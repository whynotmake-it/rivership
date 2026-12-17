import 'package:coil/coil.dart';
import 'package:coil_example/src/pages/components/activity_study.dart';
import 'package:coil_example/src/registry.dart';
import 'package:coil_example/src/widgets/catalog_page.dart';
import 'package:coil_example/src/widgets/icons.dart';
import 'package:coil_example/src/widgets/reference.dart';
import 'package:flutter/widgets.dart';

const thinkingStepsEntry = CatalogEntry(
  slug: 'thinking-steps',
  title: 'ThinkingSteps',
  group: CatalogGroup.layoutAndDisplay,
  summary: 'Explore agent activity, tool calls, retries and sources.',
  page: ThinkingStepsPage.new,
);

/// A completed research task for the style playground.
const _research = [
  CoilThinkingStep(
    leading: CatalogIcon(Glyph.search),
    title: Text('Searched biographical archives'),
    sources: [
      Text('wikipedia.org'),
      Text('britannica.com'),
      Text('bodleian.ox.ac.uk'),
    ],
  ),
  CoilThinkingStep(
    leading: CatalogIcon(Glyph.fileText),
    title: Text('Found her 1843 translation'),
    detail: Text('Includes Note G with the Bernoulli numbers algorithm.'),
  ),
  CoilThinkingStep(
    leading: CatalogIcon(Glyph.globe),
    title: Text('Checked primary letters'),
  ),
  CoilThinkingStep(
    leading: CatalogIcon(Glyph.calendar),
    title: Text('Cross-checked dates'),
    detail: Text(
      'Confirmed collaboration with Charles Babbage on the Analytical Engine.',
    ),
  ),
];

class ThinkingStepsPage extends StatefulWidget {
  const ThinkingStepsPage({super.key});

  @override
  State<ThinkingStepsPage> createState() => _ThinkingStepsPageState();
}

class _ThinkingStepsPageState extends State<ThinkingStepsPage> {
  var _details = true;
  var _sources = true;
  var _icons = true;
  var _expanded = true;
  var _connectorGap = 4.0;
  var _connectorWidth = 1.0;

  @override
  Widget build(BuildContext context) => CatalogPage(
    title: 'ThinkingSteps',
    summary:
        'Open “Checked 3 files” to inspect the code. Replay the review to '
        'watch it search, then retry a simulated timeout.',
    hero: const ActivityStudy(),
    usage: '''
CoilThinkingSteps(
  label: Text(summary),
  active: running && !expanded,
  expanded: expanded,
  onChanged: activity.isEmpty
      ? null
      : (open) => setState(() => expanded = open),
  steps: [
    for (final step in activity)
      CoilThinkingStep(
        key: ValueKey(step.id),
        status: step.status,
        title: Text(step.title),
        detail: step.evidence,
      ),
  ],
)''',
    notes: const [
      CatalogNote(
        'Keyboard',
        'The initial search is just a status line. Once steps arrive, Tab '
            'to the summary and press Enter or Space to toggle the list.',
      ),
      CatalogNote(
        'Motion',
        'New steps fade in as they grow. Changes to the summary or a keyed '
            'step’s title crossfade in place. While work is running, the '
            'closed summary shimmers. Open it and only the active dot pulses.',
      ),
      CatalogNote(
        'Activity',
        'Show observable work, not private reasoning. Group similar calls '
            'under one step and keep its key when the status changes. Put '
            'actions such as Retry outside the fold.',
      ),
      CatalogNote(
        'Screen readers',
        'The replay announces changes to the summary. The separate '
            'ThinkingIndicator announces a new word at most every 4 seconds.',
      ),
    ],
    children: [
      DemoSection(
        title: 'Steps',
        description:
            'A connector runs from each glyph down past the details to the '
            'next step, and a step without a glyph gets a small dot instead.',
        controls: DemoControls(
          children: [
            DemoControl.toggle(
              label: 'Details',
              value: _details,
              onChanged: (v) => setState(() => _details = v),
            ),
            DemoControl.toggle(
              label: 'Sources',
              value: _sources,
              onChanged: (v) => setState(() => _sources = v),
            ),
            DemoControl.toggle(
              label: 'Glyphs',
              value: _icons,
              onChanged: (v) => setState(() => _icons = v),
            ),
            DemoControl.choice<double>(
              label: 'Line gap',
              value: _connectorGap,
              values: const [0, 2, 4, 8],
              labelOf: (v) => '${v.toInt()}',
              onChanged: (v) => setState(() => _connectorGap = v),
            ),
            DemoControl.choice<double>(
              label: 'Line width',
              value: _connectorWidth,
              values: const [0, 1, 2],
              labelOf: (v) => '${v.toInt()}',
              onChanged: (v) => setState(() => _connectorWidth = v),
            ),
          ],
        ),
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: CoilThinkingSteps(
            label: const Text('Checked 3 sources'),
            expanded: _expanded,
            onChanged: (v) => setState(() => _expanded = v),
            style: CoilThinkingStepsStyle(
              connectorGap: _connectorGap,
              connectorWidth: _connectorWidth,
            ),
            steps: [
              for (final step in _research)
                CoilThinkingStep(
                  leading: _icons ? step.leading : null,
                  title: step.title,
                  detail: _details ? step.detail : null,
                  sources: _sources ? step.sources : const [],
                ),
            ],
          ),
        ),
      ),
      const DemoSection(
        title: 'Indicator',
        description:
            'Shown while the answer is still on its way. The word changes '
            'every 4 seconds, and the row stays as wide as the longest one.',
        child: DemoWrap(
          spacing: 32,
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            Labeled(
              'With a glyph',
              child: CoilThinkingIndicator(
                leading: CatalogIcon(Glyph.sparkles),
                words: [Text('Thinking'), Text('Searching'), Text('Reading')],
              ),
            ),
            Labeled(
              'Words only',
              child: CoilThinkingIndicator(
                words: [Text('Thinking'), Text('Writing')],
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
