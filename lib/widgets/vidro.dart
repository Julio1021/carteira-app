// O vidro do app: um material só, usado em todas as peças.
//
// Como funciona a profundidade:
// - PLACA (cartões): uma lâmina de vidro escuro com grossura. A borda de baixo
//   aparece verde, como a de um vidro de verdade, a de cima pega a luz e a
//   sombra faz a lâmina flutuar sobre o fundo;
// - POÇO (números de apoio, campos, trilhos): um rebaixo cavado na placa. Com
//   [Vidro.fundo], vira um corte: aparecem a parede verde e a sombra lá dentro;
// - GEMA (ícones coloridos, botão branco): peça cheia que sobe da placa;
// - BOTÃO (redondos e pílulas secundárias): lâmina pequena de vidro;
// - FLUTUANTE (menu de baixo, folhas): vidro que deixa ver o que passa atrás.
//
// As luzes ficam paradas na tela, atrás de tudo: quando a lista rola, cada
// cartão passa por elas e o brilho muda. Inclinar o celular move as luzes.
//
// O desenho é feito por um shader (shaders/vidro.frag). Se ele não carregar, vale
// o desenho reserva feito com degradês, no fim deste arquivo.

import 'dart:async';
import 'dart:collection' show Queue;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'movimento.dart' show semAnimacao;
import 'site.dart';

/// Verdes do visual: a borda do vidro e os brilhos.
const limaVidro = Color(0xFFC2F23C);
const verdeVidro = Color(0xFF22B573);
const mentaVidro = Color(0xFF5EDB8A);

enum TipoVidro { placa, poco, gema, flutuante, botao }

// ------------------------------------------------------------------ programas

/// Os programas dos shaders, carregados uma vez ao abrir o app (nulos = desenho
/// reserva).
///
/// Cada desenho usa um FragmentShader só dele. No celular os valores são copiados
/// na hora do desenho; na web eles são lidos depois, direto da memória do shader:
/// lá, ele não pode mudar nem ser descartado enquanto o desenho estiver na tela.
class Vidros {
  static ui.FragmentProgram? _pPeca, _pFundo, _pArco;
  static final _guardados = Queue<ui.FragmentShader>(); // só na web

  static ui.FragmentShader? _guarda(ui.FragmentShader? s) {
    if (kIsWeb && s != null) {
      _guardados.add(s);
      if (_guardados.length > 20000) {
        for (var i = 0; i < 6000; i++) {
          _guardados.removeFirst();
        }
      }
    }
    return s;
  }

  static ui.FragmentShader? novaPeca() => _guarda(_pPeca?.fragmentShader());
  static ui.FragmentShader? novoArco() => _guarda(_pArco?.fragmentShader());

  static Future<void> carregar() async {
    try {
      final r = await Future.wait([
        ui.FragmentProgram.fromAsset('shaders/vidro.frag'),
        ui.FragmentProgram.fromAsset('shaders/fundo.frag'),
        ui.FragmentProgram.fromAsset('shaders/arco.frag'),
      ]);
      _pPeca = r[0];
      _pFundo = r[1];
      _pArco = r[2];
    } catch (_) {
      _pPeca = _pFundo = _pArco = null;
    }
  }
}

/// Shaders de uma camada que se redesenha a toda hora (rolagem, inclinação):
/// reaproveita os dela em vez de criar outros a cada quadro.
class _Rodizio {
  final ui.FragmentProgram? _p;
  final _s = <ui.FragmentShader>[];
  int _vez = 0;
  _Rodizio(this._p);
  ui.FragmentShader? get proximo {
    final p = _p;
    if (p == null) return null;
    const n = kIsWeb ? 3 : 1;
    if (_s.length < n) {
      _s.add(p.fragmentShader());
      return _s.last;
    }
    _vez = (_vez + 1) % n;
    return _s[_vez];
  }
}

// ------------------------------------------------------------------------ luz

/// Inclinação do celular em relação a como ele estava (−1 a 1 em cada eixo).
/// Move as luzes da cena e o brilho das bordas.
final luzDoVidro = ValueNotifier<Offset>(Offset.zero);

/// Ajuste da pessoa: a luz acompanha o movimento do celular.
final luzAcompanha = ValueNotifier<bool>(true);

class LuzMovel {
  static StreamSubscription<AccelerometerEvent>? _sub;
  static double _rx = 0, _ry = 0, _lx = 0, _ly = 0;
  static bool _primeiro = true;
  /// Falso nos testes e na versão de exemplo, onde o sensor não é usado.
  static bool carregou = false;

  static Future<void> carregar() async {
    carregou = true;
    try {
      final sp = await SharedPreferences.getInstance();
      luzAcompanha.value = sp.getBool('luzAcompanha') ?? true;
    } catch (_) {}
  }

  static Future<void> definir(bool v) async {
    luzAcompanha.value = v;
    v ? ligar() : desligar();
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool('luzAcompanha', v);
    } catch (_) {}
  }

  /// Começa a ouvir o sensor (só no celular).
  static void ligar() {
    if (kIsWeb || !luzAcompanha.value || _sub != null) return;
    _primeiro = true;
    try {
      _sub = accelerometerEventStream(samplingPeriod: const Duration(milliseconds: 33)).listen(_leitura, onError: (_) => desligar(), cancelOnError: true);
    } catch (_) {
      _sub = null;
    }
  }

  static void desligar() {
    _sub?.cancel();
    _sub = null;
    if (luzDoVidro.value != Offset.zero) luzDoVidro.value = Offset.zero;
  }

  static void _leitura(AccelerometerEvent e) {
    if (_primeiro) {
      _primeiro = false;
      _rx = _lx = e.x;
      _ry = _ly = e.y;
      return;
    }
    // a média rápida segue a mão; a lenta vira o "normal" depois de uns segundos.
    // A diferença é a inclinação: a luz mexe com o movimento e volta ao lugar.
    _rx += (e.x - _rx) * .30;
    _ry += (e.y - _ry) * .30;
    _lx += (e.x - _lx) * .022;
    _ly += (e.y - _ly) * .022;
    double suave(double v) => v / (1 + v.abs());
    final n = Offset(suave((_rx - _lx) / 2.6), suave((_ry - _ly) / -2.6));
    // tremidas pequenas não redesenham nada
    if ((n - luzDoVidro.value).distance > .016) luzDoVidro.value = n;
  }
}

// -------------------------------------------------------------------- receita

/// Tudo o que define o desenho de uma peça.
@immutable
class ReceitaVidro {
  final TipoVidro tipo;
  final double raio, esp, bisel, forca, alfa;
  /// Cor da peça; o alfa diz quanto ela pinta o vidro.
  final Color? cor;
  final bool escuro;
  const ReceitaVidro({required this.tipo, required this.escuro, this.raio = 28, this.esp = 4, this.bisel = 7, this.forca = 1, this.alfa = 1, this.cor});

  ReceitaVidro com({double? esp, double? forca, Color? cor}) =>
      ReceitaVidro(tipo: tipo, escuro: escuro, raio: raio, esp: esp ?? this.esp, bisel: bisel, forca: forca ?? this.forca, alfa: alfa, cor: cor ?? this.cor);

  @override
  bool operator ==(Object o) =>
      o is ReceitaVidro && o.tipo == tipo && o.raio == raio && o.esp == esp && o.bisel == bisel && o.forca == forca && o.alfa == alfa && o.cor == cor && o.escuro == escuro;
  @override
  int get hashCode => Object.hash(tipo, raio, esp, bisel, forca, alfa, cor, escuro);
}

Size _tamTela() {
  final v = ui.PlatformDispatcher.instance.views.first;
  return v.physicalSize / v.devicePixelRatio;
}

/// Desenha uma peça com o canto em (0,0). [pos] é onde ela está na tela.
/// [sombreador]: o de uma camada que se redesenha sempre (evita criar outro).
void pintarVidro(Canvas canvas, Size tam, ReceitaVidro r, {Offset pos = Offset.zero, required double px, Size? tela, Offset? luz, ui.FragmentShader? sombreador}) {
  if (tam.isEmpty) return;
  final s = sombreador ?? Vidros.novaPeca();
  if (s == null) return _reserva(canvas, tam, r);
  final t = tela ?? _tamTela();
  final l = luz ?? luzDoVidro.value;
  final c = r.cor;
  final v = <double>[
    tam.width, tam.height, pos.dx, pos.dy, t.width, t.height, l.dx, l.dy,
    r.raio, r.esp, r.bisel, r.tipo.index.toDouble(), px, r.forca, r.escuro ? 1 : 0, r.alfa,
    c?.r ?? 0, c?.g ?? 0, c?.b ?? 0, c?.a ?? 0,
  ];
  for (var i = 0; i < v.length; i++) {
    s.setFloat(i, v[i]);
  }
  // sobra em volta para a sombra e a luz que cai embaixo
  final Rect area = switch (r.tipo) {
    TipoVidro.poco => (Offset.zero & tam).inflate(1),
    TipoVidro.gema => Rect.fromLTRB(-20, -10, tam.width + 20, tam.height + 30 + r.esp),
    TipoVidro.botao => Rect.fromLTRB(-18, -10, tam.width + 18, tam.height + 28 + r.esp),
    _ => Rect.fromLTRB(-30, -14, tam.width + 30, tam.height + 52 + r.esp),
  };
  canvas.drawRect(area, Paint()..shader = s);
}

// ------------------------------------------------------- camada que segue a luz

/// O vidro de uma peça grande, numa camada própria: acompanha a rolagem e a
/// inclinação sem redesenhar o conteúdo que está por cima.
class CamadaVidro extends StatelessWidget {
  final ReceitaVidro receita;
  /// Falso: desenha uma vez só (peças pequenas dentro de outras).
  final bool viva;
  const CamadaVidro(this.receita, {super.key, this.viva = true});
  @override
  Widget build(BuildContext context) {
    final rolagens = <Listenable>[];
    if (viva) {
      // o poço está preso ao cartão: só a inclinação mexe com ele, a rolagem não
      var s = receita.tipo == TipoVidro.poco ? null : Scrollable.maybeOf(context);
      while (s != null) {
        rolagens.add(s.position);
        s = Scrollable.maybeOf(s.context);
      }
    }
    return _CamadaVidro(receita, viva, MediaQuery.devicePixelRatioOf(context), MediaQuery.sizeOf(context), rolagens);
  }
}

class _CamadaVidro extends LeafRenderObjectWidget {
  final ReceitaVidro receita;
  final bool viva;
  final double dpr;
  final Size tela;
  final List<Listenable> rolagens;
  const _CamadaVidro(this.receita, this.viva, this.dpr, this.tela, this.rolagens);
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderVidro(receita, viva, dpr, tela, rolagens);
  @override
  void updateRenderObject(BuildContext context, _RenderVidro ro) => ro.atualizar(receita, viva, dpr, tela, rolagens);
}

class _RenderVidro extends RenderBox {
  ReceitaVidro _r;
  bool _viva;
  double _dpr;
  Size _tela;
  List<Listenable> _rolagens;
  final _sombreadores = _Rodizio(Vidros._pPeca);
  _RenderVidro(this._r, this._viva, this._dpr, this._tela, this._rolagens);

  void atualizar(ReceitaVidro r, bool viva, double dpr, Size tela, List<Listenable> rolagens) {
    if (!listEquals(rolagens, _rolagens) || viva != _viva) {
      if (attached) _soltar();
      _rolagens = rolagens;
      final mudou = viva != _viva;
      _viva = viva;
      if (attached) _ouvir();
      if (mudou) markNeedsCompositingBitsUpdate();
    }
    if (r != _r || dpr != _dpr || tela != _tela) {
      _r = r;
      _dpr = dpr;
      _tela = tela;
    }
    markNeedsPaint();
  }

  void _ouvir() {
    if (!_viva) return;
    luzDoVidro.addListener(markNeedsPaint);
    for (final l in _rolagens) {
      l.addListener(markNeedsPaint);
    }
  }

  void _soltar() {
    luzDoVidro.removeListener(markNeedsPaint);
    for (final l in _rolagens) {
      l.removeListener(markNeedsPaint);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _ouvir();
  }

  @override
  void detach() {
    _soltar();
    super.detach();
  }

  @override
  bool get isRepaintBoundary => _viva;
  @override
  bool get sizedByParent => true;
  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;
  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    pintarVidro(canvas, size, _r, pos: localToGlobal(Offset.zero), px: 1 / _dpr, tela: _tela, sombreador: _sombreadores.proximo);
    canvas.restore();
  }
}

// ------------------------------------------------------------------- a peça

/// Uma peça de vidro com conteúdo. É a base dos cartões, blocos e botões.
///
/// Com [onTap], a peça afunda no toque: desce até quase encostar no fundo (a
/// borda de baixo some) e volta com um pulinho.
class Vidro extends StatefulWidget {
  final Widget? child;
  final TipoVidro tipo;
  final double raio, esp, forca, alfa;
  /// Só no poço: a profundidade do corte (0 = rebaixo raso).
  final double fundo;
  final double? bisel, largura, altura;
  final Color? cor;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap, onLongPress;
  /// Corta o conteúdo nos cantos (listas com linhas que vão até a borda).
  final bool recortar;
  /// Acompanha a rolagem e a inclinação (por padrão, só as placas).
  final bool? viva;
  final AlignmentGeometry? alinhar;
  /// Nulo = o do tema (o cartão de crédito é sempre um vidro escuro tingido).
  final bool? escuro;
  const Vidro({
    super.key,
    this.child,
    this.tipo = TipoVidro.placa,
    this.raio = S.raio,
    this.esp = 4,
    this.fundo = 0,
    this.bisel,
    this.forca = 1,
    this.alfa = 1,
    this.cor,
    this.padding = EdgeInsets.zero,
    this.onTap,
    this.onLongPress,
    this.recortar = false,
    this.viva,
    this.largura,
    this.altura,
    this.alinhar,
    this.escuro,
  });

  @override
  State<Vidro> createState() => _VidroState();
}

class _VidroState extends State<Vidro> with SingleTickerProviderStateMixin {
  AnimationController? _a;

  AnimationController get _aperto => _a ??= AnimationController(vsync: this, duration: const Duration(milliseconds: 90), reverseDuration: const Duration(milliseconds: 300));

  @override
  void dispose() {
    _a?.dispose();
    super.dispose();
  }

  void _toque(bool baixo) {
    if (!mounted || semAnimacao(context)) return;
    if (baixo) {
      _aperto.forward();
    } else if (_aperto.value < .7 && _aperto.status == AnimationStatus.forward) {
      // toque rápido: desce até o fim antes de voltar
      _aperto.forward().whenComplete(() {
        if (mounted) _aperto.reverse();
      });
    } else {
      _aperto.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final placa = w.tipo == TipoVidro.placa || w.tipo == TipoVidro.flutuante;
    final receita = ReceitaVidro(
      tipo: w.tipo,
      escuro: w.escuro ?? S.escuro,
      raio: w.raio,
      esp: w.tipo == TipoVidro.poco ? w.fundo : w.esp,
      bisel: w.bisel ?? (placa ? 7 : 5),
      forca: w.forca,
      alfa: w.alfa,
      cor: w.cor,
    );
    final viva = w.viva ?? (placa || w.fundo > 0);
    final r = BorderRadius.circular(w.raio);
    Widget c = Padding(padding: w.padding, child: w.alinhar != null ? Align(alignment: w.alinhar!, child: w.child) : w.child);
    if (w.onTap != null || w.onLongPress != null) {
      c = InkWell(
        borderRadius: r,
        onTap: w.onTap,
        onLongPress: w.onLongPress,
        onHighlightChanged: _toque,
        splashColor: S.escuro ? const Color(0x14FFFFFF) : const Color(0x0F000000),
        highlightColor: S.escuro ? const Color(0x08FFFFFF) : const Color(0x08000000),
        child: c,
      );
    }
    c = Material(type: MaterialType.transparency, child: c);
    if (w.recortar) c = ClipRRect(borderRadius: r, child: c);
    if (w.largura != null || w.altura != null) c = SizedBox(width: w.largura, height: w.altura, child: c);

    Widget peca(ReceitaVidro rc) => Stack(fit: StackFit.passthrough, clipBehavior: Clip.none, children: [Positioned.fill(child: CamadaVidro(rc, viva: viva)), c]);
    if (w.onTap == null) return peca(receita);
    return AnimatedBuilder(
      animation: _aperto,
      builder: (_, __) {
        final v = _aperto.status == AnimationStatus.reverse ? 1 - Curves.easeOutBack.transform(1 - _aperto.value) : Curves.easeOut.transform(_aperto.value);
        if (v == 0) return Transform.translate(offset: Offset.zero, child: peca(receita));
        final desce = w.tipo == TipoVidro.poco ? 0.0 : math.min(w.esp, 5) * .8 * v;
        return Transform.translate(offset: Offset(0, desce), child: peca(receita.com(esp: math.max(0, receita.esp - desce), forca: w.forca * (1 + .35 * v))));
      },
    );
  }
}

/// Cartão de vidro com o respiro padrão.
class CartaoVidro extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double raio, esp;
  final VoidCallback? onTap;
  final Color? cor;
  const CartaoVidro({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 20), this.raio = S.raio, this.esp = 4.5, this.onTap, this.cor});
  @override
  Widget build(BuildContext context) => Vidro(raio: raio, esp: esp, padding: padding, onTap: onTap, cor: cor, child: child);
}

/// Quadradinho colorido com um ícone (atalhos, avisos): uma gema de vidro.
class Gema extends StatelessWidget {
  final Color cor;
  final double tam, raio;
  final Widget child;
  final double esp;
  const Gema({super.key, required this.cor, required this.child, this.tam = 46, double? raio, this.esp = 3}) : raio = raio ?? tam * .32;
  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: tam,
        child: DecoratedBox(
          decoration: VidroDeco(ReceitaVidro(tipo: TipoVidro.gema, escuro: S.escuro, raio: raio, esp: esp, cor: cor)),
          child: Center(child: child),
        ),
      );
}

// ------------------------------------------------------------------ decoração

/// O vidro como decoração (para usar em Container, Ink e DecoratedBox). Não
/// acompanha a rolagem: é para as peças pequenas (poços, gemas, botões).
class VidroDeco extends Decoration {
  final ReceitaVidro receita;
  const VidroDeco(this.receita);
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _PintorDeco(receita);
  @override
  Path getClipPath(Rect rect, TextDirection textDirection) => Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(math.min(receita.raio, rect.shortestSide / 2))));
  @override
  bool hitTest(Size size, Offset position, {TextDirection? textDirection}) =>
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(math.min(receita.raio, size.shortestSide / 2))).contains(position);
  @override
  bool operator ==(Object o) => o is VidroDeco && o.receita == receita;
  @override
  int get hashCode => receita.hashCode;
}

class _PintorDeco extends BoxPainter {
  final ReceitaVidro r;
  _PintorDeco(this.r);
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    pintarVidro(canvas, cfg.size!, r, pos: Offset(offset.dx, _tamTela().height * .45), px: 1 / (cfg.devicePixelRatio ?? 2));
    canvas.restore();
  }
}

/// Rebaixo no vidro (números de apoio, campos, trilhos).
Decoration pocoVidro({double raio = 20, Color? cor}) => VidroDeco(ReceitaVidro(tipo: TipoVidro.poco, escuro: S.escuro, raio: raio, esp: 0, cor: cor));

/// Peça cheia com a própria cor (botão principal, selos).
Decoration gemaVidro(Color cor, {double raio = 99, double esp = 3, double forca = 1, double alfa = 1}) =>
    VidroDeco(ReceitaVidro(tipo: TipoVidro.gema, escuro: S.escuro, raio: raio, esp: esp, cor: cor, forca: forca, alfa: alfa));

/// Lâmina pequena de vidro (botões redondos, pílulas secundárias). Com [cor], o
/// vidro fica tingido.
Decoration botaoVidro({double raio = 99, double esp = 2.5, Color? cor, double forca = .7}) =>
    VidroDeco(ReceitaVidro(tipo: TipoVidro.botao, escuro: S.escuro, raio: raio, esp: esp, bisel: 5, forca: forca, cor: cor ?? S.vidroBotao));

// ----------------------------------------------------------------- fundo vivo

/// Fundo das telas: grafite (claro: cinza bem clarinho) com luzes verdes suaves
/// que se mexem com a inclinação do celular.
class FundoVivo extends StatelessWidget {
  final Widget child;
  const FundoVivo({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.passthrough, children: [
        Positioned.fill(child: _CamadaFundo(S.escuro, MediaQuery.devicePixelRatioOf(context), MediaQuery.sizeOf(context), Offset.zero, 1, true)),
        child,
      ]);
}

/// Névoa: o próprio fundo aparecendo aos poucos por cima do conteúdo, para ele
/// sumir na distância perto do cabeçalho ([deBaixo] falso) ou do menu.
class Nevoa extends StatelessWidget {
  final bool deBaixo;
  final double forca, altura;
  const Nevoa({super.key, required this.altura, this.deBaixo = false, this.forca = 1});
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: SizedBox(
          height: altura,
          child: _CamadaFundo(S.escuro, MediaQuery.devicePixelRatioOf(context), MediaQuery.sizeOf(context), deBaixo ? Offset(0, altura * .72) : Offset(altura, altura * .12), forca, false),
        ),
      );
}

class _CamadaFundo extends LeafRenderObjectWidget {
  final bool escuro;
  final double dpr;
  final Size tela;
  /// Altura em que a névoa é zero (dx) e em que é total (dy).
  final Offset rampa;
  final double alfa;
  final bool inteiro;
  const _CamadaFundo(this.escuro, this.dpr, this.tela, this.rampa, this.alfa, this.inteiro);
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFundo(this);
  @override
  void updateRenderObject(BuildContext context, _RenderFundo ro) => ro.w = this;
}

class _RenderFundo extends RenderBox {
  _CamadaFundo _w;
  final _sombreadores = _Rodizio(Vidros._pFundo);
  _RenderFundo(this._w);
  set w(_CamadaFundo v) {
    _w = v;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    luzDoVidro.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    luzDoVidro.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;
  @override
  bool get sizedByParent => true;
  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;
  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_w.alfa <= 0) return;
    final canvas = context.canvas;
    final r = offset & size;
    final s = _sombreadores.proximo;
    if (s == null) return _fundoReserva(canvas, r, _w);
    final pos = localToGlobal(Offset.zero);
    final l = luzDoVidro.value;
    final v = <double>[pos.dx, pos.dy, _w.tela.width, _w.tela.height, l.dx, l.dy, _w.rampa.dx, _w.rampa.dy, 1 / _w.dpr, _w.escuro ? 1 : 0, _w.alfa];
    for (var i = 0; i < v.length; i++) {
      s.setFloat(i, v[i]);
    }
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.drawRect(Offset.zero & size, Paint()..shader = s);
    canvas.restore();
  }
}

/// Faz o conteúdo de uma lista sumir na névoa ao chegar no alto (perto do
/// título). Parada no começo, a lista fica inteira.
class ComNevoa extends StatefulWidget {
  final Widget child;
  final double altura;
  /// Cor em que o conteúdo some; nula = o fundo das telas.
  final Color? cor;
  const ComNevoa({super.key, required this.child, this.altura = 40, this.cor});
  @override
  State<ComNevoa> createState() => _ComNevoaState();
}

class _ComNevoaState extends State<ComNevoa> {
  final _f = ValueNotifier<double>(0);

  bool _rolou(ScrollMetrics m) {
    if (m.axis == Axis.vertical) _f.value = ((m.pixels - 2) / 26).clamp(0.0, 1.0);
    return false;
  }

  @override
  void dispose() {
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollNotification>(
        onNotification: (n) => n.depth == 0 ? _rolou(n.metrics) : false,
        child: Stack(fit: StackFit.passthrough, children: [
          widget.child,
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: ValueListenableBuilder<double>(
              valueListenable: _f,
              builder: (_, v, __) {
                final c = widget.cor;
                if (c == null) return Nevoa(altura: widget.altura, forca: v);
                return IgnorePointer(
                  child: Container(
                    height: widget.altura,
                    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.withValues(alpha: v), c.withValues(alpha: 0)])),
                  ),
                );
              },
            ),
          ),
        ]),
      );
}

// ------------------------------------------------------------- vidro flutuante

/// Vidro que deixa ver o que passa por trás, desfocado e com a cor viva (menu de
/// baixo, folhas que sobem).
class VidroFlutuante extends StatelessWidget {
  final Widget child;
  final double raio, esp, alfa, desfoque;
  /// Só os cantos de cima (folhas que sobem de baixo).
  final bool folha;
  /// Nulo = o do tema (o visualizador de documentos é sempre escuro).
  final bool? escuro;
  const VidroFlutuante({super.key, required this.child, this.raio = 36, this.esp = 4, this.alfa = .62, this.desfoque = 18, this.folha = false, this.escuro});

  /// Desfoca e aviva a cor do que está atrás.
  static ui.ImageFilter filtro(double s) => ui.ImageFilter.compose(
        outer: ui.ImageFilter.blur(sigmaX: s, sigmaY: s, tileMode: TileMode.clamp),
        inner: const ColorFilter.matrix(<double>[
          1.42, -.32, -.10, 0, 0, //
          -.18, 1.28, -.10, 0, 0, //
          -.18, -.32, 1.50, 0, 0, //
          0, 0, 0, 1, 0, //
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final r = folha ? BorderRadius.vertical(top: Radius.circular(raio)) : BorderRadius.circular(raio);
    final receita = ReceitaVidro(tipo: TipoVidro.flutuante, escuro: escuro ?? S.escuro, raio: raio, esp: folha ? 0 : esp, bisel: folha ? 8 : 9, alfa: alfa);
    return Stack(fit: StackFit.passthrough, clipBehavior: Clip.none, children: [
      Positioned.fill(
        child: ClipRRect(borderRadius: r, child: BackdropFilter(filter: filtro(desfoque), child: const SizedBox.expand())),
      ),
      // na folha, os cantos de baixo ficam para fora da tela
      Positioned(
        left: folha ? -1.5 : 0,
        right: folha ? -1.5 : 0,
        top: 0,
        bottom: folha ? -raio - 8 : 0,
        child: folha ? ClipRRect(borderRadius: r, child: CamadaVidro(receita)) : CamadaVidro(receita),
      ),
      child,
    ]);
  }
}

/// Degradê que dá volume a uma barra de gráfico (como um tubo de gel visto de
/// frente). [deitada]: a barra vai da esquerda para a direita.
LinearGradient gelBarra(Color c, {bool deitada = false, double alfa = 1}) {
  final esc = S.escuro;
  Color t(Color para, double q) => Color.lerp(c, para, q)!.withValues(alpha: alfa);
  return LinearGradient(
    begin: deitada ? Alignment.topCenter : Alignment.centerLeft,
    end: deitada ? Alignment.bottomCenter : Alignment.centerRight,
    colors: [t(Colors.black, esc ? .20 : .06), t(Colors.white, .30), t(c, 0), t(Colors.black, esc ? .26 : .12)],
    stops: const [0, .30, .62, 1],
  );
}

/// Sombra colorida embaixo da linha principal de um gráfico.
Shadow sombraLinha(Color c) => Shadow(color: Color.lerp(c, Colors.black, S.escuro ? .35 : 0)!.withValues(alpha: S.escuro ? .55 : .30), offset: const Offset(0, 5), blurRadius: 7);

// ----------------------------------------------------------- barra em tubo

/// Barra de progresso: um tubo cavado no vidro com um gel colorido dentro.
class TuboVidro extends StatelessWidget {
  /// De 0 a 1 (acima de 1 enche tudo).
  final double valor;
  final Color cor;
  /// Cor do resto do tubo (barras de duas partes); nulo = vazio.
  final Color? resto;
  final double altura;
  final Duration duracao;
  final bool? escuro;
  const TuboVidro(this.valor, {super.key, required this.cor, this.resto, this.altura = 10, this.duracao = const Duration(milliseconds: 900), this.escuro});
  @override
  Widget build(BuildContext context) {
    final v = valor.isNaN ? 0.0 : valor.clamp(0.0, 1.0).toDouble();
    final px = 1 / MediaQuery.devicePixelRatioOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: v),
      duration: semAnimacao(context) ? Duration.zero : duracao,
      curve: Curves.easeOutCubic,
      builder: (_, x, __) => CustomPaint(size: Size(double.infinity, altura), painter: _Tubo(x, cor, resto, escuro ?? S.escuro, px)),
    );
  }
}

class _Tubo extends CustomPainter {
  final double v, px;
  final Color cor;
  final Color? resto;
  final bool escuro;
  _Tubo(this.v, this.cor, this.resto, this.escuro, this.px);
  @override
  void paint(Canvas canvas, Size s) {
    pintarVidro(canvas, s, ReceitaVidro(tipo: TipoVidro.poco, escuro: escuro, raio: s.height / 2, esp: 0), px: px);
    final folga = s.height >= 9 ? 1.5 : 1.0;
    final h = s.height - 2 * folga;
    void gel(double parte, Color c) => pintarVidro(canvas, Size(math.max(h, (s.width - 2 * folga) * parte), h), ReceitaVidro(tipo: TipoVidro.gema, escuro: escuro, raio: h / 2, esp: 0, bisel: h * .45, cor: c), px: px);
    canvas.save();
    canvas.translate(folga, folga);
    if (resto != null) gel(1, resto!);
    if (v > 0) gel(v, cor);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Tubo o) => o.v != v || o.cor != cor || o.resto != resto || o.escuro != escuro || o.px != px;
}

/// Tubo com pedaços de gel de cores diferentes, um ao lado do outro.
class BarraPartes extends StatelessWidget {
  final List<(double, Color)> partes;
  final double altura;
  const BarraPartes(this.partes, {super.key, this.altura = 16});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(double.infinity, altura), painter: _Partes(partes, S.escuro, 1 / MediaQuery.devicePixelRatioOf(context)));
}

class _Partes extends CustomPainter {
  final List<(double, Color)> partes;
  final bool escuro;
  final double px;
  _Partes(this.partes, this.escuro, this.px);
  @override
  void paint(Canvas canvas, Size s) {
    pintarVidro(canvas, s, ReceitaVidro(tipo: TipoVidro.poco, escuro: escuro, raio: s.height / 2, esp: 0), px: px);
    final l = [for (final p in partes) if (p.$1 > 0) p];
    final tot = l.fold<double>(0, (a, p) => a + p.$1);
    if (tot <= 0) return;
    const folga = 2.0, vao = 2.0;
    final h = s.height - 2 * folga;
    final util = s.width - 2 * folga - vao * (l.length - 1);
    // pedaço pequeno ainda aparece; o que ele ganha sai dos maiores
    final minimo = math.min(h * .7, util / l.length);
    final larg = [for (final p in l) math.max(minimo, util * p.$1 / tot)];
    final sobra = larg.fold<double>(0, (a, b) => a + b) - util;
    if (sobra > 0) {
      final folgados = [for (final w in larg) math.max(0.0, w - minimo)];
      final tf = folgados.fold<double>(0, (a, b) => a + b);
      if (tf > 0) {
        for (var i = 0; i < larg.length; i++) {
          larg[i] -= sobra * folgados[i] / tf;
        }
      }
    }
    var x = folga;
    for (var i = 0; i < l.length; i++) {
      canvas.save();
      canvas.translate(x, folga);
      pintarVidro(canvas, Size(larg[i], h), ReceitaVidro(tipo: TipoVidro.gema, escuro: escuro, raio: l.length == 1 ? h / 2 : math.min(5, h / 2), esp: 0, bisel: h * .4, forca: .5, cor: l[i].$2), px: px);
      canvas.restore();
      x += larg[i] + vao;
    }
  }

  @override
  bool shouldRepaint(_Partes o) => true;
}

// ------------------------------------------------------- bordas para o tema

/// Borda dos campos de texto: o campo vira um poço no vidro.
class BordaPoco extends OutlineInputBorder {
  const BordaPoco({super.borderRadius = const BorderRadius.all(Radius.circular(18)), super.borderSide = BorderSide.none, super.gapPadding});

  /// O nome do campo fica dentro do rebaixo, e não cortando a beirada.
  @override
  bool get isOutline => false;

  @override
  BordaPoco copyWith({BorderSide? borderSide, BorderRadius? borderRadius, double? gapPadding}) =>
      BordaPoco(borderSide: borderSide ?? this.borderSide, borderRadius: borderRadius ?? this.borderRadius, gapPadding: gapPadding ?? this.gapPadding);
  @override
  BordaPoco scale(double t) => BordaPoco(borderSide: borderSide.scale(t), borderRadius: borderRadius * t, gapPadding: gapPadding * t);
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is BordaPoco ? _entre(a, this, t) : super.lerpFrom(a, t);
  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is BordaPoco ? _entre(this, b, t) : super.lerpTo(b, t);
  static BordaPoco _entre(BordaPoco a, BordaPoco b, double t) => BordaPoco(
        borderRadius: BorderRadius.lerp(a.borderRadius, b.borderRadius, t)!,
        borderSide: BorderSide.lerp(a.borderSide, b.borderSide, t),
        gapPadding: b.gapPadding,
      );

  @override
  void paint(Canvas canvas, Rect rect, {double? gapStart, double gapExtent = 0.0, double gapPercentage = 0.0, TextDirection? textDirection}) {
    canvas.save();
    canvas.translate(rect.left, rect.top);
    final px = 1 / ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
    pintarVidro(canvas, rect.size, ReceitaVidro(tipo: TipoVidro.poco, escuro: S.escuro, raio: borderRadius.topLeft.x, esp: 0), px: px);
    canvas.restore();
    // foco e erro: um fio de cor por dentro da quina
    if (borderSide.style != BorderStyle.none && borderSide.width > 0) {
      final rr = borderRadius.toRRect(rect).deflate(borderSide.width / 2);
      canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderSide.width
          ..color = borderSide.color,
      );
    }
  }

  @override
  bool operator ==(Object o) => o is BordaPoco && o.borderSide == borderSide && o.borderRadius == borderRadius && o.gapPadding == gapPadding;
  @override
  int get hashCode => Object.hash(borderSide, borderRadius, gapPadding);
}

/// Contorno das janelas e menus que abrem: fio de luz no alto e grossura embaixo.
class FormaVidro extends RoundedRectangleBorder {
  final double esp;
  const FormaVidro({super.borderRadius = const BorderRadius.all(Radius.circular(28)), this.esp = 4});

  @override
  FormaVidro copyWith({BorderSide? side, BorderRadiusGeometry? borderRadius}) => FormaVidro(borderRadius: borderRadius ?? this.borderRadius, esp: esp);
  @override
  ShapeBorder scale(double t) => FormaVidro(borderRadius: borderRadius * t, esp: esp * t);
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => this;
  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is FormaVidro ? b : super.lerpTo(b, t);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final rr = borderRadius.resolve(textDirection).toRRect(rect);
    final esc = S.escuro;
    // a grossura, por fora, embaixo
    if (esp > 0) {
      canvas.save();
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(rect.inflate(90))
          ..addRRect(rr),
      );
      canvas.drawRRect(
        rr.shift(Offset(0, esp + 14)),
        Paint()
          ..color = Colors.black.withValues(alpha: esc ? .6 : .22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
      );
      canvas.drawRRect(
        rr.shift(Offset(0, esp)),
        Paint()
          ..shader = LinearGradient(colors: esc ? const [Color(0xFF17502F), Color(0xFF4FA865), Color(0xFF1E5E3A)] : const [Color(0xFF9CCBA6), Color(0xFFBFE6C2), Color(0xFF9CCBA6)], stops: const [0, .62, 1]).createShader(rect),
      );
      canvas.restore();
    }
    canvas.drawRRect(
      rr.deflate(.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: esc ? const [Color(0x6BFFFFFF), Color(0x1FFFFFFF), Color(0x14FFFFFF)] : const [Color(0xFFFFFFFF), Color(0x14000000), Color(0x1A000000)],
          stops: const [0, .25, 1],
        ).createShader(rect),
    );
  }

  @override
  bool operator ==(Object o) => o is FormaVidro && o.borderRadius == borderRadius && o.esp == esp;
  @override
  int get hashCode => Object.hash(borderRadius, esp);
}

/// Fundo dos botões do tema (FilledButton e OutlinedButton): a pílula ganha
/// relevo e afunda quando apertada. O botão precisa de clipBehavior: Clip.none
/// (senão o Material corta a grossura e a sombra).
Widget fundoBotaoCheio(BuildContext context, Set<WidgetState> estados, Widget? child) => _FundoBotao(estados: estados, cor: S.cta, child: child);
Widget fundoBotaoVidro(BuildContext context, Set<WidgetState> estados, Widget? child) => _FundoBotao(estados: estados, child: child);

/// Botão cheio em outra cor (vermelho para apagar, por exemplo).
ButtonStyle botaoCor(Color cor, {Color texto = Colors.white}) => ButtonStyle(
      foregroundColor: WidgetStatePropertyAll(texto),
      backgroundBuilder: (context, estados, child) => _FundoBotao(estados: estados, cor: cor, child: child),
    );

class _FundoBotao extends StatelessWidget {
  final Set<WidgetState> estados;
  /// Cor da peça cheia; nula = vidro.
  final Color? cor;
  final Widget? child;
  const _FundoBotao({required this.estados, this.cor, this.child});
  @override
  Widget build(BuildContext context) {
    if (estados.contains(WidgetState.disabled)) {
      return DecoratedBox(decoration: pocoVidro(raio: 99), child: Opacity(opacity: .55, child: child));
    }
    final baixo = estados.contains(WidgetState.pressed);
    final c = cor;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: baixo ? 1 : 0),
      duration: Duration(milliseconds: semAnimacao(context) ? 0 : (baixo ? 80 : 240)),
      curve: baixo ? Curves.easeOut : Curves.easeOutBack,
      child: child,
      builder: (_, v, filho) {
        final esp = c != null ? 3.0 : 2.5;
        final dy = esp * .8 * v;
        final fica = math.max(0.0, esp - dy);
        return Transform.translate(
          offset: Offset(0, dy),
          child: DecoratedBox(decoration: c != null ? gemaVidro(c, esp: fica, forca: .8) : botaoVidro(esp: fica), child: filho),
        );
      },
    );
  }
}

// ------------------------------------------------------- desenho sem o shader

void _reserva(Canvas canvas, Size tam, ReceitaVidro r) {
  final rect = Offset.zero & tam;
  final raio = Radius.circular(math.min(r.raio, tam.shortestSide / 2));
  final rr = RRect.fromRectAndRadius(rect, raio);
  final esc = r.escuro;
  LinearGradient desce(List<Color> c) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c);

  if (r.tipo == TipoVidro.poco) {
    if (r.esp > 0) {
      // a parede do corte, em cima, e o fundo
      canvas.save();
      canvas.clipRRect(rr);
      canvas.drawRRect(rr, Paint()..color = esc ? const Color(0xFF1B4A2E) : const Color(0xFF9CCBA6));
      canvas.drawRRect(rr.shift(Offset(0, r.esp)), Paint()..color = esc ? const Color(0xFF101315) : const Color(0xFFEDF7F1));
      canvas.restore();
    }
    canvas.drawRRect(rr, Paint()..shader = desce(esc ? const [Color(0x66000000), Color(0x38000000)] : const [Color(0x1C0C1614), Color(0x0C0C1614)]).createShader(rect));
    if (r.cor != null) canvas.drawRRect(rr, Paint()..color = r.cor!);
    canvas.drawRRect(
      rr.deflate(.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = desce(esc ? const [Color(0x59000000), Color(0x2EFFFFFF)] : const [Color(0x1F000000), Color(0xE6FFFFFF)]).createShader(rect),
    );
    return;
  }

  final gema = r.tipo == TipoVidro.gema;
  final cor = r.cor;
  if (r.tipo != TipoVidro.flutuante) {
    canvas.drawRRect(
      rr.shift(Offset(0, r.esp + (gema ? 4 : 12))).deflate(3),
      Paint()
        ..color = Colors.black.withValues(alpha: esc ? .45 : .12)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, gema ? 5 : 12),
    );
  }
  if (r.esp > 0) {
    canvas.drawRRect(
      rr.shift(Offset(0, r.esp)),
      Paint()
        ..shader = LinearGradient(
          colors: gema && cor != null
              ? [Color.lerp(cor, Colors.black, .4)!, Color.lerp(cor, Colors.black, .3)!]
              : (esc ? const [Color(0xFF17502F), Color(0xFF4FA865), Color(0xFF1E5E3A)] : const [Color(0xFF9CCBA6), Color(0xFFBFE6C2), Color(0xFF9CCBA6)]),
        ).createShader(rect),
    );
  }
  final List<Color> face = gema && cor != null
      ? [Color.lerp(cor, Colors.white, .18)!, cor]
      : (esc ? const [Color(0xFF282A2F), Color(0xFF191A1D)] : const [Color(0xFFFFFFFF), Color(0xFFF7F9F8)]);
  canvas.drawRRect(rr, Paint()..shader = desce([for (final c in face) c.withValues(alpha: r.alfa)]).createShader(rect));
  if (!gema && cor != null) canvas.drawRRect(rr, Paint()..color = cor);
  canvas.drawRRect(
    rr.deflate(.5),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: esc ? const [Color(0x70FFFFFF), Color(0x1AFFFFFF), Color(0x14FFFFFF)] : const [Color(0xFFFFFFFF), Color(0x10000000), Color(0x18000000)],
        stops: const [0, .3, 1],
      ).createShader(rect),
  );
}

void _fundoReserva(Canvas canvas, Rect r, _CamadaFundo w) {
  final a = w.escuro ? const Color(0xFF14151A) : const Color(0xFFF0F1F2);
  final b = w.escuro ? const Color(0xFF0C0D0F) : const Color(0xFFE5E8E9);
  if (w.inteiro) {
    canvas.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, b]).createShader(r));
    void brilho(Offset c, double raio, Color cor) => canvas.drawCircle(c, raio, Paint()..shader = RadialGradient(colors: [cor, cor.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: raio)));
    final l = math.min(r.width, 640.0);
    brilho(Offset(r.right, r.top + r.height * .12), l * .7, w.escuro ? const Color(0x1F3D9E4C) : const Color(0x33A3E635));
    brilho(Offset(r.left, r.top + r.height * .46), l * .75, w.escuro ? const Color(0x1A0A8F66) : const Color(0x2234D399));
    return;
  }
  final c = Color.lerp(a, b, w.rampa.dy > w.rampa.dx ? 1 : 0)!;
  final cima = w.rampa.dy < w.rampa.dx;
  canvas.drawRect(
    r,
    Paint()
      ..shader = LinearGradient(
        begin: cima ? Alignment.bottomCenter : Alignment.topCenter,
        end: cima ? Alignment.topCenter : Alignment.bottomCenter,
        colors: [c.withValues(alpha: 0), c.withValues(alpha: w.alfa)],
      ).createShader(r),
  );
}
