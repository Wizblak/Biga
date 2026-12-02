import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../state/providers.dart';
import 'routes.dart';
import 'screens/albums.dart';
import 'screens/artists.dart';
import 'screens/home.dart';
import 'screens/now_playing.dart';
import 'screens/playlists.dart';
import 'screens/songs.dart';
import 'widgets/bottom_nav.dart';
import 'widgets/common.dart';
import 'widgets/mini_player.dart';

/// Bottom space every tab leaves so content scrolls clear of the floating
/// mini player and nav bar.
double shellBottomPadding(BuildContext context, {required bool hasSong}) =>
    kNavBarHeight + MediaQuery.paddingOf(context).bottom + (hasSong ? miniPlayerHeight(context) + 6 : 0) + 16;

/// Navigator holding the tabs and the pages opened from them.
final shellNavigatorKey = GlobalKey<NavigatorState>();

/// The app frame: five tabs inside one nested navigator, so album, artist and
/// playlist pages open above the tabs while the mini player and nav stay put.
class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});

  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  final _scrollTops = List.generate(5, (_) => ScrollController());

  @override
  void initState() {
    super.initState();
    _errors = ref.read(audioHandlerProvider).errors.listen((msg) {
      if (mounted) showBigaSnack(context, msg);
    });
    // Tapping the media notification or lock-screen player opens the full player.
    _notificationTaps = AudioService.notificationClicked.where((clicked) => clicked).listen((_) {
      final ctx = shellNavigatorKey.currentContext;
      if (!mounted || ctx == null || !ctx.mounted) return;
      if (NowPlayingScreen.isOpen || ref.read(currentSongProvider) == null) return;
      openNowPlaying(ctx);
    });
  }

  StreamSubscription<bool>? _notificationTaps;
  StreamSubscription<String>? _errors;

  @override
  void dispose() {
    _notificationTaps?.cancel();
    _errors?.cancel();
    for (final c in _scrollTops) {
      c.dispose();
    }
    super.dispose();
  }

  void _select(int i) {
    final nav = shellNavigatorKey.currentState;
    final current = ref.read(tabIndexProvider);
    if (nav != null && nav.canPop()) nav.popUntil((r) => r.isFirst);
    if (i == current) {
      // Tapping the active tab scrolls it back to the top.
      final c = _scrollTops[i];
      if (c.hasClients) {
        c.animateTo(0, duration: Motion.d(context, 500), curve: BigaCurves.emphasized);
      }
    }
    ref.read(tabIndexProvider.notifier).set(i);
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(tabIndexProvider);
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value:
          (ref.watch(brightnessProvider) == Brightness.light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
              .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarContrastEnforced: false,
              ),
      child: NavigatorPopHandler(
        onPopWithResult: (_) {
          final nav = shellNavigatorKey.currentState;
          if (nav != null && nav.canPop()) {
            nav.pop();
          } else if (ref.read(tabIndexProvider) != 0) {
            ref.read(tabIndexProvider.notifier).set(0);
          } else {
            SystemNavigator.pop();
          }
        },
        child: Scaffold(
          extendBody: true,
          body: Stack(
            children: [
              Positioned.fill(
                child: Navigator(
                  key: shellNavigatorKey,
                  onGenerateRoute: (_) => PageRouteBuilder<void>(
                    pageBuilder: (_, _, _) => _Tabs(index: index, controllers: _scrollTops),
                    transitionDuration: Duration.zero,
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSize(
                      duration: Motion.d(context, 320),
                      curve: BigaCurves.emphasized,
                      child: hasSong ? const MiniPlayer() : const SizedBox(width: double.infinity),
                    ),
                    BigaBottomNav(index: index, onSelect: _select),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tabs extends ConsumerWidget {
  const _Tabs({required this.index, required this.controllers});
  final int index;
  final List<ScrollController> controllers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = ref.watch(tabIndexProvider);
    final pages = [
      HomeScreen(controller: controllers[0]),
      SongsScreen(controller: controllers[1]),
      AlbumsScreen(controller: controllers[2]),
      ArtistsScreen(controller: controllers[3]),
      PlaylistsScreen(controller: controllers[4]),
    ];
    return _FadeIndexedStack(index: i, children: pages);
  }
}

/// IndexedStack that cross-fades between tabs and keeps each tab's state.
class _FadeIndexedStack extends StatefulWidget {
  const _FadeIndexedStack({required this.index, required this.children});
  final int index;
  final List<Widget> children;

  @override
  State<_FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<_FadeIndexedStack> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, value: 1);

  @override
  void didUpdateWidget(_FadeIndexedStack old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _c.duration = Motion.d(context, 280);
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _c, curve: BigaCurves.standard);
    return FadeTransition(
      opacity: curved,
      child: AnimatedBuilder(
        animation: curved,
        builder: (context, child) => Transform.translate(offset: Offset(0, (1 - curved.value) * 10), child: child),
        child: IndexedStack(index: widget.index, children: widget.children),
      ),
    );
  }
}
