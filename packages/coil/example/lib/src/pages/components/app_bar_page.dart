import 'package:coil/coil.dart';
import 'package:coil_example/src/registry.dart';
import 'package:coil_example/src/widgets/catalog_page.dart';
import 'package:coil_example/src/widgets/reference.dart';
import 'package:flutter/widgets.dart';

const appBarEntry = CatalogEntry(
  slug: 'app-bar',
  title: 'AppBar',
  group: CatalogGroup.shellAndComposites,
  summary: 'Phone navigation, a page heading and its actions.',
  page: AppBarPage.new,
);

class AppBarPage extends StatelessWidget {
  const AppBarPage({super.key});

  @override
  Widget build(BuildContext context) => const CatalogPage(
    title: 'AppBar',
    summary:
        'Scroll the story. The controls stay pinned in both sizes. '
        'In Large, a short drag snaps the heading open or closed.',
    hero: _Reader(),
    usage: r'''
CustomScrollView(
  slivers: [
    CoilAppBar.sliver(
      // Snap is automatic. No controller or custom physics needed.
      large: true,
      title: Text(chapter.title),
      subtitle: Text('Chapter $number of $total'),
      actions: [
        CoilButton.icon(
          variant: CoilButtonVariant.ghost,
          icon: CoilIcon(CoilIconRole.chevronEnd),
          semanticLabel: 'Next chapter',
          onPressed: next,
        ),
      ],
    ),
    SliverList.list(children: paragraphs),
  ],
)''',
    notes: [
      CatalogNote(
        'How snapping works',
        'After the drag or fling stops, a large bar checks how far it '
            'collapsed. Below 50% it opens; at 50% or above it closes. '
            'CoilScrollSpring moves the scroll position using the theme’s '
            'gentle motion. Wheel input, keyboard navigation and scrolling '
            'from code keep their own positions. Set snap: false if your '
            'scroll view already handles settling.',
      ),
      CatalogNote(
        'Navigation',
        'On a pushed page the bar supplies Back, or Close for a full-screen '
            'dialog. Give it a leading control to replace that button.',
      ),
      CatalogNote(
        'Compact',
        'The compact title stays between the controls as the story passes '
            'underneath. The subtitle is optional in either size.',
      ),
      CatalogNote(
        'Large',
        'In Large, the title and subtitle scroll up with the story while '
            'the controls stay pinned. One CoilBlurFade shrinks both lines '
            'together, then reveals them in the toolbar.',
      ),
      CatalogNote(
        'Reading behind the bar',
        'Scroll the story, then turn off Gradient to see the divider. '
            'With CoilAppBarStyle(fadeExtent: 0), the line appears only '
            'while content passes under the bar. Set fadeStartExtent to '
            'zero on a surrounding CoilScrollArea to avoid a second fade.',
      ),
      CatalogNote(
        'Screen readers',
        'The page title is a heading. Give each icon button a name '
            'that says what it does.',
      ),
    ],
    children: [],
  );
}

class _Reader extends StatefulWidget {
  const _Reader();

  @override
  State<_Reader> createState() => _ReaderState();
}

class _ReaderState extends State<_Reader> {
  static const _chapters = [
    (
      title: 'The ferry',
      text: 'At six, we were the only two passengers waiting on the quay.',
      passage:
          'The ticket office was still shuttered. A boy in a green coat '
          'was painting over the name of the ferry with a brush hardly '
          'wider than his thumb.',
    ),
    (
      title: 'A bend in the river',
      text: 'Beyond the last warehouses, the river turned east into the sun.',
      passage:
          'We went out on deck. I held the map down with my elbows '
          'while Nell tried to match the little brass numbers on the '
          'buoys to the ones printed in blue.',
    ),
    (
      title: 'Landfall',
      text: 'The first thing I heard on the island was the sound of a piano.',
      passage:
          'A window stood open above the bakery. Someone was playing '
          'the same three bars over and over, a little faster each time.',
    ),
  ];

  final _scroll = ScrollController();
  int _index = 1;
  bool _large = true;
  bool _subtitle = true;
  bool _gradient = true;
  TargetPlatform? _platform;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _chapter(int index) {
    _scroll.jumpTo(0);
    setState(() => _index = index);
  }

  Widget _story() {
    final chapter = _chapters[_index];
    final paragraphs = [
      chapter.text,
      chapter.passage,
      '“Here,” she said. “You can still see the old road.”',
      'I followed the thin line of ink to the edge of the paper.',
      'The map was older than either of us.',
      'In the margin our father had drawn a star, and under it a date.',
      'It was the day before we were born.',
      'Nell folded the paper along its old creases.',
      'From the other side of the river came the faint sound of a bell.',
      '“That’s our stop,” she said.',
    ];
    return CoilScrollArea(
      controller: _scroll,
      style: const CoilScrollAreaStyle(fadeStartExtent: 0),
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          CoilAppBar.sliver(
            large: _large,
            style: _gradient ? null : const CoilAppBarStyle(fadeExtent: 0),
            leading: CoilButton.icon(
              variant: CoilButtonVariant.ghost,
              icon: const CoilIcon(CoilIconRole.chevronStart),
              semanticLabel: 'Previous chapter',
              onPressed: _index == 0 ? null : () => _chapter(_index - 1),
            ),
            title: Text(chapter.title),
            subtitle: _subtitle
                ? Text('Chapter ${_index + 1} of ${_chapters.length}')
                : null,
            actions: [
              CoilButton.icon(
                variant: CoilButtonVariant.ghost,
                icon: const CoilIcon(CoilIconRole.chevronEnd),
                semanticLabel: 'Next chapter',
                onPressed: _index == _chapters.length - 1
                    ? null
                    : () => _chapter(_index + 1),
              ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList.list(
              children: [
                for (final paragraph in paragraphs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(paragraph),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final apple =
        CoilSheetHeaderLayout.forPlatform(
          CoilTheme.platformOf(context),
        ) ==
        CoilSheetHeaderLayout.centered;
    final platform =
        _platform ?? (apple ? TargetPlatform.iOS : TargetPlatform.android);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            CoilTabs<bool>(
              size: CoilSize.compact,
              value: _large,
              tabs: const [
                CoilTab(value: true, label: Text('Large')),
                CoilTab(value: false, label: Text('Compact')),
              ],
              onChanged: (large) {
                _scroll.jumpTo(0);
                setState(() => _large = large);
              },
            ),
            CoilTabs<TargetPlatform>(
              size: CoilSize.compact,
              value: platform,
              tabs: const [
                CoilTab(value: TargetPlatform.iOS, label: Text('iOS')),
                CoilTab(value: TargetPlatform.android, label: Text('Android')),
              ],
              onChanged: (value) => setState(() => _platform = value),
            ),
            DemoControl.toggle(
              label: 'Subtitle',
              value: _subtitle,
              onChanged: (value) => setState(() => _subtitle = value),
            ),
            DemoControl.toggle(
              label: 'Gradient',
              value: _gradient,
              onChanged: (value) => setState(() => _gradient = value),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              removeLeft: true,
              removeRight: true,
              child: CoilAdaptiveScope(
                tier: CoilTier.touch,
                platform: platform,
                child: SizedBox(
                  height: 240 + MediaQuery.textScalerOf(context).scale(80),
                  child: _story(),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: ListenableBuilder(
            listenable: _scroll,
            builder: (context, _) {
              final scrolled = _scroll.hasClients && _scroll.offset > 0;
              return CoilButton(
                variant: CoilButtonVariant.secondary,
                size: CoilSize.compact,
                onPressed: () => CoilScrollSpring.scrollTo(
                  _scroll,
                  scrolled ? 0 : _scroll.position.maxScrollExtent,
                  CoilTheme.motionOf(context).standard,
                ),
                child: Text(scrolled ? 'Back to top' : 'Scroll down'),
              );
            },
          ),
        ),
      ],
    );
  }
}
