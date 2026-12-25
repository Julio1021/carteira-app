// Vidro do visual Minimal: superfície fosca e translúcida com brilhos
// verde-limão por trás, borda com reflexo de luz e sombra que faz o cartão
// "flutuar". Usado no cartão "Previsão do mês".

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'site.dart';

/// Verdes do visual novo.
const limaVidro = Color(0xFFC2F23C);
const verdeVidro = Color(0xFF22B573);
const mentaVidro = Color(0xFF5EDB8A);

/// Cartão de vidro: brilhos coloridos atrás, desfoque, véu claro e borda com reflexo.
class CartaoVidro extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double raio;
  const CartaoVidro({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 18), this.raio = 30});

  @override
  Widget build(BuildContext context) {
    final esc = S.escuro;
    final r = BorderRadius.circular(raio);
    return DecoratedBox(
      // sombra fora do recorte: o vidro "flutua" sobre o fundo
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: esc ? .45 : .10), blurRadius: 34, offset: const Offset(0, 16), spreadRadius: -8),
          if (esc) BoxShadow(color: limaVidro.withValues(alpha: .06), blurRadius: 40, spreadRadius: -4),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Stack(children: [
          // 1) brilhos por trás do vidro (verde-limão em cima, verde embaixo)
          Positioned.fill(child: CustomPaint(painter: _Aurora(esc))),
          // 2) desfoque do que está atrás + véu fosco
          Positioned.fill(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: esc
                        ? [Colors.white.withValues(alpha: .10), Colors.white.withValues(alpha: .035), Colors.white.withValues(alpha: .06)]
                        : [Colors.white.withValues(alpha: .72), Colors.white.withValues(alpha: .48), Colors.white.withValues(alpha: .62)],
                    stops: const [0, .55, 1],
                  ),
                ),
              ),
            ),
          ),
          // 3) reflexo de luz em diagonal no alto
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: const Alignment(.2, -.1),
                    colors: [Colors.white.withValues(alpha: esc ? .09 : .35), Colors.white.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
          // 4) conteúdo
          Padding(padding: padding, child: child),
          // 5) borda com reflexo (clara no alto, quase some embaixo, toque de limão no canto)
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _BordaVidro(raio, esc)))),
        ]),
      ),
    );
  }
}

class _Aurora extends CustomPainter {
  final bool esc;
  _Aurora(this.esc);
  @override
  void paint(Canvas canvas, Size s) {
    // fundo do vidro (bem escuro no escuro, cinza clarinho no claro)
    canvas.drawRect(Offset.zero & s, Paint()..color = esc ? const Color(0xFF17181B) : const Color(0xFFF1F3EE));
    void orbe(Offset c, double raio, Color cor, double a) {
      canvas.drawCircle(
        c,
        raio,
        Paint()
          ..shader = RadialGradient(colors: [cor.withValues(alpha: a), cor.withValues(alpha: a * .35), cor.withValues(alpha: 0)], stops: const [0, .45, 1])
              .createShader(Rect.fromCircle(center: c, radius: raio)),
      );
    }

    final w = s.width, h = s.height;
    orbe(Offset(w * .92, h * .02), w * .66, limaVidro, esc ? .40 : .55);
    orbe(Offset(w * .02, h * .62), w * .62, verdeVidro, esc ? .34 : .30);
    orbe(Offset(w * .55, h * .36), w * .36, mentaVidro, esc ? .14 : .16);
    orbe(Offset(w * .85, h * .98), w * .44, limaVidro, esc ? .16 : .22);
  }

  @override
  bool shouldRepaint(_Aurora o) => o.esc != esc;
}

class _BordaVidro extends CustomPainter {
  final double raio;
  final bool esc;
  _BordaVidro(this.raio, this.esc);
  @override
  void paint(Canvas canvas, Size s) {
    final rr = RRect.fromRectAndRadius((Offset.zero & s).deflate(.6), Radius.circular(raio - .6));
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: esc
              ? [Colors.white.withValues(alpha: .42), Colors.white.withValues(alpha: .10), Colors.white.withValues(alpha: .04), limaVidro.withValues(alpha: .30)]
              : [Colors.white, Colors.white.withValues(alpha: .7), Colors.black.withValues(alpha: .05), verdeVidro.withValues(alpha: .30)],
          stops: const [0, .35, .7, 1],
        ).createShader(Offset.zero & s),
    );
  }

  @override
  bool shouldRepaint(_BordaVidro o) => o.esc != esc || o.raio != raio;
}

/// Pedaço de vidro dentro do cartão (para números menores e botões).
BoxDecoration vidroInterno({double raio = 20}) => BoxDecoration(
      borderRadius: BorderRadius.circular(raio),
      color: S.escuro ? Colors.white.withValues(alpha: .06) : Colors.white.withValues(alpha: .55),
      border: Border.all(color: S.escuro ? Colors.white.withValues(alpha: .11) : Colors.white.withValues(alpha: .9)),
    );

/// Anel do limite: arco de 240°, trilho fosco, progresso em degradê de verdes
/// com brilho, bolinha na ponta e a marca de onde o gasto deveria estar hoje.
class AnelLimite extends StatelessWidget {
  /// Quanto do limite já foi usado (1 = 100%).
  final double uso;
  /// Onde deveria estar hoje (0–1); nulo fora do mês atual.
  final double? ideal;
  final Widget centro;
  const AnelLimite({super.key, required this.uso, required this.ideal, required this.centro});

  @override
  Widget build(BuildContext context) {
    final parado = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return LayoutBuilder(builder: (context, c) {
      final w = math.min(c.maxWidth, 280.0);
      return Center(
        child: SizedBox(
          width: w,
          height: w * .82,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: uso),
            duration: parado ? Duration.zero : const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => CustomPaint(
              painter: _Anel(v, ideal, S.escuro),
              // o centro do texto fica no centro do círculo (um pouco abaixo do meio da caixa)
              child: Align(alignment: const Alignment(0, .2), child: centro),
            ),
          ),
        ),
      );
    });
  }
}

class _Anel extends CustomPainter {
  final double v;
  final double? ideal;
  final bool esc;
  _Anel(this.v, this.ideal, this.esc);

  static const _ini = math.pi * 5 / 6; // 150°
  static const _varre = math.pi * 4 / 3; // 240°

  @override
  void paint(Canvas canvas, Size s) {
    final traco = s.width * .075;
    final raio = s.width / 2 - traco / 2 - 6;
    final c = Offset(s.width / 2, raio + traco / 2 + 6);
    final rect = Rect.fromCircle(center: c, radius: raio);

    // trilho fosco com risquinhos
    canvas.drawArc(
      rect,
      _ini,
      _varre,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = traco
        ..strokeCap = StrokeCap.round
        ..color = esc ? Colors.white.withValues(alpha: .08) : Colors.black.withValues(alpha: .06),
    );
    final risco = Paint()
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = esc ? Colors.white.withValues(alpha: .16) : Colors.black.withValues(alpha: .12);
    for (var k = 1; k < 10; k++) {
      final a = _ini + _varre * k / 10;
      final p1 = c + Offset(math.cos(a), math.sin(a)) * (raio - traco / 2 - 7);
      final p2 = c + Offset(math.cos(a), math.sin(a)) * (raio - traco / 2 - (k % 5 == 0 ? 14 : 11));
      canvas.drawLine(p1, p2, risco);
    }

    final passou = v > 1;
    final frac = v.clamp(0.0, 1.0);
    if (frac > 0.002) {
      final cores = passou
          ? const [Color(0xFFF5B544), Color(0xFFFF7A59), Color(0xFFFF5A5F)]
          : (esc ? const [verdeVidro, mentaVidro, limaVidro] : const [Color(0xFF15803D), Color(0xFF4D9A12), Color(0xFF84CC16)]);
      // o degradê começa um pouco antes do arco: a ponta redonda do início
      // fica com a primeira cor (e não com a última)
      final sh = SweepGradient(
        startAngle: 0,
        endAngle: _varre * frac + .5,
        colors: cores,
        transform: const GradientRotation(_ini - .25),
      ).createShader(rect);
      // brilho
      canvas.drawArc(
        rect,
        _ini,
        _varre * frac,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = traco
          ..strokeCap = StrokeCap.round
          ..shader = sh
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, esc ? 12 : 8)
          ..color = Colors.white.withValues(alpha: esc ? .7 : .45),
      );
      // arco
      canvas.drawArc(
        rect,
        _ini,
        _varre * frac,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = traco
          ..strokeCap = StrokeCap.round
          ..shader = sh,
      );
      // reflexo fininho por cima do arco
      canvas.drawArc(
        rect.deflate(traco * .22),
        _ini,
        _varre * frac,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: esc ? .35 : .5),
      );
      // bolinha na ponta
      final a = _ini + _varre * frac;
      final p = c + Offset(math.cos(a), math.sin(a)) * raio;
      canvas.drawCircle(p, traco * .62, Paint()..color = (passou ? const Color(0xFFFF5A5F) : limaVidro).withValues(alpha: .35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      canvas.drawCircle(p, traco * .34, Paint()..color = Colors.white);
    }

    // marca do ideal de hoje: tracinho atravessando o trilho
    final id = ideal;
    if (id != null && id > 0 && id < 1) {
      final a = _ini + _varre * id;
      final dir = Offset(math.cos(a), math.sin(a));
      final p1 = c + dir * (raio - traco / 2 - 3), p2 = c + dir * (raio + traco / 2 + 3);
      canvas.drawLine(p1, p2, Paint()..strokeWidth = 5..strokeCap = StrokeCap.round..color = (esc ? const Color(0xFF131416) : Colors.white));
      canvas.drawLine(p1, p2, Paint()..strokeWidth = 2.6..strokeCap = StrokeCap.round..color = esc ? Colors.white : const Color(0xFF131416));
    }
  }

  @override
  bool shouldRepaint(_Anel o) => o.v != v || o.ideal != ideal || o.esc != esc;
}
