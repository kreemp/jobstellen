/// The QR code of a device transfer and the encryption of what is sent.
///
/// The code holds the host's local addresses, its port and a fresh random
/// 256-bit key. Whoever scans it can talk to the host; everyone else on the
/// network sees only AES-GCM ciphertext, and a request without the key is
/// refused. Each direction has its own associated data, so a message can't
/// be sent back to the device it came from.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

const syncScheme = 'jobstellen-sync';

/// 10/8, 172.16/12 and 192.168/16: where phones and PCs at home are. A code
/// pointing anywhere else is refused, so a code from a stranger can't send
/// the data out to the internet.
bool isPrivateIPv4(String a) {
  final p = a.split('.').map(int.tryParse).toList();
  if (p.length != 4 || p.any((x) => x == null || x < 0 || x > 255)) {
    return false;
  }
  final b0 = p[0]!, b1 = p[1]!;
  return b0 == 10 ||
      (b0 == 172 && b1 >= 16 && b1 <= 31) ||
      (b0 == 192 && b1 == 168);
}

const syncProtocol = 1;

/// What the QR code says.
class SyncInvite {
  const SyncInvite({
    required this.addresses,
    required this.port,
    required this.key,
  });

  /// The host's IPv4 addresses in the local network, most likely first.
  final List<String> addresses;
  final int port;

  /// 32 random bytes.
  final List<int> key;

  /// Creates an invite with a new random key.
  factory SyncInvite.create(List<String> addresses, int port) {
    final rnd = Random.secure();
    return SyncInvite(
      addresses: addresses,
      port: port,
      key: [for (var i = 0; i < 32; i++) rnd.nextInt(256)],
    );
  }

  /// `jobstellen-sync:1?a=192.168.1.20,10.0.0.5&p=41234&k=…`
  String encode() =>
      '$syncScheme:$syncProtocol?a=${addresses.join(',')}&p=$port'
      '&k=${base64Url.encode(key).replaceAll('=', '')}';

  /// Parses a scanned or pasted code; null when it isn't one of ours (or is
  /// from an incompatible version).
  static SyncInvite? parse(String text) {
    final s = text.trim();
    final m = RegExp(
      '^$syncScheme:(\\d+)\\?(.+)\$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null || int.tryParse(m[1]!) != syncProtocol) return null;
    final Map<String, String> q;
    try {
      q = Uri.splitQueryString(m[2]!);
    } catch (_) {
      return null;
    }
    final addresses = [
      for (final a in (q['a'] ?? '').split(','))
        if (isPrivateIPv4(a.trim())) a.trim(),
    ];
    final port = int.tryParse(q['p'] ?? '');
    final k = q['k'] ?? '';
    List<int> key;
    try {
      key = base64Url.decode(k.padRight((k.length + 3) ~/ 4 * 4, '='));
    } catch (_) {
      return null;
    }
    if (addresses.isEmpty ||
        port == null ||
        port <= 0 ||
        port > 65535 ||
        key.length != 32) {
      return null;
    }
    return SyncInvite(addresses: addresses, port: port, key: key);
  }
}

/// Which way a message goes (bound into the ciphertext).
enum SyncDirection {
  toHost('jobstellen-sync/1 guest->host'),
  toGuest('jobstellen-sync/1 host->guest');

  const SyncDirection(this.aad);

  final String aad;
}

/// The key was wrong or the message was altered.
class SyncAuthError implements Exception {
  const SyncAuthError();

  @override
  String toString() => 'SyncAuthError';
}

final _aes = AesGcm.with256bits();

/// Gzipped JSON, encrypted: 12-byte nonce, ciphertext, 16-byte tag.
Future<Uint8List> sealBundle(
  Map<String, Object?> bundle,
  List<int> key,
  SyncDirection direction,
) async {
  final plain = gzip.encode(utf8.encode(jsonEncode(bundle)));
  final box = await _aes.encrypt(
    plain,
    secretKey: SecretKey(key),
    aad: utf8.encode(direction.aad),
  );
  return box.concatenation();
}

/// Reverses [sealBundle]; throws [SyncAuthError] for a wrong key or a
/// changed message, [FormatException] for something that isn't a bundle.
Future<Map<String, Object?>> openBundle(
  List<int> sealed,
  List<int> key,
  SyncDirection direction,
) async {
  final List<int> plain;
  try {
    final box = SecretBox.fromConcatenation(
      sealed,
      nonceLength: _aes.nonceLength,
      macLength: _aes.macAlgorithm.macLength,
    );
    plain = await _aes.decrypt(
      box,
      secretKey: SecretKey(key),
      aad: utf8.encode(direction.aad),
    );
  } on SecretBoxAuthenticationError {
    throw const SyncAuthError();
  } on ArgumentError {
    throw const SyncAuthError(); // too short to be a message
  }
  final json = jsonDecode(utf8.decode(gzip.decode(plain)));
  if (json is! Map) throw const FormatException('not a bundle');
  return json.cast<String, Object?>();
}
