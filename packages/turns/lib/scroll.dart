/// Scroll views for chat apps, built on Motor springs and Flutter slivers.
///
/// - [TurnScrollView] and [TurnScrollView.sectioned]: chat lists that open at
///   the bottom or any `initialItemId` in O(1), prepend history without visual
///   shift, pin active turns, and support sticky section headers.
/// - [CustomTurnScrollView] and [SliverTurnList]: mix chat lists with slivers
///   like `SliverAppBar` while keeping offscreen `scrollTo` and
///   `scrollToBottom`.
/// - [TurnSectionHeader]: reads sticky state and offsets from `context`.
/// - [TurnScrollController] and [TurnScrollFuture]: programmatic scrolling,
///   bottom state, visible items, and [TurnScrollFuture.ended].
/// - [TurnScrollNotification], [TurnScrollScope], [TurnScrollItem],
///   [SliverTurnStage], and [TurnAnchorConfig].
///
/// @docImport 'package:turns/scroll.dart';
library;

export 'src/scroll/custom_turn_scroll_view.dart';
export 'src/scroll/sliver_turn_list.dart';
export 'src/scroll/turn_scroll_controller.dart'
    hide TurnHold, TurnScrollDelegate;
export 'src/scroll/turn_scroll_motion.dart';
export 'src/scroll/turn_scroll_notification.dart';
export 'src/scroll/turn_scroll_view.dart';
export 'src/scroll/turn_section_header.dart' hide TurnSectionHeaderScope;
export 'src/scroll/turn_sliver.dart'
    hide
        RenderTurnItemExtentObserver,
        SliverTurnReserve,
        TurnItemExtentObserver,
        TurnListRegistration;
