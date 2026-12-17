import 'package:coil/coil.dart';
import 'package:coil_example/src/registry.dart';
import 'package:coil_example/src/widgets/catalog_page.dart';
import 'package:coil_example/src/widgets/icons.dart';
import 'package:coil_example/src/widgets/reference.dart';
import 'package:coil_example/src/widgets/shortcut.dart';
import 'package:flutter/widgets.dart';

const tooltipEntry = CatalogEntry(
  slug: 'tooltip',
  title: 'Tooltip',
  group: CatalogGroup.menusAndOverlays,
  summary: 'Magnetic labels for icon-only controls.',
  page: TooltipPage.new,
);

class TooltipPage extends StatefulWidget {
  const TooltipPage({super.key});

  @override
  State<TooltipPage> createState() => _TooltipPageState();
}

class _TooltipPageState extends State<TooltipPage> {
  var _side = CoilTooltipSide.top;
  var _follow = CoilTooltipFollow.magnetic;
  var _shortcut = true;

  @override
  Widget build(BuildContext context) => CatalogPage(
    title: 'Tooltip',
    summary:
        'Move across the formatting buttons. The label leans toward the '
        'pointer, then glides to the next button without closing.',
    hero: const _EditorToolbar(),
    usage: '''
CoilTooltipGroup(
  child: Row(
    children: [
      CoilTooltip(
        message: const Text('Bold'),
        shortcut: CoilKbd('⌘B'),
        child: CoilButton.icon(
          variant: CoilButtonVariant.ghost,
          semanticLabel: 'Bold',
          icon: const Icon(LucideIcons.bold),
          onPressed: toggleBold,
        ),
      ),
      // …
    ],
  ),
)''',
    notes: const [
      CatalogNote(
        'Pointer',
        'The bubble opens after the pointer has hovered for 200 ms and '
            'closes when it leaves, on blur, on Esc or on pointer down. If '
            'another tooltip closed within the last 300 ms, it opens at once.',
      ),
      CatalogNote(
        'Keyboard',
        'Tab shows the label immediately, centered on the focused button. '
            'With reduced motion, hover labels also stay centered and fade '
            'in place.',
      ),
      CatalogNote(
        'Touch',
        'On Android a long press on an icon-only button shows the bubble '
            'above the finger without firing the button. iOS shows none by '
            'default, and an element with a context menu opens the menu '
            'instead.',
      ),
      CatalogNote(
        'Screen readers',
        'Give the button its own accessible name. The tooltip adds a hint '
            'to that same control, not a second stop.',
      ),
      CatalogNote(
        "Do / Don't",
        'Use tooltips for icon-only controls, and skip them on buttons that '
            'already have a label. Required information should never live '
            'only in a tooltip.',
      ),
    ],
    children: [
      DemoSection(
        title: 'Playground',
        description:
            'Sweep along the longer edge. Magnetic keeps a pull toward the '
            'middle. Compare it with a fixed label or an exact pointer '
            'follow, useful on a resize handle.',
        controls: DemoControls(
          children: [
            DemoControl.choice(
              label: 'Follow',
              value: _follow,
              values: const [
                CoilTooltipFollow.magnetic,
                CoilTooltipFollow.trigger,
                CoilTooltipFollow.pointer,
              ],
              labelOf: (v) => switch (v) {
                CoilTooltipFollow.magnetic => 'Magnetic',
                CoilTooltipFollow.trigger => 'Fixed',
                CoilTooltipFollow.pointer => 'Pointer',
              },
              onChanged: (v) => setState(() => _follow = v),
            ),
            DemoControl.choice(
              label: 'Side',
              value: _side,
              values: CoilTooltipSide.values,
              labelOf: (v) => switch (v) {
                CoilTooltipSide.top => 'Top',
                CoilTooltipSide.bottom => 'Bottom',
                CoilTooltipSide.start => 'Start',
                CoilTooltipSide.end => 'End',
              },
              onChanged: (v) => setState(() => _side = v),
            ),
            DemoControl.toggle(
              label: 'Shortcut',
              value: _shortcut,
              onChanged: (v) => setState(() => _shortcut = v),
            ),
          ],
        ),
        child: SizedBox(
          height: 168,
          child: Center(
            child: CoilTooltip(
              side: _side,
              follow: _follow,
              message: const Text('Download'),
              shortcut: _shortcut
                  ? CoilKbd(shortcutOf(context, 'S', shift: true))
                  : null,
              child: SizedBox.fromSize(
                size: switch (_side) {
                  CoilTooltipSide.top ||
                  CoilTooltipSide.bottom => const Size(220, 48),
                  CoilTooltipSide.start ||
                  CoilTooltipSide.end => const Size(48, 132),
                },
                child: CoilButton.icon(
                  variant: CoilButtonVariant.secondary,
                  semanticLabel: 'Download',
                  icon: const CatalogIcon(Glyph.download),
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

enum _Format {
  bold('Bold', Glyph.bold, 'B'),
  italic('Italic', Glyph.italic, 'I'),
  underline('Underline', Glyph.underline, 'U'),
  strikethrough('Strikethrough', Glyph.strikethrough, 'X');

  const _Format(this.label, this.glyph, this.key);

  final String label;
  final Glyph glyph;
  final String key;
}

/// A text editor's toolbar: the format buttons toggle and style the
/// sentence below, and one bubble glides between their tooltips.
class _EditorToolbar extends StatefulWidget {
  const _EditorToolbar();

  @override
  State<_EditorToolbar> createState() => _EditorToolbarState();
}

class _EditorToolbarState extends State<_EditorToolbar> {
  final _active = <_Format>{_Format.bold};

  void _toggle(_Format format) => setState(() {
    if (!_active.add(format)) _active.remove(format);
  });

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final decorations = [
      if (_active.contains(_Format.underline)) TextDecoration.underline,
      if (_active.contains(_Format.strikethrough)) TextDecoration.lineThrough,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CoilTooltipGroup(
          child: Row(
            children: [
              for (final format in _Format.values)
                CoilTooltip(
                  message: Text(format.label),
                  shortcut: CoilKbd(
                    shortcutOf(
                      context,
                      format.key,
                      shift: format == _Format.strikethrough,
                    ),
                  ),
                  child: CoilButton.icon(
                    variant: CoilButtonVariant.ghost,
                    semanticLabel: format.label,
                    selected: _active.contains(format),
                    icon: CatalogIcon(format.glyph),
                    onPressed: () => _toggle(format),
                  ),
                ),
              const SizedBox(width: 8),
              CoilTooltip(
                message: const Text('Add link'),
                shortcut: CoilKbd(shortcutOf(context, 'L')),
                child: CoilButton.icon(
                  variant: CoilButtonVariant.ghost,
                  semanticLabel: 'Add link',
                  icon: const CatalogIcon(Glyph.link),
                  onPressed: () {},
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Ship the new onboarding on Friday, after the design review.',
          style: text.body.copyWith(
            fontWeight: _active.contains(_Format.bold)
                ? FontWeight.w700
                : text.body.fontWeight,
            fontStyle: _active.contains(_Format.italic)
                ? FontStyle.italic
                : FontStyle.normal,
            decoration: TextDecoration.combine(decorations),
          ),
        ),
      ],
    );
  }
}
