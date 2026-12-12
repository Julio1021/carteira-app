// Efeito de vidro (temas "Vidro & Aurora", claro, e "Noite Boreal", escuro).
//
// Como funciona:
// - Cada tela pinta por trás uma "aurora": manchas grandes e bem suaves de
//   cor sobre o fundo ([FundoVidro]). No Noite Boreal a aurora se move devagar
//   (uma volta a cada 48 s) e fica parada quando o celular pede menos animações.
// - Os cartões são vidro fosco: película translúcida em degradê, borda que pega
//   a luz e uma sombra que fica só do lado de fora ([CaixaVidro]). Uma sombra
//   comum apareceria através do vidro e deixaria o cartão "sujo".
// - O que fica por cima do conteúdo que rola (menu de baixo, cabeçalhos
//   fixos, folhas) desfoca de verdade o que passa por trás ([PainelVidro]).

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../tema.dart';

/// Vidro escuro (Noite Boreal) em vez do vidro claro (Vidro & Aurora).
bool get vidroEscuro => G.site?.escuro ?? false;

/// Animações que nunca terminam travam os testes automáticos; lá ficam paradas.
bool get emTesteAutomatico => WidgetsBinding.instance.runtimeType.toString().contains('Test');

/// Película "branca" do vidro com a força [a] pensada para o vidro claro.
/// No vidro escuro vira um branco bem mais fraco (o mesmo papel, na noite).
Color veu(double a) => vidroEscuro ? Colors.white.withValues(alpha: (a * .13).clamp(0, 1).toDouble()) : Colors.white.withValues(alpha: a);

/// Fundo da aurora.
class FundoVidro extends StatefulWidget {
  final Widget child;
  const FundoVidro({super.key, required this.child});
  @override
  State<FundoVidro> createState() => _FundoVidroState();
}

class _FundoVidroState extends State<FundoVidro> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mover = vidroEscuro && !MediaQuery.disableAnimationsOf(context) && !emTesteAutomatico;
    if (mover) {
      _c ??= AnimationController(vsync: this, duration: const Duration(seconds: 48));
      if (!_c!.isAnimating) _c!.repeat();
    } else {
      _c?.stop();
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final escuro = vidroEscuro;
    final c = _c;
    return Stack(children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: c == null || !escuro
              ? CustomPaint(painter: _Aurora(escuro: escuro, fase: 0))
              : AnimatedBuilder(animation: c, builder: (_, __) => CustomPaint(painter: _Aurora(escuro: true, fase: c.value))),
        ),
      ),
      widget.child,
    ]);
  }
}

class _Aurora extends CustomPainter {
  final bool escuro;
  /// 0..1: em que ponto da volta lenta a aurora está.
  final double fase;
  const _Aurora({required this.escuro, required this.fase});

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: escuro
              ? const [Color(0xFF0E0F2A), Color(0xFF0A0C1F), Color(0xFF070816)]
              : const [Color(0xFFF3F0FF), Color(0xFFEEF2FC), Color(0xFFF5EFFA)],
          stops: const [0, .55, 1],
        ).createShader(r),
    );
    // o tamanho das manchas acompanha a largura (no computador não ficam enormes)
    final base = math.min(size.width, 560.0);
    final a = fase * 2 * math.pi;
    void mancha(double cx, double cy, double raio, Color c, {double dx = 0, double dy = 0, double k = 1}) {
      final centro = Offset(size.width * (cx + dx * math.sin(a * k)), size.height * (cy + dy * math.cos(a * k)));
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

    if (escuro) {
      // Noite Boreal: véus de violeta, verde-água e um fio de âmbar, sem
      // brigar com o texto (cores fortes só bem no alto e nas bordas).
      // Suavizada na repaginada "diário aberto": o texto agora fica direto
      // no fundo, então a aurora descansa um pouco mais o olho.
      mancha(.08, -.04, 1.10, const Color(0x665B3BFF), dx: .10, dy: .03); // violeta, no alto à esquerda
      mancha(1.00, .10, .95, const Color(0x4D14C8B4), dx: -.08, dy: .04, k: 2); // verde-água, à direita
      mancha(-.10, .52, .85, const Color(0x33C04BD8), dx: .06, dy: .05); // magenta, no meio
      mancha(1.04, .80, 1.00, const Color(0x383A5BFF), dx: -.05, dy: -.04, k: 2); // azul, embaixo
      mancha(.45, 1.06, .75, const Color(0x24FFB45C), dx: .08); // âmbar, no pé da tela
    } else {
      mancha(.02, .00, 1.05, const Color(0x7AA996FA)); // lilás, no alto à esquerda
      mancha(1.02, .17, .95, const Color(0x6674DDF5)); // azul-céu, à direita
      mancha(-.04, .55, .9, const Color(0x52F5A8D2)); // rosa, no meio à esquerda
      mancha(.98, .78, 1.05, const Color(0x528F98F6)); // índigo, embaixo à direita
      mancha(.40, 1.04, .8, const Color(0x36FBD38D)); // pêssego, no pé da tela
    }
  }

  @override
  bool shouldRepaint(covariant _Aurora old) => old.fase != fase || old.escuro != escuro;
}

/// Preenchimento do vidro fosco: película translúcida, mais clara no canto de cima.
LinearGradient gradienteVidro({double forca = 1}) => vidroEscuro
    ? LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: (.095 * forca).clamp(0, 1).toDouble()),
          Colors.white.withValues(alpha: (.035 * forca).clamp(0, 1).toDouble()),
        ],
      )
    : LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: (.76 * forca).clamp(0, 1).toDouble()),
          Colors.white.withValues(alpha: (.52 * forca).clamp(0, 1).toDouble()),
        ],
      );

/// Borda do vidro: um fio de luz.
Color get bordaVidro => vidroEscuro ? const Color(0x24FFFFFF) : const Color(0xE6FFFFFF);

/// Sombra macia, desenhada só do lado de fora do cartão.
class SombraFora extends StatelessWidget {
  final double raio;
  final Widget child;
  final double forca;
  const SombraFora({super.key, required this.raio, required this.child, this.forca = 1});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SombraFora(raio, forca, vidroEscuro), child: child);
}

class _SombraFora extends CustomPainter {
  final double raio, forca;
  final bool escuro;
  const _SombraFora(this.raio, this.forca, this.escuro);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || forca <= 0) return;
    final rr = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(raio));
    canvas.save();
    // recorta o próprio cartão: a sombra não aparece através do vidro
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(80))
      ..addRRect(rr));
    canvas.drawRRect(
      rr.shift(Offset(0, escuro ? 14 : 10)).deflate(6),
      Paint()
        ..color = (escuro ? const Color(0xFF000000) : const Color(0xFF3B2F9E)).withValues(alpha: (escuro ? .55 : .13) * forca)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, escuro ? 20 : 14),
    );
    canvas.drawRRect(
      rr.shift(const Offset(0, 1)),
      Paint()
        ..color = (escuro ? const Color(0xFF000000) : const Color(0xFF16183A)).withValues(alpha: (escuro ? .3 : .05) * forca)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SombraFora old) => old.raio != raio || old.forca != forca || old.escuro != escuro;
}

/// Fio de luz do vidro escuro: a borda de cima pega mais luz que a de baixo.
class _FioDeLuz extends CustomPainter {
  final double raio;
  const _FioDeLuz(this.raio);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rr = RRect.fromRectAndRadius((Offset.zero & size).deflate(.5), Radius.circular(raio));
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x4DFFFFFF), Color(0x17FFFFFF), Color(0x0DFFFFFF)],
          stops: [0, .35, 1],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _FioDeLuz old) => old.raio != raio;
}

/// Borda de vidro com luz vinda de cima (no vidro claro, nada muda).
Widget comFioDeLuz({required double raio, required Widget child}) =>
    vidroEscuro ? CustomPaint(foregroundPainter: _FioDeLuz(raio), child: child) : child;

/// Cartão de vidro fosco (sem desfoque: o fundo atrás já é suave).
class CaixaVidro extends StatelessWidget {
  final Widget child;
  final double raio;
  final bool sombra;
  final Clip clip;
  const CaixaVidro({super.key, required this.child, this.raio = 18, this.sombra = true, this.clip = Clip.none});
  @override
  Widget build(BuildContext context) {
    final escuro = vidroEscuro;
    final caixa = Container(
      clipBehavior: clip,
      decoration: BoxDecoration(
        gradient: gradienteVidro(),
        borderRadius: BorderRadius.circular(raio),
        border: escuro ? null : Border.all(color: bordaVidro),
      ),
      child: child,
    );
    final comLuz = comFioDeLuz(raio: raio, child: caixa);
    return sombra ? SombraFora(raio: raio, child: comLuz) : comLuz;
  }
}

/// Painel que desfoca o que passa por trás (menu de baixo, cabeçalhos fixos, folhas).
class PainelVidro extends StatelessWidget {
  final Widget child;
  final BorderRadius raio;
  final double desfoque;
  /// Opacidade da película por cima do desfoque.
  final double opacidade;
  final Border? borda;
  /// Sombra macia por fora (só faz sentido com cantos iguais).
  final bool sombra;
  const PainelVidro({super.key, required this.child, this.raio = BorderRadius.zero, this.desfoque = 22, this.opacidade = .62, this.borda, this.sombra = false});
  @override
  Widget build(BuildContext context) {
    final escuro = vidroEscuro;
    // no escuro a película é a própria noite (azul-tinta), com um brilho em cima
    const noite = Color(0xFF14163A);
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
              colors: escuro
                  ? [const Color(0xFF1D2050).withValues(alpha: math.min(1, opacidade + .12)), noite.withValues(alpha: opacidade)]
                  : [Colors.white.withValues(alpha: math.min(1, opacidade + .1)), Colors.white.withValues(alpha: opacidade)],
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
