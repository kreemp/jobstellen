import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class JobstellenApp extends ConsumerStatefulWidget {
  const JobstellenApp({super.key});

  @override
  ConsumerState<JobstellenApp> createState() => _JobstellenAppState();
}

class _JobstellenAppState extends ConsumerState<JobstellenApp>
    with WidgetsBindingObserver {
  static final _light = AppTheme.light();
  static final _dark = AppTheme.dark();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) =>
      ref.invalidate(systemLocaleProvider);

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final reduceMotion = ref.watch(
      settingsProvider.select((s) => s.reduceMotion),
    );
    // The View above MaterialApp already provides the system MediaQuery.
    final reducedMotion =
        reduceMotion || MediaQuery.disableAnimationsOf(context);
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      themeMode: themeMode,
      // Theme switches are a colour cross-fade: allowed, but short, when
      // motion is reduced by the system or by the app setting.
      themeAnimationDuration: reducedMotion
          ? reducedFadeLimit
          : const Duration(milliseconds: 300),
      locale: ref.watch(appLocaleProvider),
      supportedLocales: supportedAppLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      routerConfig: ref.watch(routerProvider),
      // "Меньше анимаций" is folded into MediaQuery.disableAnimations so
      // that the motion.dart helpers see one flag. Most built-in Material
      // widgets ignore that flag; our own animations must go through
      // motion() / fade().
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        if (!reduceMotion || mq.disableAnimations) return child!;
        return MediaQuery(
          data: mq.copyWith(disableAnimations: true),
          child: child!,
        );
      },
    );
  }
}
