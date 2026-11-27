import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_customer/core/mock/mock_api.dart';
import 'package:sevanest_customer/core/network/dio_provider.dart';
import 'package:sevanest_customer/features/service_discovery/data/catalog_repository_mock.dart';
import 'package:sevanest_customer/features/service_discovery/data/catalog_repository_remote.dart';
import 'package:sevanest_customer/features/service_discovery/domain/catalog.dart';
import 'package:sevanest_customer/features/service_discovery/presentation/providers/requirement_draft_provider.dart';

/// Default "Others" category when customer needs a custom service (BUG-CUST-014).
const otherServiceCategory = ServiceCategory(
  id: 'other',
  name: 'Others',
  description:
      'Need an unlisted service? Tap to specify your custom requirement.',
  icon: Icons.more_horiz_rounded,
  engagements: [
    EngagementOption(EngagementType.fullTime),
    EngagementOption(EngagementType.partTime),
    EngagementOption(EngagementType.daily),
    EngagementOption(EngagementType.oneTime),
  ],
);

/// Live backend in stg / prod (and in dev when switched on); seeded mock otherwise.
final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  final live = ref.watch(mockApiProvider.select((s) => s.live));
  return live
      ? CatalogRepositoryRemote(ref.watch(dioProvider))
      : CatalogRepositoryMock(() => ref.read(mockApiProvider));
});

/// `GET /catalog/categories`. Ensures "Others" option is present when catalog has services (BUG-CUST-014).
final categoriesProvider = FutureProvider.autoDispose<List<ServiceCategory>>((
  ref,
) async {
  ref.watch(mockApiProvider);
  final raw = await ref.read(catalogRepositoryProvider).categories();
  if (raw.isEmpty || raw.any((c) => c.id == 'other')) return raw;
  return [...raw, otherServiceCategory];
});

/// The category chosen in the draft, once the catalogue is loaded.
final selectedCategoryProvider = Provider.autoDispose<ServiceCategory?>((ref) {
  final id = ref.watch(requirementDraftProvider.select((d) => d.serviceId));
  final list = ref.watch(categoriesProvider).value;
  if (id == null) return null;
  if (list != null) {
    for (final c in list) {
      if (c.id == id) return c;
    }
  }
  if (id == 'other') return otherServiceCategory;
  return null;
});
