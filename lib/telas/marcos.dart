// Marcos do patrimônio: cartão no Patrimônio, a tela com a trilha e a
// comemoração em tela cheia quando um marco novo é alcançado.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dados/marcos.dart';
import '../dados/patrimonio.dart';
import '../dados/repo.dart';
import '../util/fmt.dart';
import '../widgets/animado.dart' show Compasso, animacoesLigadas;
import '../widgets/cenas_marco.dart';
import '../widgets/comum.dart';
import '../widgets/minimal.dart';
import '../widgets/site.dart';
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import '../widgets/movimento.dart';

Color get _verde => S.escuro ? S.limao : const Color(0xFF3F6212);
Color get _fioVerde => S.escuro ? S.limao.withValues(alpha: .55) : const Color(0xFF65A30D).withValues(alpha: .55);
/// Cor do gel das barras e da trilha.
Color get _gel => S.escuro ? const Color(0xFF8FDB55) : const Color(0xFF6DBE2F);

/// Vitrine da cena: um rebaixo verde com a borda acesa.
Widget _vitrine({required double tam, required double raio, required Widget child}) => Container(
      width: tam,
      height: tam,
      decoration: S.poco(raio: raio, cor: S.limao.withValues(alpha: S.escuro ? .08 : .16)),
      foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(raio), border: Border.all(color: _fioVerde, width: 1.4)),
      child: ClipRRect(borderRadius: BorderRadius.circular(raio), child: child),
    );

void abrirMarcos(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaMarcos()));

// ------------------------------------------------------------ comemoração
bool _verificando = false;

/// Confere se a carteira passou de um marco novo e comemora (uma vez por marco).
/// Na primeira vez que roda, comemora o maior marco que você já tem.
Future<void> verificarMarcos(NavigatorState nav, Repo repo) async {
  if (_verificando) return;
  if (kIsWeb && Uri.base.queryParameters['demo'] == '1') return; // prints da versão de exemplo
  if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) return;
  _verificando = true;
  try {
    final c = calcularCarteira(repo);
    if (c.vazia) return;
    final s = SituacaoMarcos.de(c);
    final sp = await SharedPreferences.getInstance();
    final antes = sp.getInt('marcosComemorados');
    if (s.alcancados > (antes ?? 0)) {
      await sp.setInt('marcosComemorados', s.alcancados);
      if (!nav.mounted) return;
      final m = Marco(s.alcancados - 1);
      comemorarMarco(nav, m, data: s.datas[m.i], outros: antes == null ? 0 : s.alcancados - 1 - antes, jaTinha: antes == null);
    } else if (antes == null) {
      await sp.setInt('marcosComemorados', s.alcancados);
    }
  } finally {
    _verificando = false;
  }
}

/// Comemoração em tela cheia: a cena do marco, confete, o valor contando e uma frase.
/// [replay]: revendo um marco já alcançado (a partir da trilha).
Future<void> comemorarMarco(NavigatorState nav, Marco m, {String? data, int outros = 0, bool replay = false, bool jaTinha = false}) =>
    nav.push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => _Festa(marco: m, data: data, outros: outros, replay: replay, jaTinha: jaTinha),
      transitionsBuilder: (_, a, __, filho) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: filho),
    ));

class _Festa extends StatefulWidget {
  final Marco marco;
  final String? data;
  final int outros;
  final bool replay, jaTinha;
  const _Festa({required this.marco, this.data, this.outros = 0, this.replay = false, this.jaTinha = false});
  @override
  State<_Festa> createState() => _FestaState();
}

class _FestaState extends State<_Festa> with TickerProviderStateMixin {
  late final AnimationController _entra = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late final Ticker _ticker;
  final _t = ValueNotifier<double>(0);
  bool _parada = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      _t.value = d.inMicroseconds / 1e6;
      if (_t.value > 6) _ticker.stop();
    });
    _vibrar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _parada = (MediaQuery.maybeDisableAnimationsOf(context) ?? false) || WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (_parada) {
      _entra.value = 1;
      _t.value = 6;
    } else if (!_entra.isAnimating && _entra.value == 0) {
      _entra.forward();
      _ticker.start();
    }
  }

  /// Vibração em ritmo de comemoração (mais longa nos marcos redondos).
  Future<void> _vibrar() async {
    HapticFeedback.heavyImpact();
    var antes = 0;
    for (final (ms, forte) in [(160, false), (320, true), (520, false), if (widget.marco.grande || widget.marco.milhao) ...[(760, true), (980, false), (1180, true)]]) {
      await Future<void>.delayed(Duration(milliseconds: ms - antes));
      antes = ms;
      if (!mounted) return;
      forte ? HapticFeedback.mediumImpact() : HapticFeedback.lightImpact();
    }
  }

  @override
  void dispose() {
    _entra.dispose();
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  Animation<double> _fatia(double a, double b, [Curve curva = Curves.easeOutCubic]) => CurvedAnimation(parent: _entra, curve: Interval(a, b, curve: curva));

  Widget _surge(double a, double b, Widget filho, {double desloca = 18}) {
    final an = _fatia(a, b);
    return AnimatedBuilder(
      animation: an,
      builder: (_, f) => Opacity(opacity: an.value, child: Transform.translate(offset: Offset(0, (1 - an.value) * desloca), child: f)),
      child: filho,
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.marco;
    final cor = corDaFaixa(m.faixa);
    final larg = MediaQuery.sizeOf(context).width;
    final tam = math.min(larg * .74, 300.0);
    final rotulo = widget.replay ? 'Marco alcançado' : (widget.jaTinha ? 'Você já chegou aqui' : 'Novo marco');
    final mil = m.valor < 1000000;

    return Material(
      type: MaterialType.transparency,
      child: Stack(children: [
        // palco: fundo escuro desfocado com a luz da cor da faixa
        Positioned.fill(
          child: GestureDetector(
            onTap: () {
              if (_entra.value > .8) Navigator.of(context).maybePop();
            },
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -.32),
                    radius: 1.05,
                    colors: [Color.lerp(const Color(0xFF0E0F11), cor, .22)!.withValues(alpha: .96), const Color(0xF20B0C0E), const Color(0xFA08090A)],
                    stops: const [0, .55, 1],
                  ),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _surge(
                  0,
                  .3,
                  Vidro(
                    tipo: TipoVidro.botao,
                    escuro: true,
                    raio: 99,
                    esp: 3,
                    forca: .8,
                    cor: Color.lerp(cor, Colors.black, .35)!.withValues(alpha: .52),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.auto_awesome_rounded, size: 17, color: Color.lerp(cor, Colors.white, .35)),
                      const SizedBox(width: 9),
                      Text(rotulo, style: TextStyle(fontFamily: 'Outfit', fontSize: 16, fontWeight: FontWeight.w600, color: Color.lerp(cor, Colors.white, .5))),
                    ]),
                  ),
                ),
                const SizedBox(height: 6),
                // a cena entra crescendo com um quique
                AnimatedBuilder(
                  animation: _fatia(0, .55, Curves.elasticOut),
                  builder: (_, f) => Transform.scale(scale: .5 + .5 * _fatia(0, .55, Curves.elasticOut).value, child: f),
                  child: CenaAnimada(marco: m, tamanho: tam, comEntrada: !_parada, parada: _parada),
                ),
                const SizedBox(height: 4),
                _surge(
                  .2,
                  .55,
                  mil
                      ? TweenAnimationBuilder<double>(
                          tween: Tween(begin: _parada ? m.valor / 1000 : (m.i == 0 ? 0 : valorMarco(m.i - 1) / 1000), end: m.valor / 1000),
                          duration: Duration(milliseconds: _parada ? 0 : 1300),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, __) => Text('R\$ ${v.round()} mil', style: const TextStyle(fontFamily: 'Outfit', fontSize: 50, fontWeight: FontWeight.w800, letterSpacing: -1.6, color: Colors.white, height: 1.05)),
                        )
                      : FittedBox(fit: BoxFit.scaleDown, child: Text(m.nome, style: const TextStyle(fontFamily: 'Outfit', fontSize: 46, fontWeight: FontWeight.w800, letterSpacing: -1.4, color: Colors.white))),
                ),
                const SizedBox(height: 8),
                _surge(.3, .65, Text(m.titulo, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Outfit', fontSize: 23, fontWeight: FontWeight.w700, color: cor))),
                const SizedBox(height: 10),
                _surge(
                  .38,
                  .75,
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Text(m.frase, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Outfit', fontSize: 16.5, color: Color(0xFFC9CAD0), height: 1.45)),
                  ),
                ),
                if (widget.data != null || widget.outros > 0 || m.faixa > 0) ...[
                  const SizedBox(height: 14),
                  _surge(
                    .45,
                    .8,
                    Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                      if (m.faixa > 0) _Etiqueta(icone: Icons.military_tech_rounded, texto: 'Nível ${m.nivel}', cor: cor),
                      if (widget.data != null) _Etiqueta(icone: Icons.event_rounded, texto: 'Alcançado em ${dataBr(widget.data!)}', cor: Colors.white),
                      if (widget.outros > 0) _Etiqueta(icone: Icons.bolt_rounded, texto: widget.outros == 1 ? 'e passou de mais 1 marco junto' : 'e passou de mais ${widget.outros} marcos juntos', cor: cor),
                    ]),
                  ),
                ],
                const SizedBox(height: 26),
                _surge(
                  .55,
                  .9,
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Column(children: [
                      _BotaoFesta(texto: widget.replay ? 'Fechar' : 'Continuar', onTap: () => Navigator.of(context).maybePop()),
                      if (!widget.replay) ...[
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () {
                            final nav = Navigator.of(context);
                            nav.pop();
                            nav.push(MaterialPageRoute(builder: (_) => const TelaMarcos()));
                          },
                          child: Text('Ver meus marcos', style: TextStyle(fontFamily: 'Outfit', fontSize: 15.5, fontWeight: FontWeight.w600, color: cor)),
                        ),
                      ],
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
        // confete por cima de tudo
        if (!_parada) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Confete(_t, cor, forte: m.grande || m.milhao)))),
      ]),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  final IconData icone;
  final String texto;
  final Color cor;
  const _Etiqueta({required this.icone, required this.texto, required this.cor});
  @override
  Widget build(BuildContext context) => Vidro(
        tipo: TipoVidro.poco,
        escuro: true,
        raio: 99,
        padding: const EdgeInsets.fromLTRB(14, 9, 17, 10),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icone, size: 17, color: cor),
          const SizedBox(width: 9),
          Flexible(child: Text(texto, style: const TextStyle(fontFamily: 'Outfit', fontSize: 14.5, color: Colors.white))),
        ]),
      );
}

class _BotaoFesta extends StatelessWidget {
  final String texto;
  final VoidCallback onTap;
  const _BotaoFesta({required this.texto, required this.onTap});
  @override
  Widget build(BuildContext context) => Vidro(
        tipo: TipoVidro.gema,
        raio: 99,
        esp: 4,
        escuro: true,
        cor: const Color(0xFFF4F4F5),
        altura: 56,
        onTap: onTap,
        child: Center(child: Text(texto, style: const TextStyle(fontFamily: 'Outfit', fontSize: 17, fontWeight: FontWeight.w600, color: Color(0xFF131416)))),
      );
}

// ------------------------------------------------------- cartão no Patrimônio
/// Confete: duas explosões saindo de baixo dos lados e uma chuva que vai parando.
class _Confete extends CustomPainter {
  final ValueNotifier<double> t;
  final Color cor;
  final bool forte;
  _Confete(this.t, this.cor, {this.forte = false}) : super(repaint: t);

  static double _r(int i) {
    final v = math.sin(i * 91.7 + 17.3) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final tempo = t.value;
    if (tempo >= 6) return;
    final cores = [cor, const Color(0xFFC2F23C), const Color(0xFF5EDB8A), const Color(0xFFF7C948), Colors.white, const Color(0xFF22B573)];
    final n = forte ? 150 : 100;
    for (var i = 0; i < n; i++) {
      // metade sai do canto esquerdo, metade do direito
      final esq = i.isEven;
      final atraso = _r(i + 5) * .35 + (forte && i % 3 == 0 ? .9 : 0);
      final tt = tempo - atraso;
      if (tt <= 0) continue;
      final ang = (esq ? -math.pi / 2 + .25 + _r(i) * .75 : -math.pi / 2 - .25 - _r(i) * .75);
      final v = s.height * (.95 + _r(i + 11) * .65);
      final x0 = esq ? s.width * .05 : s.width * .95;
      final y0 = s.height * .98;
      final g = s.height * 1.25;
      final arrasto = math.exp(-tt * 1.1);
      final vx = math.cos(ang) * v, vy = math.sin(ang) * v;
      final x = x0 + vx * (1 - arrasto) / 1.1 + math.sin(tt * 3 + i) * 14;
      final y = y0 + vy * (1 - arrasto) / 1.1 + .5 * g * tt * tt * .45;
      if (y > s.height + 20) continue;
      final some = tempo > 4.6 ? (1 - (tempo - 4.6) / 1.4).clamp(0.0, 1.0) : 1.0;
      // profundidade: os de longe são miúdos e apagados; os de perto, grandes e
      // fora de foco
      final z = _r(i + 21);
      final esc = .55 + z * z * 1.75;
      final giro = math.cos(tt * (5 + _r(i + 7) * 5) + i);
      final base = cores[i % cores.length];
      final p = Paint()
        // a face virada para a luz fica mais clara que a de trás
        ..color = Color.lerp(base, giro > 0 ? Colors.white : Colors.black, .22 * giro.abs())!.withValues(alpha: (.45 + .5 * math.min(1, z * 1.8)) * some);
      if (z > .86) p.maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(tt * (3 + _r(i + 3) * 6) + i);
      canvas.scale(esc);
      // gira em 3D: a largura "pisca"
      final w = 8 * giro.abs() + 1.5;
      if (i % 4 == 0) {
        canvas.drawCircle(Offset.zero, 3.2, p);
      } else {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: 5), const Radius.circular(1.2)), p);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Confete o) => false;
}

/// Cartão "Próximo marco" (Patrimônio): a cena do último marco alcançado,
/// quanto falta para o próximo e a barra. Também confere marcos novos.
class CartaoMarcos extends StatefulWidget {
  final Carteira c;
  const CartaoMarcos({super.key, required this.c});
  @override
  State<CartaoMarcos> createState() => _CartaoMarcosState();
}

class _CartaoMarcosState extends State<CartaoMarcos> {
  @override
  void initState() {
    super.initState();
    _conferir();
  }

  @override
  void didUpdateWidget(CartaoMarcos old) {
    super.didUpdateWidget(old);
    if ((old.c.total - widget.c.total).abs() > .005) _conferir();
  }

  void _conferir() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        verificarMarcos(Navigator.of(context, rootNavigator: true), RepoScope.ler(context));
      });

  @override
  Widget build(BuildContext context) {
    final s = SituacaoMarcos.de(widget.c);
    final ult = s.ultimo;
    final prox = s.proximo;
    return Semantics(
      button: true,
      label: 'Próximo marco: ${prox.nome}. ${(s.progresso * 100).floor()}% do caminho. Toque para ver seus marcos.',
      child: CartaoVidro(
          onTap: () {
            HapticFeedback.selectionClick();
            abrirMarcos(context);
          },
          padding: const EdgeInsets.fromLTRB(13, 13, 16, 14),
          child: Row(children: [
            _vitrine(
              tam: 84,
              raio: 20,
              child: ult != null ? CenaAnimada(marco: ult, tamanho: 84, zoom: 1.22) : CenaAnimada(marco: prox, tamanho: 84, silhueta: true, zoom: 1.15),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text('Próximo marco', style: TextStyle(fontFamily: 'Outfit', fontSize: 13.5, color: S.muted)),
                  const Spacer(),
                  Icon(Icons.chevron_right_rounded, size: 20, color: S.muted),
                ]),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(prox.nome, maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 23, fontWeight: FontWeight.w700, letterSpacing: -.4, color: S.ink, height: 1.2)),
                ),
                const SizedBox(height: 8),
                TuboVidro(s.progresso, cor: _gel, duracao: const Duration(milliseconds: 1200)),
                const SizedBox(height: 7),
                Row(children: [
                  Text('${(s.progresso * 100).floor()}% do caminho', style: TextStyle(fontFamily: 'Outfit', fontSize: 13, fontWeight: FontWeight.w600, color: _verde)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text('faltam ${brl(s.falta)}', maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 13, color: S.muted)),
                    ),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
    );
  }
}

// --------------------------------------------------------------- a tela
class TelaMarcos extends StatelessWidget {
  const TelaMarcos({super.key});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final c = calcularCarteira(repo);
    final s = SituacaoMarcos.de(c);
    final nav = Navigator.of(context);
    // trilha: tudo até 3 marcos depois do próximo (pelo menos a primeira faixa)
    final ate = math.max(s.alcancados + 4, 5);
    final itens = <Widget>[];
    for (var i = 0; i < ate; i++) {
      final m = Marco(i);
      if (m.degrau == 0) {
        itens.add(Padding(
          padding: EdgeInsets.fromLTRB(4, i == 0 ? 0 : 18, 4, 10),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
              decoration: botaoVidro(esp: 2, forca: .6, cor: corDaFaixa(m.faixa).withValues(alpha: S.escuro ? .26 : .34)),
              child: Text('Nível ${m.nivel}', style: TextStyle(fontFamily: 'Outfit', fontSize: 13.5, fontWeight: FontWeight.w600, color: S.escuro ? Color.lerp(corDaFaixa(m.faixa), Colors.white, .5) : S.ink)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                m.faixa == 0 ? 'até R\$ 100 mil' : 'de ${nomeValorMarco(m.faixa * 100000.0)} a ${nomeValorMarco((m.faixa + 1) * 100000.0)}',
                style: TextStyle(fontFamily: 'Outfit', fontSize: 14, color: S.muted),
              ),
            ),
          ]),
        ));
      }
      final estado = i < s.alcancados ? _Estado.feito : (i == s.alcancados ? _Estado.atual : _Estado.depois);
      itens.add(_ItemTrilha(
        marco: m,
        estado: estado,
        primeiroDaFaixa: m.degrau == 0,
        ultimoDaFaixa: m.degrau == 4 || i == ate - 1,
        data: s.datas[i],
        progresso: estado == _Estado.atual ? s.progresso : null,
        falta: estado == _Estado.atual ? s.falta : null,
        onTap: estado == _Estado.feito ? () => comemorarMarco(nav, m, data: s.datas[i], replay: true) : null,
      ));
    }

    return Scaffold(
      backgroundColor: S.fundoTela,
      appBar: const BarraTopo(titulo: 'Marcos'),
      body: c.vazia
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text('Lance os valores dos seus investimentos para começar a trilha dos marcos.', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: S.muted, height: 1.4)),
              ),
            )
          : ComNevoa(child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
              _Topo(s: s),
              const SizedBox(height: 22),
              const RotuloSecao('Sua trilha'),
              ...itens,
              const SizedBox(height: 18),
              Text(
                'Os marcos seguem 10, 30, 50, 75 e 100 mil em cada faixa de R\$ 100 mil. Cada um tem a sua animação, que só aparece quando você chega lá. Marco alcançado não se perde: se o valor cair, ele continua seu.',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Outfit', fontSize: 14, color: S.muted, height: 1.45),
              ),
            ])),
    );
  }
}

class _Topo extends StatelessWidget {
  final SituacaoMarcos s;
  const _Topo({required this.s});
  @override
  Widget build(BuildContext context) {
    final p = s.proximo;
    final meses = s.mesesAte;
    return CartaoVidro(
      esp: 5.5,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Próximo marco', style: TextStyle(fontFamily: 'Outfit', fontSize: 14, color: S.muted)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(p.nome, maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -.8, color: S.ink, height: 1.15)),
              ),
              const SizedBox(height: 4),
              Text(p.titulo, style: TextStyle(fontFamily: 'Outfit', fontSize: 15.5, fontWeight: FontWeight.w600, color: _verde)),
              const SizedBox(height: 2),
              Text(p.faixa > 0 ? 'Nível ${p.nivel} · animação surpresa' : 'Animação surpresa', style: TextStyle(fontFamily: 'Outfit', fontSize: 13, color: S.muted)),
            ]),
          ),
          const SizedBox(width: 12),
          Stack(clipBehavior: Clip.none, children: [
            _vitrine(tam: 104, raio: 26, child: CenaAnimada(marco: p, tamanho: 104, silhueta: true, zoom: 1.12)),
            Positioned(
              right: -7,
              bottom: -7,
              child: Container(
                width: 34,
                height: 34,
                decoration: botaoVidro(esp: 2.5, cor: S.escuro ? const Color(0xF22B2E33) : Colors.white),
                child: Icon(Icons.lock_rounded, size: 16, color: _verde),
              ),
            ),
          ]),
        ]),
        const SizedBox(height: 18),
        TuboVidro(s.progresso, cor: _gel, altura: 14, duracao: const Duration(milliseconds: 1200)),
        const SizedBox(height: 10),
        Row(children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: brl(s.total), style: TextStyle(fontWeight: FontWeight.w600, color: S.ink)),
              TextSpan(text: '  ·  ${(s.progresso * 100).floor()}%', style: TextStyle(fontWeight: FontWeight.w700, color: _verde)),
            ]),
            style: const TextStyle(fontFamily: 'Outfit', fontSize: 14),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text('faltam ${brl(s.falta)}', maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 14, color: S.muted)),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
          decoration: S.poco(raio: 20),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(meses != null ? Icons.schedule_rounded : Icons.insights_rounded, size: 18, color: _verde)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                meses != null
                    ? 'Crescendo ${brl(s.porMes!.roundToDouble()).replaceAll(RegExp(r',00$'), '')} por mês, você chega lá ${quandoChega(meses)}.'
                    : 'Continue lançando os valores: com alguns meses de histórico eu digo quando você chega lá.',
                style: TextStyle(fontFamily: 'Outfit', fontSize: 14, color: S.ink2, height: 1.4),
              ),
            ),
          ]),
        ),
        if (s.total < s.maximo - .5 && s.ultimo != null && s.total < s.ultimo!.valor) ...[
          const SizedBox(height: 10),
          Text('Seu valor caiu um pouco abaixo de ${s.ultimo!.nome}, mas o marco continua seu.', style: TextStyle(fontFamily: 'Outfit', fontSize: 13, color: S.muted, height: 1.4)),
        ],
      ]),
    );
  }
}

enum _Estado { feito, atual, depois }

class _ItemTrilha extends StatelessWidget {
  final Marco marco;
  final _Estado estado;
  final bool primeiroDaFaixa, ultimoDaFaixa;
  final String? data;
  final double? progresso, falta;
  final VoidCallback? onTap;
  const _ItemTrilha({required this.marco, required this.estado, required this.primeiroDaFaixa, required this.ultimoDaFaixa, this.data, this.progresso, this.falta, this.onTap});

  @override
  Widget build(BuildContext context) {
    final esc = S.escuro;
    // trilho: um tubo cavado; o trecho já percorrido fica cheio de gel
    BoxDecoration tubo(bool feito) => BoxDecoration(
          gradient: LinearGradient(
            colors: feito
                ? [Color.lerp(_gel, Colors.black, .30)!, Color.lerp(_gel, Colors.white, .30)!, _gel, Color.lerp(_gel, Colors.black, .28)!]
                : (esc ? const [Color(0xFF08090A), Color(0xFF15171A), Color(0xFF191B1F), Color(0xFF2B2E33)] : const [Color(0xFFC9D0CE), Color(0xFFDCE1E0), Color(0xFFE2E6E5), Color(0xFFFDFEFE)]),
            stops: const [0, .35, .65, 1],
          ),
        );
    final cimaFeita = estado != _Estado.depois; // o trecho que chega neste marco
    final baixoFeita = estado == _Estado.feito;

    // moeda: a cena no meio de um disco de vidro com grossura
    Widget moeda(Widget cena, Color cor, {bool cheia = false}) => Container(
          width: 60,
          height: 60,
          padding: const EdgeInsets.all(4),
          decoration: cheia ? gemaVidro(cor, esp: 3.5, forca: .7) : botaoVidro(esp: 3.5, cor: cor),
          child: Container(decoration: ShapeDecoration(color: esc ? const Color(0xFF14171A) : const Color(0xFFF4F8F0), shape: const CircleBorder()), child: ClipOval(child: cena)),
        );
    final no = switch (estado) {
      _Estado.feito => moeda(CenaAnimada(marco: marco, tamanho: 52, parada: true, zoom: 1.25), _gel, cheia: true),
      _Estado.atual => _Pulso(child: moeda(CenaAnimada(marco: marco, tamanho: 52, silhueta: true, parada: true, zoom: 1.2), esc ? const Color(0xF24A4E56) : Colors.white)),
      _Estado.depois => Container(
          width: 46,
          height: 46,
          decoration: botaoVidro(esp: 2.5, forca: .5, cor: esc ? const Color(0xFF202226) : const Color(0xFFF1F4F3)),
          child: Icon(Icons.lock_rounded, size: 18, color: esc ? const Color(0xFF6A6C74) : const Color(0xFF9DA3A1)),
        ),
    };

    final sub = switch (estado) {
      _Estado.feito => data != null ? 'Alcançado em ${dataBr(data!)}' : 'Alcançado',
      _Estado.atual => '${((progresso ?? 0) * 100).floor()}% do caminho · faltam ${brl(falta ?? 0)}',
      _Estado.depois => 'Surpresa ao chegar',
    };

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 66,
              child: Stack(alignment: Alignment.center, children: [
                // trilho: metade de cima e de baixo, cada uma com a sua cor
                Column(children: [
                  Expanded(child: Center(child: Container(width: 7, decoration: primeiroDaFaixa ? null : tubo(cimaFeita)))),
                  Expanded(child: Center(child: Container(width: 7, decoration: ultimoDaFaixa ? null : tubo(baixoFeita)))),
                ]),
                no,
              ]),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: marco.nome, style: TextStyle(fontWeight: FontWeight.w700, color: estado == _Estado.depois ? S.muted : S.ink)),
                      TextSpan(text: '  ${marco.titulo}', style: TextStyle(fontWeight: FontWeight.w500, color: estado == _Estado.depois ? S.muted : (estado == _Estado.atual ? _verde : S.ink2))),
                    ]),
                    style: const TextStyle(fontFamily: 'Outfit', fontSize: 16.5, height: 1.25),
                  ),
                  const SizedBox(height: 3),
                  Text(sub, style: TextStyle(fontFamily: 'Outfit', fontSize: 14, color: estado == _Estado.atual ? _verde : S.muted, fontWeight: estado == _Estado.atual ? FontWeight.w600 : FontWeight.w400)),
                ]),
              ),
            ),
            if (estado == _Estado.feito)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Center(child: Icon(Icons.play_circle_outline_rounded, size: 26, color: _verde.withValues(alpha: .85))),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Anel que pulsa em volta do marco atual.
class _Pulso extends StatefulWidget {
  final Widget child;
  const _Pulso({required this.child});
  @override
  State<_Pulso> createState() => _PulsoState();
}

class _PulsoState extends State<_Pulso> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800), value: 1);
  bool _roda = false;

  void _bate(int _) => _a.forward(from: 0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final roda = animacoesLigadas(context);
    if (roda == _roda) return;
    _roda = roda;
    roda ? Compasso.entrar(_bate) : Compasso.sair(_bate);
  }

  @override
  void dispose() {
    if (_roda) Compasso.sair(_bate);
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (_, f) => Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          Container(
            width: 60 + 18 * _a.value,
            height: 60 + 18 * _a.value,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _verde.withValues(alpha: (1 - _a.value) * .6), width: 2)),
          ),
          f!,
        ]),
        child: widget.child,
      );
}

/// Vitrine com todas as cenas (só para conferir os desenhos nos prints).
class TelaVitrineCenas extends StatelessWidget {
  const TelaVitrineCenas({super.key});
  @override
  Widget build(BuildContext context) {
    final marcos = [for (var i = 0; i < 10; i++) Marco(i), const Marco(49), const Marco(12)];
    return Scaffold(
      backgroundColor: S.fundoTela,
      appBar: const BarraTopo(titulo: 'Cenas'),
      body: GridView.count(
        crossAxisCount: 3,
        padding: const EdgeInsets.all(8),
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: .82,
        children: [
          for (final m in marcos)
            Column(children: [
              Expanded(child: LayoutBuilder(builder: (_, c) => CenaAnimada(marco: m, tamanho: c.biggest.shortestSide))),
              Text('${m.curto} · ${m.titulo}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: S.muted)),
            ]),
          for (final m in [const Marco(4), const Marco(7), const Marco(8)])
            Column(children: [
              Expanded(child: LayoutBuilder(builder: (_, c) => CenaAnimada(marco: m, tamanho: c.biggest.shortestSide, silhueta: true))),
              Text('silhueta ${m.curto}', style: TextStyle(fontSize: 11, color: S.muted)),
            ]),
        ],
      ),
    );
  }
}
