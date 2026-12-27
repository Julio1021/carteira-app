// Gráfico de rosca: fatias de gel dentro de um trilho cavado no cartão, com um
// respiro entre elas, entrada animada e toque por fatia.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'anel.dart';
import 'site.dart';

class RoscaModerna extends StatefulWidget {
  final List<double> valores;
  final List<Color> cores;
  final double tam;

  /// Espessura do anel, em fração do raio (0,2 = 20%).
  final double espessura;

  /// Fatia em destaque controlada por fora (opcional).
  final int? selecionado;
  final ValueChanged<int?>? onToque;

  /// true: a fatia destacada vem só de [selecionado] (quem usa guarda o estado).
  final bool controlado;

  /// Conteúdo do meio; recebe a fatia tocada (ou null).
  final Widget Function(int? sel)? centro;

  const RoscaModerna({
    super.key,
    required this.valores,
    required this.cores,
    this.tam = 200,
    this.espessura = .235,
    this.selecionado,
    this.onToque,
    this.controlado = false,
    this.centro,
  });

  @override
  State<RoscaModerna> createState() => _RoscaModernaState();
}

class _RoscaModernaState extends State<RoscaModerna> with SingleTickerProviderStateMixin {
  late final AnimationController an = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  int? toque;
  List<(double ini, double fim)> faixas = const [];

  int? get sel => widget.controlado ? widget.selecionado : toque;

  @override
  void initState() {
    super.initState();
    final semAnim = WidgetsBinding.instance.runtimeType.toString().contains('Test') || WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (semAnim) {
      an.value = 1;
    } else {
      an.forward();
    }
  }

  @override
  void didUpdateWidget(RoscaModerna old) {
    super.didUpdateWidget(old);
    if (old.valores.length != widget.valores.length) toque = null;
  }

  @override
  void dispose() {
    an.dispose();
    super.dispose();
  }

  void _tocar(Offset p) {
    final r = widget.tam / 2;
    final c = Offset(r, r);
    final d = (p - c).distance;
    final esp = r * widget.espessura;
    int? achou;
    if (d >= r - esp * 2.2 && d <= r + 6) {
      var ang = math.atan2(p.dy - c.dy, p.dx - c.dx) + math.pi / 2;
      if (ang < 0) ang += 2 * math.pi;
      for (var i = 0; i < faixas.length; i++) {
        final (a, b) = faixas[i];
        if (ang >= a && ang <= b) achou = i;
      }
      // toque no respiro entre duas fatias: pega a mais próxima
      if (achou == null && faixas.isNotEmpty) {
        var melhor = 9.0;
        for (var i = 0; i < faixas.length; i++) {
          final (a, b) = faixas[i];
          final m = (ang - (a + b) / 2).abs();
          if (m < melhor) {
            melhor = m;
            achou = i;
          }
        }
      }
    }
    final novo = achou == sel ? null : achou;
    setState(() => toque = novo);
    widget.onToque?.call(novo);
  }

  @override
  Widget build(BuildContext context) {
    final tam = widget.tam;
    return SizedBox(
      width: tam,
      height: tam,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => _tocar(d.localPosition),
        child: Stack(alignment: Alignment.center, children: [
          AnimatedBuilder(
            animation: an,
            builder: (_, __) => CustomPaint(
              size: Size(tam, tam),
              painter: _RoscaPainter(
                valores: widget.valores,
                cores: widget.cores,
                espessura: widget.espessura,
                progresso: Curves.easeOutCubic.transform(an.value),
                sel: sel,
                escuro: S.escuro,
                px: 1 / MediaQuery.devicePixelRatioOf(context),
                aoMedir: (f) => faixas = f,
              ),
            ),
          ),
          if (widget.centro != null)
            Padding(
              padding: EdgeInsets.all(tam * (widget.espessura + .06)),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .9, end: 1.0).animate(a), child: c)),
                child: KeyedSubtree(key: ValueKey(sel), child: widget.centro!(sel)),
              ),
            ),
        ]),
      ),
    );
  }
}

class _RoscaPainter extends CustomPainter {
  final List<double> valores;
  final List<Color> cores;
  final double espessura, progresso, px;
  final int? sel;
  final bool escuro;
  final void Function(List<(double, double)>) aoMedir;
  _RoscaPainter({required this.valores, required this.cores, required this.espessura, required this.progresso, required this.sel, required this.escuro, required this.px, required this.aoMedir});

  @override
  void paint(Canvas canvas, Size size) {
    final r0 = size.width / 2;
    final trilho = r0 * espessura;
    final esp = trilho - 6; // o gel fica 3 para dentro do trilho
    final r = r0 - trilho / 2 - 1;
    final c = Offset(r0, r0);
    final idx = [for (var i = 0; i < valores.length; i++) if (valores[i] > 0) i];
    final tot = idx.fold<double>(0, (a, i) => a + valores[i]);
    pintarArco(canvas, centro: c, raio: r, largura: trilho, inicio: 0, varre: 2 * math.pi, px: px);
    if (tot <= 0) {
      aoMedir(const []);
      return;
    }
    final circ = 2 * math.pi * r;
    const gap = 4.0;
    final n = idx.length;
    final util = circ - n * gap;
    final minL = esp * .62; // fatia minúscula ainda aparece
    // comprimento de cada fatia, garantindo o mínimo e redistribuindo o resto
    final fr = [for (final i in idx) valores[i] / tot];
    final comp = List<double>.filled(n, 0);
    var restante = util;
    var somaFr = 1.0;
    final fixos = <int>{};
    for (var it = 0; it < 3; it++) {
      for (var k = 0; k < n; k++) {
        if (fixos.contains(k)) continue;
        final l = restante * fr[k] / somaFr;
        if (l < minL) {
          fixos.add(k);
          comp[k] = minL;
        }
      }
      restante = util - fixos.length * minL;
      somaFr = [for (var k = 0; k < n; k++) if (!fixos.contains(k)) fr[k]].fold<double>(0, (a, b) => a + b);
      if (somaFr <= 0) break;
    }
    for (var k = 0; k < n; k++) {
      if (!fixos.contains(k)) comp[k] = restante * fr[k] / somaFr;
    }
    if (n == 1) comp[0] = circ; // uma fatia só: anel inteiro
    final limite = 2 * math.pi * progresso;
    var ang = 0.0; // a partir do topo
    final faixas = <(double, double)>[];
    for (var k = 0; k < n; k++) {
      final i = idx[k];
      final fatia = comp[k] / r;
      final vao = n == 1 ? 0.0 : gap / r;
      faixas.add((ang, ang + fatia + vao));
      final a0 = ang + vao / 2;
      ang += fatia + vao;
      if (a0 >= limite) continue;
      final destaque = sel == i;
      final apagada = sel != null && !destaque;
      pintarArco(
        canvas,
        centro: c,
        raio: r,
        largura: destaque ? esp + 5 : esp,
        inicio: -math.pi / 2 + a0,
        varre: math.min(fatia, limite - a0),
        px: px,
        cores: [cores[i % cores.length]],
        canto: 4.5,
        bisel: 6,
        brilho: apagada ? 0 : (destaque ? .9 : .4),
        alfa: apagada ? .30 : 1,
      );
    }
    aoMedir(faixas);
  }

  @override
  bool shouldRepaint(_RoscaPainter o) => o.progresso != progresso || o.sel != sel || o.valores != valores || o.cores != cores || o.escuro != escuro || o.px != px;
}

/// Centro padrão: rótulo pequeno em cima e valor grande embaixo (encolhe para caber).
class CentroRosca extends StatelessWidget {
  final String rotulo, valor;
  final String? sub;
  final Color? cor;
  const CentroRosca({super.key, required this.rotulo, required this.valor, this.sub, this.cor});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(rotulo, textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 14, color: S.muted, height: 1.2)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(valor, style: TextStyle(fontFamily: S.fonteNum, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -.4, color: S.ink)),
        ),
        if (sub != null) Text(sub!, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: S.muted)),
      ]);
}
