// Uma função escondida atrás de um botão: tocar faz o de sempre, segurar abre outra
// coisa. Uma luz verde dá a volta no botão (como nos cartões que mudam de visual) e,
// quando ela se fecha, a tela nova cresce de dentro dele. Ao sair, ela volta para lá.

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'largo.dart' show Estreito;
import 'minimal.dart' show FundoMinimal;
import 'movimento.dart' show semAnimacao;
import 'site.dart';
import 'visuais.dart' show VoltaDeLuz;
import 'vidro.dart' show mentaVidro;

class SegurarPara extends StatefulWidget {
  static const tempo = Duration(milliseconds: 1150);
  /// Canto do botão: a luz acompanha a borda dele.
  final double raio;
  /// Para o leitor de tela.
  final String dica;
  /// Recebe o centro do botão na tela.
  final ValueChanged<Offset> aoCompletar;
  final Widget child;
  const SegurarPara({super.key, required this.raio, required this.dica, required this.aoCompletar, required this.child});
  @override
  State<SegurarPara> createState() => _SegurarParaState();
}

class _SegurarParaState extends State<SegurarPara> with TickerProviderStateMixin {
  late final AnimationController _volta = AnimationController(vsync: this, duration: SegurarPara.tempo, reverseDuration: const Duration(milliseconds: 260));

  /// Quando a volta se fecha, a luz se espalha e some.
  late final AnimationController _clarao = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  Offset? _inicio;
  bool _desistiu = false, _fechou = false;

  @override
  void dispose() {
    _volta.dispose();
    _clarao.dispose();
    super.dispose();
  }

  void _desceu(PointerDownEvent e) {
    if (_fechou || _inicio != null) return;
    _inicio = e.position;
    _desistiu = false;
    _volta.forward(from: 0);
  }

  void _mexeu(PointerMoveEvent e) {
    final i = _inicio;
    if (i == null) return;
    final folga = MediaQuery.maybeGestureSettingsOf(context)?.touchSlop ?? kTouchSlop;
    if ((e.position - i).distance > folga) {
      _desistiu = true;
      _soltou();
    }
  }

  void _soltou([PointerEvent? _]) {
    _inicio = null;
    if (!_fechou) _volta.reverse();
  }

  void _completou() {
    if (_fechou || _desistiu) return;
    _inicio = null;
    HapticFeedback.heavyImpact();
    setState(() => _fechou = true);
    _clarao.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      _volta.value = 0;
      setState(() => _fechou = false);
    });
    final b = context.findRenderObject()! as RenderBox;
    widget.aoCompletar(b.localToGlobal(b.size.center(Offset.zero)));
  }

  @override
  Widget build(BuildContext context) => Semantics(
        onLongPressHint: widget.dica,
        child: Listener(
          onPointerDown: _desceu,
          onPointerMove: _mexeu,
          onPointerUp: _soltou,
          onPointerCancel: _soltou,
          child: RawGestureDetector(
            gestures: {
              LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(duration: SegurarPara.tempo, debugOwner: this),
                (g) => g.onLongPress = _completou,
              ),
            },
            child: AnimatedBuilder(
              animation: Listenable.merge([_volta, _clarao]),
              child: widget.child,
              builder: (context, filho) => CustomPaint(
                foregroundPainter: VoltaDeLuz(
                  raio: widget.raio,
                  // um toque comum não chega a acender a luz
                  volta: _fechou ? 1 : ((_volta.value - .15) / .85).clamp(0.0, 1.0).toDouble(),
                  forca: _fechou ? 1 - Curves.easeOut.transform(_clarao.value) : 1,
                  espalha: _fechou ? Curves.easeOutCubic.transform(_clarao.value) : 0,
                  escuro: S.escuro,
                ),
                child: filho,
              ),
            ),
          ),
        ),
      );
}

/// Tela que cresce em círculo a partir de [de] e, ao fechar, encolhe de volta.
class RotaDoBotao<T> extends PageRouteBuilder<T> {
  RotaDoBotao({required Offset de, required WidgetBuilder tela})
      : super(
          transitionDuration: const Duration(milliseconds: 480),
          reverseTransitionDuration: const Duration(milliseconds: 360),
          pageBuilder: (context, _, __) => tela(context),
          transitionsBuilder: (context, anima, _, child) {
            // as telas são transparentes: o fundo vem junto
            final cheia = FundoMinimal(child: Estreito(child: child));
            if (semAnimacao(context)) return cheia;
            return AnimatedBuilder(
              animation: anima,
              child: RepaintBoundary(child: cheia),
              builder: (context, filho) {
                final t = Curves.easeInOutCubicEmphasized.transform(anima.value);
                return CustomPaint(
                  foregroundPainter: _Borda(de, t, S.escuro),
                  child: ClipPath(clipper: _Circulo(de, t), clipBehavior: t < 1 ? Clip.antiAlias : Clip.none, child: filho),
                );
              },
            );
          },
        );
}

/// Raio do círculo no instante [t]: em 1 cobre até o canto mais longe.
double _raio(Offset de, Size s, double t) {
  final x = math.max(de.dx, s.width - de.dx), y = math.max(de.dy, s.height - de.dy);
  return math.sqrt(x * x + y * y) * t;
}

class _Circulo extends CustomClipper<Path> {
  final Offset de;
  final double t;
  const _Circulo(this.de, this.t);
  @override
  Path getClip(Size size) => Path()..addOval(Rect.fromCircle(center: de, radius: _raio(de, size, t)));
  @override
  bool shouldReclip(_Circulo o) => o.t != t || o.de != de;
}

/// A luz do botão segue na borda do círculo e se apaga no caminho.
class _Borda extends CustomPainter {
  final Offset de;
  final double t;
  final bool escuro;
  const _Borda(this.de, this.t, this.escuro);
  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final r = _raio(de, size, t), forca = 1 - t;
    final verde = escuro ? mentaVidro : const Color(0xFF16A34A);
    canvas.drawCircle(
      de,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..color = verde.withValues(alpha: .30 * forca)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawCircle(
      de,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = verde.withValues(alpha: .85 * forca),
    );
  }

  @override
  bool shouldRepaint(_Borda o) => o.t != t || o.de != de || o.escuro != escuro;
}
