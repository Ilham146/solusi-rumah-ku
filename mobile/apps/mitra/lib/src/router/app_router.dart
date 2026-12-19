import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../screens/auth_screen.dart';
import '../screens/mitra_availability_screen.dart';
import '../screens/mitra_documents_screen.dart';
import '../screens/mitra_reviews_screen.dart';
import '../screens/mitra_wallet_screen.dart';
import '../screens/mitra_booking_detail_screen.dart';
import '../screens/mitra_bookings_screen.dart';
import '../screens/mitra_home_screen.dart';
import '../screens/mitra_offers_screen.dart';
import '../screens/mitra_shell.dart';
import '../screens/mitra_skills_screen.dart';
import '../screens/otp_verify_screen.dart';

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
        path: '/skills',
        builder: (_, _) => const MitraSkillsScreen(),
      ),
      GoRoute(
        path: '/availability',
        builder: (_, _) => const MitraAvailabilityScreen(),
      ),
      GoRoute(
        path: '/documents',
        builder: (_, _) => const MitraDocumentsScreen(),
      ),
      GoRoute(
        path: '/reviews',
        builder: (_, _) => const MitraReviewsScreen(),
      ),
      GoRoute(
        path: '/wallet',
        builder: (_, _) => const MitraWalletScreen(),
      ),
      GoRoute(
        path: '/bookings/:publicId',
        builder: (_, state) => MitraBookingDetailScreen(
          bookingPublicId: state.pathParameters['publicId'] ?? '',
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) =>
            MitraShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const MitraHomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/offers',
                builder: (_, _) => const MitraOffersScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/bookings',
                builder: (_, _) => const MitraBookingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});