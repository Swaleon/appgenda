import 'package:flutter/material.dart';

enum PaletteGroup { vibrante, combinada, suave }

const paletteGroupNames = {
  PaletteGroup.vibrante: 'Vibrantes',
  PaletteGroup.combinada: 'Combinaciones de color',
  PaletteGroup.suave: 'Suaves',
};

/// Paleta de colores. Las «combinaciones» fijan a mano los tres colores principales
/// (principal, secundario y de acento) en vez de dejar que se deriven del primero.
class Palette {
  final String id;
  final String name;
  final PaletteGroup group;
  final Color seed;
  final Color? second;
  final Color? third;
  final DynamicSchemeVariant variant;
  const Palette(this.id, this.name, this.group, this.seed,
      {this.second, this.third, this.variant = DynamicSchemeVariant.tonalSpot});

  bool get vibrant => group != PaletteGroup.suave;

  static final Map<String, ColorScheme> _cache = {};

  ColorScheme scheme(Brightness b) => _cache.putIfAbsent('$id|${b.name}', () {
        var s = ColorScheme.fromSeed(seedColor: seed, brightness: b, dynamicSchemeVariant: variant);
        ColorScheme roles(Color c) => ColorScheme.fromSeed(seedColor: c, brightness: b, dynamicSchemeVariant: variant);
        if (second != null) {
          final o = roles(second!);
          s = s.copyWith(
            secondary: o.primary,
            onSecondary: o.onPrimary,
            secondaryContainer: o.primaryContainer,
            onSecondaryContainer: o.onPrimaryContainer,
            secondaryFixed: o.primaryFixed,
            secondaryFixedDim: o.primaryFixedDim,
            onSecondaryFixed: o.onPrimaryFixed,
            onSecondaryFixedVariant: o.onPrimaryFixedVariant,
          );
        }
        if (third != null) {
          final o = roles(third!);
          s = s.copyWith(
            tertiary: o.primary,
            onTertiary: o.onPrimary,
            tertiaryContainer: o.primaryContainer,
            onTertiaryContainer: o.onPrimaryContainer,
            tertiaryFixed: o.primaryFixed,
            tertiaryFixedDim: o.primaryFixedDim,
            onTertiaryFixed: o.onPrimaryFixed,
            onTertiaryFixedVariant: o.onPrimaryFixedVariant,
          );
        }
        return s;
      });
}

const _v = DynamicSchemeVariant.vibrant;
const _f = DynamicSchemeVariant.fidelity;

const palettes = [
  // Vibrantes (un color protagonista)
  Palette('neon', 'Neón', PaletteGroup.vibrante, Color(0xFFD500F9), variant: _v),
  Palette('tropical', 'Tropical', PaletteGroup.vibrante, Color(0xFF00BFA5), variant: _v),
  Palette('atardecer', 'Atardecer', PaletteGroup.vibrante, Color(0xFFFF5722), variant: _v),
  Palette('electrico', 'Eléctrico', PaletteGroup.vibrante, Color(0xFF2962FF), variant: _v),
  Palette('fresa', 'Fresa', PaletteGroup.vibrante, Color(0xFFFF1744), variant: _v),
  Palette('lima', 'Lima', PaletteGroup.vibrante, Color(0xFF64DD17), variant: _v),
  Palette('mango', 'Mango', PaletteGroup.vibrante, Color(0xFFFFA000), variant: _v),
  Palette('fucsia', 'Fucsia', PaletteGroup.vibrante, Color(0xFFF50057), variant: _f),
  Palette('oceano', 'Océano', PaletteGroup.vibrante, Color(0xFF0091EA), variant: _f),
  Palette('uva', 'Uva', PaletteGroup.vibrante, Color(0xFF7C4DFF), variant: _f),
  Palette('esmeralda', 'Esmeralda', PaletteGroup.vibrante, Color(0xFF00C853), variant: _f),
  Palette('rubi', 'Rubí', PaletteGroup.vibrante, Color(0xFFC2185B), variant: _f),
  // Combinaciones (tres colores elegidos a mano)
  Palette('caribe', 'Caribe', PaletteGroup.combinada, Color(0xFF00ACC1),
      second: Color(0xFFFF7043), third: Color(0xFFFFCA28), variant: _f),
  Palette('aurora', 'Aurora boreal', PaletteGroup.combinada, Color(0xFF00BFA5),
      second: Color(0xFF7C4DFF), third: Color(0xFF00B0FF), variant: _f),
  Palette('retro', 'Retro 80', PaletteGroup.combinada, Color(0xFFFF2E97),
      second: Color(0xFF00E5FF), third: Color(0xFF7C4DFF), variant: _f),
  Palette('sandia', 'Sandía', PaletteGroup.combinada, Color(0xFFFF4F6D),
      second: Color(0xFF43A047), third: Color(0xFFFFC107), variant: _f),
  Palette('flamenco', 'Flamenco', PaletteGroup.combinada, Color(0xFFD32F2F),
      second: Color(0xFFFFB300), third: Color(0xFF00897B), variant: _f),
  Palette('galaxia', 'Galaxia', PaletteGroup.combinada, Color(0xFF5E35B1),
      second: Color(0xFFEC407A), third: Color(0xFF26C6DA), variant: _f),
  Palette('limonada', 'Limonada', PaletteGroup.combinada, Color(0xFFFBC02D),
      second: Color(0xFF26A69A), third: Color(0xFFEF5350), variant: _f),
  Palette('otono', 'Otoño', PaletteGroup.combinada, Color(0xFFBF360C),
      second: Color(0xFFF9A825), third: Color(0xFF6D4C41), variant: _f),
  Palette('bosque', 'Bosque', PaletteGroup.combinada, Color(0xFF2E7D32),
      second: Color(0xFF8D6E63), third: Color(0xFFFFB74D), variant: _f),
  Palette('helado', 'Heladería', PaletteGroup.combinada, Color(0xFFF48FB1),
      second: Color(0xFF80DEEA), third: Color(0xFFFFE082), variant: _f),
  Palette('mediterraneo', 'Mediterráneo', PaletteGroup.combinada, Color(0xFF1565C0),
      second: Color(0xFF4FC3F7), third: Color(0xFFE76F51), variant: _f),
  Palette('cafe', 'Cafetería', PaletteGroup.combinada, Color(0xFF795548),
      second: Color(0xFFD7A86E), third: Color(0xFF8FA98B), variant: _f),
  // Suaves
  Palette('cosmos', 'Cosmos', PaletteGroup.suave, Color(0xFF3F51B5)),
  Palette('lavanda', 'Lavanda', PaletteGroup.suave, Color(0xFFB39DDB)),
  Palette('salvia', 'Salvia', PaletteGroup.suave, Color(0xFF8FA98B)),
  Palette('arena', 'Arena', PaletteGroup.suave, Color(0xFFC8A97E)),
  Palette('cielo', 'Cielo', PaletteGroup.suave, Color(0xFF90CAF9)),
  Palette('rosa', 'Rosa empolvado', PaletteGroup.suave, Color(0xFFD7A1A8)),
  Palette('menta', 'Menta', PaletteGroup.suave, Color(0xFF98D8C8)),
  Palette('melocoton', 'Melocotón', PaletteGroup.suave, Color(0xFFF5B994)),
  Palette('pizarra', 'Pizarra', PaletteGroup.suave, Color(0xFF78909C)),
  Palette('vainilla', 'Vainilla', PaletteGroup.suave, Color(0xFFE6D3A3)),
  Palette('niebla', 'Niebla', PaletteGroup.suave, Color(0xFFA8B5C8), third: Color(0xFFD9B8C4)),
];

Palette paletteById(String id) =>
    palettes.firstWhere((p) => p.id == id, orElse: () => palettes.firstWhere((p) => p.id == 'cosmos'));

ThemeData buildTheme(Palette p, Brightness b) {
  final scheme = p.scheme(b);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    cardTheme: const CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16))),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12))),
    ),
  );
}

/// Color de acento por tipo de entrada, tomado del esquema activo.
Color kindColor(ColorScheme cs, int kindIndex) =>
    [cs.primary, cs.secondary, cs.tertiary, cs.error][kindIndex];
