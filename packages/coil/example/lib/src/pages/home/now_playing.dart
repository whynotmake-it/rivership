part of 'tiles.dart';

const _coverSize = 48.0;
const _thumbnailSize = 44.0;
const _titleInset = _coverSize + 12;
const _rowInset = 8.0;

enum _Track {
  coastline('Coastline', 'Hannah Park', 214),
  paperPlanes('Paper Planes', 'The Lowlands', 187),
  goldenHour('Golden Hour', 'David Morales', 203),
  nightDrive('Night Drive', 'Claire Bennett', 231);

  const _Track(this.title, this.artist, this.seconds);

  final String title;
  final String artist;
  final int seconds;
}

String _time(num seconds) {
  final s = seconds.round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// A simulated player. The queue wraps, with the current track at its head.
class NowPlayingTile extends StatefulWidget {
  const NowPlayingTile({super.key});

  @override
  State<NowPlayingTile> createState() => _NowPlayingTileState();
}

class _NowPlayingTileState extends State<NowPlayingTile> {
  final _favorites = {_Track.coastline, _Track.paperPlanes};
  var _order = _Track.values;
  var _position = 72.0;
  var _shuffle = false;
  var _repeat = false;
  var _seeking = false;
  Timer? _timer;

  _Track get _track => _order.first;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _togglePlay() {
    setState(() {
      if (_timer != null) {
        _timer!.cancel();
        _timer = null;
        return;
      }
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_seeking) return;
        if (_position + 1 >= _track.seconds) {
          _skip(_repeat ? 0 : 1);
        } else {
          setState(() => _position++);
        }
      });
    });
  }

  void _skip(int by) {
    final start = by % _order.length;
    setState(() {
      _order = [..._order.skip(start), ..._order.take(start)];
      _position = 0;
    });
  }

  void _toggleShuffle() {
    setState(() {
      _shuffle = !_shuffle;
      if (_shuffle) {
        // Change the next song even in this very short sample queue.
        final rest = _order.skip(2).toList()..shuffle();
        _order = [_track, ...rest, _order[1]];
      } else {
        _order = [
          ..._Track.values.skip(_track.index),
          ..._Track.values.take(_track.index),
        ];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    final metrics = CoilTheme.metricsOf(context);
    final liked = _favorites.contains(_track);
    final upNext = _order.skip(1);
    final remaining = upNext.fold(0, (sum, song) => sum + song.seconds);
    final timeStyle = text.muted.caption.tabular;
    const horizontal = EdgeInsets.symmetric(horizontal: _rowInset);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            top: _rowInset,
            start: _rowInset,
          ),
          child: _TrackRow(
            track: _track,
            current: true,
            trailing: CoilButton.icon(
              variant: CoilButtonVariant.ghost,
              semanticLabel: liked
                  ? 'Remove from favorites'
                  : 'Add to favorites',
              icon: HeartGlyph(filled: liked),
              onPressed: () => setState(() {
                if (liked) {
                  _favorites.remove(_track);
                } else {
                  _favorites.add(_track);
                }
              }),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: horizontal,
          child: CoilSlider(
            variant: CoilSliderVariant.pill,
            valueDisplay: CoilSliderValueDisplay.tooltip,
            style: CoilSliderStyle(
              pillHeight: 6,
              knobSize: 14,
              knobBox: math.max(metrics.controlHeight, metrics.minHitTarget),
              knob: colors.foreground,
              pillFill: colors.foreground,
            ),
            value: _position,
            max: _track.seconds.toDouble(),
            semanticLabel: 'Seek',
            semanticFormatter: _time,
            valueBuilder: (_, value) => Text(_time(value)),
            onChangeStart: (_) => _seeking = true,
            onChanged: (value) => setState(() => _position = value),
            onChangeEnd: (_) => _seeking = false,
          ),
        ),
        Padding(
          padding: horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_time(_position), style: timeStyle),
              Text(_time(_track.seconds), style: timeStyle),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _transport(metrics),
        const SizedBox(height: 24),
        Padding(
          padding: horizontal,
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text('Up next', style: text.muted.caption),
                ),
              ),
              Text(_time(remaining), style: timeStyle),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _Queue(tracks: upNext, onSkip: _skip),
      ],
    );
  }

  Widget _transport(CoilMetrics metrics) {
    final playing = _timer != null;
    final shuffle = CoilButton.icon(
      variant: CoilButtonVariant.ghost,
      selected: _shuffle,
      semanticLabel: 'Shuffle',
      icon: const CatalogIcon(Glyph.shuffle),
      onPressed: _toggleShuffle,
    );
    final repeat = CoilButton.icon(
      variant: CoilButtonVariant.ghost,
      selected: _repeat,
      semanticLabel: 'Repeat track',
      icon: const CatalogIcon(
        Glyph(LucideIcons300.repeat, LucideIcons400.repeat),
      ),
      onPressed: () => setState(() => _repeat = !_repeat),
    );
    final previous = CoilButton.icon(
      variant: CoilButtonVariant.ghost,
      semanticLabel: 'Previous track',
      icon: const CatalogIcon(Glyph.skipBack),
      onPressed: () => _skip(-1),
    );
    final playSize = math.max<double>(44, metrics.controlHeight);
    final play = CoilButton.icon(
      style: CoilButtonStyle(minHeight: playSize, iconSize: 20),
      semanticLabel: playing ? 'Pause' : 'Play',
      icon: CatalogIcon(playing ? Glyph.pause : Glyph.play),
      onPressed: _togglePlay,
    );
    final next = CoilButton.icon(
      variant: CoilButtonVariant.ghost,
      semanticLabel: 'Next track',
      icon: const CatalogIcon(Glyph.skipForward),
      onPressed: () => _skip(1),
    );
    final buttonWidth = math.max(metrics.controlHeight, metrics.minHitTarget);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 4 * buttonWidth + playSize) {
          return Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [previous, play, next],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [shuffle, repeat],
              ),
            ],
          );
        }
        return Row(
          children: [
            shuffle,
            const Spacer(flex: 2),
            previous,
            const Spacer(),
            play,
            const Spacer(),
            next,
            const Spacer(flex: 2),
            repeat,
          ],
        );
      },
    );
  }
}

class _Queue extends StatelessWidget {
  const _Queue({required this.tracks, required this.onSkip});

  final Iterable<_Track> tracks;
  final ValueChanged<int> onSkip;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final timeStyle = CoilTheme.textOf(context).muted.caption.tabular;
    final radii = CoilTheme.radiiOf(context);
    final rowRadius = radii.concentric(
      radii.item,
      _rowInset,
      innerExtent: _thumbnailSize,
    );
    return CoilHoverHighlight(
      radius: rowRadius,
      child: Column(
        children: [
          for (final (i, track) in tracks.indexed)
            CoilHoverItem(
              child: Semantics(
                container: true,
                button: true,
                child: CoilInteraction(
                  onPressed: () => onSkip(i + 1),
                  builder: (context, states, child) => CoilFocusRing(
                    visible: states.contains(WidgetState.focused),
                    borderRadius: BorderRadius.circular(rowRadius),
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: states.contains(WidgetState.pressed)
                            ? colors.pressed
                            : null,
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(rowRadius),
                        ),
                      ),
                      child: child,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(_rowInset),
                    child: _TrackRow(
                      track: track,
                      trailing: Text(
                        _time(track.seconds),
                        style: timeStyle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.track,
    required this.trailing,
    this.current = false,
  });

  final _Track track;
  final Widget trailing;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final title = Text(
      track.title,
      style: current ? text.title : text.body,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    final artist = Text(
      track.artist,
      style: text.muted.caption,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    final size = current ? _coverSize : _thumbnailSize;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _titleInset,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SizedBox.square(
              dimension: size,
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(
                  CoilTheme.radiiOf(context).item,
                ),
                child: track == _Track.paperPlanes
                    ? const Image(
                        image: _photo,
                        fit: BoxFit.cover,
                        alignment: Alignment(0, -0.2),
                        excludeFromSemantics: true,
                      )
                    : CustomPaint(painter: _Landscape(track)),
              ),
            ),
          ),
        ),
        Expanded(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: size),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // At large type, give the song the whole line and put its
                // time beside the artist, still on the same trailing edge.
                final scaler = MediaQuery.textScalerOf(context);
                final narrow =
                    constraints.maxWidth <
                    9 * scaler.scale(text.body.fontSize!);
                if (!current && narrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      title,
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          Expanded(child: artist),
                          trailing,
                        ],
                      ),
                    ],
                  );
                }
                return Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [title, artist],
                      ),
                    ),
                    trailing,
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Three miniature sleeve illustrations on the same 48-unit canvas.
class _Landscape extends CustomPainter {
  const _Landscape(this.track);

  final _Track track;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    void sky(Color color) => canvas.drawColor(color, BlendMode.srcOver);
    void land(Color color, Path path) => canvas.drawPath(
      path
        ..lineTo(48, 48)
        ..lineTo(0, 48)
        ..close(),
      paint..color = color,
    );

    canvas
      ..save()
      ..scale(size.width / _coverSize);
    switch (track) {
      case _Track.coastline:
        sky(const Color(0xFFBDD7D3));
        land(
          const Color(0xFF608E89),
          Path()
            ..moveTo(0, 14)
            ..quadraticBezierTo(20, 23, 48, 13),
        );
        land(
          const Color(0xFF346768),
          Path()
            ..moveTo(0, 24)
            ..quadraticBezierTo(30, 41, 48, 20),
        );
        land(
          const Color(0xFFF2EAD1),
          Path()
            ..moveTo(0, 48)
            ..quadraticBezierTo(24, 29, 48, 34),
        );
      case _Track.goldenHour:
        sky(const Color(0xFFD9AD67));
        canvas.drawCircle(
          const Offset(24, 26),
          17,
          paint..color = const Color(0xFFFFDF96),
        );
        land(
          const Color(0xFFA66131),
          Path()
            ..moveTo(0, 26)
            ..lineTo(48, 35),
        );
        land(
          const Color(0xFF713F25),
          Path()
            ..moveTo(0, 43)
            ..lineTo(48, 22),
        );
      case _Track.nightDrive:
        sky(const Color(0xFF202440));
        canvas.drawCircle(
          const Offset(14, 12),
          4,
          paint..color = const Color(0xFFE6D3FB),
        );
        land(
          const Color(0xFF66679C),
          Path()
            ..moveTo(0, 22)
            ..lineTo(13, 28)
            ..lineTo(24, 19)
            ..lineTo(48, 30),
        );
        land(
          const Color(0xFF393860),
          Path()
            ..moveTo(0, 32)
            ..lineTo(48, 19),
        );
        canvas.drawPath(
          Path()
            ..moveTo(0, 46)
            ..lineTo(34, 26)
            ..lineTo(10, 46)
            ..close(),
          paint..color = const Color(0xFFFFAB8B),
        );
      case _Track.paperPlanes:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Landscape oldDelegate) => oldDelegate.track != track;
}
