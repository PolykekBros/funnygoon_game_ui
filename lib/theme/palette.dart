import 'package:material_ui/material_ui.dart';

/// New Year night palette: dark winter sky, Santa red, fir green, gold lights.
/// See docs/theme.md.
abstract final class AppPalette {
  static const night = Color(0xFF0B0F1A);
  static const nightSurface = Color(0xFF141A2A);
  static const nightOutline = Color(0xFF2A3350);
  static const santaRed = Color(0xFFE53935);
  static const santaRedDeep = Color(0xFFB71C1C);
  static const firGreen = Color(0xFF2E7D32);
  static const firGreenBright = Color(0xFF66BB6A);
  static const gold = Color(0xFFFFC94D);
  static const snow = Color(0xFFF4F7FB);
  static const snowMuted = Color(0xFFAAB4C8);
  static const iceBlue = Color(0xFF7EC8E3);
  static const garlandPink = Color(0xFFFF6FA5);
  static const danger = Color(0xFFFF5252);
}

/// Extra festive tokens not covered by [ColorScheme].
@immutable
class FestiveColors extends ThemeExtension<FestiveColors> {
  const FestiveColors({
    required this.gold,
    required this.iceBlue,
    required this.garlandPink,
    required this.snowMuted,
    required this.nightOutline,
    required this.firGreenBright,
    required this.santaRedDeep,
  });

  final Color gold;
  final Color iceBlue;
  final Color garlandPink;
  final Color snowMuted;
  final Color nightOutline;
  final Color firGreenBright;
  final Color santaRedDeep;

  static const standard = FestiveColors(
    gold: AppPalette.gold,
    iceBlue: AppPalette.iceBlue,
    garlandPink: AppPalette.garlandPink,
    snowMuted: AppPalette.snowMuted,
    nightOutline: AppPalette.nightOutline,
    firGreenBright: AppPalette.firGreenBright,
    santaRedDeep: AppPalette.santaRedDeep,
  );

  /// Garland bulb cycle used by decorations.
  List<Color> get garlandBulbs =>
      [AppPalette.santaRed, gold, firGreenBright, iceBlue, garlandPink];

  @override
  FestiveColors copyWith({
    Color? gold,
    Color? iceBlue,
    Color? garlandPink,
    Color? snowMuted,
    Color? nightOutline,
    Color? firGreenBright,
    Color? santaRedDeep,
  }) {
    return FestiveColors(
      gold: gold ?? this.gold,
      iceBlue: iceBlue ?? this.iceBlue,
      garlandPink: garlandPink ?? this.garlandPink,
      snowMuted: snowMuted ?? this.snowMuted,
      nightOutline: nightOutline ?? this.nightOutline,
      firGreenBright: firGreenBright ?? this.firGreenBright,
      santaRedDeep: santaRedDeep ?? this.santaRedDeep,
    );
  }

  @override
  FestiveColors lerp(ThemeExtension<FestiveColors>? other, double t) {
    if (other is! FestiveColors) return this;
    return FestiveColors(
      gold: Color.lerp(gold, other.gold, t)!,
      iceBlue: Color.lerp(iceBlue, other.iceBlue, t)!,
      garlandPink: Color.lerp(garlandPink, other.garlandPink, t)!,
      snowMuted: Color.lerp(snowMuted, other.snowMuted, t)!,
      nightOutline: Color.lerp(nightOutline, other.nightOutline, t)!,
      firGreenBright: Color.lerp(firGreenBright, other.firGreenBright, t)!,
      santaRedDeep: Color.lerp(santaRedDeep, other.santaRedDeep, t)!,
    );
  }
}

extension FestiveThemeX on ThemeData {
  FestiveColors get festive =>
      extension<FestiveColors>() ?? FestiveColors.standard;
}