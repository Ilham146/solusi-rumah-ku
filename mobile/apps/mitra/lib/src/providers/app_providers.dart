import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(tokenStorage: ref.watch(tokenStorageProvider));
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    apiClient: ref.watch(apiClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final mitraRepositoryProvider = Provider<MitraRepository>((ref) {
  return MitraRepository(apiClient: ref.watch(apiClientProvider));
});

final serviceCatalogRepositoryProvider =
    Provider<ServiceCatalogRepository>((ref) {
  return ServiceCatalogRepository(apiClient: ref.watch(apiClientProvider));
});

final authUserProvider = FutureProvider.autoDispose<AuthUser>((ref) async {
  return ref.watch(authRepositoryProvider).me();
});

final mitraProfileProvider =
    FutureProvider.autoDispose<MitraProfileModel?>((ref) async {
  return ref.watch(mitraRepositoryProvider).getProfile();
});

final serviceCatalogProvider =
    FutureProvider.autoDispose<List<ServiceModel>>((ref) async {
  return ref.watch(serviceCatalogRepositoryProvider).listServices();
});

final mitraOffersProvider = FutureProvider.autoDispose
    .family<List<MitraOfferModel>, String>((ref, status) async {
  return ref.watch(mitraRepositoryProvider).listOffers(status: status);
});

class MitraBookingListFilter {
  const MitraBookingListFilter({
    this.status,
    this.page = 1,
  });

  final String? status;
  final int page;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is MitraBookingListFilter &&
            other.status == status &&
            other.page == page;
  }

  @override
  int get hashCode => Object.hash(status, page);
}

final mitraBookingsProvider = FutureProvider.autoDispose
    .family<PaginatedMitraBookingsModel, MitraBookingListFilter>(
        (ref, filter) async {
  return ref.watch(mitraRepositoryProvider).listBookings(
        status: filter.status,
        page: filter.page,
      );
});

final mitraBookingDetailProvider = FutureProvider.autoDispose
    .family<MitraBookingModel, String>((ref, bookingPublicId) async {
  return ref.watch(mitraRepositoryProvider).getBooking(bookingPublicId);
});

final reverbClientProvider = Provider<ReverbClient>((ref) {
  final client = ReverbClient(
    apiClient: ref.watch(apiClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
  ref.onDispose(client.dispose);
  return client;
});

final reverbConnectionStateProvider =
    StreamProvider.autoDispose<ReverbConnectionState>((ref) async* {
  final client = ref.watch(reverbClientProvider);
  yield client.connectionState;
  yield* client.connectionStateStream;
});

final mitraOfferEventsProvider = StreamProvider.autoDispose
    .family<ReverbEvent, String>((ref, technicianPublicId) {
  return ref
      .watch(reverbClientProvider)
      .subscribe(ReverbClient.mitraChannel(technicianPublicId));
});

final mitraBookingEventsProvider = StreamProvider.autoDispose
    .family<ReverbEvent, String>((ref, bookingPublicId) {
  return ref
      .watch(reverbClientProvider)
      .subscribe(ReverbClient.bookingChannel(bookingPublicId));
});

final mitraDocumentsProvider =
    FutureProvider.autoDispose<List<TechnicianDocumentModel>>((ref) async {
  return ref.watch(mitraRepositoryProvider).listDocuments();
});

final mitraMediaBytesProvider = FutureProvider.autoDispose
    .family<Uint8List, String>((ref, contentPath) async {
  return ref.watch(mitraRepositoryProvider).fetchMediaBytes(contentPath);
});

final mitraReviewsProvider =
    FutureProvider.autoDispose<PaginatedMitraReviewsModel>((ref) async {
  return ref.watch(mitraRepositoryProvider).listReviews(page: 1);
});

final mitraWalletProvider =
    FutureProvider.autoDispose<PaginatedWalletModel>((ref) async {
  return ref.watch(mitraRepositoryProvider).getWallet(page: 1);
});

final mitraPayoutsProvider =
    FutureProvider.autoDispose<PaginatedPayoutsModel>((ref) async {
  return ref.watch(mitraRepositoryProvider).listPayouts(page: 1);
});
