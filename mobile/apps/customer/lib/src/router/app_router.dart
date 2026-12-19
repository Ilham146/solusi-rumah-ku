import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../screens/account_privacy_screen.dart';
import '../screens/auth_screen.dart';
import '../screens/booking_detail_screen.dart';
import '../screens/bookings_screen.dart';
import '../screens/customer_shell.dart';
import '../screens/home_screen.dart';
import '../screens/homes_screen.dart';
import '../screens/otp_verify_screen.dart';
import '../screens/scan_ai_preview_screen.dart';
import '../screens/service_booking_screen.dart';
import '../screens/services_catalog_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/auth',
    routes: [
      GoRoute(
        path: '/auth',
        builder: (_, _) => const AuthScreen(),
      ),
      GoRoute(
        path: '/otp',
        builder: (_, state) {
          final rawExtra = state.extra;
          final extra = rawExtra is Map ? rawExtra : const {};
          return OtpVerifyScreen(
            phone: extra['phone']?.toString() ?? '',
            purpose: extra['purpose']?.toString() ?? 'login',
            channel: extra['channel']?.toString(),
          );
        },
      ),
      GoRoute(
        path: '/account',
        builder: (_, _) => const AccountPrivacyScreen(),
      ),
      GoRoute(
        path: '/services',
        builder: (_, state) => ServicesCatalogScreen(
          initialEmergencyOnly:
              state.uri.queryParameters['emergency'] == 'true',
          initialCategorySlug: state.uri.queryParameters['category'],
        ),
      ),
      GoRoute(
        path: '/services/:slug',
        builder: (_, state) {
          final initialService =
              state.extra is ServiceModel ? state.extra as ServiceModel : null;
          return ServiceBookingScreen(
            serviceSlug: state.pathParameters['slug'] ?? '',
            initialService: initialService,
            initialProblem: state.uri.queryParameters['problem'],
          );
        },
      ),
      GoRoute(
        path: '/bookings/:publicId',
        builder: (_, state) => BookingDetailScreen(
          bookingPublicId: state.pathParameters['publicId'] ?? '',
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) =>
            CustomerShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/bookings',
                builder: (_, _) => const BookingsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/scan-ai',
                builder: (_, _) => const ScanAiPreviewScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/homes',
                builder: (_, _) => const HomesScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});