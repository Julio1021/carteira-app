// Profundidade no movimento: a tela nova desliza por cima e a de trás recua e
// escurece; quando uma folha sobe, a tela inteira recua junto com o dedo.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'largo.dart';
import 'minimal.dart';
import 'movimento.dart' show semAnimacao;

/// Quanto a tela de trás está recuada (0 = no lugar, 1 = recuada por completo).
final recuo = ValueNotifier<double>(0);

/// Acompanha as folhas e janelas que abrem para mover a tela de trás.
class ObservaFolhas extends NavigatorObserver {
  final _vivas = <Animation<double>, double>{};

  void _conta() {
    var v = 0.0;
    _vivas.forEach((a, peso) => v = math.max(v, a.value * peso));
    recuo.value = v;
  }

  void _solta(Animation<double> a) {
    a.removeListener(_conta);
    _vivas.remove(a);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final peso = route is ModalBottomSheetRoute ? 1.0 : (route is RawDialogRoute ? .45 : 0.0);
    final a = route is ModalRoute ? route.animation : null;
    if (peso == 0 || a == null) return;
    _vivas[a] = peso;
    a.addListener(_conta);
    late final AnimationStatusListener fim;
    fim = (s) {
      if (s != AnimationStatus.dismissed) return;
      a.removeStatusListener(fim);
      _solta(a);
      _conta();
    };
    a.addStatusListener(fim);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final a = route is ModalRoute ? route.animation : null;
    if (a == null || !_vivas.containsKey(a)) return;
    _solta(a);
    WidgetsBinding.instance.addPostFrameCallback((_) => _conta());
  }
}

/// Transição das telas. No computador, a tela aberta fica numa coluna central.
class TransicaoProfunda extends PageTransitionsBuilder {
  const TransicaoProfunda();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 340);

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    // cada tela leva o próprio fundo por trás (as telas são transparentes)
    final tela = FundoMinimal(child: route.isFirst ? child : Estreito(child: child));
    if (semAnimacao(context)) return tela;
    return _Camada(entra: animation, sai: secondaryAnimation, deBaixo: route.fullscreenDialog, child: tela);
  }
}

class _Camada extends StatelessWidget {
  final Animation<double> entra, sai;
  final bool deBaixo;
  final Widget child;
  const _Camada({required this.entra, required this.sai, required this.deBaixo, required this.child});

  @override
  Widget build(BuildContext context) {
    final topo = MediaQuery.paddingOf(context).top;
    return AnimatedBuilder(
      animation: Listenable.merge([entra, sai, recuo]),
      child: RepaintBoundary(child: child),
      builder: (context, filho) {
        final e = Curves.fastEaseInToSlowEaseOut.transform(entra.value.clamp(0.0, 1.0));
        final s = Curves.fastEaseInToSlowEaseOut.transform(sai.value.clamp(0.0, 1.0));
        final r = Curves.easeOut.transform(recuo.value.clamp(0.0, 1.0));
        final escala = (1 - .06 * s) * (1 - .07 * r);
        final canto = math.max(34 * r, math.max(30 * s, e < 1 ? 30.0 : 0.0));
        return LayoutBuilder(builder: (context, k) {
          final w = k.maxWidth, h = k.maxHeight;
          return Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.identity()
              ..translateByDouble((deBaixo ? 0 : w * (1 - e)) - w * .22 * s, (deBaixo ? h * (1 - e) : 0) + (topo * .55 + 8) * r + h * .03 * s, 0, 1)
              ..scaleByDouble(escala, escala, 1, 1),
            child: DecoratedBox(
              // sombra da tela que entra sobre a de trás
              decoration: BoxDecoration(boxShadow: e < 1 && e > 0 ? const [BoxShadow(color: Color(0x8A000000), blurRadius: 36, spreadRadius: 2)] : null),
              child: ClipRRect(
                clipBehavior: canto > .1 ? Clip.antiAlias : Clip.none,
                borderRadius: BorderRadius.circular(canto),
                child: Stack(fit: StackFit.passthrough, children: [
                  filho!,
                  // a de trás escurece enquanto recua
                  if (s > 0) Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Color.fromRGBO(0, 0, 0, .5 * s)))),
                ]),
              ),
            ),
          );
        });
      },
    );
  }
}
