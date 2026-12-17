import 'package:coil/coil.dart';
import 'package:coil_example/src/registry.dart';
import 'package:coil_example/src/shell/preset_chooser.dart';
import 'package:coil_example/src/shell/preview_settings.dart';
import 'package:coil_example/src/shell/settings.dart';
import 'package:coil_example/src/widgets/catalog_page.dart';
import 'package:flutter/widgets.dart';

const colorsEntry = CatalogEntry(
  slug: 'colors',
  title: 'Colors',
  group: CatalogGroup.foundations,
  summary: 'Try a theme, then inspect its light and dark color tokens.',
  page: ColorsPage.new,
);

/// A named color token read from a [CoilColors].
typedef _Token = (String name, Color Function(CoilColors c) read);

final _surfaces = <_Token>[
  for (var level = 1; level <= 8; level++)
    ('surface($level)', (c) => c.surface(level)),
];

final _neutrals = <_Token>[
  ('foreground', (c) => c.foreground),
  ('mutedForeground', (c) => c.mutedForeground),
  ('fill', (c) => c.fill),
  ('fillStrong', (c) => c.fillStrong),
  ('fillStrongHover', (c) => c.fillStrongHover),
  ('border', (c) => c.border),
  ('borderStrong', (c) => c.borderStrong),
];

final _tints = <_Token>[
  ('hover', (c) => c.hover),
  ('pressed', (c) => c.pressed),
  ('scrim', (c) => c.scrim),
  ('shadowColor', (c) => c.shadowColor),
];

final _brand = <_Token>[
  ('brand', (c) => c.brand),
  ('brandInk', (c) => c.brandInk),
  ('ring', (c) => c.ring),
  ('mark', (c) => c.mark),
  ('textSelection', (c) => c.textSelection),
];

/// A named role: its five colors.
typedef _RoleToken = (String name, CoilColorRole Function(CoilColors c) read);

final _roles = <_RoleToken>[
  ('primary', (c) => c.primary),
  ('secondary', (c) => c.secondary),
  ('brandFill', (c) => c.brandFill),
  ('selection', (c) => c.selection),
  ('accent', (c) => c.accent),
  ('destructive', (c) => c.destructive),
  ('error', (c) => c.error),
  ('info', (c) => c.info),
  ('success', (c) => c.success),
  ('warning', (c) => c.warning),
];

class ColorsPage extends StatelessWidget {
  const ColorsPage({super.key});

  @override
  Widget build(BuildContext context) => CatalogPage(
    title: 'Colors',
    summary:
        'Preview each theme in light or dark. Apply a look to the catalog, '
        'then inspect its color tokens below.',
    children: [
      if (CatalogSettingsScope.maybeOf(context) != null)
        PresetChooser.gallery(onCustomize: () => showPreviewSettings(context)),
      const _TokenSection(
        title: 'Surfaces',
        description:
            'Level 1 is the page, popovers and sheets sit two levels above '
            'whatever opened them, and dialogs four.',
        tokens: _TokenGroup.surfaces,
      ),
      const _TokenSection(
        title: 'Neutrals',
        description: 'The colors for text, quiet fills and hairlines.',
        tokens: _TokenGroup.neutrals,
      ),
      const _TokenSection(
        title: 'Washes and depth',
        description:
            'Hover sits at 4% and pressed at 7%, the translucent washes of '
            'ghost controls and rows, and the scrim and shadow color sit '
            'behind modal surfaces and under raised ones.',
        tokens: _TokenGroup.tints,
      ),
      const _TokenSection(
        title: 'Brand',
        description:
            'The brand itself, untouched, plus the colors derived from it for '
            'text (ink), marks (ring and mark) and highlighted text.',
        tokens: _TokenGroup.brand,
      ),
      const _RoleSection(),
      const DemoSection(
        title: 'Selection presets',
        description:
            'The selection role marks the current tab, segment, and row. '
            'Pick a preset in fromSeed, or switch one part of an app with '
            'colors.withSelection in a nested theme: each column below is '
            'one preset.',
        child: _BrandSelection(),
      ),
      const DemoSection(
        title: 'Elevation',
        description:
            'Each surface level pairs with the shadow of the same level, and '
            'in dark mode the surfaces add an inset ring.',
        child: _Elevation(),
      ),
    ],
  );
}

enum _TokenGroup {
  surfaces,
  neutrals,
  tints,
  brand;

  List<_Token> get tokens => switch (this) {
    surfaces => _surfaces,
    neutrals => _neutrals,
    tints => _tints,
    brand => _brand,
  };
}

class _RoleSection extends StatelessWidget {
  const _RoleSection();

  @override
  Widget build(BuildContext context) {
    final settings = CatalogSettingsScope.maybeOf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    CoilColors resolve(Brightness brightness) {
      final c =
          settings?.theme(brightness).colors ??
          (brightness == Brightness.dark ? CoilColors.dark : CoilColors.light);
      return highContrast ? c.highContrast() : c;
    }

    return DemoSection(
      title: 'Roles',
      description:
          'A role bundles the five colors of one kind of surface: fill, '
          'hover, pressed, the label on it (on), and its quieter content '
          '(onMuted). Override one role to restyle every surface that uses '
          'it.',
      child: Wrap(
        spacing: 24,
        runSpacing: 24,
        children: [
          for (final brightness in Brightness.values)
            SizedBox(
              width: 320,
              child: _RoleColumn(colors: resolve(brightness)),
            ),
        ],
      ),
    );
  }
}

class _RoleColumn extends StatelessWidget {
  const _RoleColumn({required this.colors});

  final CoilColors colors;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final radius = CoilTheme.radiiOf(context).item;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.background,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(radius + 4),
          side: BorderSide(color: colors.border),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            for (final (name, read) in _roles)
              Row(
                spacing: 4,
                children: [
                  SizedBox(
                    width: 84,
                    child: Text(
                      name,
                      style: text.caption.copyWith(color: colors.foreground),
                    ),
                  ),
                  for (final (label, fill) in [
                    ('fill', read(colors).fill),
                    ('hover', read(colors).hover),
                    ('pressed', read(colors).pressed),
                  ])
                    Expanded(
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colors.background,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(radius),
                          ),
                        ),
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: fill,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(radius),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Center(
                              child: Text(
                                label,
                                style: text.micro.copyWith(
                                  color: read(colors).on,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Text(
                    'Aa',
                    style: text.caption.copyWith(color: read(colors).onMuted),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _TokenSection extends StatelessWidget {
  const _TokenSection({
    required this.title,
    required this.description,
    required this.tokens,
  });

  final String title;
  final String description;
  final _TokenGroup tokens;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    // The app's palettes, so the preview settings (the brand color) show.
    final settings = CatalogSettingsScope.maybeOf(context);
    CoilColors resolve(Brightness brightness) {
      final c =
          settings?.theme(brightness).colors ??
          (brightness == Brightness.dark ? CoilColors.dark : CoilColors.light);
      return highContrast ? c.highContrast() : c;
    }

    return DemoSection(
      title: title,
      description: description,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final light = _ThemeColumn(
            title: 'Light',
            colors: resolve(Brightness.light),
            tokens: tokens.tokens,
          );
          final dark = _ThemeColumn(
            title: 'Dark',
            colors: resolve(Brightness.dark),
            tokens: tokens.tokens,
          );
          if (constraints.maxWidth < 480) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [light, const SizedBox(height: 16), dark],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: light),
              const SizedBox(width: 16),
              Expanded(child: dark),
            ],
          );
        },
      ),
    );
  }
}

/// One theme's swatches, drawn on that theme's own background, so the
/// translucent tokens show as they really look.
class _ThemeColumn extends StatelessWidget {
  const _ThemeColumn({
    required this.title,
    required this.colors,
    required this.tokens,
  });

  final String title;
  final CoilColors colors;
  final List<_Token> tokens;

  @override
  Widget build(BuildContext context) {
    final radius = CoilTheme.radiiOf(context).item;
    final text = CoilTheme.textOf(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.background,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(radius + 4),
          side: BorderSide(color: colors.border),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: colors.foreground),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: text.caption.copyWith(
                  fontWeight: text.emphasis,
                  color: colors.mutedForeground,
                ),
              ),
              const SizedBox(height: 8),
              for (final (name, read) in tokens)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: _Swatch(
                    name: name,
                    color: read(colors),
                    colors: colors,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.name,
    required this.color,
    required this.colors,
  });

  final String name;
  final Color color;
  final CoilColors colors;

  static String hex(Color c) {
    String two(double v) =>
        (v * 255).round().toRadixString(16).padLeft(2, '0').toUpperCase();
    final rgb = '#${two(c.r)}${two(c.g)}${two(c.b)}';
    return c.a < 1 ? '$rgb · ${(c.a * 100).round()}%' : rgb;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.textScalerOf(context).scale(28);
    final text = CoilTheme.textOf(context);
    return Row(
      children: [
        SizedBox.square(
          dimension: size,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: color,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(size / 4),
                side: BorderSide(color: colors.border),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.caption.copyWith(
                  fontWeight: text.emphasis,
                  color: colors.foreground,
                ),
              ),
              Text(
                hex(color),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.micro.copyWith(
                  color: colors.mutedForeground,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Elevation extends StatelessWidget {
  const _Elevation();

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final radius = BorderRadius.circular(CoilTheme.radiiOf(context).container);
    return ColoredBox(
      color: colors.background,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (var level = 1; level <= 8; level++)
              SizedBox(
                width: 72,
                height: 56,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colors.surface(level),
                    shadows: colors.shadow(level),
                    shape: RoundedSuperellipseBorder(borderRadius: radius),
                  ),
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: ShapeDecoration(
                      shape: RoundedSuperellipseBorder(
                        borderRadius: radius,
                        side: colors.insetRing(level),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        '$level',
                        style: CoilTheme.textOf(context).caption,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The same controls under each selection preset, in nested themes.
class _BrandSelection extends StatefulWidget {
  const _BrandSelection();

  @override
  State<_BrandSelection> createState() => _BrandSelectionState();
}

class _BrandSelectionState extends State<_BrandSelection> {
  var _tab = 'billing';
  var _frequency = 'weekly';
  var _theme = {'system'};

  Widget _group(String caption) => Builder(
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Text(caption, style: CoilTheme.textOf(context).muted.caption),
        CoilTabs<String>(
          tabs: const [
            CoilTab(value: 'general', label: Text('General')),
            CoilTab(value: 'billing', label: Text('Billing')),
            CoilTab(value: 'team', label: Text('Team')),
          ],
          value: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        CoilRadioGroup<String>(
          options: const [
            CoilOption(value: 'daily', label: Text('Daily')),
            CoilOption(value: 'weekly', label: Text('Weekly')),
          ],
          value: _frequency,
          onChanged: (v) => setState(() => _frequency = v),
        ),
        CoilToggleGroup<String>(
          options: const [
            CoilOption(value: 'light', label: Text('Light')),
            CoilOption(value: 'dark', label: Text('Dark')),
            CoilOption(value: 'system', label: Text('System')),
          ],
          values: _theme,
          onChanged: (v) => setState(() => _theme = v),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 48,
    runSpacing: 32,
    children: [
      for (final style in CoilSelection.values)
        SizedBox(
          width: 280,
          child: CoilTheme.override(
            transform: (t) => t.copyWith(colors: t.colors.withSelection(style)),
            child: _group(style.name),
          ),
        ),
    ],
  );
}
