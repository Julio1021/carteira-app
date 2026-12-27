// Temas do app. Os nomes das cores seguem os do site Diário da Carteira
// (bg, surface, ink, accent...), para as peças do app lerem do mesmo jeito.

import 'package:flutter/material.dart';

class TemaSite {
  final String id, nome, tipo;
  final bool escuro;
  final Map<String, Color> c;
  final List<Color> series;
  const TemaSite(this.id, this.nome, this.tipo, this.escuro, this.c, this.series);
  Color operator [](String k) => c[k]!;
}

// Visual Minimal em vidro: quase preto, cartões de vidro escuro com grossura
// (a borda de baixo é verde, como a de um vidro de verdade), pílulas brancas e
// verde-limão nos detalhes. Tem a versão clara (o botão de sol no cabeçalho troca).
// "surface-2", "tile" e "input" são películas translúcidas: deixam a luz do vidro
// aparecer. "solid" é a superfície opaca (janelas e menus).
const temasSite = <TemaSite>[
  TemaSite('minimal', 'Escuro', 'Minimal', true, {
    'bg': Color(0xFF111215),
    'surface': Color(0xFF212225),
    'surface-2': Color(0x14FFFFFF),
    'solid': Color(0xFF1E2024),
    'ink': Color(0xFFF4F4F5),
    'ink-2': Color(0xFFC6C7CC),
    'muted': Color(0xFF9C9EA6),
    'line': Color(0x17FFFFFF),
    'accent': Color(0xFFC2F23C),
    'accent-ink': Color(0xFF131416),
    'accent-soft': Color(0x24C2F23C),
    'pos': Color(0xFF5EDB8A),
    'pos-soft': Color(0x225EDB8A),
    'neg': Color(0xFFFF6B6B),
    'neg-soft': Color(0x22FF6B6B),
    'focus': Color(0xFFF4F4F5),
    'card': Color(0xFF24262B),
    'card-2': Color(0xFF191A1D),
    'borda': Color(0x14FFFFFF),
    'tile': Color(0x14FFFFFF),
    'tile-borda': Color(0x1FFFFFFF),
    'vidro-botao': Color(0x8C2E3036),
    'card-alt': Color(0xFF2B2720), 'card-alt2': Color(0xFF221F1A),
    'card-alt-ink2': Color(0xFFF5D08A),
    'hero': Color(0xFF232427), 'hero-mid': Color(0xFF202124), 'hero2': Color(0xFF1C1D20),
    'hero-ink': Color(0xFFF4F4F5),
    'hero-ink2': Color(0xFFA6A7AD),
    'top': Color(0xE6131416),
    'top-ink': Color(0xFFF4F4F5),
    'tabs-bg': Color(0x4D000000),
    'tab-on': Color(0xFFF4F4F5),
    'tab-on-ink': Color(0xFF131416),
    'cta': Color(0xFFF4F4F5),
    'cta-ink': Color(0xFF131416),
    'second': Color(0xFFF5B544),
    'input': Color(0x12FFFFFF),
    'banner': Color(0x1FF5B544),
    'limao': Color(0xFFC2F23C),
  }, [Color(0xFFC2F23C), Color(0xFF5B9CFF), Color(0xFF9B7BFF), Color(0xFFF59E42), Color(0xFF2DD4BF), Color(0xFFF472B6), Color(0xFF5EDB8A), Color(0xFF8B8C92)]),
  TemaSite('minimal-claro', 'Claro', 'Minimal', false, {
    'bg': Color(0xFFEDF0F0),
    'surface': Color(0xFFFFFFFF),
    'surface-2': Color(0x0C0B1512),
    'solid': Color(0xFFFFFFFF),
    'ink': Color(0xFF121316),
    'ink-2': Color(0xFF3F4148),
    'muted': Color(0xFF666973),
    'line': Color(0x14000000),
    'accent': Color(0xFF4D7C0F),
    'accent-ink': Color(0xFFFFFFFF),
    'accent-soft': Color(0x334D7C0F),
    'pos': Color(0xFF15803D),
    'pos-soft': Color(0x1A15803D),
    'neg': Color(0xFFDC2626),
    'neg-soft': Color(0x17DC2626),
    'focus': Color(0xFF121316),
    'card': Color(0xFFFFFFFF),
    'card-2': Color(0xFFFBFBFC),
    'borda': Color(0x12000000),
    'tile': Color(0x0C0B1512),
    'tile-borda': Color(0x14000000),
    'vidro-botao': Color(0xE6FFFFFF),
    'card-alt': Color(0xFFFFF8E8), 'card-alt2': Color(0xFFFBF0D9),
    'card-alt-ink2': Color(0xFF6E5320),
    'hero': Color(0xFFFFFFFF), 'hero-mid': Color(0xFFFDFDFE), 'hero2': Color(0xFFFBFBFC),
    'hero-ink': Color(0xFF121316),
    'hero-ink2': Color(0xFF5B5D65),
    'top': Color(0xE6F2F2F4),
    'top-ink': Color(0xFF121316),
    'tabs-bg': Color(0x0F0B1512),
    'tab-on': Color(0xFF121316),
    'tab-on-ink': Color(0xFFFFFFFF),
    'cta': Color(0xFF121316),
    'cta-ink': Color(0xFFFFFFFF),
    'second': Color(0xFFB45309),
    'input': Color(0x0C0B1512),
    'banner': Color(0xFFFFF6E0),
    'limao': Color(0xFFC2F23C),
  }, [Color(0xFF65A30D), Color(0xFF2563EB), Color(0xFF7C3AED), Color(0xFFEA7A1E), Color(0xFF0D9488), Color(0xFFDB2777), Color(0xFF16A34A), Color(0xFF8B8D95)]),
];

TemaSite? temaSite(String id) { for (final t in temasSite) { if (t.id == id) return t; } return null; }
