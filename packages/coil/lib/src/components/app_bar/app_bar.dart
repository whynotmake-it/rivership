import 'dart:math' as math;

import 'package:coil/button.dart';
import 'package:coil/foundation.dart';
import 'package:coil/primitives.dart';
import 'package:coil/src/components/app_bar/app_bar_layout.dart';
import 'package:coil/src/components/app_bar/app_bar_style.dart';
import 'package:flutter/widgets.dart';

/// A phone page's navigation, heading and actions.
///
/// Place it above the content in a [Column]. It clears the top
/// and side safe areas and grows with its contents. When the heading
/// doesn't fit between the controls it gets its own line below them.
///
/// For scrolling pages, put [CoilAppBar.sliver] first in a [CustomScrollView].
/// Both sizes pin their controls. The large heading scrolls up with the
/// page before settling in the toolbar. Neither form needs a scaffold or
/// a scroll controller.
///
/// ```dart
/// CoilAppBar(
///   title: const Text('Reading list'),
///   subtitle: Text('$unread unread'),
///   actions: [
///     CoilButton.icon(
///       variant: CoilButtonVariant.ghost,
///       icon: searchIcon,
///       semanticLabel: 'Search',
///       onPressed: search,
///     ),
///   ],
/// )
/// ```
class CoilAppBar extends StatelessWidget {
  /// Creates an app bar.
  const CoilAppBar({
    required this.title,
    super.key,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.automaticallyImplyLeading = true,
    this.backLabel = 'Back',
    this.closeLabel = 'Close',
    this.centerTitle,
    this.style,
  }) : _sliver = false,
       snap = false,
       large = false;

  /// A header for a vertical, top-to-bottom [CustomScrollView].
  ///
  /// The toolbar stays pinned in either size. With [large], a drag or fling
  /// stopping within the collapse range settles on [CoilMotion.gentle] at the
  /// nearer endpoint (compact at the midpoint) if both are reachable. Wheel
  /// input and programmatic scrolling keep their requested positions.
  ///
  /// ```dart
  /// CustomScrollView(
  ///   slivers: [
  ///     // Automatically snaps if a drag ends partway through collapse.
  ///     CoilAppBar.sliver(title: Text('Library'), large: true),
  ///     SliverList.list(children: books),
  ///   ],
  /// )
  /// ```
  ///
  /// The bar owns the top fade. When wrapping the view in a
  /// `CoilScrollArea`, set its style's `fadeStartExtent` to zero.
  const CoilAppBar.sliver({
    required this.title,
    super.key,
    this.large = false,
    this.snap = true,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.automaticallyImplyLeading = true,
    this.backLabel = 'Back',
    this.closeLabel = 'Close',
    this.centerTitle,
    this.style,
  }) : _sliver = true;

  final bool _sliver;

  /// Start below the controls at the content's leading edge. The heading
  /// fades through to the pinned toolbar. A drag ending in between settles
  /// at the nearer endpoint when both are reachable.
  final bool large;

  /// Set to false to leave settling entirely to the scroll view.
  /// Only applies to a [large] sliver.
  final bool snap;

  /// The page name, usually a [Text]. Announced as a heading.
  final Widget title;

  /// A short second line, such as a folder or a count, in either size.
  final Widget? subtitle;

  /// Replaces the route's navigation button, e.g. with a sidebar trigger.
  final Widget? leading;

  /// Controls at the end, usually one or two ghost [CoilButton.icon]s.
  ///
  /// Put further actions in a menu. If necessary the controls wrap rather
  /// than shrink their hit targets.
  final List<Widget> actions;

  /// Without a [leading], show Back (Close for a full-screen dialog)
  /// when the nearest route implies dismissal. Uses [Navigator.maybePop]
  /// so a [PopScope] can still veto leaving.
  final bool automaticallyImplyLeading;

  /// Accessible name of the implied Back button.
  final String backLabel;

  /// Accessible name of the implied Close button.
  final String closeLabel;

  /// Center the heading on the safe width, shifting only to avoid controls.
  ///
  /// Defaults to true on iOS and macOS, false on other platforms.
  final bool? centerTitle;

  /// Overrides for this bar's look.
  final CoilAppBarStyle? style;

  Widget? _navigation(BuildContext context) {
    if (leading != null || !automaticallyImplyLeading) return leading;
    final route = ModalRoute.of(context);
    if (route == null || !route.impliesAppBarDismissal) return null;
    final close = route.fullscreenDialog;
    return CoilButton.icon(
      variant: CoilButtonVariant.ghost,
      icon: CoilIcon(close ? CoilIconRole.close : CoilIconRole.chevronStart),
      semanticLabel: close ? closeLabel : backLabel,
      onPressed: () => Navigator.maybePop(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = CoilTheme.metricsOf(context);
    final look = CoilAppBarStyle.fallback(
      CoilTheme.of(context),
      metrics,
    ).merge(CoilTheme.styleOf<CoilAppBarStyle>(context)).merge(style);
    final centered =
        centerTitle ??
        CoilSheetHeaderLayout.forPlatform(CoilTheme.platformOf(context)) ==
            CoilSheetHeaderLayout.centered;
    final navigation = _navigation(context);
    final target = math.max(metrics.controlHeight, metrics.minHitTarget);

    Widget line(Widget child, TextStyle style, {int lines = 1}) =>
        DefaultTextStyle(
          style: style,
          textAlign: centered && !large ? TextAlign.center : TextAlign.start,
          maxLines: lines,
          softWrap: lines > 1,
          overflow: TextOverflow.ellipsis,
          child: child,
        );

    final scaler = MediaQuery.textScalerOf(context);
    final padding = look.padding!.resolve(Directionality.of(context));
    final safe = MediaQuery.paddingOf(context).copyWith(bottom: 0);
    final color =
        look.backgroundColor ??
        CoilTheme.of(context).colors.surface(CoilSurface.levelOf(context));
    final heading = Semantics(
      container: true,
      header: true,
      child: line(
        title,
        large ? look.largeTitleStyle! : look.titleStyle!,
        lines: 2,
      ),
    );
    final caption = subtitle == null
        ? null
        : line(subtitle!, look.subtitleStyle!);
    final trailing = actions.isEmpty
        ? null
        : Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          );
    AppBarLayout layout(double progress) => AppBarLayout(
      progress: progress,
      padding: safe + padding,
      minHeight: target,
      centered: centered,
      gap: look.gap!,
      // Without a control, the text still lines up with its glyph.
      titleInset: math.max(0, (target - metrics.iconSize) / 2),
      compactScale: large
          ? scaler.scale(look.titleStyle!.fontSize!) /
                scaler.scale(look.largeTitleStyle!.fontSize!)
          : null,
      leading: navigation,
      heading: heading,
      subtitle: caption,
      actions: trailing,
    );
    return MediaQuery.removePadding(
      context: context,
      removeTop: true,
      removeLeft: true,
      removeRight: true,
      child: _sliver
          ? AppBarSliver(
              color: color,
              fadeExtent: look.fadeExtent!,
              snap: large && snap,
              layout: layout,
            )
          : Semantics(
              container: true,
              explicitChildNodes: true,
              child: ColoredBox(color: color, child: layout(1)),
            ),
    );
  }
}
