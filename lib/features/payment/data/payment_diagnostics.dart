import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Sanitized payment trail for the backend developer: time, step, HTTP status, backend error
/// `code` / `requestId`, payment status and the SDK's error codes. Never a signature, gateway
/// payment id, key, message text or anything about the customer: every value must be a short
/// code-like token or it is dropped.
abstract final class PaymentDiagnostics {
  static const _max = 50;
  static final _token = RegExp(r'^[A-Za-z0-9_.:/-]{1,64}$');

  /// The latest lines, oldest first (also written to the device log as `[pay-diag]`).
  static final lines = <String>[];

  static void record(String step, [Map<String, Object?> fields = const {}]) {
    final out = StringBuffer(
      '[pay-diag] ${DateTime.now().toUtc().toIso8601String()} $step',
    );
    for (final e in fields.entries) {
      final v = '${e.value ?? ''}';
      if (_token.hasMatch(v)) out.write(' ${e.key}=$v');
    }
    lines.add('$out');
    if (lines.length > _max) lines.removeAt(0);
    debugPrint('$out');
  }

  /// A refused or unanswered backend call.
  static void httpFailure(String step, DioException e, {String? paymentId}) {
    final body = e.response?.data;
    record(step, {
      'paymentId': paymentId,
      'http': e.response?.statusCode,
      'code': body is Map ? body['code'] : null,
      'requestId': body is Map ? body['requestId'] : null,
      'transport': e.response == null ? e.type.name : null,
    });
  }
}
