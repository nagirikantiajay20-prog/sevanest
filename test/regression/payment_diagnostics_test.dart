import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/features/payment/data/payment_diagnostics.dart';
import 'package:sevanest_customer/features/payment/data/payment_repository_remote.dart';

import '../helpers/fakes.dart';

Dio dio(Future<ResponseBody> Function(RequestOptions) h) =>
    Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = FakeAdapter(h);

void main() {
  setUp(PaymentDiagnostics.lines.clear);

  test('a failed verify records status, code and requestId only', () async {
    final repo = PaymentRepositoryRemote(
      dio(
        (o) async => jsonBody(
          '{"code":"PAYMENT_VERIFICATION_FAILED","message":"secret text",'
          '"requestId":"req-123"}',
          502,
        ),
      ),
    );
    await expectLater(
      repo.verify(
        'p1',
        providerPaymentId: 'pay_SECRET',
        signature: 'SIGNATURE',
        idempotencyKey: 'key-12345678',
      ),
      throwsA(isA<ServerFailure>()),
    );
    final line = PaymentDiagnostics.lines.single;
    expect(line, contains(' verify '));
    expect(line, contains('http=502'));
    expect(line, contains('code=PAYMENT_VERIFICATION_FAILED'));
    expect(line, contains('requestId=req-123'));
    for (final s in ['SIGNATURE', 'pay_SECRET', 'secret text']) {
      expect(line, isNot(contains(s)));
    }
  });

  test('free text is dropped from a line', () {
    PaymentDiagnostics.record('x', {'reason': 'call me on 98765 43210'});
    expect(PaymentDiagnostics.lines.single, isNot(contains('98765')));
  });
}
