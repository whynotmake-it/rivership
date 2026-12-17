/// @docImport 'package:coil/src/foundation/theme.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

bool get _desktop =>
    !kIsWeb &&
    switch (defaultTargetPlatform) {
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => true,
      _ => false,
    };

bool get _appActive => switch (WidgetsBinding.instance.lifecycleState) {
  null || AppLifecycleState.detached || AppLifecycleState.resumed => true,
  AppLifecycleState.inactive ||
  AppLifecycleState.hidden ||
  AppLifecycleState.paused => false,
};

/// Installs the desktop fallback once, without subscribing nested themes to
/// activation changes.
Widget withDefaultWindowScope(BuildContext context, Widget child) {
  if (!_desktop ||
      context.getInheritedWidgetOfExactType<_WindowActivity>() != null) {
    return child;
  }
  return CoilWindowScope(child: child);
}

/// Whether a window should use its active appearance.
///
/// [CoilTheme] installs this automatically on desktop. The app lifecycle
/// can't distinguish windows, so for multiple windows wrap each one above
/// its [Navigator] and overlays and pass the host's activation state:
///
/// ```dart
/// CoilWindowScope(active: window.isActive, child: MyWindow())
/// ```
class CoilWindowScope extends StatefulWidget {
  /// Provides the window's [active] appearance to [child].
  const CoilWindowScope({required this.child, super.key, this.active});

  /// The host's override. If omitted, inherit an enclosing scope or follow
  /// the app lifecycle on native desktop. Other platforms default to active.
  final bool? active;

  /// The window's contents.
  final Widget child;

  /// Whether the nearest window is active, or true outside a scope.
  static bool activeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_WindowActivity>()?.active ??
      true;

  @override
  State<CoilWindowScope> createState() => _CoilWindowScopeState();
}

class _CoilWindowScopeState extends State<CoilWindowScope>
    with WidgetsBindingObserver {
  bool? _inherited;
  bool _observing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _inherited = context
        .dependOnInheritedWidgetOfExactType<_WindowActivity>()
        ?.active;
    _updateObserver();
  }

  @override
  void didUpdateWidget(CoilWindowScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateObserver();
  }

  void _updateObserver() {
    final automatic = widget.active == null && _inherited == null && _desktop;
    if (automatic == _observing) return;
    _observing = automatic;
    if (automatic) {
      WidgetsBinding.instance.addObserver(this);
    } else {
      WidgetsBinding.instance.removeObserver(this);
    }
  }

  @override
  void dispose() {
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => setState(() {});

  @override
  Widget build(BuildContext context) => _WindowActivity(
    active: widget.active ?? _inherited ?? (!_desktop || _appActive),
    child: widget.child,
  );
}

class _WindowActivity extends InheritedWidget {
  const _WindowActivity({required this.active, required super.child});

  final bool active;

  @override
  bool updateShouldNotify(_WindowActivity oldWidget) =>
      active != oldWidget.active;
}
