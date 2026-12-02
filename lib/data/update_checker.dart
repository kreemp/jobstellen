/// Manual "Check for updates" against GitHub Releases. Runs only when the
/// user asks; no background checks.
library;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/app/config.dart';
import 'package:jobstellen/data/providers.dart';

class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.notes,
    this.apkUrl,
    this.exeUrl,
    required this.pageUrl,
  });

  final String version;
  final String notes;
  final Uri? apkUrl;
  final Uri? exeUrl;
  final Uri pageUrl;
}

/// `githubOwner` is still the placeholder; there is nothing to ask.
class UpdatesNotConfigured implements Exception {
  const UpdatesNotConfigured();
}

/// GitHub refused the request because of rate limiting.
class UpdatesRateLimited implements Exception {
  const UpdatesRateLimited();
}

/// The repository has no published release yet.
class NoReleasesYet implements Exception {
  const NoReleasesYet();
}

/// `1.2.0` vs `1.10.0`: compares up to three numeric parts, ignoring a
/// leading `v` and any `-suffix`. True when [a] is newer than [b].
bool isNewer(String a, String b) {
  final pa = _parts(a);
  final pb = _parts(b);
  for (var i = 0; i < 3; i++) {
    if (pa[i] != pb[i]) return pa[i] > pb[i];
  }
  return false;
}

String _stripV(String s) {
  final t = s.trim();
  return t.startsWith('v') || t.startsWith('V') ? t.substring(1) : t;
}

List<int> _parts(String v) {
  var s = _stripV(v);
  final dash = s.indexOf(RegExp('[-+]'));
  if (dash >= 0) s = s.substring(0, dash);
  final nums = s.split('.');
  return [
    for (var i = 0; i < 3; i++)
      i < nums.length ? int.tryParse(nums[i].trim()) ?? 0 : 0,
  ];
}

class UpdateChecker {
  UpdateChecker(this._dio, {this.owner = githubOwner, this.repo = githubRepo});

  final Dio _dio;
  final String owner;
  final String repo;

  /// The latest release when it is newer than [currentVersion], else null.
  /// Throws [UpdatesNotConfigured], [NoReleasesYet], [UpdatesRateLimited] or
  /// a [DioException] on network errors.
  Future<UpdateInfo?> check(String currentVersion) async {
    if (owner == 'OWNER') throw const UpdatesNotConfigured();
    final Response<dynamic> res;
    try {
      res = await _dio.get<dynamic>(
        'https://api.github.com/repos/$owner/$repo/releases/latest',
        options: Options(
          headers: {'Accept': 'application/vnd.github+json'},
          responseType: ResponseType.json,
        ),
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 404) throw const NoReleasesYet();
      if (status == 403 || status == 429) throw const UpdatesRateLimited();
      rethrow;
    }
    final json = res.data;
    if (json is! Map) throw const FormatException('Unexpected response');
    final tag = _stripV(json['tag_name'] as String? ?? '');
    if (tag.isEmpty || !isNewer(tag, currentVersion)) return null;

    Uri? asset(String name) {
      for (final a in (json['assets'] as List?) ?? const []) {
        if (a is Map && a['name'] == name) {
          return Uri.tryParse(a['browser_download_url'] as String? ?? '');
        }
      }
      return null;
    }

    return UpdateInfo(
      version: tag,
      notes: (json['body'] as String? ?? '').trim(),
      apkUrl: asset('Jobstellen.apk'),
      exeUrl: asset('JobstellenSetup.exe'),
      pageUrl:
          Uri.tryParse(json['html_url'] as String? ?? '') ??
          Uri.https('github.com', '/$owner/$repo/releases/latest'),
    );
  }
}

final updateCheckerProvider = Provider<UpdateChecker>(
  (ref) => UpdateChecker(ref.watch(dioProvider)),
);
