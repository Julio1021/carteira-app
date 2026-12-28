// Cartões que mudam de visual. Segurar o cartão por 1,2 segundo abre a escolha:
// ele vai afundando, uma luz verde dá a volta na borda e, quando ela se fecha,
// aparecem os visuais em miniatura, com os números da pessoa.

import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'formulario.dart';
import 'movimento.dart' show semAnimacao;
import 'site.dart';
import 'vidro.dart';

/// Um dos visuais de um cartão. O [codigo] é o que fica guardado no aparelho.
class Visual {
  final String codigo, nome, sobre;
  const Visual(this.codigo, this.nome, this.sobre);
}

/// O visual escolhido de um cartão (a posição em [opcoes]), guardado no aparelho.
class EscolhaVisual extends ValueNotifier<int> {
  final String chave;
  final List<Visual> opcoes;
  EscolhaVisual(this.chave, this.opcoes) : super(0);

  Future<void> carregar() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final guardado = sp.getString(chave);
      final i = opcoes.indexWhere((o) => o.codigo == guardado);
      if (i >= 0) value = i;
    } catch (_) {}
  }

  Future<void> definir(int i) async {
    value = i;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(chave, opcoes[i].codigo);
    } catch (_) {}
  }
}

/// Duração e ritmo da passagem de um visual para o outro.
Duration duracaoVisual(BuildContext context) => Duration(milliseconds: semAnimacao(context) ? 0 : 760);
const curvaVisual = Curves.easeInOutCubicEmphasized;

/// Cartão que troca de visual ao ser segurado.
class CartaoDeVisuais extends StatefulWidget {
  final EscolhaVisual escolha;
  /// Título da folha com os visuais.
  final String titulo;
  /// Monta o cartão. `esp` é a grossura da placa (diminui enquanto ele afunda) e
  /// `segurar` envolve a parte que atende ao gesto.
  final Widget Function(BuildContext context, double esp, Widget Function(Widget filho) segurar) cartao;
  /// O mesmo cartão, parado, no visual `i`, montado em [tamanho] e depois reduzido.
  final Widget Function(BuildContext context, int i) miniatura;
  final Size tamanho;
  const CartaoDeVisuais({super.key, required this.escolha, required this.titulo, required this.cartao, required this.miniatura, required this.tamanho});
  @override
  State<CartaoDeVisuais> createState() => _CartaoDeVisuaisState();
}

class _CartaoDeVisuaisState extends State<CartaoDeVisuais> with TickerProviderStateMixin {
  static const _espera = Duration(milliseconds: 1200);
  static const _esp = 5.5;

  late final AnimationController _segura = AnimationController(vsync: this, duration: _espera, reverseDuration: const Duration(milliseconds: 300));

  /// Quando a volta se fecha, a luz da borda se espalha e some.
  late final AnimationController _clarao = AnimationController(vsync: this, duration: const Duration(milliseconds: 560));
  Offset? _inicio;
  bool _desistiu = false, _aberta = false;

  @override
  void dispose() {
    _segura.dispose();
    _clarao.dispose();
    super.dispose();
  }

  void _desceu(PointerDownEvent e) {
    if (_aberta || _inicio != null) return;
    _inicio = e.position;
    _desistiu = false;
    _segura.forward(from: 0);
  }

  void _mexeu(PointerMoveEvent e) {
    final i = _inicio;
    if (i == null) return;
    // o dedo começou a rolar a lista ou a arrastar o cartão: desiste
    final folga = MediaQuery.maybeGestureSettingsOf(context)?.touchSlop ?? kTouchSlop;
    if ((e.position - i).distance > folga) {
      _desistiu = true;
      _soltou();
    }
  }

  void _soltou([PointerEvent? _]) {
    _inicio = null;
    if (!_aberta) _segura.reverse();
  }

  Future<void> _completou() async {
    if (_aberta || _desistiu) return;
    _inicio = null;
    setState(() => _aberta = true);
    HapticFeedback.heavyImpact();
    _clarao.forward(from: 0);
    _segura.animateBack(0, duration: const Duration(milliseconds: 340), curve: Curves.easeOutCubic);
    // deixa ver a volta se fechar e o cartão subir antes de a folha aparecer
    await Future<void>.delayed(Duration(milliseconds: semAnimacao(context) ? 0 : 150));
    if (!mounted) return;
    final novo = await abrirFolha<int>(context, _FolhaVisuais(escolha: widget.escolha, titulo: widget.titulo, miniatura: widget.miniatura, tamanho: widget.tamanho));
    if (!mounted) return;
    setState(() => _aberta = false);
    _segura.value = 0;
    if (novo == null || novo == widget.escolha.value) return;
    // espera a folha sair da frente, para dar para ver o cartão se transformar
    await Future<void>.delayed(Duration(milliseconds: semAnimacao(context) ? 0 : 190));
    await widget.escolha.definir(novo);
  }

  Widget _segurar(Widget filho) => Semantics(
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
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([_segura, _clarao]),
        builder: (context, _) {
          // um toque comum (até 0,18 s) não chega a mexer no cartão
          final volta = ((_segura.value - .15) / .85).clamp(0.0, 1.0).toDouble();
          final desce = 3.6 * Curves.easeOutCubic.transform(volta);
          return Transform.translate(
            offset: Offset(0, desce),
            child: CustomPaint(
              foregroundPainter: VoltaDeLuz(
                volta: _aberta ? 1 : volta,
                forca: _aberta ? 1 - Curves.easeOut.transform(_clarao.value) : 1,
                espalha: _aberta ? Curves.easeOutCubic.transform(_clarao.value) : 0,
                escuro: S.escuro,
              ),
              child: widget.cartao(context, _esp - desce, _segurar),
            ),
          );
        },
      );
}

/// A luz que dá a volta na borda enquanto o cartão (ou botão) é segurado: sai do meio
/// do alto para os dois lados e se encontra embaixo.
class VoltaDeLuz extends CustomPainter {
  final double volta, forca, espalha;
  final bool escuro;
  /// Canto da peça; nulo = o dos cartões.
  final double? raio;
  const VoltaDeLuz({required this.volta, required this.forca, required this.espalha, required this.escuro, this.raio});

  @override
  void paint(Canvas canvas, Size size) {
    if (volta <= 0 || forca <= 0) return;
    const dentro = 1.3;
    final w = size.width, h = size.height, meio = w / 2, r = (raio ?? S.raio) - dentro;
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
  bool shouldRepaint(VoltaDeLuz o) => o.volta != volta || o.forca != forca || o.espalha != espalha || o.escuro != escuro || o.raio != raio;
}

/// Os visuais em miniatura: dois lado a lado; de três em diante, um por linha,
/// com uma frase dizendo o que muda.
class _FolhaVisuais extends StatefulWidget {
  final EscolhaVisual escolha;
  final String titulo;
  final Widget Function(BuildContext context, int i) miniatura;
  final Size tamanho;
  const _FolhaVisuais({required this.escolha, required this.titulo, required this.miniatura, required this.tamanho});
  @override
  State<_FolhaVisuais> createState() => _FolhaVisuaisState();
}

class _FolhaVisuaisState extends State<_FolhaVisuais> {
  late int _marcado = widget.escolha.value;
  bool _indo = false;

  Future<void> _escolher(int i) async {
    if (_indo) return;
    _indo = true;
    HapticFeedback.selectionClick();
    if (i != _marcado) {
      setState(() => _marcado = i);
      // dá tempo de ver a marca mudar antes de a folha descer
      await Future<void>.delayed(const Duration(milliseconds: 260));
    }
    if (mounted) Navigator.of(context).pop(i);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.escolha.opcoes;
    final emLinhas = o.length > 2;
    final itens = [
      for (var i = 0; i < o.length; i++)
        _Opcao(
          visual: o[i],
          marcado: i == _marcado,
          emLinha: emLinhas,
          tamanho: widget.tamanho,
          onTap: () => _escolher(i),
          miniatura: Builder(builder: (context) => widget.miniatura(context, i)),
        ),
    ];
    return CorpoFolha([
      TituloFolha(widget.titulo),
      const SizedBox(height: 18),
      if (emLinhas)
        for (var i = 0; i < itens.length; i++) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 12), child: itens[i])
      else
        Row(children: [
          for (var i = 0; i < itens.length; i++) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: itens[i])],
        ]),
      const SizedBox(height: 8),
    ]);
  }
}

class _Opcao extends StatelessWidget {
  final Visual visual;
  final bool marcado, emLinha;
  final Size tamanho;
  final VoidCallback onTap;
  final Widget miniatura;
  const _Opcao({required this.visual, required this.marcado, required this.emLinha, required this.tamanho, required this.onTap, required this.miniatura});

  @override
  Widget build(BuildContext context) {
    final mini = AspectRatio(
      aspectRatio: tamanho.aspectRatio,
      child: LayoutBuilder(builder: (context, lim) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          // reduzido: o contorno das peças precisa saber o tamanho real do pixel
          data: mq.copyWith(devicePixelRatio: mq.devicePixelRatio * lim.maxWidth / tamanho.width, textScaler: TextScaler.noScaling),
          child: FittedBox(child: SizedBox(width: tamanho.width, child: IgnorePointer(child: miniatura))),
        );
      }),
    );
    final marca = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      transitionBuilder: (f, a) => ScaleTransition(scale: a, child: f),
      child: Icon(marcado ? Icons.check_circle_rounded : Icons.circle_outlined, key: ValueKey(marcado), size: emLinha ? 24 : 20, color: marcado ? S.pos : S.muted),
    );
    final nome = TextStyle(fontFamily: 'Outfit', fontSize: emLinha ? 17 : 15.5, height: 1.25, fontWeight: marcado || emLinha ? FontWeight.w600 : FontWeight.w500, color: marcado || emLinha ? S.ink : S.ink2);
    return Semantics(
      button: true,
      selected: marcado,
      label: visual.nome,
      excludeSemantics: true,
      child: Stack(children: [
        Vidro(
          tipo: TipoVidro.poco,
          raio: 24,
          cor: marcado ? S.pos.withValues(alpha: S.escuro ? .12 : .10) : null,
          onTap: onTap,
          padding: emLinha ? const EdgeInsets.fromLTRB(12, 13, 14, 13) : const EdgeInsets.fromLTRB(11, 13, 11, 13),
          child: emLinha
              ? Row(children: [
                  SizedBox(width: 138, child: mini),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(visual.nome, style: nome),
                      const SizedBox(height: 4),
                      Text(visual.sobre, style: TextStyle(fontFamily: 'Outfit', fontSize: 14, height: 1.35, color: S.muted)),
                      const SizedBox(height: 11),
                      marca,
                    ]),
                  ),
                ])
              : Column(children: [
                  mini,
                  const SizedBox(height: 13),
                  FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [marca, const SizedBox(width: 7), Text(visual.nome, style: nome)])),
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
}
