/// Routes and the adaptive navigation shell: a bottom NavigationBar on
/// narrow windows, a NavigationRail from 900 px.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/features/company/company_screen.dart';
import 'package:jobstellen/features/favorites/favorites_screen.dart';
import 'package:jobstellen/features/results/results_screen.dart';
import 'package:jobstellen/features/search/search_screen.dart';
import 'package:jobstellen/features/settings/about_screen.dart';
import 'package:jobstellen/features/settings/settings_screen.dart';
import 'package:jobstellen/features/hidden/hidden_screen.dart';
import 'package:jobstellen/features/sync/sync_screen.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppRoutes {
  static const search = '/search';
  static const results = '/results';
  static const favorites = '/favorites';
  static const settings = '/settings';
  static const about = '/settings/about';
  static const hidden = '/settings/hidden';
  static const sync = '/settings/sync';
  static String company(String id) => '/company/${Uri.encodeComponent(id)}';

  /// The company page opened from the Favorites tab (stays in that tab).
  static String favoriteCompany(String id) =>
      '/favorites/company/${Uri.encodeComponent(id)}';
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.search,
    routes: [
      StatefulShellRoute(
        builder: (context, state, shell) => AppShell(shell: shell),
        navigatorContainerBuilder: (context, shell, children) =>
            _FadingBranches(current: shell.currentIndex, children: children),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.search,
                pageBuilder: (context, state) =>
                    _page(context, state, const SearchScreen()),
              ),
              // Results and company pages live in the search branch so the
              // navigation stays visible and heroes share one Navigator.
              GoRoute(
                path: AppRoutes.results,
                pageBuilder: (context, state) =>
                    _page(context, state, const ResultsScreen()),
              ),
              GoRoute(path: '/company/:id', pageBuilder: _companyPage),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.favorites,
                pageBuilder: (context, state) =>
                    _page(context, state, const FavoritesScreen()),
              ),
              GoRoute(
                path: '${AppRoutes.favorites}/company/:id',
                pageBuilder: _companyPage,
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                pageBuilder: (context, state) =>
                    _page(context, state, const SettingsScreen()),
              ),
              GoRoute(
                path: AppRoutes.about,
                pageBuilder: (context, state) =>
                    _page(context, state, const AboutScreen()),
              ),
              GoRoute(
                path: AppRoutes.hidden,
                pageBuilder: (context, state) =>
                    _page(context, state, const HiddenCompaniesScreen()),
              ),
              GoRoute(
                path: AppRoutes.sync,
                pageBuilder: (context, state) =>
                    _page(context, state, const SyncScreen()),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

Page<void> _companyPage(BuildContext context, GoRouterState state) =>
    _page(context, state, CompanyScreen(id: state.pathParameters['id'] ?? ''));

/// Pushed pages fade in while drifting a few pixels from the right; with
/// reduced motion only a short fade remains.
Page<void> _page(BuildContext context, GoRouterState state, Widget child) {
  final duration = fade(context, const Duration(milliseconds: 320));
  return CustomTransitionPage<void>(
    key: state.pageKey,
    name: state.name,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (context, animation, secondary, child) {
      if (!motionEnabled(context)) {
        return FadeTransition(opacity: animation, child: child);
      }
      final enter = animation.drive(CurveTween(curve: AppTokens.curveEnter));
      return FadeTransition(
        opacity: enter,
        child: SlideTransition(
          position: enter.drive(
            Tween(begin: const Offset(0.04, 0), end: Offset.zero),
          ),
          child: child,
        ),
      );
    },
  );
}

class _Destination {
  const _Destination(this.icon, this.selectedIcon, this.label);

  final IconData icon;
  final IconData selectedIcon;
  final String Function(AppLocalizations) label;
}

const _destinations = [
  _Destination(Icons.search_rounded, Icons.manage_search_rounded, _search),
  _Destination(
    Icons.favorite_border_rounded,
    Icons.favorite_rounded,
    _favorites,
  ),
  _Destination(Icons.tune_outlined, Icons.tune_rounded, _settings),
];

String _search(AppLocalizations l) => l.navSearch;
String _favorites(AppLocalizations l) => l.navFavorites;
String _settings(AppLocalizations l) => l.navSettings;

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  void _select(int index) =>
      shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final hairline = context.palette.hairline;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= AppTokens.railBreakpoint) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: shell.currentIndex,
                  onDestinationSelected: _select,
                  leading: const Padding(
                    padding: EdgeInsets.only(
                      top: AppTokens.spaceLg,
                      bottom: AppTokens.space2xl,
                    ),
                    child: _BrandMark(),
                  ),
                  destinations: [
                    for (final d in _destinations)
                      NavigationRailDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.selectedIcon),
                        label: Text(d.label(l)),
                        padding: const EdgeInsets.only(
                          bottom: AppTokens.spaceSm,
                        ),
                      ),
                  ],
                ),
                VerticalDivider(width: 1, thickness: 1, color: hairline),
                Expanded(child: shell),
              ],
            ),
          );
        }
        return Scaffold(
          body: shell,
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: hairline)),
            ),
            child: NavigationBar(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _select,
              animationDuration: motion(context, AppTokens.durSlow),
              destinations: [
                for (final d in _destinations)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label(l),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// App mark in the rail: a blue tile with an amber corner, echoing the
/// "blue structure, amber highlight" palette.
class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: context.l10n.appTitle,
      child: SizedBox.square(
        dimension: 48,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF1E3A8A),
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                  boxShadow: p.cardShadow,
                ),
                child: Center(
                  child: Text(
                    'J',
                    style: context.textStyles.headlineMedium!.copyWith(
                      color: Colors.white,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 7,
              top: 7,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: p.amber,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Branch container that keeps every tab's state (like an IndexedStack) and
/// fades the incoming tab in over the outgoing one. The outgoing tab stays
/// painted, but muted and non-interactive, until the fade completes; then it
/// goes offstage like any other inactive tab.
class _FadingBranches extends StatefulWidget {
  const _FadingBranches({required this.current, required this.children});

  final int current;
  final List<Widget> children;

  @override
  State<_FadingBranches> createState() => _FadingBranchesState();
}

class _FadingBranchesState extends State<_FadingBranches>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeIn = AnimationController(
    vsync: this,
    value: 1,
  )..addStatusListener(_onStatus);
  late final CurvedAnimation _opacity = CurvedAnimation(
    parent: _fadeIn,
    curve: AppTokens.curveStandard,
  );

  /// The tab being faded out, while the fade runs.
  int? _leaving;

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _leaving != null) {
      setState(() => _leaving = null);
    }
  }

  @override
  void didUpdateWidget(_FadingBranches old) {
    super.didUpdateWidget(old);
    if (old.current == widget.current) return;
    _leaving = old.current;
    _fadeIn
      ..duration = fade(context, AppTokens.durMedium)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _opacity.dispose();
    _fadeIn.dispose();
    super.dispose();
  }

  Widget _layer(int i) {
    final active = i == widget.current;
    return KeyedSubtree(
      key: ValueKey(i),
      child: Offstage(
        offstage: !active && i != _leaving,
        child: TickerMode(
          enabled: active,
          child: IgnorePointer(
            ignoring: !active,
            child: ExcludeSemantics(
              excluding: !active,
              child: FadeTransition(
                opacity: active ? _opacity : kAlwaysCompleteAnimation,
                child: widget.children[i],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.children.length;
    // Paint order: hidden tabs, then the outgoing tab, then the incoming tab
    // on top. Keys keep each tab's state when the order changes.
    final order = [
      for (var i = 0; i < n; i++)
        if (i != widget.current && i != _leaving) i,
      ?_leaving,
      widget.current,
    ];
    return Stack(
      fit: StackFit.expand,
      children: [for (final i in order) _layer(i)],
    );
  }
}
