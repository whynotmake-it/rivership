/// Coil's primitives: behavior and geometry shared by two or more components.
///
/// This is the contract ejected components build on.
library;

export 'src/primitives/action_bar.dart';
export 'src/primitives/action_list.dart';
export 'src/primitives/active_item.dart';
export 'src/primitives/adaptive_popup.dart';
export 'src/primitives/anchor.dart';
export 'src/primitives/card_stack.dart' hide RenderCoilCardStack;
export 'src/primitives/choice_group.dart';
export 'src/primitives/choice_item.dart';
export 'src/primitives/choice_row.dart';
export 'src/primitives/collapsible.dart';
export 'src/primitives/context_trigger.dart';
export 'src/primitives/copy_feedback.dart';
export 'src/primitives/disclosure_trigger.dart';
export 'src/primitives/drawer.dart';
export 'src/primitives/drawn_glyph.dart';
export 'src/primitives/eased_gradient.dart' show coilEasedGradient;
export 'src/primitives/edge_fade.dart';
export 'src/primitives/field_scope.dart';
export 'src/primitives/focus_ring.dart';
export 'src/primitives/focus_within.dart' hide CoilFocusAlwaysVisible;
export 'src/primitives/folding_row.dart';
export 'src/primitives/hover.dart' hide CoilHoverItemHost, CoilHoverSuspend;
export 'src/primitives/icon_presence.dart';
export 'src/primitives/input_slot.dart';
export 'src/primitives/intents.dart';
export 'src/primitives/interaction.dart';
export 'src/primitives/layer.dart';
export 'src/primitives/line_box.dart';
export 'src/primitives/modal.dart';
export 'src/primitives/motion_layer.dart'
    hide
        CoilLayerPainter,
        CoilPainterContribution,
        CoilPainterLayer,
        RenderCoilLayerContribution,
        RenderCoilMotionLayer;
export 'src/primitives/popover_surface.dart';
export 'src/primitives/popup_controller.dart';
export 'src/primitives/presence.dart';
export 'src/primitives/present_slot.dart';
export 'src/primitives/roving_focus.dart';
export 'src/primitives/screen_radius.dart';
export 'src/primitives/scroll_spring.dart';
export 'src/primitives/scrollbar.dart';
export 'src/primitives/scrub.dart';
export 'src/primitives/selection_blocks.dart'
    hide CoilSelectionPainter, CoilSelectionRun, CoilSelectionRuns;
export 'src/primitives/sheet.dart';
export 'src/primitives/shimmer.dart';
export 'src/primitives/size_switcher.dart';
export 'src/primitives/surface.dart';
export 'src/primitives/text_field_core.dart';
export 'src/primitives/tooltip_anchor.dart';
export 'src/primitives/typeahead.dart';
