import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_customer/core/errors/app_failure.dart';
import 'package:sevanest_customer/core/network/dio_provider.dart';
import 'package:sevanest_customer/features/addresses/domain/address.dart';
import 'package:sevanest_customer/features/addresses/presentation/providers/address_providers.dart';
import 'package:sevanest_customer/features/authentication/presentation/providers/auth_providers.dart';
import 'package:sevanest_customer/features/customer_profile/data/customer_profile_repository_demo.dart';
import 'package:sevanest_customer/features/customer_profile/data/customer_profile_repository_remote.dart';
import 'package:sevanest_customer/features/customer_profile/domain/customer_profile.dart';
import 'package:sevanest_customer/features/customer_profile/domain/profile_completion.dart';
import 'package:sevanest_customer/features/customer_profile/presentation/providers/customer_photo_providers.dart';
import 'package:sevanest_customer/shared/utils/submit_state.dart';

/// Kept on the device while the demo login is active (dev flavor); otherwise the backend.
final customerProfileRepositoryProvider = Provider<CustomerProfileRepository>(
  (ref) => ref.watch(demoLoginProvider)
      ? CustomerProfileRepositoryDemo()
      : CustomerProfileRepositoryRemote(ref.watch(dioProvider)),
);

/// V1 is English only (BUG-CUST-001, OPEN_QUESTIONS #16). Add a language here once it is translated.
const profileLanguages = [(code: 'en', label: 'English', enabled: true)];

/// `GET /customers/me`. Auto-disposed so one customer's data never outlives their session.
class ProfileNotifier extends AsyncNotifier<CustomerProfile> {
  @override
  Future<CustomerProfile> build() =>
      ref.read(customerProfileRepositoryProvider).get();

  // ignore: use_setters_to_change_properties
  void replace(CustomerProfile p) => state = AsyncData(p);
}

final profileProvider =
    AsyncNotifierProvider.autoDispose<ProfileNotifier, CustomerProfile>(
      ProfileNotifier.new,
    );

/// Create (`POST`) on first login, update (`PATCH`) afterwards. Ignores taps while a request runs.
class ProfileFormController extends Notifier<SubmitState> {
  @override
  SubmitState build() => const SubmitState();

  /// Returns the saved profile, or null on failure (see [state]).
  Future<CustomerProfile?> submit({
    required bool create,
    required String name,
    required String email,
    required String preferredLanguage,
  }) async {
    if (state.busy) return null;
    state = const SubmitState(busy: true);
    final repo = ref.read(customerProfileRepositoryProvider);
    try {
      final saved = create
          ? await repo.create(
              name: name,
              email: email,
              preferredLanguage: preferredLanguage,
            )
          : await repo.update(
              name: name,
              email: email,
              preferredLanguage: preferredLanguage,
            );
      state = const SubmitState();
      return saved;
    } on AppFailure catch (f) {
      state = SubmitState(failure: f);
      return null;
    }
  }
}

final profileFormProvider =
    NotifierProvider.autoDispose<ProfileFormController, SubmitState>(
      ProfileFormController.new,
    );

/// Persisted profile completion percentage (0–100) across profile, addresses, and photo.
final profileCompletionProvider = Provider.autoDispose<int>((ref) {
  final profile = ref.watch(profileProvider).value;
  final addresses = ref.watch(addressesProvider).value ?? const <Address>[];
  final photo = ref.watch(profilePhotoProvider).value;
  return calculateSavedProfileCompletion(
    profile: profile,
    addresses: addresses,
    photo: photo,
  );
});
