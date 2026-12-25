// Vidro do visual Minimal: superfície fosca e translúcida com brilhos
// verde-limão por trás, borda com reflexo de luz e sombra que faz o cartão
// "flutuar". Usado no cartão "Previsão do mês".

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'site.dart';

/// Verdes do visual novo.
const limaVidro = Color(0xFFC2F23C);
const verdeVidro = Color(0xFF22B573);
const mentaVidro = Color(0xFF5EDB8A);

/// Cartão de vidro nítido: o centro fica limpo (texto com contraste total) e a
/// luz verde entra só pelos cantos, como num vidro escuro iluminado de lado.
/// Borda dupla (fio de luz por fora e um fio interno bem fraco) dá a espessura
/// do vidro; o reflexo fica só no alto. Nada de véu leitoso por cima.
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
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: esc ? .55 : .09), blurRadius: 32, offset: const Offset(0, 18), spreadRadius: -12),
          BoxShadow(color: Colors.black.withValues(alpha: esc ? .30 : .04), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Stack(children: [
          // vidro + luz dos cantos (desenhados juntos; sem desfoque nem véu)
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _Vidro(esc)))),
          Padding(padding: padding, child: child),
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _BordaVidro(raio, esc)))),
        ]),
      ),
    );
  }
}

class _Vidro extends CustomPainter {
  final bool esc;
  _Vidro(this.esc);
  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    final w = s.width, h = s.height;
    // corpo do vidro: grafite um tom acima do fundo, descendo um pouco no fim
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: esc ? const [Color(0xFF1E1F23), Color(0xFF16171A)] : const [Color(0xFFFFFFFF), Color(0xFFF6F8F2)],
        ).createShader(r),
    );
    void luz(Offset c, double raio, Color cor, double a) {
      canvas.drawCircle(
        c,
        raio,
        Paint()
          ..shader = RadialGradient(
            colors: [cor.withValues(alpha: a), cor.withValues(alpha: a * .42), cor.withValues(alpha: a * .12), cor.withValues(alpha: 0)],
            stops: const [0, .35, .68, 1],
          ).createShader(Rect.fromCircle(center: c, radius: raio)),
      );
    }

    final m = math.max(w, h);
    // verde-limão entrando pelo canto de cima à direita; verde pelo de baixo à esquerda
    luz(Offset(w * 1.02, -h * .04), m * .62, limaVidro, esc ? .26 : .42);
    luz(Offset(-w * .06, h * 1.02), m * .58, verdeVidro, esc ? .20 : .22);
    // reflexo do alto (some antes do meio do cartão)
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: const Alignment(0, -.35),
          colors: [Colors.white.withValues(alpha: esc ? .06 : .5), Colors.white.withValues(alpha: 0)],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(_Vidro o) => o.esc != esc;
}

class _BordaVidro extends CustomPainter {
  final double raio;
  final bool esc;
  _BordaVidro(this.raio, this.esc);
  @override
  void paint(Canvas canvas, Size s) {
    final fora = RRect.fromRectAndRadius((Offset.zero & s).deflate(.5), Radius.circular(raio - .5));
    // fio de luz: forte no alto, quase some nas laterais, um toque de limão embaixo à direita
    canvas.drawRRect(
      fora,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: esc
              ? [Colors.white.withValues(alpha: .34), Colors.white.withValues(alpha: .10), Colors.white.withValues(alpha: .05), Colors.white.withValues(alpha: .08)]
              : [Colors.white, Colors.black.withValues(alpha: .05), Colors.black.withValues(alpha: .07), Colors.black.withValues(alpha: .09)],
          stops: const [0, .18, .7, 1],
        ).createShader(Offset.zero & s),
    );
    canvas.drawRRect(
      fora,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = RadialGradient(
          center: Alignment.topRight,
          radius: 1.1,
          colors: [limaVidro.withValues(alpha: esc ? .45 : .55), limaVidro.withValues(alpha: 0)],
        ).createShader(Offset.zero & s),
    );
    // fio interno: a espessura do vidro
    if (esc) {
      canvas.drawRRect(
        RRect.fromRectAndRadius((Offset.zero & s).deflate(1.6), Radius.circular(raio - 1.6)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.black.withValues(alpha: .35),
      );
    }
  }

  @override
  bool shouldRepaint(_BordaVidro o) => o.esc != esc || o.raio != raio;
}

/// Fio de luz de uma peça de vidro qualquer (menu de baixo, pílulas): claro no
/// alto e quase sumindo embaixo.
class FioDeLuz extends CustomPainter {
  final double raio;
  final bool esc;
  FioDeLuz({required this.raio, required this.esc});
  @override
  void paint(Canvas canvas, Size s) {
    final rr = RRect.fromRectAndRadius((Offset.zero & s).deflate(.5), Radius.circular(math.min(raio, s.height / 2) - .5));
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: esc
              ? [Colors.white.withValues(alpha: .30), Colors.white.withValues(alpha: .08), Colors.white.withValues(alpha: .05)]
              : [Colors.white, Colors.black.withValues(alpha: .06), Colors.black.withValues(alpha: .10)],
          stops: const [0, .4, 1],
        ).createShader(Offset.zero & s),
    );
  }

  @override
  bool shouldRepaint(FioDeLuz o) => o.esc != esc || o.raio != raio;
}

/// Pedaço de vidro dentro do cartão (números menores e botões): mais escuro que
/// o cartão, com fio claro em cima. Nítido, sem branco leitoso.
BoxDecoration vidroInterno({double raio = 20}) => S.escuro
    ? BoxDecoration(
        borderRadius: BorderRadius.circular(raio),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black.withValues(alpha: .22), Colors.black.withValues(alpha: .32)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: .09)),
      )
    : BoxDecoration(
        borderRadius: BorderRadius.circular(raio),
        color: const Color(0xFFF4F5F1),
        border: Border.all(color: Colors.black.withValues(alpha: .06)),
      );

/// Anel do limite: arco de 240°, trilho fosco, progresso em degradê de verdes
/// com brilho, bolinha na ponta e a marca de onde o gasto deveria estar hoje.
class AnelLimite extends StatelessWidget {
  /// Quanto do limite já foi usado (1 = 100%).
  final double uso;
  /// Onde deveria estar hoje (0–1); nulo fora do mês atual.
  final double? ideal;
  final Widget centro;
  /// Fica no vão de baixo do anel (o selo da situação).
  final Widget? rodape;
  const AnelLimite({super.key, required this.uso, required this.ideal, required this.centro, this.rodape});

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
              child: Stack(children: [
                // o texto fica no centro do círculo (um pouco acima do meio da caixa)
                Align(alignment: const Alignment(0, .06), child: centro),
                if (rodape != null) Positioned(left: w * .2, right: w * .2, bottom: 0, child: Center(child: rodape)),
              ]),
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
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, esc ? 7 : 5)
          ..color = Colors.white.withValues(alpha: esc ? .38 : .25),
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
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: esc ? .22 : .4),
      );
      // bolinha na ponta
      final a = _ini + _varre * frac;
      final p = c + Offset(math.cos(a), math.sin(a)) * raio;
      canvas.drawCircle(p, traco * .55, Paint()..color = (passou ? const Color(0xFFFF5A5F) : limaVidro).withValues(alpha: .28)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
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
