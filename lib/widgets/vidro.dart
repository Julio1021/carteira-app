// Efeito de vidro (tema "Vidro & Aurora").
//
// Como funciona:
// - Cada tela pinta por trás uma "aurora": manchas grandes e bem suaves de
//   lilás, azul-céu, rosa e índigo sobre um fundo quase branco ([FundoVidro]).
// - Os cartões são vidro fosco: branco translúcido em degradê, borda branca e
//   uma sombra que fica só do lado de fora ([CaixaVidro]). Uma sombra comum
//   apareceria através do vidro e deixaria o cartão "sujo".
// - O que fica por cima do conteúdo que rola (menu de baixo, cabeçalhos
//   fixos, folhas) desfoca de verdade o que passa por trás ([PainelVidro]).

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Fundo da aurora. Pintado uma vez por tela (fica em cache).
class FundoVidro extends StatelessWidget {
  final Widget child;
  const FundoVidro({super.key, required this.child});
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const _Aurora(),
        child: child,
      );
}

class _Aurora extends CustomPainter {
  const _Aurora();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF3F0FF), Color(0xFFEEF2FC), Color(0xFFF5EFFA)],
          stops: [0, .55, 1],
        ).createShader(r),
    );
    // o tamanho das manchas acompanha a largura (no computador não ficam enormes)
    final base = math.min(size.width, 560.0);
    void mancha(double cx, double cy, double raio, Color c) {
      final centro = Offset(size.width * cx, size.height * cy);
      final rr = base * raio;
      final q = Rect.fromCircle(center: centro, radius: rr);
      canvas.drawCircle(
        centro,
        rr,
        Paint()
          ..shader = RadialGradient(
            colors: [c, c.withValues(alpha: c.a * .5), c.withValues(alpha: 0)],
            stops: const [0, .42, 1],
          ).createShader(q),
      );
    }

    mancha(.02, .00, 1.05, const Color(0x8FA996FA)); // lilás, no alto à esquerda
    mancha(1.02, .17, .95, const Color(0x7A74DDF5)); // azul-céu, à direita
    mancha(-.04, .55, .9, const Color(0x5CF5A8D2)); // rosa, no meio à esquerda
    mancha(.98, .78, 1.05, const Color(0x5C8F98F6)); // índigo, embaixo à direita
    mancha(.40, 1.04, .8, const Color(0x45FBD38D)); // pêssego, no pé da tela
  }

  @override
  bool shouldRepaint(covariant _Aurora oldDelegate) => false;
}

/// Preenchimento do vidro fosco: branco translúcido, mais claro no canto de cima.
LinearGradient gradienteVidro({double forca = 1}) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white.withValues(alpha: (.80 * forca).clamp(0, 1).toDouble()),
        Colors.white.withValues(alpha: (.58 * forca).clamp(0, 1).toDouble()),
      ],
    );

/// Borda do vidro: um fio branco que pega a luz.
const bordaVidro = Color(0xE6FFFFFF);

/// Sombra azulada e macia, desenhada só do lado de fora do cartão.
class SombraFora extends StatelessWidget {
  final double raio;
  final Widget child;
  final double forca;
  const SombraFora({super.key, required this.raio, required this.child, this.forca = 1});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SombraFora(raio, forca), child: child);
}

class _SombraFora extends CustomPainter {
  final double raio, forca;
  const _SombraFora(this.raio, this.forca);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rr = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(raio));
    canvas.save();
    // recorta o próprio cartão: a sombra não aparece através do vidro
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(80))
      ..addRRect(rr));
    canvas.drawRRect(
      rr.shift(const Offset(0, 10)).deflate(6),
      Paint()
        ..color = const Color(0xFF3B2F9E).withValues(alpha: .13 * forca)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawRRect(
      rr.shift(const Offset(0, 1)),
      Paint()
        ..color = const Color(0xFF16183A).withValues(alpha: .05 * forca)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SombraFora old) => old.raio != raio || old.forca != forca;
}

/// Cartão de vidro fosco (sem desfoque: o fundo atrás já é suave).
class CaixaVidro extends StatelessWidget {
  final Widget child;
  final double raio;
  final bool sombra;
  final Clip clip;
  const CaixaVidro({super.key, required this.child, this.raio = 18, this.sombra = true, this.clip = Clip.none});
  @override
  Widget build(BuildContext context) {
    final caixa = Container(
      clipBehavior: clip,
      decoration: BoxDecoration(
        gradient: gradienteVidro(),
        borderRadius: BorderRadius.circular(raio),
        border: Border.all(color: bordaVidro),
      ),
      child: child,
    );
    return sombra ? SombraFora(raio: raio, child: caixa) : caixa;
  }
}

/// Painel que desfoca o que passa por trás (menu de baixo, cabeçalhos fixos, folhas).
class PainelVidro extends StatelessWidget {
  final Widget child;
  final BorderRadius raio;
  final double desfoque;
  /// Opacidade do branco por cima do desfoque.
  final double opacidade;
  final Border? borda;
  /// Sombra macia por fora (só faz sentido com cantos iguais).
  final bool sombra;
  const PainelVidro({super.key, required this.child, this.raio = BorderRadius.zero, this.desfoque = 22, this.opacidade = .62, this.borda, this.sombra = false});
  @override
  Widget build(BuildContext context) {
    final painel = ClipRRect(
      borderRadius: raio,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: desfoque, sigmaY: desfoque),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: raio,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white.withValues(alpha: math.min(1, opacidade + .1)), Colors.white.withValues(alpha: opacidade)],
            ),
            border: borda,
          ),
          child: child,
        ),
      ),
    );
    return sombra ? SombraFora(raio: raio.topLeft.x, forca: 1.25, child: painel) : painel;
  }
}
