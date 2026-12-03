import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/app/config.dart';

void main() {
  test('limiter never runs more than 4 at once', () async {
    final limiter = RequestLimiter(4);
    var active = 0;
    var maxActive = 0;
    Future<int> task(int i) => limiter.run(() async {
      active++;
      if (active > maxActive) maxActive = active;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      active--;
      return i;
    });
    final results = await Future.wait(List.generate(10, task));
    expect(results, List.generate(10, (i) => i));
    expect(maxActive, lessThanOrEqualTo(4));
    expect(maxActive, greaterThan(1));
  });

  test('withRetry retries then succeeds', () async {
    var calls = 0;
    final r = await withRetry(() async {
      calls++;
      if (calls < 3) throw Exception('fail');
      return 'ok';
    }, base: const Duration(milliseconds: 1));
    expect(r, 'ok');
    expect(calls, 3);
  });

  test('withRetry respects retryIf=false', () async {
    var calls = 0;
    await expectLater(
      withRetry(
        () async {
          calls++;
          throw Exception('fail');
        },
        base: const Duration(milliseconds: 1),
        retryIf: (_) => false,
      ),
      throwsException,
    );
    expect(calls, 1);
  });

  test('limitedRetry releases the limiter slot during backoff', () async {
    final limiter = RequestLimiter(1);
    final events = <String>[];
    var calls = 0;
    final slow = limitedRetry(
      () async {
        calls++;
        if (calls == 1) throw Exception('transient');
        events.add('retry done');
        return 'ok';
      },
      limiter: limiter,
      base: const Duration(milliseconds: 300),
    );
    // Give the first attempt time to fail and start its backoff sleep.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final other = limiter.run(() async => events.add('other done'));
    await Future.wait([slow, other]);
    expect(calls, 2);
    expect(events, ['other done', 'retry done']);
  });

  test('createDio sets user agent and timeouts', () {
    final dio = createDio(headers: {'X-Test': '1'});
    expect(dio.options.headers['User-Agent'], appUserAgent);
    expect(dio.options.headers['Accept-Encoding'], 'gzip');
    expect(dio.options.headers['X-Test'], '1');
    expect(dio.options.connectTimeout, const Duration(seconds: 10));
    expect(dio.options.receiveTimeout, const Duration(seconds: 15));
    expect(appUserAgent, 'Jobstellen/$appVersion (personal, non-commercial)');
  });

  group('isTransientDioError', () {
    final ro = RequestOptions(path: '/x');
    DioException ex(DioExceptionType t, [int? status]) => DioException(
      requestOptions: ro,
      type: t,
      response: status == null
          ? null
          : Response(requestOptions: ro, statusCode: status),
    );

    test('retries timeouts, connection errors, 5xx and 429', () {
      expect(
        isTransientDioError(ex(DioExceptionType.connectionTimeout)),
        isTrue,
      );
      expect(isTransientDioError(ex(DioExceptionType.receiveTimeout)), isTrue);
      expect(isTransientDioError(ex(DioExceptionType.sendTimeout)), isTrue);
      expect(isTransientDioError(ex(DioExceptionType.connectionError)), isTrue);
      expect(
        isTransientDioError(ex(DioExceptionType.badResponse, 503)),
        isTrue,
      );
      expect(
        isTransientDioError(ex(DioExceptionType.badResponse, 429)),
        isTrue,
      );
    });

    test('does not retry 4xx, cancel or non-Dio errors', () {
      expect(
        isTransientDioError(ex(DioExceptionType.badResponse, 404)),
        isFalse,
      );
      expect(
        isTransientDioError(ex(DioExceptionType.badResponse, 400)),
        isFalse,
      );
      expect(isTransientDioError(ex(DioExceptionType.cancel)), isFalse);
      expect(isTransientDioError(Exception('x')), isFalse);
    });
  });
}
