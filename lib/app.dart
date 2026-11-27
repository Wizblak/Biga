import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/motion.dart';
import 'core/text_scale.dart';
import 'core/theme.dart';
import 'data/settings.dart';
import 'state/providers.dart';
import 'ui/library_actions.dart';
import 'ui/shell.dart';

class BigaApp extends ConsumerStatefulWidget {
  const BigaApp({super.key});

  @override
  ConsumerState<BigaApp> createState() => _BigaAppState();
}

class _BigaAppState extends ConsumerState<BigaApp> {
  final _rootKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    // Refresh the library quietly on launch when access is already granted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _rootKey.currentContext;
      if (ctx != null && ref.read(libraryProvider).hasScanned) {
        requestAccessAndScan(ctx, ref, quiet: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final accent = ref.watch(accentProvider);
    final platform = MediaQuery.platformBrightnessOf(context);
    final brightness = switch (settings.appearance) {
      AppearanceMode.dark => Brightness.dark,
      AppearanceMode.light => Brightness.light,
      AppearanceMode.system => platform,
    };
    if (brightness != ref.read(brightnessProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(brightnessProvider.notifier).set(brightness);
        // Widgets read BigaColors during build, so repaint everything once.
        _rebuildAll(_rootKey.currentContext);
      });
    }
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        final seed = darkDynamic?.primary ?? lightDynamic?.primary;
        if (seed != ref.read(materialYouSeedProvider)) {
          WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(materialYouSeedProvider.notifier).set(seed));
        }
        final theme = buildBigaTheme(
          accent: accent,
          amoled: settings.amoled,
          textScale: settings.textSize.scale,
          brightness: brightness,
        );
        return Motion(
          level: settings.motion,
          child: AnimatedTheme(
            data: theme,
            duration: const Duration(milliseconds: 500),
            child: MaterialApp(
              title: 'Biga',
              navigatorKey: _rootKey,
              debugShowCheckedModeBanner: false,
              theme: theme,
              darkTheme: theme,
              themeMode: brightness == Brightness.light ? ThemeMode.light : ThemeMode.dark,
              home: const Shell(),
              // Follow the phone's font size, but let big headings grow less than
              // body text so 200% stays readable without breaking layouts.
              builder: (context, child) {
                final mq = MediaQuery.of(context);
                return MediaQuery(
                  data: mq.copyWith(textScaler: BigaTextScaler.from(mq.textScaler)),
                  child: child!,
                );
              },
            ),
          ),
        );
      },
    );
  }
}

void _rebuildAll(BuildContext? context) {
  if (context == null) return;
  void mark(Element e) {
    e.markNeedsBuild();
    e.visitChildren(mark);
  }

  (context as Element).visitChildren(mark);
}
