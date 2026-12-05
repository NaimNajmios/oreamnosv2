import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/core/error/exception_mapper.dart';
import 'package:oreamnos/core/error/failures.dart';

void main() {
  test('passes an existing Failure through unchanged', () {
    const failure = RateLimitFailure('429', retryDelayMs: 1000);
    expect(mapException(failure), same(failure));
  });

  test('maps a timeout to NetworkFailure with its message', () {
    final mapped = mapException(
      TimeoutException('Receive timeout', const Duration(seconds: 90)),
    );
    expect(mapped, isA<NetworkFailure>());
    expect(mapped.message, contains('Receive timeout'));
  });

  test('maps unknown exceptions to UnknownFailure', () {
    final mapped = mapException(StateError('unexpected shape'));
    expect(mapped, isA<UnknownFailure>());
    expect(mapped.message, contains('unexpected shape'));
  });

  test('source-content failures can carry the originating URL', () {
    const failure = SourceContentFailure(
      'Could not extract tweet content.',
      url: 'https://x.com/user/status/1',
    );
    final mapped = mapException(failure) as SourceContentFailure;
    expect(mapped.url, 'https://x.com/user/status/1');
  });
}
