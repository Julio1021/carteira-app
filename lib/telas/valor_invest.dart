// O cartão com o valor dos investimentos, em dois visuais: o valor no fundo de
// um corte no vidro ou em cima da lâmina, só com os detalhes no corte.
//
// Segurar o cartão por 1,2 segundo abre a escolha: ele vai afundando, uma luz
// verde dá a volta na borda e, quando ela se fecha, aparecem os dois visuais em
// miniatura. Ao trocar, o corte se recolhe ou se abre em volta do número.

import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dados/patrimonio.dart';
import '../dados/planejar.dart' show diasEntre;
import '../util/fmt.dart';
import '../widgets/formulario.dart';
import '../widgets/minimal.dart';
import '../widgets/movimento.dart' show semAnimacao;
import '../widgets/painel.dart';
import '../widgets/site.dart';
import '../widgets/vidro.dart';
import 'lancar_valores.dart';

enum EstiloValor {
  noFundo('Valor no fundo'),
  emCima('Valor em cima');

  final String nome;
  const EstiloValor(this.nome);
}

/// O visual escolhido, guardado no aparelho.
final estiloValor = ValueNotifier<EstiloValor>(EstiloValor.noFundo);

Future<void> carregarEstiloValor() async {
  try {
    final sp = await SharedPreferences.getInstance();
    estiloValor.value = sp.getString('estiloValor') == EstiloValor.emCima.name ? EstiloValor.emCima : EstiloValor.noFundo;
  } catch (_) {}
}

Future<void> _definir(EstiloValor e) async {
  estiloValor.value = e;
  try {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('estiloValor', e.name);
  } catch (_) {}
}

class CartaoValor extends StatefulWidget {
  final Carteira c;
  const CartaoValor({super.key, required this.c});
  @override
  State<CartaoValor> createState() => _CartaoValorState();
}

class _CartaoValorState extends State<CartaoValor> with TickerProviderStateMixin {
  /// Quanto tempo segurar para abrir a escolha.
  static const _espera = Duration(milliseconds: 1200);

  late final AnimationController _segura = AnimationController(vsync: this, duration: _espera, reverseDuration: const Duration(milliseconds: 300));

  /// Quando a volta se fecha, a luz da borda se espalha e some.
  late final AnimationController _clarao = AnimationController(vsync: this, duration: const Duration(milliseconds: 560));
  Offset? _inicio;
  bool _aberta = false;

  @override
  void dispose() {
    _segura.dispose();
    _clarao.dispose();
    super.dispose();
  }

  void _desceu(PointerDownEvent e) {
    if (_aberta || _inicio != null) return;
    _inicio = e.position;
    _segura.forward(from: 0);
  }

  void _mexeu(PointerMoveEvent e) {
    final i = _inicio;
    if (i == null) return;
    // começou a rolar a lista ou o dedo saiu do lugar: desiste
    final folga = MediaQuery.maybeGestureSettingsOf(context)?.touchSlop ?? kTouchSlop;
    if ((e.position.dy - i.dy).abs() > folga || (e.position - i).distance > kTouchSlop) _soltou();
  }

  void _soltou([PointerEvent? _]) {
    _inicio = null;
    if (!_aberta) _segura.reverse();
  }

  Future<void> _completou() async {
    if (_aberta) return;
    _inicio = null;
    setState(() => _aberta = true);
    HapticFeedback.heavyImpact();
    _clarao.forward(from: 0);
    _segura.animateBack(0, duration: const Duration(milliseconds: 340), curve: Curves.easeOutCubic);
    // deixa ver a volta se fechar e o cartão subir antes de a folha aparecer
    await Future<void>.delayed(Duration(milliseconds: semAnimacao(context) ? 0 : 150));
    if (!mounted) return;
    final novo = await abrirFolha<EstiloValor>(context, _EscolhaValor(c: widget.c));
    if (!mounted) return;
    setState(() => _aberta = false);
    _segura.value = 0;
    if (novo == null || novo == estiloValor.value) return;
    // espera a folha sair da frente, para dar para ver o cartão se transformar
    await Future<void>.delayed(Duration(milliseconds: semAnimacao(context) ? 0 : 190));
    await _definir(novo);
  }

  Widget _comToque(Widget filho) => Semantics(
        onLongPressHint: 'mudar o visual do cartão',
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _desceu,
          onPointerMove: _mexeu,
          onPointerUp: _soltou,
          onPointerCancel: _soltou,
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(duration: _espera, debugOwner: this),
                (g) => g.onLongPress = _completou,
              ),
            },
            child: filho,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<EstiloValor>(
        valueListenable: estiloValor,
        builder: (context, estilo, _) => TweenAnimationBuilder<double>(
          tween: Tween<double>(end: estilo == EstiloValor.emCima ? 1 : 0),
          duration: Duration(milliseconds: semAnimacao(context) ? 0 : 760),
          curve: Curves.easeInOutCubicEmphasized,
          builder: (context, t, _) => AnimatedBuilder(
            animation: Listenable.merge([_segura, _clarao]),
            builder: (context, _) {
              // um toque comum (até 0,18 s) não chega a mexer no cartão
              final volta = ((_segura.value - .15) / .85).clamp(0.0, 1.0);
              final aperto = Curves.easeOutCubic.transform(volta);
              final desce = 3.6 * aperto;
              return Transform.translate(
                offset: Offset(0, desce),
                child: CustomPaint(
                  foregroundPainter: _VoltaDeLuz(
                    volta: _aberta ? 1 : volta,
                    forca: _aberta ? 1 - Curves.easeOut.transform(_clarao.value) : 1,
                    espalha: _aberta ? Curves.easeOutCubic.transform(_clarao.value) : 0,
                    escuro: S.escuro,
                  ),
                  child: _Corpo(c: widget.c, t: t, esp: 5.5 - desce, toque: _comToque),
                ),
              );
            },
          ),
        ),
      );
}

/// O cartão em si. [t]: 0 = valor no fundo do corte, 1 = valor em cima; entre um
/// e outro, a passagem (a beirada do corte desce por trás do número).
class _Corpo extends StatelessWidget {
  final Carteira c;
  final double t, esp;
  /// Envolve a parte de cima do cartão (sem o botão) com o gesto de segurar.
  final Widget Function(Widget filho)? toque;
  /// Miniatura: sem o aviso de lançamento parado, para as duas terem o mesmo jeito.
  final bool mini;
  const _Corpo({required this.c, required this.t, this.esp = 5.5, this.toque, this.mini = false});

  @override
  Widget build(BuildContext context) {
    final data = c.ultimo!.data, h = hojeIso();
    final quando = data == h ? 'hoje' : (data == addDias(h, -1) ? 'ontem' : 'em ${dataCurta(data)}');
    final dias = diasEntre(data, h) - 1;
    final subiu = c.rendeu >= 0;
    final cor = subiu ? S.pos : S.neg;
    final porcento = c.investido > 0 ? pct(c.rendeu / c.investido, sinal: true) : null;

    double entre(double a, double b) => ui.lerpDouble(a, b, t)!;
    // alturas fixas: é por elas que a beirada do corte sabe até onde descer
    final letra = MediaQuery.textScalerOf(context);
    final altRotulo = letra.scale(16.5) * 1.25, altNumero = letra.scale(50) * 1.1;
    final corteEmCima = 8 + altRotulo + 3 + altNumero + 15;
    final lado = EdgeInsets.symmetric(horizontal: entre(18, 8));
    final folga = entre(11, 10);

    final bloco = Stack(children: [
      Positioned(
        left: 0,
        right: 0,
        top: corteEmCima * t,
        bottom: 0,
        child: Vidro(tipo: TipoVidro.poco, raio: 20, fundo: 5),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: entre(20, 8)),
        Padding(
          padding: lado,
          child: SizedBox(
            height: altRotulo,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Seus investimentos $quando', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Outfit', fontSize: 16.5, color: S.muted, height: 1.25)),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Padding(
          padding: lado,
          child: SizedBox(
            height: altNumero,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                brl(c.total),
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 50,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -1.5,
                  height: 1.1,
                  color: S.ink,
                  // no escuro o número flutua; no claro, parece gravado no vidro
                  shadows: S.escuro ? const [Shadow(color: Color(0x80000000), offset: Offset(0, 5), blurRadius: 12)] : const [Shadow(color: Color(0xF2FFFFFF), offset: Offset(0, 1.2))],
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: entre(11, 21)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(children: [
            Opacity(opacity: 1 - t, child: const Sulco()),
            LinhaValor(subiu ? 'Rendeu' : 'Perdeu', subiu ? brl(c.rendeu, sinal: true) : brl(-c.rendeu), extra: porcento == null ? null : '($porcento)', abreExtra: 1 - t, cor: cor, folga: folga),
            if (porcento != null && t > 0)
              ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: t,
                  // a linha abre primeiro e o texto acende depois
                  child: Opacity(opacity: ((t - .45) / .55).clamp(0.0, 1.0).toDouble(), child: Column(children: [const Sulco(), LinhaValor('Rentabilidade', porcento, cor: cor, folga: folga)])),
                ),
              ),
            const Sulco(),
            LinhaValor('Você aplicou', brl(c.investido), folga: folga),
          ]),
        ),
        const SizedBox(height: 4),
      ]),
    ]);

    final cima = Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: bloco);
    return Vidro(
      esp: esp,
      bisel: 8,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        toque == null ? cima : toque!(cima),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 15, 12, 19),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            BotaoPilula('Lançar valores', icone: Ico.mais, onTap: () {
              HapticFeedback.selectionClick();
              abrirLancarValores(context);
            }),
            if (dias > 7 && !mini)
              Padding(
                padding: const EdgeInsets.only(top: 13),
                child: Text('Faz $dias dias que você não lança.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: S.second, fontWeight: FontWeight.w600)),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// A luz que dá a volta na borda enquanto o cartão é segurado: sai do meio do
/// alto para os dois lados e se encontra embaixo.
class _VoltaDeLuz extends CustomPainter {
  final double volta, forca, espalha;
  final bool escuro;
  const _VoltaDeLuz({required this.volta, required this.forca, required this.espalha, required this.escuro});

  @override
  void paint(Canvas canvas, Size size) {
    if (volta <= 0 || forca <= 0) return;
    const dentro = 1.3;
    final w = size.width, h = size.height, meio = w / 2, r = S.raio - dentro;
    final arco = Radius.circular(r);
    final metade = Path()
      ..moveTo(meio, dentro)
      ..lineTo(w - dentro - r, dentro)
      ..arcToPoint(Offset(w - dentro, dentro + r), radius: arco)
      ..lineTo(w - dentro, h - dentro - r)
      ..arcToPoint(Offset(w - dentro - r, h - dentro), radius: arco)
      ..lineTo(meio, h - dentro);
    final m = metade.computeMetrics().first;
    final andou = m.length * volta;
    final trecho = m.extractPath(0, andou);
    final ponta = m.getTangentForOffset(andou)?.position;

    final verde = escuro ? mentaVidro : const Color(0xFF16A34A);
    final brilho = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7 + 9 * espalha
      ..color = verde.withValues(alpha: (escuro ? .46 : .34) * forca)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 + 9 * espalha);
    final fio = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, h),
        [for (final x in escuro ? const [limaVidro, mentaVidro] : const [Color(0xFF4FBF3F), Color(0xFF12934A)]) x.withValues(alpha: forca)],
      );
    final luz = Paint()
      ..color = (escuro ? const Color(0xFFF1FFD6) : const Color(0xFF7BE05A)).withValues(alpha: .95 * forca)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2);

    for (final l in const [1.0, -1.0]) {
      canvas.save();
      canvas.translate(meio, 0);
      canvas.scale(l, 1);
      canvas.translate(-meio, 0);
      canvas.drawPath(trecho, brilho);
      canvas.drawPath(trecho, fio);
      if (ponta != null && volta < 1) canvas.drawCircle(ponta, 3.6, luz);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_VoltaDeLuz o) => o.volta != volta || o.forca != forca || o.espalha != espalha || o.escuro != escuro;
}

/// Os dois visuais em miniatura, com os seus números.
class _EscolhaValor extends StatefulWidget {
  final Carteira c;
  const _EscolhaValor({required this.c});
  @override
  State<_EscolhaValor> createState() => _EscolhaValorState();
}

class _EscolhaValorState extends State<_EscolhaValor> {
  EstiloValor _marcado = estiloValor.value;
  bool _indo = false;

  Future<void> _escolher(EstiloValor e) async {
    if (_indo) return;
    _indo = true;
    HapticFeedback.selectionClick();
    if (e != _marcado) {
      setState(() => _marcado = e);
      // dá tempo de ver a marca mudar antes de a folha descer
      await Future<void>.delayed(const Duration(milliseconds: 260));
    }
    if (mounted) Navigator.of(context).pop(e);
  }

  @override
  Widget build(BuildContext context) => CorpoFolha([
        const TituloFolha('Como mostrar o valor'),
        const SizedBox(height: 18),
        Row(children: [
          for (final e in EstiloValor.values) ...[
            if (e.index > 0) const SizedBox(width: 12),
            Expanded(child: _Opcao(c: widget.c, estilo: e, marcado: e == _marcado, onTap: () => _escolher(e))),
          ],
        ]),
        const SizedBox(height: 8),
      ]);
}

class _Opcao extends StatelessWidget {
  final Carteira c;
  final EstiloValor estilo;
  final bool marcado;
  final VoidCallback onTap;
  const _Opcao({required this.c, required this.estilo, required this.marcado, required this.onTap});

  // a miniatura é o próprio cartão, na largura do celular, reduzido
  static const _largura = 328.0, _altura = 354.0;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: marcado,
        label: estilo.nome,
        excludeSemantics: true,
        child: Stack(children: [
          Vidro(
            tipo: TipoVidro.poco,
            raio: 24,
            cor: marcado ? S.pos.withValues(alpha: S.escuro ? .12 : .10) : null,
            onTap: onTap,
            padding: const EdgeInsets.fromLTRB(11, 13, 11, 13),
            child: Column(children: [
              AspectRatio(
                aspectRatio: _largura / _altura,
                child: LayoutBuilder(builder: (context, lim) {
                  final mq = MediaQuery.of(context);
                  return MediaQuery(
                    // reduzido: o contorno das peças precisa saber o tamanho real do pixel
                    data: mq.copyWith(devicePixelRatio: mq.devicePixelRatio * lim.maxWidth / _largura, textScaler: TextScaler.noScaling),
                    child: FittedBox(
                      child: SizedBox(width: _largura, child: IgnorePointer(child: _Corpo(c: c, t: estilo == EstiloValor.emCima ? 1 : 0, mini: true))),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 13),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder: (f, a) => ScaleTransition(scale: a, child: f),
                    child: Icon(marcado ? Icons.check_circle_rounded : Icons.circle_outlined, key: ValueKey(marcado), size: 20, color: marcado ? S.pos : S.muted),
                  ),
                  const SizedBox(width: 7),
                  Text(estilo.nome, style: TextStyle(fontFamily: 'Outfit', fontSize: 15.5, fontWeight: marcado ? FontWeight.w600 : FontWeight.w500, color: marcado ? S.ink : S.ink2)),
                ]),
              ),
            ]),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(width: 2, color: S.pos.withValues(alpha: marcado ? .9 : 0))),
              ),
            ),
          ),
        ]),
      );
}
