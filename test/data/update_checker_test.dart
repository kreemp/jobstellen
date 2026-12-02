import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/data/update_checker.dart';

class FakeGithubAdapter implements HttpClientAdapter {
  FakeGithubAdapter(this.status, this.body);

  final int status;
  final Object body;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _release = {
  'tag_name': 'v1.2.0',
  'body': 'Новое: карта',
  'html_url': 'https://github.com/me/jobstellen/releases/tag/v1.2.0',
  'assets': [
    {
      'name': 'Jobstellen.apk',
      'browser_download_url': 'https://example.com/Jobstellen.apk',
    },
    {
      'name': 'JobstellenSetup.exe',
      'browser_download_url': 'https://example.com/JobstellenSetup.exe',
    },
    {'name': 'other.zip', 'browser_download_url': 'https://example.com/o.zip'},
  ],
};

UpdateChecker checker(FakeGithubAdapter a, {String owner = 'me'}) =>
    UpdateChecker(Dio()..httpClientAdapter = a, owner: owner);

void main() {
  test('isNewer compares numerically, not as text', () {
    expect(isNewer('1.10.0', '1.2.0'), isTrue);
    expect(isNewer('1.2.0', '1.10.0'), isFalse);
    expect(isNewer('v2.0', '1.9.9'), isTrue);
    expect(isNewer('1.2.0-beta', '1.2.0'), isFalse);
    expect(isNewer('1.2.1', '1.2.0'), isTrue);
    expect(isNewer('1.0.0', '1.0.0'), isFalse);
  });

  test('check parses assets', () async {
    final a = FakeGithubAdapter(200, _release);
    final info = await checker(a).check('1.0.0');
    expect(info, isNotNull);
    expect(info!.version, '1.2.0');
    expect(info.notes, 'Новое: карта');
    expect(info.apkUrl, Uri.parse('https://example.com/Jobstellen.apk'));
    expect(info.exeUrl, Uri.parse('https://example.com/JobstellenSetup.exe'));
    expect(info.pageUrl.path, '/me/jobstellen/releases/tag/v1.2.0');
    final req = a.requests.single;
    expect(
      req.uri.toString(),
      'https://api.github.com/repos/me/jobstellen/releases/latest',
    );
    expect(req.headers['Accept'], 'application/vnd.github+json');
  });

  test('check returns null when same version', () async {
    expect(
      await checker(FakeGithubAdapter(200, _release)).check('1.2.0'),
      isNull,
    );
    expect(
      await checker(FakeGithubAdapter(200, _release)).check('1.10.0'),
      isNull,
    );
  });

  test('placeholder owner is reported without a request', () async {
    final a = FakeGithubAdapter(200, _release);
    await expectLater(
      checker(a, owner: 'OWNER').check('1.0.0'),
      throwsA(isA<UpdatesNotConfigured>()),
    );
    expect(a.requests, isEmpty);
  });

  test('404 means no releases yet', () async {
    await expectLater(
      checker(FakeGithubAdapter(404, {'message': 'Not Found'})).check('1.0.0'),
      throwsA(isA<NoReleasesYet>()),
    );
  });

  test('403 is a rate limit', () async {
    await expectLater(
      checker(FakeGithubAdapter(403, {'message': 'rate limit'})).check('1.0.0'),
      throwsA(isA<UpdatesRateLimited>()),
    );
  });
}
