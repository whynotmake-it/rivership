import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:coil_example/src/shell/navigation.dart';
import 'package:coil_example/src/shell/phone_frame.dart';
import 'package:coil_example/src/shell/preset_chooser.dart';
import 'package:coil_example/src/shell/preview_settings.dart';
import 'package:coil_example/src/shell/settings.dart';
import 'package:coil_example/src/widgets/icons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// A narrow window or a phone in either orientation gets the full-screen
/// catalog without the desktop preview controls.
const catalogPhoneBreakpoint = 600.0;

/// The catalog: its settings, the top bar with the desktop ↔ mobile toggle,
/// and the pages with their navigation, full window or inside a device
/// frame. Uses the settings of an enclosing [CatalogSettingsScope], or owns
/// a set when mounted inside another app.
class CatalogShell extends StatefulWidget {
  const CatalogShell({super.key, this.onHome, this.onOpenPackage});

  /// Takes the host app back to its landing page, when the catalog is
  /// mounted inside another app. See [CatalogHome].
  final VoidCallback? onHome;

  /// Opens another package's example in the host app. See [CatalogHome].
  final ValueChanged<String>? onOpenPackage;

  @override
  State<CatalogShell> createState() => _CatalogShellState();
}

class _CatalogShellState extends State<CatalogShell> {
  CatalogSettings? _ownSettings;

  final _chromeNavigator = GlobalKey<NavigatorState>(
    debugLabel: 'catalog chrome',
  );

  @override
  void dispose() {
    _ownSettings?.dispose();
    super.dispose();
  }

  Future<bool> _popChrome() async {
    final navigator = _chromeNavigator.currentState;
    if (navigator == null || !navigator.canPop()) return false;
    navigator.pop();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final content = AutoRouter(
      builder: (context, navigator) => CatalogNavigation(
        router: AutoRouter.of(context),
        child: navigator,
      ),
    );
    // The top bar's own overlays (the preview settings) open on a
    // navigator of their own, inside the settings' theme but outside the
    // device frame.
    Widget chrome = Navigator(
      key: _chromeNavigator,
      pages: [_ChromePage(child: content)],
      onDidRemovePage: (_) {},
    );
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS) {
      chrome = CoilWindowScope(child: chrome);
    }
    if (Router.maybeOf(context)?.backButtonDispatcher != null) {
      chrome = BackButtonListener(
        onBackButtonPressed: _popChrome,
        child: chrome,
      );
    }
    final environment = CatalogEnvironment(
      child: CatalogHome(
        onHome: widget.onHome,
        onOpenPackage: widget.onOpenPackage,
        child: chrome,
      ),
    );
    if (CatalogSettingsScope.maybeOf(context) != null) return environment;
    return CatalogSettingsScope(
      settings: _ownSettings ??= CatalogSettings(),
      child: environment,
    );
  }
}

/// The one page of the chrome's navigator. Its route rebuilds with each
/// new page, so the frame below always shows the current [child].
class _ChromePage extends Page<void> {
  const _ChromePage({required this.child})
    : super(key: const ValueKey('catalog chrome'));

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _ChromeRoute(this);
}

class _ChromeRoute extends PageRoute<void> {
  _ChromeRoute(_ChromePage page) : super(settings: page);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => (settings as _ChromePage).child;

  @override
  bool get opaque => true;

  @override
  bool get maintainState => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => Duration.zero;
}

/// The host app's hooks, when the catalog is mounted inside another app:
/// pressing the coil wordmark calls [onHome], and links to another
/// package's example call [onOpenPackage] with its pub name.
class CatalogHome extends InheritedWidget {
  const CatalogHome({
    required this.onHome,
    required super.child,
    super.key,
    this.onOpenPackage,
  });

  final VoidCallback? onHome;
  final ValueChanged<String>? onOpenPackage;

  static VoidCallback? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatalogHome>()?.onHome;

  /// Opens [package]'s example in the host app, or null when no host can.
  static VoidCallback? openPackageOf(BuildContext context, String package) {
    final open = context
        .dependOnInheritedWidgetOfExactType<CatalogHome>()
        ?.onOpenPackage;
    return open == null ? null : () => open(package);
  }

  @override
  bool updateShouldNotify(CatalogHome oldWidget) =>
      onHome != oldWidget.onHome || onOpenPackage != oldWidget.onOpenPackage;
}

/// [child] as a link back to all packages when the catalog has a
/// [CatalogHome], else as it is. The hover fill reaches [inset] past the
/// child on each side; callers pull the link back by as much so the child
/// keeps its place.
class CatalogHomeLink extends StatelessWidget {
  const CatalogHomeLink({required this.child, super.key, this.inset = 8});

  final Widget child;
  final double inset;

  static const label = 'Back to all packages';

  @override
  Widget build(BuildContext context) {
    final onHome = CatalogHome.of(context);
    if (onHome == null) return child;
    final colors = CoilTheme.of(context).colors;
    final radius = BorderRadius.circular(CoilTheme.radiiOf(context).item);
    final motion = CoilTheme.motionOf(context);
    return CoilTooltip(
      message: const Text('All packages'),
      side: CoilTooltipSide.bottom,
      child: Semantics(
        link: true,
        label: label,
        onTap: onHome,
        excludeSemantics: true,
        child: CoilInteraction(
          onPressed: onHome,
          excludeFromSemantics: true,
          builder: (context, states, child) {
            final fill = states.contains(WidgetState.pressed)
                ? colors.pressed
                : states.contains(WidgetState.hovered)
                ? colors.hover
                : colors.hover.withValues(alpha: 0);
            return CoilFocusRing(
              visible: states.contains(WidgetState.focused),
              borderRadius: radius,
              child: SingleMotionBuilder(
                value: fill.a,
                motion: motion.fade,
                builder: (context, alpha, child) => DecoratedBox(
                  decoration: ShapeDecoration(
                    color: fill.withValues(alpha: alpha.clamp(0, 1)),
                    shape: RoundedSuperellipseBorder(borderRadius: radius),
                  ),
                  child: child,
                ),
                child: child,
              ),
            );
          },
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: inset, vertical: 4),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Whether the catalog shows its top bar, which holds the preview
/// settings. Without it (a phone), each page header has the settings
/// button.
class CatalogChrome extends InheritedWidget {
  const CatalogChrome({
    required this.hasTopBar,
    required super.child,
    super.key,
  });

  final bool hasTopBar;

  static bool hasTopBarOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatalogChrome>()?.hasTopBar ??
      false;

  /// Only the Mac window's own chrome recedes, never a device inside it.
  /// Keep the full selection in high contrast, even on an inactive window.
  static CoilColorRole? inactiveSelectionOf(BuildContext context) {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.macOS ||
        CoilTheme.platformOf(context) != TargetPlatform.macOS ||
        !hasTopBarOf(context) ||
        MediaQuery.highContrastOf(context) ||
        CoilWindowScope.activeOf(context)) {
      return null;
    }
    final colors = CoilTheme.of(context).colors;
    return CoilColorRole(
      fill: colors.hover,
      hover: colors.hover,
      pressed: colors.pressed,
      on: colors.foreground,
      onMuted: colors.mutedForeground,
    );
  }

  /// The phone shell also runs inside the desktop's phone previews.
  static bool isPhoneOf(BuildContext context) {
    if (!hasTopBarOf(context)) return true;
    final settings = CatalogSettingsScope.of(context);
    return settings.viewport == CatalogViewport.mobile &&
        settings.device.isPhone;
  }

  @override
  bool updateShouldNotify(CatalogChrome oldWidget) =>
      hasTopBar != oldWidget.hasTopBar;
}

/// Lays the catalog out for the window: on a phone, [content] full screen
/// on the touch tier; otherwise the top bar over [content], full width or
/// framed as the device the settings pick.
class CatalogFrame extends StatelessWidget {
  const CatalogFrame({required this.content, super.key});

  /// The pages and their navigation.
  final Widget content;

  @override
  Widget build(BuildContext context) {
    final settings = CatalogSettingsScope.of(context);
    final window = MediaQuery.sizeOf(context);
    final touch =
        CoilTier.forPlatform(CoilTheme.platformOf(context)) == CoilTier.touch;
    if (window.width < catalogPhoneBreakpoint ||
        (touch && window.shortestSide < catalogPhoneBreakpoint)) {
      return CatalogChrome(
        hasTopBar: false,
        child: CoilAdaptiveScope(
          tier: settings.tier.tier ?? CoilTier.touch,
          child: content,
        ),
      );
    }
    final framed = settings.viewport == CatalogViewport.mobile;
    return CatalogChrome(
      hasTopBar: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CatalogTopBar(),
          Expanded(
            child: framed
                ? DeviceStage(
                    device: settings.device,
                    orientation: settings.orientation,
                    child: content,
                  )
                // Desktop is the pointer tier, unless the settings pin one.
                : CoilAdaptiveScope(
                    tier: settings.tier.tier ?? CoilTier.pointer,
                    child: content,
                  ),
          ),
        ],
      ),
    );
  }
}

/// The bar above the catalog: the wordmark, the desktop ↔ mobile toggle,
/// the device picker and rotation while framed, the light/dark switch and
/// the preview settings.
class CatalogTopBar extends StatelessWidget {
  const CatalogTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = CatalogSettingsScope.of(context);
    final colors = CoilTheme.of(context).colors;
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 840;
    final wide = width >= 960;
    final framed = settings.viewport == CatalogViewport.mobile;
    final dark = CoilTheme.of(context).brightness == Brightness.dark;
    final gap = CoilTheme.metricsOf(context).gap;
    final inactive = CatalogChrome.inactiveSelectionOf(context);
    final mark = inactive == null
        ? const CoilMark()
        : const Opacity(opacity: 0.6, child: CoilMark());
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.border)),
        ),
        child: Padding(
          // A home link's hover fill reaches 8 past the wordmark, so the
          // bar pulls it back by as much to keep the mark at 16.
          padding: EdgeInsetsDirectional.fromSTEB(
            CatalogHome.of(context) == null ? 16 : 8,
            8,
            12,
            8,
          ),
          child: Row(
            children: [
              // Wide, the toggle sits in the middle; narrower, the
              // wordmark gives way to the mark and the controls pack right.
              if (wide)
                Expanded(
                  child: _Wordmark(
                    mark: mark,
                    color: inactive?.onMuted,
                    showTagline: width >= 1280,
                  ),
                )
              else ...[
                CatalogHomeLink(child: mark),
                const Spacer(),
              ],
              SizedBox(width: gap),
              CoilTabs<CatalogViewport>(
                value: settings.viewport,
                onChanged: (value) => settings.viewport = value,
                style: inactive == null
                    ? null
                    : CoilTabsStyle(
                        pill: inactive.fill,
                        label: WidgetStateProperty<Color?>.fromMap({
                          WidgetState.selected: inactive.on,
                        }),
                      ),
                labels: narrow ? CoilTabLabels.selected : CoilTabLabels.always,
                tabs: [
                  for (final viewport in CatalogViewport.values)
                    CoilTab(
                      value: viewport,
                      label: Text(viewport.label),
                      icon: IconTheme.merge(
                        data: IconThemeData(color: inactive?.onMuted),
                        child: CatalogIcon(switch (viewport) {
                          CatalogViewport.desktop => Glyph.monitor,
                          CatalogViewport.mobile => Glyph.smartphone,
                        }),
                      ),
                    ),
                ],
              ),
              SizedBox(width: gap),
              Expanded(
                flex: wide ? 1 : 0,
                child: Row(
                  mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (framed) ...[
                      if (wide)
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 200),
                            child: _DeviceSelect(settings: settings),
                          ),
                        )
                      else
                        _DeviceMenu(settings: settings),
                      const SizedBox(width: 4),
                      CoilTooltip(
                        message: const Text('Rotate'),
                        side: CoilTooltipSide.bottom,
                        child: CoilButton.icon(
                          variant: CoilButtonVariant.ghost,
                          semanticLabel: 'Rotate device',
                          icon: const CatalogIcon(Glyph.rotate),
                          onPressed: () => settings.orientation =
                              settings.orientation == Orientation.portrait
                              ? Orientation.landscape
                              : Orientation.portrait,
                        ),
                      ),
                    ],
                    SizedBox(width: gap),
                    CoilTooltip(
                      message: Text(dark ? 'Light theme' : 'Dark theme'),
                      side: CoilTooltipSide.bottom,
                      child: CoilButton.icon(
                        variant: CoilButtonVariant.ghost,
                        semanticLabel: dark
                            ? 'Use light theme'
                            : 'Use dark theme',
                        icon: CatalogIcon(dark ? Glyph.sun : Glyph.moon),
                        onPressed: () => settings.themeMode = dark
                            ? CatalogThemeMode.light
                            : CatalogThemeMode.dark,
                      ),
                    ),
                    const CoilTooltip(
                      message: Text('Preview settings'),
                      side: CoilTooltipSide.bottom,
                      child: SettingsButton(),
                    ),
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

/// The framed device, picked from a select.
class _DeviceSelect extends StatelessWidget {
  const _DeviceSelect({required this.settings});

  final CatalogSettings settings;

  @override
  Widget build(BuildContext context) => CoilSelect<CatalogDevice>(
    value: settings.device,
    onChanged: (value) => settings.device = value,
    options: [
      for (final device in CatalogDevice.values)
        CoilOption(
          value: device,
          label: Text(device.label),
          searchText: device.label,
          icon: CatalogIcon(_glyphOf(device)),
        ),
    ],
  );
}

/// The framed device, picked from a menu behind an icon button, where the
/// bar has no room for a select.
class _DeviceMenu extends StatelessWidget {
  const _DeviceMenu({required this.settings});

  final CatalogSettings settings;

  @override
  Widget build(BuildContext context) => CoilDropdown(
    entries: [
      for (final device in CatalogDevice.values)
        CoilAction(
          label: Text(device.label),
          searchText: device.label,
          leading: CatalogIcon(_glyphOf(device)),
          selected: device == settings.device,
          mark: CoilActionMark.check,
          onPressed: () => settings.device = device,
        ),
    ],
    builder: (context, menu) => CoilButton.icon(
      variant: CoilButtonVariant.ghost,
      semanticLabel: 'Device: ${settings.device.label}',
      icon: CatalogIcon(_glyphOf(settings.device)),
      onPressed: menu.open,
    ),
  );
}

Glyph _glyphOf(CatalogDevice device) =>
    device == CatalogDevice.iPad ? Glyph.tablet : Glyph.smartphone;

/// "coil", with the tagline on wide windows.
class _Wordmark extends StatelessWidget {
  const _Wordmark({
    required this.mark,
    required this.color,
    required this.showTagline,
  });

  final Widget mark;
  final Color? color;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    final hasLink = CatalogHome.of(context) != null;
    // On the baseline, so the tagline sits on the wordmark's line.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        CatalogHomeLink(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              mark,
              const SizedBox(width: 8),
              Text(
                'coil',
                style: text.subtitle.copyWith(
                  color: color,
                  fontWeight: text.emphasis,
                ),
              ),
            ],
          ),
        ),
        if (showTagline) ...[
          // The link's own inset already stands between them.
          SizedBox(width: hasLink ? 4 : 12),
          Flexible(
            child: Text(
              'Flutter components, built on springs',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.caption.copyWith(color: colors.mutedForeground),
            ),
          ),
        ],
      ],
    );
  }
}

/// The same coiled rings as the theme picker, in the current palette.
class CoilMark extends StatelessWidget {
  const CoilMark({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) =>
      PresetMark(CatalogPreset.coil, size: size);
}

/// [child] inside [device]'s frame, on the touch tier and with the
/// device's platform, screen size, safe areas and pixel ratio, so it lays
/// out and behaves as it would on that device. The frame scales down to
/// fit, never up.
class DeviceStage extends StatelessWidget {
  const DeviceStage({
    required this.device,
    required this.orientation,
    required this.child,
    super.key,
  });

  final CatalogDevice device;
  final Orientation orientation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final screen = device.screenSizeIn(orientation);
    final platform = switch (device.platform) {
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.android => 'Android',
      final other => other.name,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: PhoneFrame(
                device: device,
                orientation: orientation,
                child: DeviceScreen(device: device, child: child),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${device.label} · $platform · touch tier · '
            '${screen.width.round()} × ${screen.height.round()}',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.muted.caption,
          ),
        ],
      ),
    );
  }
}

/// What a device's screen sets up for the catalog inside it: the touch
/// tier, the device's platform for coil's conventions and for scrolling,
/// and drags from any pointer, so a mouse scrolls and swipes like a finger.
class DeviceScreen extends StatelessWidget {
  const DeviceScreen({required this.device, required this.child, super.key});

  final CatalogDevice device;
  final Widget child;

  @override
  Widget build(BuildContext context) => CoilAdaptiveScope(
    tier: CoilTier.touch,
    platform: device.platform,
    child: ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        platform: device.platform,
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      child: Builder(
        builder: (context) => ColoredBox(
          color: CoilTheme.of(context).colors.background,
          child: child,
        ),
      ),
    ),
  );
}
