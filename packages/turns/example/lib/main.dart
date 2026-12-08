import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:turns_example/src/chapters/both_ends_chapter.dart';
import 'package:turns_example/src/chapters/follow_bottom_chapter.dart';
import 'package:turns_example/src/chapters/hold_place_chapter.dart';
import 'package:turns_example/src/chapters/jump_anywhere_chapter.dart';
import 'package:turns_example/src/chapters/pin_prompt_chapter.dart';
import 'package:turns_example/src/chapters/sticky_sections_chapter.dart';
import 'package:turns_example/src/chapters/streaming_markdown_chapter.dart';
import 'package:turns_example/src/shell/turns_overview_page.dart';
import 'package:turns_example/src/shell/turns_shell.dart';
import 'package:turns_example/src/showcases/assistant_showcase.dart';
import 'package:turns_example/src/showcases/channel_showcase.dart';
import 'package:turns_example/src/showcases/onboarding_demo.dart';

/// Runs the turns example gallery on its own as a pure [WidgetsApp].
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    WidgetsApp.router(
      title: 'turns',
      color: CoilColors.light.brand,
      debugShowCheckedModeBanner: false,
      routerConfig: router.config(),
    ),
  );
}

/// Instant in-place page swap for sidebar-driven navigation.
final _pageRouteType = RouteType.custom(
  transitionsBuilder: (context, animation, secondaryAnimation, child) =>
      Offstage(
        offstage: animation.status == AnimationStatus.reverse,
        child: child,
      ),
);

/// The gallery's routes for mounting inside another app:
///
/// ```dart
/// NamedRouteDef.shell(
///   name: 'Turns',
///   path: '/turns',
///   children: turnsRoutesFor(onHome: () => router.navigate(home)),
/// )
/// ```
///
/// With [onHome], the brand header at the top of the sidebar navigates back
/// to the host app; without it, the header stays inert.
List<AutoRoute> turnsRoutesFor({VoidCallback? onHome}) => [
  NamedRouteDef(
    name: turnsShellRouteName,
    path: '',
    type: _pageRouteType,
    builder: (context, state) => TurnsShell(onHome: onHome),
    children: [
      NamedRouteDef(
        name: turnsOverviewRouteName,
        path: '',
        type: _pageRouteType,
        builder: (context, state) => const TurnsOverviewPage(),
      ),
      for (final page in [...turnsChapters, ...turnsShowcases])
        NamedRouteDef(
          name: page.routeName,
          path: page.path,
          type: _pageRouteType,
          builder: (context, state) => _pages[page.routeName]!(),
        ),
    ],
  ),
];

/// Each chapter's and showcase's page, by route name.
final _pages = <String, Widget Function()>{
  turnsBothEndsRouteName: BothEndsChapter.new,
  turnsHoldRouteName: HoldPlaceChapter.new,
  turnsJumpRouteName: JumpAnywhereChapter.new,
  turnsPinRouteName: PinPromptChapter.new,
  turnsFollowRouteName: FollowBottomChapter.new,
  turnsSectionsRouteName: StickySectionsChapter.new,
  turnsMarkdownRouteName: StreamingMarkdownChapter.new,
  turnsAssistantRouteName: AssistantShowcase.new,
  turnsChannelRouteName: ChannelShowcase.new,
  turnsOnboardingRouteName: OnboardingDemo.new,
};

/// The gallery's routes with an inert brand header. See [turnsRoutesFor].
final turnsRoutes = turnsRoutesFor();

/// The standalone router for `packages/turns/example`.
final router = RootStackRouter.build(
  routes: [NamedRouteDef.shell(name: 'Home', path: '/', children: turnsRoutes)],
);
