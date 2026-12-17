import 'package:coil/coil.dart';
import 'package:coil_example/src/shell/contained_light.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// Light, dark, or whatever the platform says.
enum CatalogThemeMode { system, light, dark }

/// The size tier: latched from the platform, or pinned.
enum CatalogTier {
  auto('Auto', null),
  pointer('Pointer', CoilTier.pointer),
  touch('Touch', CoilTier.touch);

  const CatalogTier(this.label, this.tier);

  final String label;

  /// The pinned tier, or null to latch it from the platform.
  final CoilTier? tier;
}

/// Where the catalog renders: full window on the pointer tier, or inside a
/// device frame on the touch tier.
enum CatalogViewport {
  desktop('Desktop'),
  mobile('Mobile');

  const CatalogViewport(this.label);

  final String label;
}

/// What sits in the top of a device's screen.
enum CatalogCutout {
  /// No cutout: the camera is in the bezel.
  none,

  /// A pill under the top edge, as on recent iPhones.
  island,

  /// A round camera hole under the top edge, as on most Android phones.
  punchHole,
}

/// The devices the mobile viewport frames. The catalog paints the frames
/// itself (see `PhoneFrame`); these are the numbers it needs, in logical
/// pixels, portrait.
enum CatalogDevice {
  iPhone(
    label: 'iPhone 16 Pro',
    platform: TargetPlatform.iOS,
    screenSize: Size(402, 874),
    safeArea: EdgeInsets.only(top: 62, bottom: 34),
    landscapeSafeArea: EdgeInsets.only(left: 62, right: 62, bottom: 21),
    screenRadius: 55,
    bezel: 12,
    cutout: CatalogCutout.island,
  ),
  pixel(
    label: 'Pixel 9',
    platform: TargetPlatform.android,
    screenSize: Size(411, 923),
    safeArea: EdgeInsets.only(top: 52, bottom: 24),
    landscapeSafeArea: EdgeInsets.only(left: 52, top: 24, bottom: 24),
    screenRadius: 44,
    bezel: 11,
    cutout: CatalogCutout.punchHole,
  ),
  iPad(
    label: 'iPad Air',
    platform: TargetPlatform.iOS,
    screenSize: Size(820, 1180),
    safeArea: EdgeInsets.only(top: 24, bottom: 20),
    landscapeSafeArea: EdgeInsets.only(top: 24, bottom: 20),
    screenRadius: 18,
    bezel: 20,
    cutout: CatalogCutout.none,
  );

  const CatalogDevice({
    required this.label,
    required this.platform,
    required this.screenSize,
    required this.safeArea,
    required this.landscapeSafeArea,
    required this.screenRadius,
    required this.bezel,
    required this.cutout,
  });

  final String label;

  /// The platform whose conventions the framed catalog follows.
  final TargetPlatform platform;

  /// The screen in portrait.
  final Size screenSize;

  /// The screen's safe areas in portrait and in landscape (the device
  /// turned a quarter counterclockwise, its top to the left).
  final EdgeInsets safeArea;
  final EdgeInsets landscapeSafeArea;

  /// The screen's corner radius.
  final double screenRadius;

  /// The body's width around the screen.
  final double bezel;

  final CatalogCutout cutout;

  /// Whether this is a phone, as opposed to a tablet.
  bool get isPhone => this != iPad;

  /// The screen in [orientation].
  Size screenSizeIn(Orientation orientation) =>
      orientation == Orientation.portrait ? screenSize : screenSize.flipped;

  /// The safe areas in [orientation].
  EdgeInsets safeAreaIn(Orientation orientation) =>
      orientation == Orientation.portrait ? safeArea : landscapeSafeArea;
}

/// The text scale: the platform's, or a fixed factor.
enum CatalogTextScale {
  system('System', null),
  x1('100%', 1),
  x1_5('150%', 1.5),
  x2('200%', 2);

  const CatalogTextScale(this.label, this.factor);

  final String label;

  /// The factor, or null to follow the platform.
  final double? factor;
}

/// The bundled fonts and the platform's UI and monospace fonts.
enum CatalogFont {
  allo('Allo'),
  inter('Inter'),
  jetBrainsMono('JetBrains Mono'),
  system('System'),
  monospace('Monospace');

  const CatalogFont(this.label);

  final String label;
}

/// The brand color, the one accent coil uses (switch track, focus ring,
/// text selection, the brand badge). Yellow and navy are the hard cases: a
/// light brand that needs a dark label, and a deep one that has to lift in
/// dark.
enum CatalogBrand {
  blue('Blue', Color(0xFF6B97FF)),
  violet('Violet', Color(0xFF8B5CF6)),
  teal('Teal', Color(0xFF14B8A6)),
  orange('Orange', Color(0xFFF97316)),
  pink('Pink', Color(0xFFEC4899)),
  amber('Amber', Color(0xFFF59E0B)),
  green('Green', Color(0xFF16A34A)),
  yellow('Yellow', Color(0xFFFACC15)),
  navy('Navy', Color(0xFF1E3A8A)),
  pine('Pine', Color(0xFF006849)),
  berry('Berry', Color(0xFFC51C68)),
  graphite('Graphite', Color(0xFF71717A));

  const CatalogBrand(this.label, this.color);

  final String label;
  final Color color;
}

/// The corner shape family: one of coil's three, or a custom item radius.
enum CatalogShape {
  rounded('Rounded'),
  pill('Pill'),
  sharp('Sharp'),
  custom('Custom');

  const CatalogShape(this.label);

  final String label;
}

/// The spacing of every control.
enum CatalogSpacing {
  compact('Compact'),
  standard('Standard'),
  roomy('Roomy');

  const CatalogSpacing(this.label);

  final String label;

  /// The metrics table for this spacing.
  CoilMetricsTable get metrics {
    const table = CoilMetricsTable();
    if (this == standard) return table;
    final shift = this == roomy ? _roomy : _tight;
    return table.copyWith(
      pointer: shift(table.pointer),
      pointerCompact: shift(table.pointerCompact),
      touch: shift(table.touch),
      touchCompact: shift(table.touchCompact),
    );
  }

  /// 4 px shorter controls with 2 px less padding, the mirror of [_roomy].
  static CoilMetrics _tight(CoilMetrics m) => m.copyWith(
    controlHeight: m.controlHeight - 4,
    controlPaddingX: m.controlPaddingX - 2,
    itemPaddingX: m.itemPaddingX - 2,
    buttonPaddingX: m.buttonPaddingX - 2,
    buttonIconPaddingX: m.buttonIconPaddingX - 2,
    gap: m.gap - 1,
    buttonGap: m.buttonGap - 1,
  );

  /// 4 px taller controls with 4 px more padding. The item padding grows
  /// with the control padding, so popup rows still line up with their
  /// trigger (DESIGN.md §4.2's alignment rule).
  static CoilMetrics _roomy(CoilMetrics m) => m.copyWith(
    controlHeight: m.controlHeight + 4,
    controlPaddingX: m.controlPaddingX + 4,
    itemPaddingX: m.itemPaddingX + 4,
    buttonPaddingX: m.buttonPaddingX + 4,
    buttonIconPaddingX: m.buttonIconPaddingX + 4,
    gap: m.gap + 2,
    buttonGap: m.buttonGap + 2,
  );
}

/// The feel of every spring.
enum CatalogMotion {
  snappy('Snappy'),
  relaxed('Relaxed'),
  bouncy('Bouncy');

  const CatalogMotion(this.label);

  final String label;

  /// The motion tokens for this feel.
  CoilMotion get motion => switch (this) {
    snappy => const CoilMotion(),
    relaxed => const CoilMotion(
      quick: CupertinoMotion(duration: Duration(milliseconds: 100)),
      quickExit: CupertinoMotion(duration: Duration(milliseconds: 80)),
      standard: CupertinoMotion(duration: Duration(milliseconds: 180)),
      standardExit: CupertinoMotion(duration: Duration(milliseconds: 140)),
      gentle: CupertinoMotion(
        duration: Duration(milliseconds: 340),
        bounce: 0.1,
      ),
      gentleExit: CupertinoMotion(duration: Duration(milliseconds: 260)),
    ),
    bouncy => const CoilMotion(
      quick: CupertinoMotion(
        duration: Duration(milliseconds: 160),
        bounce: 0.2,
      ),
      standard: CupertinoMotion(
        duration: Duration(milliseconds: 300),
        bounce: 0.3,
      ),
      gentle: CupertinoMotion(
        duration: Duration(milliseconds: 450),
        bounce: 0.3,
      ),
    ),
  };
}

/// Recipes use only settings you can adjust in the catalog. In particular,
/// a preset never pins the brightness, tier or accessibility preferences.
enum CatalogPreset {
  coil('Coil'),

  /// An instrument panel: fixed-width readings, inverse keys and signal orange.
  relay(
    'Relay',
    brand: CatalogBrand.orange,
    selection: CoilSelection.inverse,
    neutralHue: 250,
    neutralChroma: 0.035,
    font: CatalogFont.jetBrainsMono,
    shape: CatalogShape.sharp,
    spacing: CatalogSpacing.compact,
    plasticity: 0.5,
  ),

  /// A reading room: warm paper, green ink and generous margins.
  folio(
    'Folio',
    brand: CatalogBrand.pine,
    selection: CoilSelection.brand,
    neutralHue: 85,
    neutralChroma: 0.032,
    font: CatalogFont.inter,
    openFigures: true,
    shape: CatalogShape.custom,
    radius: 4,
    spacing: CatalogSpacing.roomy,
    motion: CatalogMotion.relaxed,
  ),

  /// Toy-like keys, down to the letterforms and the rebound on release.
  pop(
    'Pop',
    brand: CatalogBrand.berry,
    selection: CoilSelection.brandSolid,
    neutralHue: 325,
    neutralChroma: 0.04,
    roundness: 100,
    singleStoryA: true,
    shape: CatalogShape.pill,
    plasticity: 1,
    motion: CatalogMotion.bouncy,
  );

  const CatalogPreset(
    this.label, {
    this.brand = CatalogBrand.blue,
    this.selection = CoilSelection.neutral,
    this.neutralHue = 0,
    this.neutralChroma = 0,
    this.font = CatalogFont.allo,
    this.roundness = 50,
    this.singleStoryA = false,
    this.openFigures = false,
    this.shape = CatalogShape.rounded,
    this.radius = 8,
    this.plasticity = 0,
    this.spacing = CatalogSpacing.standard,
    this.motion = CatalogMotion.snappy,
  });

  final String label;
  final CatalogBrand brand;
  final CoilSelection selection;
  final double neutralHue;
  final double neutralChroma;

  final CatalogFont font;
  final double roundness;
  final bool singleStoryA;
  final bool openFigures;
  final CatalogShape shape;
  final double radius;
  final double plasticity;
  final CatalogSpacing spacing;
  final CatalogMotion motion;

  /// Cache each side of the comparison as it's shown, so dragging a slider
  /// doesn't regenerate the whole gallery.
  static final _previewCache =
      <(CatalogPreset, Brightness, bool), CoilThemeData>{};

  CoilThemeData preview(Brightness brightness, {bool tintedStates = false}) =>
      _previewCache.putIfAbsent((this, brightness, tintedStates), () {
        final settings = CatalogSettings()
          ..preset = this
          ..tintedStates = tintedStates;
        return settings.theme(brightness);
      });
}

/// The rate every animation ticks at, through Motor's `TickerRateScope`:
/// the display's own refresh rate, or a fixed one.
enum CatalogFrameRate {
  device('Display rate', null),
  fps60('60 fps', 60),
  fps30('30 fps', 30),
  fps15('15 fps', 15);

  const CatalogFrameRate(this.label, this.fps);

  final String label;

  /// The fixed rate, or null for every display frame.
  final double? fps;

  TickerRate get rate {
    final fps = this.fps;
    return fps == null ? const TickerRate.vsync() : TickerRate.fps(fps);
  }
}

/// Whether the Motor devtools overlay is shown. It starts off. The preview
/// settings turn it on, and the apps that mount the catalog show the overlay
/// while this is true.
final ValueNotifier<bool> coilDevtoolsVisible = ValueNotifier(false);

/// The catalog's preview controls. Each one maps onto a real platform input
/// (MediaQuery, Directionality, the theme, the adaptive scope), so a
/// component sees exactly what it would see on a device set up that way.
class CatalogSettings extends ChangeNotifier {
  CatalogSettings({this.slowMoFactor = 5});

  /// How much slower everything runs while [slowMo] is on.
  final double slowMoFactor;

  CatalogThemeMode get themeMode => _themeMode;
  CatalogThemeMode _themeMode = CatalogThemeMode.system;
  set themeMode(CatalogThemeMode value) => _set(() => _themeMode = value);

  CatalogTier get tier => _tier;
  CatalogTier _tier = CatalogTier.auto;
  set tier(CatalogTier value) => _set(() => _tier = value);

  /// Full window on the pointer tier, or inside a device frame on the touch
  /// tier. [tier] pins the full-window tier instead. A narrow window
  /// ignores the viewport and shows the catalog full screen on the touch
  /// tier, as on a phone.
  CatalogViewport get viewport => _viewport;
  CatalogViewport _viewport = CatalogViewport.desktop;
  set viewport(CatalogViewport value) => _set(() => _viewport = value);

  /// The device the mobile viewport frames.
  CatalogDevice get device => _device;
  CatalogDevice _device = CatalogDevice.iPhone;
  set device(CatalogDevice value) => _set(() => _device = value);

  /// The framed device's orientation.
  Orientation get orientation => _orientation;
  Orientation _orientation = Orientation.portrait;
  set orientation(Orientation value) => _set(() => _orientation = value);

  CatalogTextScale get textScale => _textScale;
  CatalogTextScale _textScale = CatalogTextScale.system;
  set textScale(CatalogTextScale value) => _set(() => _textScale = value);

  bool get rtl => _rtl;
  bool _rtl = false;
  set rtl(bool value) => _set(() => _rtl = value);

  /// Forces high contrast on. Off follows the platform.
  bool get highContrast => _highContrast;
  bool _highContrast = false;
  set highContrast(bool value) => _set(() => _highContrast = value);

  /// Forces reduced motion on. Off follows the platform.
  bool get reducedMotion => _reducedMotion;
  bool _reducedMotion = false;
  set reducedMotion(bool value) => _set(() => _reducedMotion = value);

  /// The rate coil's springs tick at.
  CatalogFrameRate get frameRate => _frameRate;
  CatalogFrameRate _frameRate = CatalogFrameRate.device;
  set frameRate(CatalogFrameRate value) => _set(() => _frameRate = value);

  /// Slows every animation down by [slowMoFactor], through Flutter's own
  /// [timeDilation], so Motor springs keep their shape, just stretched.
  bool get slowMo => _slowMo;
  bool _slowMo = false;
  set slowMo(bool value) {
    _set(() => _slowMo = value);
    timeDilation = value ? slowMoFactor : 1;
  }

  /// The font.
  CatalogFont get font => _font;
  CatalogFont _font = CatalogFont.allo;
  set font(CatalogFont value) => _set(() => _font = value);

  /// Allo's roundness, its `ROND` axis: 0 sharp, 50 friendly, 100 round.
  double get roundness => _roundness;
  double _roundness = 50;
  set roundness(double value) => _set(() => _roundness = value);

  /// Allo's single-story a (`ss01`).
  bool get singleStoryA => _singleStoryA;
  bool _singleStoryA = false;
  set singleStoryA(bool value) => _set(() => _singleStoryA = value);

  /// Letters and figures that can't be mistaken for each other (`ss02`):
  /// a serifed I, a tailed l, a footed 1 and a slashed zero in Allo.
  bool get disambiguate => _disambiguate;
  bool _disambiguate = false;
  set disambiguate(bool value) => _set(() => _disambiguate = value);

  /// Open forms of 4, 6 and 9.
  bool get openFigures => _openFigures;
  bool _openFigures = false;
  set openFigures(bool value) => _set(() => _openFigures = value);

  /// Whether the optical size follows the font size. Off pins Allo and
  /// Inter to their text cut (14) at every size.
  bool get opticalSizing => _opticalSizing;
  bool _opticalSizing = true;
  set opticalSizing(bool value) => _set(() => _opticalSizing = value);

  /// The typography these settings describe on [platform].
  CoilTypography typography(TargetPlatform platform) {
    final opticalSize = opticalSizing ? null : 14.0;
    return switch (font) {
      CatalogFont.allo => CoilTypography.allo(
        roundness: roundness,
        opticalSize: opticalSize,
        singleStoryA: singleStoryA,
        disambiguate: disambiguate,
        openFigures: openFigures,
      ),
      CatalogFont.inter => CoilTypography.inter(
        opticalSize: opticalSize,
        disambiguate: disambiguate,
        openFigures: openFigures,
      ),
      CatalogFont.jetBrainsMono => CoilTypography.from(
        TextStyle(fontFamily: CatalogFont.jetBrainsMono.label),
      ),
      CatalogFont.system => CoilTypography.platform,
      CatalogFont.monospace => CoilTypography.from(
        TextStyle(
          fontFamily: switch (platform) {
            TargetPlatform.iOS || TargetPlatform.macOS => 'Menlo',
            TargetPlatform.windows => 'Consolas',
            TargetPlatform.linux => 'DejaVu Sans Mono',
            TargetPlatform.android || TargetPlatform.fuchsia => 'monospace',
          },
        ),
      ),
    };
  }

  /// The theme preset last picked. Picking one sets the knobs below to its
  /// values, which stay adjustable afterwards.
  CatalogPreset get preset => _preset;
  CatalogPreset _preset = CatalogPreset.coil;
  set preset(CatalogPreset value) => _set(() {
    _preset = value;
    _brand = value.brand;
    _brandFill = CoilBrandFill.accessible;
    _selection = value.selection;
    _neutralHue = value.neutralHue;
    _neutralChroma = value.neutralChroma;
    _font = value.font;
    _roundness = value.roundness;
    _singleStoryA = value.singleStoryA;
    _openFigures = value.openFigures;
    _disambiguate = false;
    _opticalSizing = true;
    _shape = value.shape;
    _customRadius = value.radius;
    _plasticity = value.plasticity;
    _spacing = value.spacing;
    _motion = value.motion;
  });

  /// An edited recipe can be picked again to restore its defaults.
  bool get presetModified =>
      brand != preset.brand ||
      brandFill != CoilBrandFill.accessible ||
      selection != preset.selection ||
      neutralHue != preset.neutralHue ||
      neutralChroma != preset.neutralChroma ||
      font != preset.font ||
      roundness != preset.roundness ||
      singleStoryA != preset.singleStoryA ||
      openFigures != preset.openFigures ||
      disambiguate ||
      !opticalSizing ||
      shape != preset.shape ||
      (shape == CatalogShape.custom && customRadius != preset.radius) ||
      plasticity != preset.plasticity ||
      spacing != preset.spacing ||
      motion != preset.motion;

  /// The brand color.
  CatalogBrand get brand => _brand;
  CatalogBrand _brand = CatalogBrand.blue;
  set brand(CatalogBrand value) => _set(() => _brand = value);

  /// How fills that carry text on the brand derive from it.
  CoilBrandFill get brandFill => _brandFill;
  CoilBrandFill _brandFill = CoilBrandFill.accessible;
  set brandFill(CoilBrandFill value) => _set(() => _brandFill = value);

  /// How the current item is marked.
  CoilSelection get selection => _selection;
  CoilSelection _selection = CoilSelection.neutral;
  set selection(CoilSelection value) => _set(() => _selection = value);

  /// The neutral tone's Oklch hue, in degrees.
  double get neutralHue => _neutralHue;
  double _neutralHue = 0;
  set neutralHue(double value) => _set(() => _neutralHue = value);

  /// The neutral tone's Oklch chroma: 0 is pure grey.
  double get neutralChroma => _neutralChroma;
  double _neutralChroma = 0;
  set neutralChroma(double value) => _set(() => _neutralChroma = value);

  /// Preview neutral-tinted washes across presets without editing the recipe.
  bool get tintedStates => _tintedStates ?? false;
  bool? _tintedStates;
  set tintedStates(bool value) => _set(() => _tintedStates = value);

  /// The corner shape family.
  CatalogShape get shape => _shape;
  CatalogShape _shape = CatalogShape.rounded;
  set shape(CatalogShape value) => _set(() => _shape = value);

  /// How lit the controls you press are: `CoilPlasticity.amount`, 0 (off)
  /// to 1.
  double get plasticity => _plasticity;
  double _plasticity = 0;
  set plasticity(double value) => _set(() => _plasticity = value);

  /// Compare the rim treatment without changing the preset or its strength.
  bool get containedLight => _containedLight ?? false;
  bool? _containedLight;
  set containedLight(bool value) => _set(() => _containedLight = value);

  CatalogPlasticity lighting(double amount) => CatalogPlasticity(
    amount: amount,
    containedLight: containedLight,
  );

  /// The pointer-tier item radius while [shape] is [CatalogShape.custom].
  double get customRadius => _customRadius;
  double _customRadius = 8;
  set customRadius(double value) => _set(() => _customRadius = value);

  CatalogSpacing get spacing => _spacing;
  CatalogSpacing _spacing = CatalogSpacing.standard;
  set spacing(CatalogSpacing value) => _set(() => _spacing = value);

  CatalogMotion get motion => _motion;
  CatalogMotion _motion = CatalogMotion.snappy;
  set motion(CatalogMotion value) => _set(() => _motion = value);

  /// A 2 px focus ring instead of 1 px. High contrast always uses 2.
  bool get boldFocusRing => _boldFocusRing;
  bool _boldFocusRing = false;
  set boldFocusRing(bool value) => _set(() => _boldFocusRing = value);

  /// The pointing hand over every control, as on the web. Off shows the
  /// arrow, the desktop convention; links point either way.
  bool get pointingCursor => _pointingCursor;
  bool _pointingCursor = false;
  set pointingCursor(bool value) => _set(() => _pointingCursor = value);

  /// Turns coil's haptics off. On follows the platform's conventions.
  bool get hapticsOff => _hapticsOff;
  bool _hapticsOff = false;
  set hapticsOff(bool value) => _set(() => _hapticsOff = value);

  /// The coil theme these settings describe for [brightness], built through
  /// the public theme API exactly as an app would build its own.
  CoilThemeData theme(Brightness brightness, {TargetPlatform? platform}) {
    final base = brightness == Brightness.dark
        ? CoilThemeData.dark
        : CoilThemeData.light;
    return base.copyWith(
      colors: _colors(brightness),
      typography: typography(platform ?? defaultTargetPlatform),
      shape: _coilShape,
      plasticity: lighting(plasticity),
      metrics: spacing.metrics,
      motion: motion.motion,
      focusRing: CoilFocusRingTheme(width: boldFocusRing ? 2 : 1),
      haptics: hapticsOff ? CoilHaptics.none : null,
      controlCursor: pointingCursor
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
    );
  }

  CoilColors _colors(Brightness brightness) {
    final colors = CoilColors.fromSeed(
      brightness: brightness,
      brand: brand.color,
      brandFill: brandFill,
      selection: selection,
      neutralHue: neutralHue,
      neutralChroma: neutralChroma,
    );
    if (!tintedStates || neutralChroma <= 0) return colors;

    // Pure black and white can't carry a hue. Tint the result of the wash
    // on the page instead, keeping its lightness. Hover adds less tint than
    // press; cap heavier secondary fills so they don't read as an accent.
    final page = colors.background;
    final pageChroma = CoilColorMix.toOklch(page).c;
    const hoverStrength = 0.51;
    Color tint(Color wash, {double strength = 0.6}) {
      final depth = (wash.a / colors.pressed.a).clamp(0.0, 1.0);
      final amount = neutralChroma * depth;
      final target = CoilColorMix.oklch(
        CoilColorMix.toOklch(Color.alphaBlend(wash, page)).l,
        pageChroma + strength * amount,
        neutralHue,
      );
      // Allow two extra opacity points per .01 tint for the colored ink.
      // Reverse the alpha blend so raised surfaces still show through.
      final alpha = (wash.a + 2 * amount).clamp(0.0, 1.0);
      return Color.lerp(page, target, 1 / alpha)!.withValues(alpha: alpha);
    }

    // copyWith also re-derives neutral selection and the gray-brand fallback.
    final secondary = colors.secondary;
    return colors.copyWith(
      hover: tint(colors.hover, strength: hoverStrength),
      pressed: tint(colors.pressed),
      secondary: secondary.copyWith(
        fill: tint(secondary.fill),
        hover: tint(secondary.hover, strength: hoverStrength),
        pressed: tint(secondary.pressed),
      ),
    );
  }

  CoilShape get _coilShape => switch (shape) {
    CatalogShape.rounded => CoilShape.rounded,
    CatalogShape.pill => CoilShape.pill,
    CatalogShape.sharp => CoilShape.sharp,
    CatalogShape.custom => customShape(customRadius),
  };

  /// A shape family from one pointer item radius, nested the way coil's
  /// own families are (DESIGN.md §5): touch items 2 px rounder, containers
  /// one popup inset larger than their items, focus rings 2 px outside.
  static CoilShape customShape(double item) => CoilShape(
    pointer: CoilRadii(
      item: item,
      container: item + CoilMetrics.pointer.popupInset,
      focusRing: item + 2,
    ),
    touch: CoilRadii(
      item: item + 2,
      container: item + 2 + CoilMetrics.touch.popupInset,
      focusRing: item + 4,
    ),
  );

  void _set(VoidCallback change) {
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    if (_slowMo) timeDilation = 1;
    super.dispose();
  }
}

/// Provides [CatalogSettings] to the catalog.
class CatalogSettingsScope extends InheritedNotifier<CatalogSettings> {
  const CatalogSettingsScope({
    required CatalogSettings settings,
    required super.child,
    super.key,
  }) : super(notifier: settings);

  static CatalogSettings of(BuildContext context) => maybeOf(context)!;

  static CatalogSettings? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CatalogSettingsScope>()
      ?.notifier;
}

/// Applies the [CatalogSettings] above [child]: the platform inputs through
/// [MediaQuery] and [Directionality], the theme through [CoilTheme] (see
/// [CatalogSettings.theme]), the tier
/// through [CoilAdaptiveScope], and the page background.
class CatalogEnvironment extends StatelessWidget {
  const CatalogEnvironment({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final settings = CatalogSettingsScope.of(context);
    final media = MediaQuery.of(context);
    final brightness = switch (settings.themeMode) {
      CatalogThemeMode.system => media.platformBrightness,
      CatalogThemeMode.light => Brightness.light,
      CatalogThemeMode.dark => Brightness.dark,
    };
    final textScale = settings.textScale.factor;
    return MediaQuery(
      data: media.copyWith(
        platformBrightness: brightness,
        textScaler: textScale == null
            ? media.textScaler
            : TextScaler.linear(textScale),
        highContrast: media.highContrast || settings.highContrast,
        disableAnimations: media.disableAnimations || settings.reducedMotion,
      ),
      child: Directionality(
        textDirection: settings.rtl ? TextDirection.rtl : TextDirection.ltr,
        child: TickerRateScope(
          rate: settings.frameRate.rate,
          child: CoilTheme(
            data: settings.theme(brightness),
            child: CoilAdaptiveScope(
              tier: settings.tier.tier,
              child: Builder(
                builder: (context) => ColoredBox(
                  color: CoilTheme.of(context).colors.background,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
