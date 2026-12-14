// Backend confirmations of 2026-12-14: history `status` values, summary parameters and the
// `replace` action of `allowedActions`.
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/features/booking/data/booking_repository_remote.dart';
import 'package:sevanest_customer/features/booking/domain/booking.dart';

import '../helpers/fakes.dart';

void main() {
  late List<RequestOptions> seen;

  BookingRepositoryRemote repo(String body) {
    seen = [];
    return BookingRepositoryRemote(
      Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = FakeAdapter((o) async {
          seen.add(o);
          return jsonBody(body, 200);
        }),
    );
  }

  test(
    'history sends status only for COMPLETED, REPLACED, CANCELLED',
    () async {
      const supported = {
        BookingStatus.completed: 'COMPLETED',
        BookingStatus.replaced: 'REPLACED',
        BookingStatus.cancelled: 'CANCELLED',
      };
      for (final s in BookingStatus.values) {
        await repo(
          '{"data":[],"meta":{"total":0}}',
        ).history(HistoryFilter(status: s));
        expect(
          seen.single.queryParameters['status'],
          supported[s],
          reason: s.name,
        );
      }
    },
  );

  test('summary sends year and category, never status or search', () async {
    await repo(
      '{"totalServices":0,"distinctWorkers":0,"totalSpentMinor":0}',
    ).historySummary(
      const HistoryFilter(
        year: 2026,
        category: 'COOK',
        search: 'ramesh',
        status: BookingStatus.completed,
      ),
    );
    expect(seen.single.queryParameters, {'year': 2026, 'category': 'COOK'});
  });

  group('replace comes from allowedActions only', () {
    bool offered(String status, {Object? actions, String? workerId = 'w1'}) =>
        Booking.fromJson({
          'id': 'b1',
          'status': status,
          'workerId': ?workerId,
          'allowedActions': ?actions,
        })!.actions.contains(BookingAction.replace);

    test('ACTIVE with and without the action', () {
      expect(offered('ACTIVE', actions: ['replace']), isTrue);
      expect(offered('ACTIVE', actions: ['cancel']), isFalse);
      expect(offered('ACTIVE', actions: <String>[]), isFalse);
      // No list at all: ACTIVE alone is not enough.
      expect(offered('ACTIVE'), isFalse);
    });

    test('REPLACEMENT_REQUESTED or no assigned worker', () {
      expect(offered('REPLACEMENT_REQUESTED', actions: <String>[]), isFalse);
      expect(offered('REPLACEMENT_REQUESTED', actions: ['replace']), isFalse);
      expect(offered('ACTIVE', actions: ['replace'], workerId: null), isFalse);
    });
  });
}
