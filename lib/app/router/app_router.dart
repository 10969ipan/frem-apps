import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/app_startup.dart';
import '../../core/services/collage_projects.dart';
import '../../core/widgets/frem_scaffold_shell.dart';
import '../../core/widgets/update_center.dart';
import '../../features/editor/presentation/edit_hub_screen.dart';
import '../../features/editor/presentation/editor_workspace_screen.dart';
import '../../features/export/presentation/export_done_screen.dart';
import '../../features/export/presentation/export_options_screen.dart';
import '../../features/export/presentation/export_progress_screen.dart';
import '../../features/gallery/presentation/gallery_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/onboarding/presentation/language_selection_screen.dart';
import '../../features/onboarding/presentation/splash_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/tools/presentation/collage_screen.dart';
import '../../features/tools/presentation/preset_manager_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'frem_root');

final appRouterProvider = Provider<GoRouter>((ref) {
  final done = ref.read(startupProvider).completed;
  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: done ? '/home' : '/splash',
    redirect: (_, state) =>
        done && const {'/language', '/splash'}.contains(state.uri.path)
        ? '/home'
        : null,
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/language',
        builder: (context, state) => const LanguageSelectionScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => UpdateGate(
          child: FremScaffoldShell(navigationShell: navigationShell),
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/edit',
                builder: (context, state) => const EditHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/gallery',
                builder: (context, state) =>
                    GalleryScreen(initialTab: state.uri.queryParameters['tab']),
                routes: [
                  GoRoute(
                    path: 'batch',
                    redirect: (context, state) => '/gallery',
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/editor/:photoId',
        builder: (context, state) => EditorWorkspaceScreen(
          photoId: state.pathParameters['photoId'] ?? 'unknown',
          initialTab: state.uri.queryParameters['tab'],
          autoLight: state.uri.queryParameters['autoLight'] == '1',
          swipePayload: state.extra is EditorSwipePayload
              ? state.extra as EditorSwipePayload
              : null,
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/tools/collage',
        builder: (context, state) => CollageScreen(
          project: state.extra is CollageProject
              ? state.extra as CollageProject
              : null,
          initialPaths: state.extra is List<String>
              ? state.extra as List<String>
              : null,
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/tools/presets',
        builder: (context, state) => const PresetManagerScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/export/:photoId',
        builder: (context, state) => ExportOptionsScreen(
          photoId: state.pathParameters['photoId'] ?? 'unknown',
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/export/:photoId/progress',
        builder: (context, state) => ExportProgressScreen(
          photoId: state.pathParameters['photoId'] ?? 'unknown',
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/export/:photoId/done',
        builder: (context, state) => ExportDoneScreen(
          photoId: state.pathParameters['photoId'] ?? 'unknown',
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
