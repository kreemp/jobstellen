import 'dart:async';
import 'dart:collection';

import 'package:dio/dio.dart';
import 'package:jobstellen/app/config.dart';

const appUserAgent = 'Jobstellen/$appVersion (personal, non-commercial)';

Dio createDio({Map<String, String> headers = const {}}) {
  return Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: {
        'User-Agent': appUserAgent,
        'Accept-Encoding': 'gzip',
        ...headers,
      },
    ),
  );
}

/// Limits the number of concurrently running async tasks.
class RequestLimiter {
  RequestLimiter(this.max);

  final int max;
  int _active = 0;
  final Queue<Completer<void>> _waiting = Queue();

  Future<T> run<T>(Future<T> Function() task) async {
    if (_active >= max) {
      final c = Completer<void>();
      _waiting.add(c);
      await c.future;
    } else {
      _active++;
    }
    try {
      return await task();
    } finally {
      if (_waiting.isNotEmpty) {
        // Hand the slot directly to the next waiter.
        _waiting.removeFirst().complete();
      } else {
        _active--;
      }
    }
  }
}

final globalLimiter = RequestLimiter(4);

Future<T> withRetry<T>(
  Future<T> Function() fn, {
  int attempts = 3,
  Duration base = const Duration(seconds: 1),
  bool Function(Object e)? retryIf,
}) async {
  for (var i = 0; ; i++) {
    try {
      return await fn();
    } catch (e) {
      if (i >= attempts - 1 || (retryIf != null && !retryIf(e))) rethrow;
      await Future<void>.delayed(base * (1 << i));
    }
  }
}

/// [withRetry] where every attempt takes its own [limiter] slot (default:
/// [globalLimiter]), so the backoff sleeps between attempts do not block
/// other requests.
Future<T> limitedRetry<T>(
  Future<T> Function() fn, {
  RequestLimiter? limiter,
  int attempts = 3,
  Duration base = const Duration(seconds: 1),
  bool Function(Object e)? retryIf,
}) {
  final l = limiter ?? globalLimiter;
  return withRetry(
    () => l.run(fn),
    attempts: attempts,
    base: base,
    retryIf: retryIf,
  );
}

/// True for errors worth retrying: timeouts, connection errors, 5xx and 429.
bool isTransientDioError(Object e) {
  if (e is! DioException) return false;
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.connectionError:
      return true;
    case DioExceptionType.badResponse:
      final s = e.response?.statusCode ?? 0;
      return s >= 500 || s == 429;
    default:
      return false;
  }
}
