// "Cédula viva": o cartão principal do tema Noite Boreal.
//
// Três camadas por cima do degradê do cartão:
// - uma roseta de guilhoché (o desenho de linhas finas das cédulas e dos
//   cheques, que dificulta a falsificação), parada, num canto;
// - linhas onduladas no pé, também como numa cédula;
// - um brilho iridescente que atravessa o cartão devagar e segue o dedo
//   quando você toca nele (não atrapalha o arrastar para trocar de mês).
// Sem animação quando o celular pede menos movimento (o brilho fica parado,
// mas ainda segue o dedo).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'vidro.dart';

class CedulaViva extends StatefulWidget {
  final Widget child;
  final List<Color> cores;
  final double raio;
  final Color corSombra;
  const CedulaViva({super.key, required this.child, required this.cores, required this.corSombra, this.raio = 28});
  @override
  State<CedulaViva> createState() => _CedulaVivaState();
}

class _CedulaVivaState extends State<CedulaViva> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 9));
  final _pos = ValueNotifier<double>(.32);
  double? _dedo;
  double _largura = 1;
  bool _anima = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_passo);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _anima = !MediaQuery.disableAnimationsOf(context) && !emTesteAutomatico;
    if (_anima) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  void _passo() {
    final d = _dedo;
    if (d != null) {
      // segue o dedo com um pequeno atraso (parece peso)
      _pos.value += (d - _pos.value) * .22;
    } else {
      final alvo = .5 + .62 * math.sin(_c.value * 2 * math.pi);
      _pos.value += (alvo - _pos.value) * .06;
    }
  }

  void _toque(Offset local) {
    _dedo = (local.dx / _largura).clamp(-.1, 1.1).toDouble();
    if (!_anima) _pos.value = _dedo!;
  }

  @override
  void dispose() {
    _c.dispose();
    _pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(widget.raio);
    return Container(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(color: widget.corSombra.withValues(alpha: .55), blurRadius: 46, offset: const Offset(0, 22), spreadRadius: -20),
          const BoxShadow(color: Color(0x80000000), blurRadius: 24, offset: Offset(0, 12), spreadRadius: -14),
        ],
      ),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) => _toque(e.localPosition),
        onPointerMove: (e) => _toque(e.localPosition),
        onPointerUp: (_) => _dedo = null,
        onPointerCancel: (_) => _dedo = null,
        child: ClipRRect(
          borderRadius: r,
          child: LayoutBuilder(builder: (context, c) {
            _largura = c.maxWidth <= 0 ? 1 : c.maxWidth;
            return Stack(children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: widget.cores, stops: const [0, .55, 1]),
                  ),
                ),
              ),
              // luz que vem do alto, à esquerda
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(center: const Alignment(-.95, -1.15), radius: 1.2, colors: [Colors.white.withValues(alpha: .22), Colors.white.withValues(alpha: 0)], stops: const [0, .7]),
                  ),
                ),
              ),
              const Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _Guilhoche())))),
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: ValueListenableBuilder<double>(
                      valueListenable: _pos,
                      builder: (_, p, __) => CustomPaint(painter: _Brilho(p)),
                    ),
                  ),
                ),
              ),
              // fio de luz na borda (mais forte em cima)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: r,
                      border: Border.all(color: Colors.white.withValues(alpha: .22)),
                    ),
                  ),
                ),
              ),
              widget.child,
            ]);
          }),
        ),
      ),
    );
  }
}

class _Guilhoche extends CustomPainter {
  const _Guilhoche();
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final linha = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = Colors.white.withValues(alpha: .085);
    // roseta: círculos iguais com o centro girando em volta de um ponto
    final centro = Offset(size.width * .93, size.height * .02);
    final raioG = size.height * .62;
    const n = 40;
    for (var k = 0; k < n; k++) {
      final a = k / n * 2 * math.pi;
      canvas.drawCircle(centro + Offset(math.cos(a), math.sin(a)) * raioG * .42, raioG * .7, linha);
    }
    // anel de fora, mais fino
    linha
      ..strokeWidth = .5
      ..color = Colors.white.withValues(alpha: .06);
    for (var k = 0; k < 60; k++) {
      final a = k / 60 * 2 * math.pi;
      canvas.drawCircle(centro + Offset(math.cos(a), math.sin(a)) * raioG * .95, raioG * .2, linha);
    }
    // linhas onduladas no pé
    final onda = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .6
      ..color = Colors.white.withValues(alpha: .07);
    for (var i = 0; i < 7; i++) {
      final y0 = size.height * (.80 + i * .035);
      final p = Path()..moveTo(0, y0);
      for (double x = 0; x <= size.width; x += 4) {
        p.lineTo(x, y0 + math.sin(x / 22 + i * .7) * 4 + math.sin(x / 61) * 3);
      }
      canvas.drawPath(p, onda);
    }
  }

  @override
  bool shouldRepaint(covariant _Guilhoche oldDelegate) => false;
}

class _Brilho extends CustomPainter {
  final double p;
  const _Brilho(this.p);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final r = Offset.zero & size;
    double s(double v) => v.clamp(0, 1).toDouble();
    // faixa inclinada: verde-água, branco e rosa (como a luz num holograma)
    canvas.drawRect(
      r,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = LinearGradient(
          begin: const Alignment(-1, -.55),
          end: const Alignment(1, .55),
          colors: const [Color(0x00FFFFFF), Color(0x1A5EF2E0), Color(0x2EFFFFFF), Color(0x1AF59AE8), Color(0x00FFFFFF)],
          stops: [s(p - .24), s(p - .09), s(p), s(p + .09), s(p + .24)],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(covariant _Brilho old) => old.p != p;
}
