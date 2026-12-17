/// Coil's foundation: tokens, theme, motion tokens, metrics, input modality,
/// and the adaptive and window scopes.
///
/// Contains values and context only; nothing here paints.
library;

export 'package:fixed_ticker/fixed_ticker.dart'
    show TickerRate, TickerRateScope;
export 'src/foundation/adaptive.dart';
export 'src/foundation/color_mix.dart';
export 'src/foundation/color_role.dart';
export 'src/foundation/colors.dart';
export 'src/foundation/focus_ring_theme.dart';
export 'src/foundation/haptics.dart';
export 'src/foundation/icons.dart';
export 'src/foundation/input_modality.dart';
export 'src/foundation/metrics.dart';
export 'src/foundation/motion.dart';
export 'src/foundation/option.dart' hide visibleLabelText;
export 'src/foundation/plasticity.dart';
export 'src/foundation/rubber_band.dart';
export 'src/foundation/shape.dart';
export 'src/foundation/style.dart';
export 'src/foundation/theme.dart';
export 'src/foundation/typography.dart';
export 'src/foundation/window_scope.dart' show CoilWindowScope;
