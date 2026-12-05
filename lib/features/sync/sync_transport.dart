/// The transfer itself, over the local network without any server: the host
/// (the device showing the QR code) listens on a random port; the guest
/// (the device that scanned it) sends its encrypted data in one request and
/// gets the host's data back in the response. Then the host stops listening.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:jobstellen/features/sync/sync_crypto.dart';

/// Largest accepted message (favorites with full company data stay far
/// below this once gzipped).
const syncMaxBytes = 32 * 1024 * 1024;

/// The host gives up after this long without a transfer.
const syncHostTimeout = Duration(minutes: 10);

/// Private IPv4 addresses of this device, Wi-Fi-like ranges first.
Future<List<String>> localIPv4Addresses() async {
  final List<NetworkInterface> interfaces;
  try {
    interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
  } catch (_) {
    return const [];
  }
  final found = <String>[
    for (final i in interfaces)
      for (final a in i.addresses)
        if (isPrivateIPv4(a.address)) a.address,
  ];
  int rank(String a) => a.startsWith('192.168.')
      ? 0
      : a.startsWith('10.')
      ? 1
      : 2;
  found.sort((a, b) => rank(a).compareTo(rank(b)));
  return found.toSet().toList();
}

/// Why a transfer failed.
enum SyncFailure {
  /// None of the host's addresses answered (another network, a firewall,
  /// or Wi-Fi that keeps devices apart).
  unreachable,

  /// The host refused the key: the code is from an earlier attempt.
  rejected,

  /// The other device runs an incompatible version.
  incompatible,

  /// The connection broke off.
  broken,
}

class SyncException implements Exception {
  const SyncException(this.failure);

  final SyncFailure failure;

  @override
  String toString() => 'SyncException($failure)';
}

/// Called on the host with the guest's bundle; returns the bundle to send
/// back. Throwing makes the host answer with an error.
typedef SyncHandler = Future<Map<String, Object?>> Function(
  Map<String, Object?> guestBundle,
);

/// The listening side. [done] completes after one successful exchange with
/// what the handler returned, or with an error on timeout / [close].
class SyncHost {
  SyncHost._(this._server, this.invite, this._handler) {
    _timer = Timer(syncHostTimeout, () => _finish(error: TimeoutException('')));
    _server.listen(_serve, onError: (_) {});
  }

  /// Starts listening on all interfaces at a random port. Null when this
  /// device has no local network address. [addresses] replaces the detected
  /// ones (tests).
  static Future<SyncHost?> start(
    SyncHandler handler, {
    List<String>? addresses,
  }) async {
    addresses ??= await localIPv4Addresses();
    if (addresses.isEmpty) return null;
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0)
      // A connection that stalls must not block the real guest for long.
      ..idleTimeout = const Duration(seconds: 30);
    return SyncHost._(
      server,
      SyncInvite.create(addresses, server.port),
      handler,
    );
  }

  final HttpServer _server;
  final SyncHandler _handler;
  final SyncInvite invite;
  late final Timer _timer;
  final _done = Completer<Map<String, Object?>>();
  var _busy = false;
  var _failures = 0;

  Future<Map<String, Object?>> get done => _done.future;

  Future<void> _serve(HttpRequest req) async {
    final res = req.response;
    // Finishing closes the server: only after the response went out.
    void Function()? finish;
    try {
      if (req.method != 'POST' || req.uri.path != '/sync') {
        res.statusCode = HttpStatus.notFound;
        return;
      }
      if (_busy || _done.isCompleted) {
        res.statusCode = HttpStatus.conflict;
        return;
      }
      _busy = true;
      try {
        final body = await _readAll(req).timeout(const Duration(seconds: 30));
        if (body == null) {
          res.statusCode = HttpStatus.requestEntityTooLarge;
          return;
        }
        final Map<String, Object?> guest;
        try {
          guest = await openBundle(body, invite.key, SyncDirection.toHost);
        } on SyncAuthError {
          // A stranger on the network: after a few, stop listening.
          res.statusCode = HttpStatus.forbidden;
          if (++_failures >= 5) {
            finish = () =>
                _finish(error: const SyncException(SyncFailure.rejected));
          }
          return;
        }
        final Map<String, Object?> reply;
        try {
          reply = await _handler(guest);
        } catch (e) {
          res.statusCode = e is FormatException
              ? HttpStatus.unprocessableEntity
              : HttpStatus.internalServerError;
          finish = () => _finish(error: e);
          return;
        }
        final sealed = await sealBundle(
          reply,
          invite.key,
          SyncDirection.toGuest,
        );
        res
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.binary
          ..contentLength = sealed.length
          ..add(sealed);
        finish = () => _finish(result: guest);
      } finally {
        _busy = false;
      }
    } catch (_) {
      res.statusCode = HttpStatus.badRequest;
    } finally {
      try {
        await res.close();
      } catch (_) {}
      finish?.call();
    }
  }

  void _finish({Map<String, Object?>? result, Object? error}) {
    if (_done.isCompleted) return;
    if (error != null) {
      _done.completeError(error);
    } else {
      _done.complete(result!);
    }
    unawaited(close());
  }

  /// Stops listening (completes [done] with an error if nothing was sent).
  Future<void> close() async {
    _timer.cancel();
    if (!_done.isCompleted) {
      _done.completeError(const SyncException(SyncFailure.broken));
      // Nobody may be listening on [done] after the screen closed.
      _done.future.ignore();
    }
    await _server.close(force: true);
  }
}

Future<Uint8List?> _readAll(Stream<List<int>> s) async {
  final b = BytesBuilder(copy: false);
  await for (final chunk in s) {
    b.add(chunk);
    if (b.length > syncMaxBytes) return null;
  }
  return b.takeBytes();
}

/// The scanning side: sends [bundle] to the host from [invite] and returns
/// the host's bundle. Tries each address in turn. Throws [SyncException].
Future<Map<String, Object?>> syncWithHost(
  SyncInvite invite,
  Map<String, Object?> bundle, {
  Duration connectTimeout = const Duration(seconds: 4),
  Duration responseTimeout = const Duration(minutes: 2),
}) async {
  final sealed = await sealBundle(bundle, invite.key, SyncDirection.toHost);
  final client = HttpClient()
    ..connectionTimeout = connectTimeout
    ..findProxy = (_) => 'DIRECT';
  try {
    SyncFailure? refused;
    for (final address in invite.addresses) {
      final HttpClientRequest req;
      try {
        req = await client.post(address, invite.port, '/sync');
      } catch (_) {
        continue; // not reachable at this address
      }
      try {
        req.headers.contentType = ContentType.binary;
        req.contentLength = sealed.length;
        req.add(sealed);
        final res = await req.close().timeout(responseTimeout);
        final body = await _readAll(res).timeout(responseTimeout);
        switch (res.statusCode) {
          case HttpStatus.ok:
            if (body == null) throw const SyncException(SyncFailure.broken);
            try {
              return await openBundle(body, invite.key, SyncDirection.toGuest);
            } on SyncAuthError {
              throw const SyncException(SyncFailure.rejected);
            }
          case HttpStatus.forbidden:
          case HttpStatus.notFound:
            // Perhaps another device at an old address: try the next one.
            refused = SyncFailure.rejected;
            continue;
          case HttpStatus.conflict:
            throw const SyncException(SyncFailure.rejected);
          case HttpStatus.unprocessableEntity:
            throw const SyncException(SyncFailure.incompatible);
          default:
            throw const SyncException(SyncFailure.broken);
        }
      } on SyncException {
        rethrow;
      } on FormatException {
        throw const SyncException(SyncFailure.incompatible);
      } catch (_) {
        throw const SyncException(SyncFailure.broken);
      }
    }
    throw SyncException(refused ?? SyncFailure.unreachable);
  } finally {
    client.close(force: true);
  }
}
