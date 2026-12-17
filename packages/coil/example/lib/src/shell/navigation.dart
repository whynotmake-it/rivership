import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:coil_example/src/registry.dart';
import 'package:coil_example/src/shell/catalog_shell.dart';
import 'package:coil_example/src/shell/routes.dart';
import 'package:coil_example/src/shell/settings.dart';
import 'package:coil_example/src/widgets/icons.dart';
import 'package:coil_example/src/widgets/shortcut.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Shows [entry]'s page in the catalog's [router], or the home page when
/// [entry] is null.
///
/// Pages don't stack: the sidebar is how to move around, so the page takes
/// the place of whatever was shown and there is no Back to a previous one.
Future<void> openCatalogPage(StackRouter router, CatalogEntry? entry) async {
  final name = entry == null ? catalogHomeRouteName : catalogRouteName(entry);
  final stack = router.stackData;
  if (stack.length == 1 && stack.single.name == name) return;
  await router.replaceAll([NamedRoute(name)]);
}

/// The catalog page [router] shows, or null on the home page (or any page
/// the registry doesn't list).
CatalogEntry? currentCatalogEntry(StackRouter router) {
  final stack = router.stackData;
  // A routed dialog sits on its page; the page is the one in the sidebar.
  for (final data in stack.reversed) {
    final entry = catalogEntryForRoute(data.name);
    if (entry != null) return entry;
  }
  return null;
}

/// The entry for this page, even while another page is fading in.
CatalogEntry? catalogEntryForRoute(String name) => catalogEntries
    .where((entry) => catalogRouteName(entry) == name)
    .firstOrNull;

/// Opens the command menu over every catalog page: type to jump.
/// A phone's search button supplies its bounds as the panel's [origin].
Future<void> showCatalogSearch(
  BuildContext context,
  StackRouter router, {
  Rect? origin,
}) => showCoilCommandMenu(
  context: context,
  origin: origin,
  placeholder: const Text('Search components…'),
  semanticLabel: 'Search components',
  empty: const Text('No matching components'),
  entries: [
    CoilAction(
      label: const Text('Home'),
      searchText: 'Home',
      leading: const CatalogIcon(Glyph.home),
      onPressed: () => unawaited(openCatalogPage(router, null)),
    ),
    for (final group in CatalogGroup.values) ...[
      CoilMenuLabel(Text(group.title)),
      for (final entry in catalogEntries.where((e) => e.group == group))
        CoilAction(
          label: Text(entry.title),
          // The summary too, so "loading" finds Button and "range"
          // finds Slider.
          searchText: '${entry.title} ${entry.summary}',
          onPressed: () => unawaited(openCatalogPage(router, entry)),
        ),
    ],
  ],
);

class _SearchIntent extends Intent {
  const _SearchIntent();
}

/// The catalog's navigation: coil's own sidebar scaffold, a sidebar on a
/// wide pane and the phone drawer revealed from behind the page on a
/// narrow one. Lists home and every page by group, highlights the one on
/// screen, and opens search with ⌘K or Ctrl+K.
class CatalogNavigation extends StatefulWidget {
  const CatalogNavigation({
    required this.router,
    required this.child,
    super.key,
  });

  /// The catalog's router, whose pages [child] shows.
  final StackRouter router;

  /// The page.
  final Widget child;

  @override
  State<CatalogNavigation> createState() => _CatalogNavigationState();
}

class _CatalogNavigationState extends State<CatalogNavigation> {
  final _sidebar = CoilSidebarController(width: 248);
  final _expanded = {for (final group in CatalogGroup.values) group: true};

  // Keep the navigator, scroll positions, open groups and drafts alive
  // when moving into and out of the device preview.
  final _contentKey = GlobalKey(debugLabel: 'catalog content');

  @override
  void dispose() {
    _sidebar.dispose();
    super.dispose();
  }

  void _open(CatalogEntry? entry) =>
      unawaited(openCatalogPage(widget.router, entry));

  @override
  Widget build(BuildContext context) {
    // The host keyboard searches from the toolbar as well as the page,
    // even while previewing a device with different modifier keys.
    final apple = usesCommandKey(context);
    final settings = CatalogSettingsScope.of(context);
    // Let the pointer stay over the exact same control during comparison.
    SingleActivator compare(LogicalKeyboardKey key) => SingleActivator(
      key,
      meta: apple,
      control: !apple,
      shift: true,
      includeRepeats: false,
    );
    return Shortcuts(
      shortcuts: {
        CharacterActivator('k', meta: apple, control: !apple):
            const _SearchIntent(),
        compare(LogicalKeyboardKey.digit1): VoidCallbackIntent(
          () => settings.tintedStates = !settings.tintedStates,
        ),
        compare(LogicalKeyboardKey.digit2): VoidCallbackIntent(
          () => settings.containedLight = !settings.containedLight,
        ),
      },
      child: Actions(
        actions: {
          _SearchIntent: CallbackAction<_SearchIntent>(
            onInvoke: (_) => showCatalogSearch(context, widget.router),
          ),
        },
        child: CatalogFrame(
          content: ListenableBuilder(
            key: _contentKey,
            listenable: widget.router,
            builder: (context, _) => CoilSidebarScaffold(
              controller: _sidebar,
              // A phone held sideways is still a drawer, not a split view.
              drawerBreakpoint: CatalogChrome.isPhoneOf(context)
                  ? double.infinity
                  : 768,
              sidebar: Builder(builder: _sidebarFor),
              body: widget.child,
            ),
          ),
        ),
      ),
    );
  }

  Widget _sidebarFor(BuildContext context) {
    final current = currentCatalogEntry(widget.router);
    final onHome =
        current == null &&
        widget.router.stackData.lastOrNull?.name == catalogHomeRouteName;
    final touch = CoilTheme.tierOf(context) == CoilTier.touch;
    final inactive = CatalogChrome.inactiveSelectionOf(context);
    final sidebar = CoilSidebar(
      semanticLabel: 'Catalog',
      header: CoilSidebarMenu(
        items: [
          // Mounted in another app, the drawer leads with the way back to
          // it; on a wide pane the top bar's wordmark is that link.
          if (CatalogHome.of(context) case final onHome?
              when !CatalogChrome.hasTopBarOf(context))
            CoilSidebarItem(
              label: const Text('coil'),
              semanticLabel: CatalogHomeLink.label,
              leading: CoilMark(size: CoilTheme.metricsOf(context).iconSize),
              onPressed: onHome,
            ),
          CoilSidebarItem(
            label: const Text('Search'),
            leading: const CatalogIcon(Glyph.search),
            // No keys to show on a phone.
            trailing: touch ? null : CoilKbd(shortcutOf(context, 'K')),
            onPressed: () =>
                unawaited(showCatalogSearch(context, widget.router)),
          ),
          CoilSidebarItem(
            label: const Text('Home'),
            leading: IconTheme.merge(
              data: IconThemeData(color: inactive?.onMuted),
              child: const CatalogIcon(Glyph.home),
            ),
            selected: onHome,
            onPressed: () => _open(null),
          ),
        ],
      ),
      children: [
        for (final group in CatalogGroup.values)
          CoilSidebarGroup(
            label: Text(group.title),
            expanded: _expanded[group]!,
            onExpandedChanged: (open) =>
                setState(() => _expanded[group] = open),
            child: CoilSidebarMenu(
              items: [
                for (final entry in catalogEntries.where(
                  (e) => e.group == group,
                ))
                  CoilSidebarItem(
                    label: Text(entry.title),
                    selected: entry == current,
                    onPressed: () => _open(entry),
                  ),
              ],
            ),
          ),
      ],
    );
    // Keep the scope mounted across activation so menu focus and scroll
    // position survive. The page beside the sidebar keeps its own selection.
    return CoilTheme.override(
      transform: (theme) => inactive == null
          ? theme
          : theme.copyWith(colors: theme.colors.copyWith(selection: inactive)),
      child: sidebar,
    );
  }
}
