import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:coil_example/src/pages/foundations/colors_page.dart';
import 'package:coil_example/src/pages/home/bento.dart';
import 'package:coil_example/src/pages/home/tiles.dart';
import 'package:coil_example/src/registry.dart';
import 'package:coil_example/src/shell/catalog_shell.dart';
import 'package:coil_example/src/shell/navigation.dart';
import 'package:coil_example/src/shell/preset_chooser.dart';
import 'package:coil_example/src/shell/settings.dart';
import 'package:coil_example/src/widgets/catalog_page.dart';
import 'package:coil_example/src/widgets/icons.dart';
import 'package:flutter/widgets.dart';

/// The catalog's front page: what coil is in a sentence, then a grid of
/// live product surfaces built from its components, each linking to the
/// components it uses, and an index of every page.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  /// The widest the home page's content gets.
  static const maxWidth = 1200.0;

  @override
  Widget build(BuildContext context) {
    final gutter = CatalogLayout.gutterOf(context);
    final padding = MediaQuery.paddingOf(context);
    // The page draws behind the keyboard; padding its end by the
    // keyboard's height lets the last field scroll above it.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return CoilScrollArea(
      style: const CoilScrollAreaStyle(fadeStartExtent: 0),
      child: CatalogPageFrame(
        title: CatalogChrome.isPhoneOf(context) ? 'coil' : 'Home',
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            gutter + padding.left,
            0,
            gutter + padding.right,
            gutter + padding.bottom + 24 + keyboard,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Hero(),
                  BentoGrid(tiles: homeTiles),
                  const SizedBox(height: 48),
                  const _Index(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final touch = CoilTheme.tierOf(context) == CoilTier.touch;
    final settings = CatalogSettingsScope.of(context);
    final canFrame =
        CatalogChrome.hasTopBarOf(context) &&
        settings.viewport == CatalogViewport.desktop;
    final router = AutoRouter.of(context);
    final gap = CoilTheme.metricsOf(context).buttonGap;
    void compareThemes() => unawaited(openCatalogPage(router, colorsEntry));

    return Padding(
      padding: EdgeInsets.only(top: touch ? 16 : 24, bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Flutter components on springs.',
                  style: text.display,
                ),
              ),
              Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  CoilButton(
                    leading: const CatalogIcon(Glyph.search),
                    onPressed: () =>
                        unawaited(showCatalogSearch(context, router)),
                    child: const Text('Find a component'),
                  ),
                  if (canFrame)
                    CoilButton(
                      variant: CoilButtonVariant.secondary,
                      leading: const CatalogIcon(Glyph.smartphone),
                      onPressed: () =>
                          settings.viewport = CatalogViewport.mobile,
                      child: const Text('Try it on a phone'),
                    ),
                ],
              ),
            ],
          ),
          Row(
            spacing: gap,
            children: [
              const Flexible(child: PresetTabs()),
              if (MediaQuery.sizeOf(context).width < 768)
                CoilTooltip(
                  message: const Text('Compare themes'),
                  child: CoilButton.icon(
                    variant: CoilButtonVariant.ghost,
                    icon: const CatalogIcon(Glyph.palette),
                    semanticLabel: 'Compare themes',
                    onPressed: compareThemes,
                  ),
                )
              else
                CoilButton(
                  variant: CoilButtonVariant.ghost,
                  trailing: const CatalogIcon(Glyph.arrowRight),
                  onPressed: compareThemes,
                  child: const Text('Compare themes'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Every page, by group, as links: the way in to the components no tile
/// shows.
class _Index extends StatelessWidget {
  const _Index();

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final router = AutoRouter.of(context);
    // Keep the link buttons outside the per-width layout callback.
    final groups = [
      for (final group in CatalogGroup.values)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 12, bottom: 4),
              child: Semantics(
                header: true,
                child: Text(group.title, style: text.muted.caption),
              ),
            ),
            Wrap(
              children: [
                for (final entry in catalogEntries.where(
                  (e) => e.group == group,
                ))
                  CoilButton(
                    variant: CoilButtonVariant.ghost,
                    size: CoilSize.compact,
                    onPressed: () => unawaited(openCatalogPage(router, entry)),
                    child: Text(entry.title),
                  ),
              ],
            ),
          ],
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('Every page', style: text.title),
        ),
        const SizedBox(height: 4),
        Text(
          'Try the live examples, then check the usage and interaction notes.',
          style: text.muted.body,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = BentoGrid.columnsFor(constraints.maxWidth);
            final width = (constraints.maxWidth - 24 * (columns - 1)) / columns;
            return Wrap(
              spacing: 24,
              runSpacing: 24,
              children: [
                for (final group in groups)
                  SizedBox(width: width, child: group),
              ],
            );
          },
        ),
      ],
    );
  }
}
