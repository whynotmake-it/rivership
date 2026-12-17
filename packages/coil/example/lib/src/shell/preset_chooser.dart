import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:coil_example/src/shell/settings.dart';
import 'package:flutter/widgets.dart';

/// Switch the whole catalog in place, keeping the live examples' state.
class PresetTabs extends StatelessWidget {
  const PresetTabs({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = CatalogSettingsScope.of(context);
    final compact = MediaQuery.sizeOf(context).width < 480;
    return CoilTabs<CatalogPreset>(
      labels: compact ? CoilTabLabels.selected : CoilTabLabels.always,
      value: settings.preset,
      onChanged: (preset) => settings.preset = preset,
      tabs: [
        for (final preset in CatalogPreset.values)
          CoilTab(
            value: preset,
            label: Text(preset.label),
            semanticLabel: '${preset.label} theme',
            icon: PresetMark(
              preset,
              size: 20,
              onControl: true,
              selected: preset == settings.preset,
            ),
          ),
      ],
    );
  }
}

/// The same four themes as radio cards in settings and live specimens on
/// the Colors page. Each preview keeps its own look as the catalog changes.
class PresetChooser extends StatefulWidget {
  const PresetChooser({super.key}) : onCustomize = null;

  const PresetChooser.gallery({
    required VoidCallback this.onCustomize,
    super.key,
  });

  final VoidCallback? onCustomize;

  @override
  State<PresetChooser> createState() => _PresetChooserState();
}

class _PresetChooserState extends State<PresetChooser> {
  // Compare a dark specimen against a light one without changing the app.
  final _previews = <CatalogPreset, Brightness>{};

  @override
  Widget build(BuildContext context) {
    final settings = CatalogSettingsScope.of(context);
    final current = settings.presetModified ? null : settings.preset;
    final theme = CoilTheme.of(context);
    final gallery = widget.onCustomize != null;
    final gap = gallery ? 16.0 : 8.0;
    final scaler = MediaQuery.textScalerOf(context);
    final minWidth = scaler.scale(gallery ? 336 : 164);
    final grid = LayoutBuilder(
      builder: (context, constraints) {
        final half = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final preset in CatalogPreset.values)
              SizedBox(
                width: half >= minWidth ? half : constraints.maxWidth,
                child: CoilTheme(
                  data: preset
                      .preview(
                        _previews[preset] ?? theme.brightness,
                        tintedStates: settings.tintedStates,
                      )
                      .copyWith(
                        plasticity: settings.lighting(preset.plasticity),
                        focusRing: theme.focusRing,
                        controlCursor: theme.controlCursor,
                        haptics: theme.haptics,
                      ),
                  child: gallery
                      ? _Specimen(
                          preset: preset,
                          current:
                              current == preset &&
                              (_previews[preset] ?? theme.brightness) ==
                                  theme.brightness,
                          onPreview: (mode) =>
                              setState(() => _previews[preset] = mode),
                          onCustomize: widget.onCustomize!,
                          onApply: () {
                            final preview = _previews.remove(preset);
                            if (preview != null &&
                                preview != theme.brightness) {
                              settings.themeMode = preview == Brightness.dark
                                  ? CatalogThemeMode.dark
                                  : CatalogThemeMode.light;
                            }
                            settings.preset = preset;
                          },
                        )
                      : _Option(preset: preset, selected: current == preset),
                ),
              ),
          ],
        );
      },
    );
    if (gallery) return grid;
    final text = CoilTheme.textOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          current == null
              ? 'Preset · ${settings.preset.label} edited'
              : 'Preset',
          style: text.body,
        ),
        CoilRadioGroup<CatalogPreset>.custom(
          semanticLabel: 'Catalog preset',
          value: current,
          onChanged: (value) => settings.preset = value,
          child: grid,
        ),
        Text(
          'Choosing a preset replaces colors, type, shape, spacing, '
          'lighting and springs.',
          style: text.muted.caption,
        ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.preset, required this.selected});

  final CatalogPreset preset;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    return CoilChoiceCard(
      selected: selected,
      control: CoilRadio(value: preset),
      style: CoilChoiceCardStyle(
        titleStyle: CoilTheme.textOf(context).title,
        padding: 12,
        border: WidgetStateProperty.fromMap({
          WidgetState.selected: theme.colors.foreground,
          WidgetState.any: theme.colors.border,
        }),
      ),
      title: Row(
        spacing: 8,
        children: [
          Expanded(child: Text(preset.label)),
          PresetMark(preset, size: 24),
        ],
      ),
      description: Text(switch (preset) {
        CatalogPreset.coil => 'Soft corners',
        CatalogPreset.relay => 'Dense mono',
        CatalogPreset.folio => 'Roomy type',
        CatalogPreset.pop => 'Raised pills',
      }),
    );
  }
}

class _Specimen extends StatelessWidget {
  const _Specimen({
    required this.preset,
    required this.current,
    required this.onPreview,
    required this.onApply,
    required this.onCustomize,
  });

  final CatalogPreset preset;
  final bool current;
  final ValueChanged<Brightness> onPreview;
  final VoidCallback onApply;
  final VoidCallback onCustomize;

  @override
  Widget build(BuildContext context) {
    final settings = CatalogSettingsScope.of(context);
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final radius = CoilTheme.radiiOf(context).container;
    final reset = settings.presetModified && settings.preset == preset;
    final action = current ? 'Edit' : (reset ? 'Reset' : 'Apply');
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: colors.background,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(radius),
            side: BorderSide(
              color: current ? colors.foreground : colors.border,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      PresetMark(preset, size: 40),
                      Flexible(child: Text(preset.label, style: text.display)),
                    ],
                  ),
                  if (current) const CoilBadge(child: Text('Active')),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${preset.font.label} · ${preset.spacing.label} · '
                '${preset.motion.label} springs',
                style: text.muted.caption,
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 12,
                children: [
                  CoilTabs<Brightness>(
                    tabs: [
                      CoilTab(
                        value: Brightness.light,
                        label: const Text('Light'),
                        semanticLabel: 'Preview ${preset.label} in light mode',
                      ),
                      CoilTab(
                        value: Brightness.dark,
                        label: const Text('Dark'),
                        semanticLabel: 'Preview ${preset.label} in dark mode',
                      ),
                    ],
                    value: CoilTheme.of(context).brightness,
                    onChanged: onPreview,
                  ),
                  CoilButton(
                    variant: CoilButtonVariant.brand,
                    onPressed: current ? onCustomize : onApply,
                    semanticLabel: '$action ${preset.label}',
                    child: Text(action),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small printer's mark for each specimen, repeated on its settings card.
class PresetMark extends StatelessWidget {
  const PresetMark(
    this.preset, {
    required this.size,
    super.key,
    this.onControl = false,
    this.selected = false,
  });

  final CatalogPreset preset;
  final double size;
  final bool onControl;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final ink = onControl ? IconTheme.of(context).color : null;
    // A solid selection can be the exact same color as the mark. Draw
    // the selected mark in the tab's ink, with the flower's center cut out.
    final foreground = ink ?? theme.colors.foreground;
    final accent = selected
        ? foreground
        : onControl
        ? preset.preview(theme.brightness).colors.ring
        : theme.colors.ring;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _MarkPainter(
          preset,
          selected && preset == CatalogPreset.pop
              ? Color.alphaBlend(
                  theme.colors.selection.fill,
                  theme.colors.background,
                )
              : foreground,
          accent,
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.preset, this.foreground, this.brand);

  final CatalogPreset preset;
  final Color foreground;
  final Color brand;

  @override
  void paint(Canvas canvas, Size size) {
    // Draw on a 40-unit grid, centered for the radial marks.
    canvas
      ..save()
      ..scale(size.width / 40)
      ..translate(20, 20);
    final ink = Paint()..color = foreground;
    final accent = Paint()..color = brand;
    switch (preset) {
      case CatalogPreset.coil:
        for (final offset in [-6.0, 0.0, 6.0]) {
          canvas.drawOval(
            Rect.fromCenter(center: Offset(offset, 0), width: 23, height: 34),
            (offset == 6 ? accent : ink)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3,
          );
        }
      case CatalogPreset.relay:
        for (var i = 0; i < 4; i++) {
          canvas.drawRect(
            Rect.fromLTRB(-19 + 10.0 * i, 5 - 8.0 * i, -11 + 10.0 * i, 17),
            i == 3 ? accent : ink,
          );
        }
      case CatalogPreset.folio:
        canvas.translate(-10, 16);
        for (var i = 0; i < 3; i++) {
          canvas
            ..drawRect(
              const Rect.fromLTWH(-4, -34, 9, 34),
              i == 2 ? accent : ink,
            )
            ..rotate(math.pi / 6);
        }
      case CatalogPreset.pop:
        for (var i = 0; i < 8; i++) {
          canvas
            ..drawOval(const Rect.fromLTWH(-6, -20, 12, 20), accent)
            ..rotate(math.pi / 4);
        }
        canvas.drawCircle(Offset.zero, 6, ink);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      preset != oldDelegate.preset ||
      foreground != oldDelegate.foreground ||
      brand != oldDelegate.brand;
}
