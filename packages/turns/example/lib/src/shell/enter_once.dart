import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';

/// Decides once, when a chat message first mounts, whether it animates in,
/// and keeps that choice for as long as it stays mounted.
///
/// A lazy list builds a message again after it scrolls far away and back.
/// Rebuilt with [fresh] still true, it would play its entrance again,
/// growing from nothing and pushing everything under it. Switched to no
/// entrance while mounted, [CoilChatMessage] changes its tree and remounts
/// what is inside, a streaming reply among it. So the choice is made in
/// [State.initState]: pass [fresh] only for a message that was just sent,
/// and stop passing it once it has been built.
class EnterOnce extends StatefulWidget {
  const EnterOnce({required this.fresh, required this.builder, super.key});

  /// Whether the message was just sent, and so animates in.
  final bool fresh;

  /// Builds the message with the entrance chosen when it mounted.
  final Widget Function(BuildContext context, CoilChatMessageEntrance entrance)
  builder;

  @override
  State<EnterOnce> createState() => _EnterOnceState();
}

class _EnterOnceState extends State<EnterOnce> {
  late final _entrance = widget.fresh
      ? CoilChatMessageEntrance.animated
      : CoilChatMessageEntrance.none;

  @override
  Widget build(BuildContext context) => widget.builder(context, _entrance);
}
