// Colors from the website's src/theme.css, in light and dark.
import 'package:flutter/material.dart';

class Tone {
  const Tone(this.bg, this.fg);
  final Color bg;
  final Color fg;
}

@immutable
class Tones extends ThemeExtension<Tones> {
  const Tones({
    required this.covered,
    required this.thin,
    required this.risk,
    required this.orphan,
    required this.open,
    required this.todo,
    required this.accentTone,
    required this.avatars,
    required this.barThin,
    required this.card,
    required this.muted,
    required this.darkBand,
  });

  final Tone covered, thin, risk, orphan, open, todo, accentTone;
  final List<Tone> avatars;
  final Color barThin, card, muted, darkBand;

  static Tones of(BuildContext context) => Theme.of(context).extension<Tones>()!;

  static const light = Tones(
    covered: Tone(Color(0xFFE3F3E8), Color(0xFF1B6B43)),
    thin: Tone(Color(0xFFFDF0D5), Color(0xFF8A5300)),
    risk: Tone(Color(0xFFFCE5DA), Color(0xFFA6370B)),
    orphan: Tone(Color(0xFFF0E7F7), Color(0xFF5E2F80)),
    open: Tone(Color(0xFFE6EEFA), Color(0xFF284D8C)),
    todo: Tone(Color(0xFFECECF0), Color(0xFF1D1D1F)),
    accentTone: Tone(Color(0x1A1F5E4E), Color(0xFF1F5E4E)),
    avatars: [
      Tone(Color(0xFFF9E1D0), Color(0xFF7A3410)),
      Tone(Color(0xFFDCEBF7), Color(0xFF1E4A73)),
      Tone(Color(0xFFE5F1DD), Color(0xFF2F5A1E)),
      Tone(Color(0xFFEDE3F6), Color(0xFF4F2C73)),
      Tone(Color(0xFFFCEFC9), Color(0xFF6B4A00)),
    ],
    barThin: Color(0xFFC98A1B),
    card: Color(0xFFF5F5F7),
    muted: Color(0xFF6E6E73),
    darkBand: Color(0xFF1D1D1F),
  );

  static const dark = Tones(
    covered: Tone(Color(0xFF17392A), Color(0xFF8BE0B0)),
    thin: Tone(Color(0xFF3B2D10), Color(0xFFF2C46B)),
    risk: Tone(Color(0xFF46200F), Color(0xFFFFA07C)),
    orphan: Tone(Color(0xFF33213F), Color(0xFFD6B0F2)),
    open: Tone(Color(0xFF1B2B46), Color(0xFFA5C4F7)),
    todo: Tone(Color(0xFF38383C), Color(0xFFF5F5F7)),
    accentTone: Tone(Color(0x297FD8B8), Color(0xFF7FD8B8)),
    avatars: [
      Tone(Color(0xFF4A2A17), Color(0xFFF9D2B6)),
      Tone(Color(0xFF17324D), Color(0xFFC4DDF5)),
      Tone(Color(0xFF1F3A16), Color(0xFFCBE8B8)),
      Tone(Color(0xFF35204D), Color(0xFFE0CDF3)),
      Tone(Color(0xFF3F3007), Color(0xFFF6E0A0)),
    ],
    barThin: Color(0xFFE0A63A),
    card: Color(0xFF1C1C1E),
    muted: Color(0xFFA1A1A6),
    darkBand: Color(0xFF242428),
  );

  @override
  Tones copyWith() => this;

  @override
  Tones lerp(ThemeExtension<Tones>? other, double t) => t < 0.5 ? this : (other as Tones? ?? this);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final accent = dark ? const Color(0xFF7FD8B8) : const Color(0xFF1F5E4E);
  final onAccent = dark ? const Color(0xFF0D2B23) : Colors.white;
  final bg = dark ? const Color(0xFF121214) : Colors.white;
  final ink = dark ? const Color(0xFFF5F5F7) : const Color(0xFF1D1D1F);
  final fill = dark ? const Color(0xFF2A2A2E) : const Color(0xFFF5F5F7);
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF1F5E4E), brightness: brightness).copyWith(
    primary: accent,
    onPrimary: onAccent,
    surface: bg,
    onSurface: ink,
    error: dark ? const Color(0xFFFF8A80) : const Color(0xFFB42318),
  );
  final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(999));
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    useMaterial3: true,
    extensions: [dark ? Tones.dark : Tones.light],
    appBarTheme: AppBarTheme(backgroundColor: bg, foregroundColor: ink, surfaceTintColor: Colors.transparent, centerTitle: true, elevation: 0),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: accent, width: 2)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: pill, minimumSize: const Size(64, 48), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: pill, minimumSize: const Size(64, 48))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: bg, indicatorColor: dark ? const Color(0x297FD8B8) : const Color(0x1A1F5E4E)),
    cardTheme: CardThemeData(
      color: dark ? const Color(0xFF1C1C1E) : const Color(0xFFF5F5F7),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: accent,
      foregroundColor: onAccent,
      extendedTextStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      shape: pill,
    ),
  );
}
