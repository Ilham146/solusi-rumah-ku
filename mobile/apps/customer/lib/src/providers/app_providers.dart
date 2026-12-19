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

final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  return HomeRepository(apiClient: ref.watch(apiClientProvider));
});

final serviceCatalogRepositoryProvider =
    Provider<ServiceCatalogRepository>((ref) {
  return ServiceCatalogRepository(apiClient: ref.watch(apiClientProvider));
});

final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  return BookingRepository(apiClient: ref.watch(apiClientProvider));
});

final aiRepositoryProvider = Provider<AiRepository>((ref) {
  return AiRepository(apiClient: ref.watch(apiClientProvider));
});

final aiStatusProvider = FutureProvider.autoDispose<AiStatusModel>((ref) async {
  return ref.watch(aiRepositoryProvider).getStatus();
});

final currentUserProvider = FutureProvider.autoDispose<AuthUser>((ref) async {
  return ref.watch(authRepositoryProvider).me();
});

final aiConsentsProvider =
    FutureProvider.autoDispose<List<AiConsentRecordModel>>((ref) async {
  return ref.watch(aiRepositoryProvider).listConsents();
});

final homesProvider = FutureProvider.autoDispose<List<HomeModel>>((ref) async {
  return ref.watch(homeRepositoryProvider).listHomes();
});

class ActiveHomeIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String publicId) => state = publicId;

  void clear() => state = null;
}

final activeHomeIdProvider =
    NotifierProvider<ActiveHomeIdNotifier, String?>(ActiveHomeIdNotifier.new);

final activeHomeProvider = Provider.autoDispose<HomeModel?>((ref) {
  final selectedId = ref.watch(activeHomeIdProvider);
  final homesAsync = ref.watch(homesProvider);

  return switch (homesAsync) {
    AsyncData(:final value) when value.isNotEmpty => value.firstWhere(
        (home) => home.publicId == selectedId,
        orElse: () => value.first,
      ),
    _ => null,
  };
});

class ServiceFilter {
  const ServiceFilter({
    this.categorySlug,
    this.emergency,
  });

  final String? categorySlug;
  final bool? emergency;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ServiceFilter &&
            other.categorySlug == categorySlug &&
            other.emergency == emergency;
  }

  @override
  int get hashCode => Object.hash(categorySlug, emergency);
}

class BookingEstimateQuery {
  const BookingEstimateQuery({
    required this.homePublicId,
    this.homeAddressPublicId,
    required this.serviceSlug,
  });

  final String homePublicId;
  final String? homeAddressPublicId;
  final String serviceSlug;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BookingEstimateQuery &&
            other.homePublicId == homePublicId &&
            other.homeAddressPublicId == homeAddressPublicId &&
            other.serviceSlug == serviceSlug;
  }

  @override
  int get hashCode =>
      Object.hash(homePublicId, homeAddressPublicId, serviceSlug);
}

class BookingListFilter {
  const BookingListFilter({
    this.status,
    this.emergency,
    this.page = 1,
  });

  final String? status;
  final bool? emergency;
  final int page;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BookingListFilter &&
            other.status == status &&
            other.emergency == emergency &&
            other.page == page;
  }

  @override
  int get hashCode => Object.hash(status, emergency, page);
}

final serviceCategoriesProvider =
    FutureProvider.autoDispose<List<ServiceCategoryModel>>((ref) async {
  return ref.watch(serviceCatalogRepositoryProvider).listCategories();
});

final servicesProvider = FutureProvider.autoDispose
    .family<List<ServiceModel>, ServiceFilter>((ref, filter) async {
  return ref.watch(serviceCatalogRepositoryProvider).listServices(
        categorySlug: filter.categorySlug,
        emergency: filter.emergency,
      );
});

final serviceDetailProvider =
    FutureProvider.autoDispose.family<ServiceModel, String>((ref, slug) async {
  return ref.watch(serviceCatalogRepositoryProvider).getService(slug);
});

final bookingEstimateProvider = FutureProvider.autoDispose
    .family<BookingEstimateModel, BookingEstimateQuery>((ref, query) async {
  return ref.watch(bookingRepositoryProvider).estimateBooking(
        homePublicId: query.homePublicId,
        homeAddressPublicId: query.homeAddressPublicId,
        serviceSlug: query.serviceSlug,
      );
});

final bookingsProvider = FutureProvider.autoDispose
    .family<PaginatedBookingsModel, BookingListFilter>((ref, filter) async {
  return ref.watch(bookingRepositoryProvider).listBookings(
        status: filter.status,
        emergency: filter.emergency,
        page: filter.page,
      );
});

final bookingDetailProvider =
    FutureProvider.autoDispose.family<BookingModel, String>((ref, id) async {
  return ref.watch(bookingRepositoryProvider).getBooking(id);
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

final customerBookingEventsProvider = StreamProvider.autoDispose
    .family<ReverbEvent, String>((ref, bookingPublicId) {
  return ref
      .watch(reverbClientProvider)
      .subscribe(ReverbClient.bookingChannel(bookingPublicId));
});

final customerMediaBytesProvider = FutureProvider.autoDispose
    .family<Uint8List, String>((ref, contentPath) async {
  return ref.watch(bookingRepositoryProvider).fetchMediaBytes(contentPath);
});
