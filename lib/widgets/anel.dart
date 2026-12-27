// Arcos de vidro: o anel do limite (Início) e as fatias das roscas. O trilho é
// cavado no cartão e o gel colorido corre dentro dele.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'movimento.dart' show semAnimacao;
import 'site.dart';
import 'vidro.dart';

/// Desenha um arco de vidro com centro em [centro]. Sem [cores], é o trilho
/// cavado; com elas, o gel (uma a três cores ao longo do arco).
void pintarArco(
  Canvas canvas, {
  required Offset centro,
  required double raio,
  required double largura,
  required double inicio,
  required double varre,
  required double px,
  List<Color>? cores,
  double? canto,
  double? bisel,
  double brilho = 1,
  double alfa = 1,
  bool? escuro,
}) {
  if (varre <= 0 || largura <= 0) return;
  final esc = escuro ?? S.escuro;
  final meia = largura / 2;
  final sh = Vidros.novoArco();
  final rect = Rect.fromCircle(center: centro, radius: raio);
  if (sh == null) {
    // desenho reserva, sem o shader
    final inteiro = varre >= 2 * math.pi - .01;
    final folga = inteiro ? 0.0 : meia / raio;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = largura
      ..strokeCap = inteiro ? StrokeCap.butt : StrokeCap.round;
    if (cores == null) {
      p.color = esc ? const Color(0x5C000000) : const Color(0x14000000);
    } else {
      p.color = cores.last.withValues(alpha: alfa);
      if (cores.length > 1) p.shader = LinearGradient(colors: cores).createShader(rect);
    }
    canvas.drawArc(rect, inicio + folga, math.max(.0001, varre - 2 * folga), false, p);
    return;
  }
  final a = cores == null || cores.isEmpty ? const Color(0x00000000) : cores.first;
  final c = cores == null || cores.isEmpty ? a : cores.last;
  final b = cores != null && cores.length > 2 ? cores[1] : (cores != null && cores.length == 2 ? Color.lerp(a, c, .5)! : a);
  final v = <double>[
    centro.dx, centro.dy, raio, meia, inicio, varre, canto ?? meia, bisel ?? meia, cores == null ? 0 : 1, px, esc ? 1 : 0, brilho, alfa,
    a.r, a.g, a.b, a.a, b.r, b.g, b.b, b.a, c.r, c.g, c.b, c.a,
  ];
  for (var i = 0; i < v.length; i++) {
    sh.setFloat(i, v[i]);
  }
  canvas.drawRect(rect.inflate(meia * (cores == null ? 1 : 3.4) + 2), Paint()..shader = sh);
}

/// Anel do limite: arco de 240°, gel em degradê de verdes dentro do trilho e a
/// marca de onde o gasto deveria estar hoje.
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
    final px = 1 / MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(builder: (context, c) {
      final w = math.min(c.maxWidth, 280.0);
      return Center(
        child: SizedBox(
          width: w,
          height: w * .82,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: uso),
            duration: semAnimacao(context) ? Duration.zero : const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => CustomPaint(
              painter: _Anel(v, ideal, S.escuro, px),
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
  final double v, px;
  final double? ideal;
  final bool esc;
  _Anel(this.v, this.ideal, this.esc, this.px);

  static const _ini = math.pi * 5 / 6; // 150°
  static const _varre = math.pi * 4 / 3; // 240°

  @override
  void paint(Canvas canvas, Size s) {
    final traco = s.width * .092;
    final raio = s.width / 2 - traco / 2 - 6;
    final c = Offset(s.width / 2, raio + traco / 2 + 6);

    pintarArco(canvas, centro: c, raio: raio, largura: traco, inicio: _ini, varre: _varre, px: px);

    // marquinhas de 10 em 10%
    final risco = Paint()
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = esc ? Colors.white.withValues(alpha: .20) : Colors.black.withValues(alpha: .14);
    for (var k = 1; k < 10; k++) {
      final a = _ini + _varre * k / 10;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * (raio - traco / 2 - 7), c + d * (raio - traco / 2 - (k % 5 == 0 ? 14 : 11)), risco);
    }

    final passou = v > 1;
    final frac = v.clamp(0.0, 1.0);
    final gel = traco - 5;
    if (frac > 0.002) {
      // nunca menor que uma bolinha
      final folga = 2.5 / raio;
      final arco = math.max(gel / raio, _varre * frac - 2 * folga);
      final cores = passou
          ? const [Color(0xFFF5B544), Color(0xFFFF7A59), Color(0xFFFF5A5F)]
          : (esc ? const [verdeVidro, mentaVidro, limaVidro] : const [Color(0xFF15904A), Color(0xFF43B649), Color(0xFF8FD02B)]);
      pintarArco(canvas, centro: c, raio: raio, largura: gel, inicio: _ini + folga, varre: arco, px: px, cores: cores, brilho: esc ? 1 : .8);
    }

    // marca do ideal de hoje: um pino atravessando o trilho
    final id = ideal;
    if (id != null && id > 0 && id < 1) {
      final a = _ini + _varre * id;
      final d = Offset(math.cos(a), math.sin(a));
      final p1 = c + d * (raio - traco / 2 - 3), p2 = c + d * (raio + traco / 2 + 3);
      final p = Paint()..strokeCap = StrokeCap.round;
      canvas.drawLine(p1 + const Offset(0, 1.5), p2 + const Offset(0, 1.5), p..strokeWidth = 6..color = Colors.black.withValues(alpha: esc ? .55 : .22));
      canvas.drawLine(p1, p2, p..strokeWidth = 3.4..color = esc ? Colors.white : const Color(0xFF16181B));
    }
  }

  @override
  bool shouldRepaint(_Anel o) => o.v != v || o.ideal != ideal || o.esc != esc || o.px != px;
}
