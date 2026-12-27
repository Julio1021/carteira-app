// Animações do app: números que contam, troca de mês arrastando, confete, o tubo
// do limite e o balanço do que precisa ser conferido. Tudo respeita "reduzir
// animações" do celular.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'site.dart';
import 'vidro.dart';

/// false quando o celular pede menos animação (ou nos testes).
bool animacoesLigadas(BuildContext context) {
  if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) return false;
  return !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
}

// ───────────────────────── números que contam ─────────────────────────

/// Número que "rola" até o valor (como um placar). Na primeira vez conta a
/// partir de zero; depois, do valor antigo para o novo.
class NumeroAnimado extends StatelessWidget {
  final double valor;
  final String Function(double) formato;
  final TextStyle? style;
  final Duration duracao;
  const NumeroAnimado(this.valor, {super.key, required this.formato, this.style, this.duracao = const Duration(milliseconds: 900)});
  @override
  Widget build(BuildContext context) {
    if (!animacoesLigadas(context)) return Text(formato(valor), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: valor),
      duration: duracao,
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(formato(v), style: style),
    );
  }
}

// ───────────────────────── troca de mês arrastando ─────────────────────────

/// Arrastar para o lado troca o mês; o conteúdo desliza na direção certa.
class TrocaMesArrastando extends StatefulWidget {
  final String ym;
  final void Function(int direcao) aoTrocar; // -1 = mês anterior, +1 = próximo
  final Widget child;
  const TrocaMesArrastando({super.key, required this.ym, required this.aoTrocar, required this.child});
  @override
  State<TrocaMesArrastando> createState() => _TrocaMesArrastandoState();
}

class _TrocaMesArrastandoState extends State<TrocaMesArrastando> {
  double arrasto = 0;
  int direcao = 1;
  late String ymAnt = widget.ym;

  @override
  void didUpdateWidget(TrocaMesArrastando old) {
    super.didUpdateWidget(old);
    if (old.ym != widget.ym) {
      direcao = widget.ym.compareTo(old.ym) > 0 ? 1 : -1;
      ymAnt = old.ym;
    }
  }

  @override
  Widget build(BuildContext context) {
    final anima = animacoesLigadas(context);
    return GestureDetector(
      onHorizontalDragUpdate: (d) => setState(() => arrasto = (arrasto + d.delta.dx).clamp(-80, 80)),
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        final dir = (arrasto < -45 || v < -350) ? 1 : ((arrasto > 45 || v > 350) ? -1 : 0);
        setState(() => arrasto = 0);
        if (dir != 0) {
          HapticFeedback.selectionClick();
          widget.aoTrocar(dir);
        }
      },
      onHorizontalDragCancel: () => setState(() => arrasto = 0),
      child: AnimatedSlide(
        offset: Offset(arrasto / 900, 0),
        duration: Duration(milliseconds: arrasto == 0 ? 220 : 0),
        curve: Curves.easeOutCubic,
        child: !anima
            ? widget.child
            : AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (atual, anteriores) => Stack(alignment: Alignment.topCenter, children: [...anteriores, if (atual != null) atual]),
                transitionBuilder: (ch, a) {
                  final entrando = ch.key == ValueKey(widget.ym);
                  final de = Offset(entrando ? .35 * direcao : -.35 * direcao, 0);
                  return FadeTransition(
                    opacity: a,
                    child: SlideTransition(position: Tween(begin: de, end: Offset.zero).animate(a), child: ch),
                  );
                },
                child: KeyedSubtree(key: ValueKey(widget.ym), child: widget.child),
              ),
      ),
    );
  }
}

// ───────────────────────── confete ─────────────────────────

/// Solta um confete rápido por cima da tela (uma vez).
void soltarConfete(BuildContext context) {
  if (!animacoesLigadas(context)) return;
  final ov = Overlay.maybeOf(context);
  if (ov == null) return;
  late OverlayEntry e;
  e = OverlayEntry(builder: (_) => _Confete(aoFim: () => e.remove()));
  ov.insert(e);
  HapticFeedback.mediumImpact();
}

class _Confete extends StatefulWidget {
  final VoidCallback aoFim;
  const _Confete({required this.aoFim});
  @override
  State<_Confete> createState() => _ConfeteState();
}

class _ConfeteState extends State<_Confete> with SingleTickerProviderStateMixin {
  late final AnimationController an = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
    ..forward().whenComplete(widget.aoFim);
  final rnd = math.Random();
  late final pecas = [
    for (var i = 0; i < 90; i++)
      (
        x: rnd.nextDouble(),
        vx: (rnd.nextDouble() - .5) * .5,
        vy: -(.9 + rnd.nextDouble() * .9),
        giro: rnd.nextDouble() * 12,
        tam: 6 + rnd.nextDouble() * 6,
        cor: [const Color(0xFFF2C94C), const Color(0xFF34C47A), const Color(0xFF4F7BF2), const Color(0xFFE8664F), const Color(0xFFB56CF0), const Color(0xFF2BB3C0)][i % 6],
        atraso: rnd.nextDouble() * .15,
      ),
  ];

  @override
  void dispose() {
    an.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: an,
          builder: (_, __) => CustomPaint(size: MediaQuery.sizeOf(context), painter: _ConfetePainter(pecas, an.value)),
        ),
      );
}

class _ConfetePainter extends CustomPainter {
  final List<({double x, double vx, double vy, double giro, double tam, Color cor, double atraso})> pecas;
  final double t;
  _ConfetePainter(this.pecas, this.t);
  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pecas) {
      final tt = ((t - p.atraso) / (1 - p.atraso)).clamp(0.0, 1.0);
      if (tt <= 0) continue;
      // sobe a partir de baixo e cai com gravidade
      final x = (p.x + p.vx * tt) * size.width;
      final y = size.height * (1.02 + p.vy * tt * 1.1 + 1.25 * tt * tt);
      final alfa = tt > .8 ? (1 - tt) / .2 : 1.0;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.giro * tt);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: p.tam, height: p.tam * .55), const Radius.circular(1.5)),
        Paint()..color = p.cor.withValues(alpha: alfa),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfetePainter o) => o.t != t;
}

// ───────────────────────── tubo deitado ─────────────────────────

/// Tubo de vidro deitado com gel: quanto do limite já foi usado, o pino de "hoje"
/// (onde o gasto deveria estar) e a escala em reais embaixo.
class TuboLimite extends StatelessWidget {
  final double uso; // 0..1+
  final double? hoje; // 0..1
  final double limite;
  final String? rotuloHoje;
  const TuboLimite({super.key, required this.uso, required this.limite, this.hoje, this.rotuloHoje});

  @override
  Widget build(BuildContext context) {
    final hj = hoje;
    final esc = S.escuro;
    final cor = uso > 1
        ? S.neg
        : (hj == null || uso <= hj + .02 ? (esc ? const Color(0xFF34B86A) : const Color(0xFF2FAE58)) : (esc ? const Color(0xFFE5A03A) : const Color(0xFFE09A2B)));
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: animacoesLigadas(context) ? 0 : uso, end: uso),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeOutCubic,
      builder: (_, u, __) => CustomPaint(
        size: Size(double.infinity, hj == null ? 72 : 94),
        painter: _TuboPainter(uso: u, hoje: hj, limite: limite, cor: cor, texto: S.muted, tinta: S.ink, escuro: esc, px: 1 / MediaQuery.devicePixelRatioOf(context), rotuloHoje: rotuloHoje ?? 'hoje'),
      ),
    );
  }
}

class _TuboPainter extends CustomPainter {
  final double uso, limite, px;
  final double? hoje;
  final Color cor, texto, tinta;
  final bool escuro;
  final String rotuloHoje;
  _TuboPainter({required this.uso, required this.hoje, required this.limite, required this.cor, required this.texto, required this.tinta, required this.escuro, required this.px, required this.rotuloHoje});

  String _mil(double v) {
    if (v <= 0) return 'R\$ 0';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1).replaceAll('.', ',').replaceAll(',0', '')} mil';
    return 'R\$ ${v.round()}';
  }

  TextPainter _t(String t, double tam, Color c, [FontWeight peso = FontWeight.w500]) =>
      TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: 'Outfit', fontSize: tam, fontWeight: peso, color: c)), textDirection: TextDirection.ltr)..layout();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final y0 = hoje == null ? 4.0 : 26.0;
    const h = 38.0, folga = 3.5;
    canvas.save();
    canvas.translate(0, y0);
    pintarVidro(canvas, Size(w, h), ReceitaVidro(tipo: TipoVidro.poco, escuro: escuro, raio: h / 2, esp: 0), px: px);
    const hg = h - 2 * folga;
    final wg = math.max(hg, (w - 2 * folga) * uso.clamp(0.0, 1.0));
    if (uso > 0.001) {
      canvas.save();
      canvas.translate(folga, folga);
      pintarVidro(canvas, Size(wg, hg), ReceitaVidro(tipo: TipoVidro.gema, escuro: escuro, raio: hg / 2, esp: 0, bisel: 11, forca: .6, cor: cor), px: px);
      canvas.restore();
    }
    // a % vai na ponta do gel (ou logo depois, se ele ainda é curto)
    final cabe = wg > 74;
    final pct = _t('${(uso * 100).round()}%', 16, cabe ? Colors.white : tinta, FontWeight.w600);
    pct.paint(canvas, Offset(cabe ? folga + wg - pct.width - 13 : folga + wg + 9, (h - pct.height) / 2));
    canvas.restore();

    // escala em reais
    for (final q in [0.0, .25, .5, .75, 1.0]) {
      final x = 17 + (w - 34) * q;
      canvas.drawLine(
        Offset(x, y0 + h + 5),
        Offset(x, y0 + h + 9),
        Paint()
          ..color = texto.withValues(alpha: .5)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );
      final tp = _t(_mil(limite * q), 12, texto);
      tp.paint(canvas, Offset((x - tp.width / 2).clamp(0, w - tp.width), y0 + h + 13));
    }

    // pino de hoje
    final hj = hoje;
    if (hj != null) {
      final x = folga + (w - 2 * folga) * hj.clamp(0, 1);
      final p = Paint()..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x, y0 - 1), Offset(x, y0 + h + 2.5), p..strokeWidth = 6..color = Colors.black.withValues(alpha: escuro ? .5 : .2));
      canvas.drawLine(Offset(x, y0 - 3), Offset(x, y0 + h + 1), p..strokeWidth = 3.4..color = escuro ? Colors.white : const Color(0xFF16181B));
      final tp = _t(rotuloHoje, 13, tinta, FontWeight.w600);
      tp.paint(canvas, Offset((x - tp.width / 2).clamp(0, w - tp.width), y0 - 24));
    }
  }

  @override
  bool shouldRepaint(_TuboPainter o) => o.uso != uso || o.cor != cor || o.hoje != hoje || o.escuro != escuro || o.px != px || o.limite != limite;
}

/// Marca o tempo do que se repete (balanço, pulso): tudo bate junto e, entre uma
/// batida e outra, a tela fica parada de verdade, sem gastar bateria.
class Compasso {
  static const passo = Duration(milliseconds: 2600);
  static final _ouvintes = <void Function(int batida)>{};
  static Timer? _relogio;
  static int _n = 0;

  static void entrar(void Function(int batida) f) {
    _ouvintes.add(f);
    if (_relogio == null) _marca();
  }

  static void sair(void Function(int batida) f) {
    _ouvintes.remove(f);
    if (_ouvintes.isNotEmpty) return;
    _relogio?.cancel();
    _relogio = null;
  }

  static void _marca() {
    _relogio = Timer(passo, () {
      _n++;
      for (final o in _ouvintes.toList()) {
        o(_n);
      }
      // a próxima batida só começa a contar depois de um quadro desenhado: com o
      // app em segundo plano não há quadro, então nada fica rodando
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (_ouvintes.isEmpty || (_relogio?.isActive ?? false)) return;
        _marca();
      });
    });
  }
}

/// Balança o filho de tempos em tempos (um "chacoalhão" a cada batida do
/// [Compasso]), para chamar atenção para algo que precisa ser conferido.
class Balanca extends StatefulWidget {
  final Widget child;
  final bool ligado;
  const Balanca({super.key, required this.child, this.ligado = true});
  @override
  State<Balanca> createState() => _BalancaState();
}

class _BalancaState extends State<Balanca> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  bool _roda = false;

  void _bate(int _) => a.forward(from: 0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(Balanca old) {
    super.didUpdateWidget(old);
    _ajustar();
  }

  void _ajustar() {
    final roda = widget.ligado && animacoesLigadas(context);
    if (roda == _roda) return;
    _roda = roda;
    if (roda) {
      Compasso.entrar(_bate);
      a.forward(from: 0);
    } else {
      Compasso.sair(_bate);
      a.value = 0;
    }
  }

  @override
  void dispose() {
    if (_roda) Compasso.sair(_bate);
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.ligado) return widget.child;
    return AnimatedBuilder(
      animation: a,
      child: widget.child,
      builder: (_, c) {
        final t = a.value;
        final f = t <= 0 ? 0.0 : math.min(t / .1, 1.0) * (1 - t);
        final ang = .24 * math.sin(t * math.pi * 3.5) * f;
        return Transform.rotate(angle: ang, child: Transform.scale(scale: 1 + .08 * f, child: c));
      },
    );
  }
}
