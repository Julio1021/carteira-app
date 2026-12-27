// Cenas animadas dos marcos do patrimônio, desenhadas à mão (sem arquivos de
// animação): cofrinho, semente, foguete, alpinista, troféu, portal, árvore,
// órbita, bandeira no cume, dois troféus e o diamante do milhão.
// Tudo num quadro de 200×200 que se ajusta ao tamanho pedido.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../dados/marcos.dart';
import 'site.dart';

// paleta das cenas
const _lima = Color(0xFFC2F23C);
const _verde = Color(0xFF22B573);
const _menta = Color(0xFF5EDB8A);
const _ouro = Color(0xFFF7C948);
const _ouroClaro = Color(0xFFFFE08A);
const _ouroEsc = Color(0xFFC99A1E);
const _escuro = Color(0xFF131416);

/// Cor de destaque de cada faixa de 100 mil (as cenas voltam com cores novas).
Color corDaFaixa(int faixa) => const [
      _lima,
      _menta,
      _ouro,
      Color(0xFF5B9CFF),
      Color(0xFF9B7BFF),
      Color(0xFFFF8A5B),
      Color(0xFF2DD4BF),
      Color(0xFFF472B6),
    ][faixa % 8];

/// Cena animada de um marco. [silhueta]: mostra só o contorno escuro (marco
/// ainda não alcançado, a surpresa fica para a hora). [parada]: um quadro só.
class CenaAnimada extends StatefulWidget {
  final Marco marco;
  final double tamanho;
  final bool silhueta, parada;
  /// Começa do zero (com a entrada da cena) — na comemoração.
  final bool comEntrada;
  /// Aproxima a cena (em caixas pequenas, para ela ocupar melhor o espaço).
  final double zoom;
  const CenaAnimada({super.key, required this.marco, this.tamanho = 160, this.silhueta = false, this.parada = false, this.comEntrada = false, this.zoom = 1});

  @override
  State<CenaAnimada> createState() => _CenaAnimadaState();
}

class _CenaAnimadaState extends State<CenaAnimada> with SingleTickerProviderStateMixin {
  // Na comemoração a cena corre a cada quadro; nos cartões, 30 vezes por segundo
  // já parece contínuo e gasta a metade.
  Ticker? _ticker;
  Timer? _passo;
  final _relogio = Stopwatch();
  final _t = ValueNotifier<double>(0);

  bool get _paradaDeVez => widget.parada || (MediaQuery.maybeDisableAnimationsOf(context) ?? false) || WidgetsBinding.instance.runtimeType.toString().contains('Test');

  // sem entrada, começa já no meio da animação (a cena aparece montada)
  void _anda() => _t.value = (widget.comEntrada ? 0.0 : 2.6) + _relogio.elapsedMicroseconds / 1e6;

  void _ligar(bool v) {
    if (v == _relogio.isRunning) return;
    if (v) {
      _relogio.start();
      if (widget.comEntrada) {
        (_ticker ??= createTicker((_) => _anda())).start();
      } else {
        _marcaPasso();
      }
    } else {
      _relogio.stop();
      _ticker?.stop();
      _passo?.cancel();
    }
  }

  /// Cada quadro desenhado marca o próximo: com o app em segundo plano não há
  /// quadro, então nada fica rodando.
  void _marcaPasso() {
    _passo?.cancel();
    _passo = Timer(const Duration(milliseconds: 22), () {
      if (!mounted || !_relogio.isRunning) return;
      _anda();
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _relogio.isRunning) _marcaPasso();
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_paradaDeVez) {
      _ligar(false);
      _t.value = 3.2;
    } else {
      _anda();
      _ligar(TickerMode.of(context));
    }
  }

  @override
  void dispose() {
    _relogio.stop();
    _passo?.cancel();
    _ticker?.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.tamanho,
          child: CustomPaint(painter: PintorCena(widget.marco, _t, silhueta: widget.silhueta, escuro: S.escuro, zoom: widget.zoom)),
        ),
      );
}

// --------------------------------------------------------------- utilidades
double _c01(double x) => x.clamp(0.0, 1.0);
double _saida(double x) => 1 - math.pow(1 - _c01(x), 3).toDouble();
double _elastico(double x) {
  x = _c01(x);
  if (x == 0 || x == 1) return x;
  return math.pow(2, -10 * x) * math.sin((x * 10 - .75) * (2 * math.pi / 3)) + 1;
}

double _rnd(int i) {
  final v = math.sin(i * 127.1 + 311.7) * 43758.5453;
  return v - v.floorToDouble();
}

Paint _p(Color c) => Paint()
  ..color = c
  ..isAntiAlias = true;
Paint _traco(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..isAntiAlias = true;
Paint _grad(Rect r, List<Color> cores, {Alignment ini = Alignment.topCenter, Alignment fim = Alignment.bottomCenter, List<double>? stops}) =>
    Paint()..shader = LinearGradient(begin: ini, end: fim, colors: cores, stops: stops).createShader(r);

/// Brilho de quatro pontas.
void _estrela(Canvas c, Offset p, double r, Color cor) {
  final q = r * .22;
  final path = Path()
    ..moveTo(p.dx, p.dy - r)
    ..quadraticBezierTo(p.dx + q, p.dy - q, p.dx + r, p.dy)
    ..quadraticBezierTo(p.dx + q, p.dy + q, p.dx, p.dy + r)
    ..quadraticBezierTo(p.dx - q, p.dy + q, p.dx - r, p.dy)
    ..quadraticBezierTo(p.dx - q, p.dy - q, p.dx, p.dy - r)
    ..close();
  c.drawPath(path, _p(cor));
}

/// Estrela de cinco pontas.
Path _estrela5(Offset c, double r) {
  final p = Path();
  for (var k = 0; k < 10; k++) {
    final a = -math.pi / 2 + k * math.pi / 5;
    final rr = k.isEven ? r : r * .45;
    final pt = c + Offset(math.cos(a), math.sin(a)) * rr;
    k == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}

/// Fogos: [n] faíscas saindo de [centro], de 0 a 1 em [fase].
void _fogos(Canvas c, Offset centro, double fase, Color cor, {int n = 12, double raio = 34, int semente = 0}) {
  if (fase <= 0 || fase >= 1) return;
  final e = _saida(fase);
  final a = (1 - fase).clamp(0.0, 1.0);
  for (var k = 0; k < n; k++) {
    final ang = k * 2 * math.pi / n + _rnd(semente + k) * .3;
    final r = raio * e * (.85 + _rnd(semente + k + 40) * .3);
    final dir = Offset(math.cos(ang), math.sin(ang));
    final p = centro + dir * r + Offset(0, fase * fase * 10);
    c.drawLine(centro + dir * r * .62 + Offset(0, fase * fase * 8), p, _traco(cor.withValues(alpha: a * .55), 1.6));
    c.drawCircle(p, 2.1 * (1 - fase * .5), _p(Color.lerp(cor, Colors.white, .35)!.withValues(alpha: a)));
  }
}

// ---------------------------------------------------------------- o pintor
class PintorCena extends CustomPainter {
  final Marco marco;
  final ValueNotifier<double> tempo;
  final bool silhueta, escuro;
  final double zoom;
  PintorCena(this.marco, this.tempo, {this.silhueta = false, this.escuro = true, this.zoom = 1}) : super(repaint: tempo);

  Color get _destaque => corDaFaixa(marco.faixa);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / 200;
    canvas.save();
    canvas.translate((size.width - 200 * k) / 2, (size.height - 200 * k) / 2);
    canvas.scale(k);
    if (zoom != 1) {
      canvas.translate(100, 100);
      canvas.scale(zoom);
      canvas.translate(-100, -100);
    }
    final t = tempo.value;
    if (silhueta) {
      // contorno: a cena inteira vira uma forma escura com um halo verde fraco
      const r = Rect.fromLTWH(-20, -20, 240, 240);
      final respira = 1 + math.sin(t * 1.6) * .015;
      canvas.translate(100, 100);
      canvas.scale(respira);
      canvas.translate(-100, -100);
      canvas.saveLayer(
        r,
        Paint()
          ..colorFilter = ColorFilter.mode((escuro ? _lima : const Color(0xFF65A30D)).withValues(alpha: escuro ? .28 : .35), BlendMode.srcIn)
          ..imageFilter = ui.ImageFilter.blur(sigmaX: 4 * k, sigmaY: 4 * k),
      );
      _cena(canvas, 3.2, efeitos: false);
      canvas.restore();
      canvas.saveLayer(r, Paint()..colorFilter = ColorFilter.mode(escuro ? const Color(0xFF2B2D33) : const Color(0xFFD9DCD3), BlendMode.srcIn));
      _cena(canvas, 3.2, efeitos: false);
      canvas.restore();
    } else {
      // luz de fundo na cor da faixa
      canvas.drawCircle(
        const Offset(100, 104),
        104,
        Paint()..shader = RadialGradient(colors: [_destaque.withValues(alpha: escuro ? .26 : .30), _destaque.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: const Offset(100, 104), radius: 104)),
      );
      _cena(canvas, t, efeitos: true);
    }
    canvas.restore();
  }

  void _cena(Canvas c, double t, {required bool efeitos}) {
    switch (marco.cena) {
      case CenaMarco.cofrinho:
        _cofrinho(c, t, efeitos);
      case CenaMarco.semente:
        _semente(c, t, efeitos);
      case CenaMarco.foguete:
        _foguete(c, t, efeitos);
      case CenaMarco.alpinista:
        _alpinista(c, t, efeitos);
      case CenaMarco.trofeu:
        _trofeuCena(c, t, efeitos);
      case CenaMarco.portal:
        _portal(c, t, efeitos);
      case CenaMarco.arvore:
        _arvore(c, t, efeitos);
      case CenaMarco.orbita:
        _orbita(c, t, efeitos);
      case CenaMarco.bandeira:
        _bandeira(c, t, efeitos);
      case CenaMarco.doisTrofeus:
        _doisTrofeus(c, t, efeitos);
      case CenaMarco.diamante:
        _diamante(c, t, efeitos);
    }
  }

  void _sombra(Canvas c, Offset centro, double rx, double a) =>
      c.drawOval(Rect.fromCenter(center: centro, width: rx * 2, height: rx * .26), _p(Colors.black.withValues(alpha: a)));

  // ------------------------------------------------------------ 1. cofrinho
  void _cofrinho(Canvas c, double t, bool fx) {
    const periodo = 1.15;
    final fase = (t % periodo) / periodo;
    final entra = _elastico(t / 1.1);
    final amassa = fx && fase > .52 && fase < .78 ? math.sin((fase - .52) / .26 * math.pi) * .07 : 0.0;
    _sombra(c, const Offset(100, 170), 52 * entra, .32);

    // moeda caindo no cofrinho
    if (fx && fase < .52 && t > .8) {
      final y = 6 + 86 * math.pow(fase / .52, 2).toDouble();
      final rx = 11 * (math.cos(fase * 14)).abs() + 1.6;
      final r = Rect.fromCenter(center: Offset(98, y), width: rx * 2, height: 22);
      c.drawOval(r, _grad(r, const [_ouroClaro, _ouro, _ouroEsc], ini: Alignment.centerLeft, fim: Alignment.centerRight));
      if (rx > 4) c.drawOval(r.deflate(3.2), _traco(_ouroEsc.withValues(alpha: .7), 1.4));
    }

    c.save();
    c.translate(100, 130);
    c.scale(entra * (1 + amassa), entra * (1 - amassa));
    // patas
    for (final x in const [-36.0, -17.0, 11.0, 29.0]) {
      final rr = RRect.fromRectAndRadius(Rect.fromLTWH(x, x.abs() > 30 ? 22 : 25, 12, 18), const Radius.circular(5));
      c.drawRRect(rr, _p(const Color(0xFF1C9A5F)));
    }
    // rabinho
    c.drawPath(Path()..moveTo(-51, -4)..cubicTo(-66, -12, -68, 8, -57, 6)..cubicTo(-52, 5, -55, -2, -60, 0), _traco(const Color(0xFF1C9A5F), 4));
    // corpo
    const corpo = Rect.fromLTWH(-55, -41, 110, 82);
    c.drawOval(corpo, _grad(corpo, const [Color(0xFF8DF0B8), _menta, _verde], stops: const [0, .45, 1]));
    c.drawOval(const Rect.fromLTWH(-40, -32, 44, 22), _p(Colors.white.withValues(alpha: .28)));
    // orelha
    c.drawPath(Path()..moveTo(-20, -35)..lineTo(-8, -56)..lineTo(4, -36)..close(), _p(const Color(0xFF2FC47F)));
    c.drawPath(Path()..moveTo(-14, -37)..lineTo(-8, -48)..lineTo(-1, -37)..close(), _p(const Color(0xFFA8F3CB)));
    // focinho
    final focinho = RRect.fromRectAndRadius(const Rect.fromLTWH(41, -13, 21, 27), const Radius.circular(10));
    c.drawRRect(focinho, _p(const Color(0xFF4AD394)));
    c.drawOval(const Rect.fromLTWH(45.5, -5, 4.6, 7), _p(const Color(0xFF16714A)));
    c.drawOval(const Rect.fromLTWH(53, -5, 4.6, 7), _p(const Color(0xFF16714A)));
    // olho e bochecha
    c.drawCircle(const Offset(22, -13), 4.8, _p(_escuro));
    c.drawCircle(const Offset(23.6, -14.6), 1.6, _p(Colors.white));
    c.drawCircle(const Offset(29, 1), 5.5, _p(const Color(0xFFFF8FA3).withValues(alpha: .55)));
    // fenda da moeda
    c.drawLine(const Offset(-14, -38.5), const Offset(9, -38.5), _traco(const Color(0xFF0F5536), 5));
    c.restore();

    // faíscas quando a moeda entra
    if (fx && fase >= .52 && t > .8) {
      final e = (fase - .52) / .48;
      final a = 1 - e;
      for (var k = 0; k < 4; k++) {
        final ang = -math.pi / 2 + (k - 1.5) * .55;
        final p = const Offset(98, 88) + Offset(math.cos(ang), math.sin(ang)) * (8 + 22 * _saida(e));
        _estrela(c, p, 4.5 * a + 1, (k.isEven ? _ouroClaro : _lima).withValues(alpha: a));
      }
    }
    if (fx) {
      // brilhinhos em volta
      for (var k = 0; k < 3; k++) {
        final a = (math.sin(t * 2.4 + k * 2.1) * .5 + .5);
        _estrela(c, [const Offset(40, 62), const Offset(160, 70), const Offset(150, 150)][k], 3 + 3 * a, _destaque.withValues(alpha: a * .9));
      }
    }
  }

  // ------------------------------------------------------------- 2. semente
  void _semente(Canvas c, double t, bool fx) {
    final cresce = _saida(t / 1.7);
    final folhas = _saida((t - .7) / 1.1);
    final mexe = math.sin(t * 1.7) * 4 * cresce;

    // halo e raios girando atrás da planta
    if (fx) {
      c.save();
      c.translate(100, 78);
      c.rotate(t * .25);
      for (var k = 0; k < 12; k++) {
        c.rotate(math.pi / 6);
        c.drawPath(Path()..moveTo(0, 0)..lineTo(-6, -96)..lineTo(6, -96)..close(), _p(_destaque.withValues(alpha: .07)));
      }
      c.restore();
    }
    // terra
    final terra = Path()
      ..moveTo(24, 172)
      ..quadraticBezierTo(100, 136, 176, 172)
      ..close();
    c.drawPath(terra, _grad(const Rect.fromLTWH(24, 140, 152, 32), const [Color(0xFF7A5235), Color(0xFF4A2F1C)]));
    // casca da semente
    c.save();
    c.translate(90, 156);
    c.rotate(-.5);
    c.drawOval(const Rect.fromLTWH(-7, -4, 14, 8), _p(const Color(0xFF9C6B43)));
    c.restore();
    c.save();
    c.translate(111, 157);
    c.rotate(.6);
    c.drawOval(const Rect.fromLTWH(-7, -4, 14, 8), _p(const Color(0xFF8A5B37)));
    c.restore();
    // capim
    for (final x in const [44.0, 58.0, 138.0, 152.0]) {
      c.drawLine(Offset(x, 166), Offset(x - 3, 158), _traco(_verde, 2));
      c.drawLine(Offset(x, 166), Offset(x + 3, 157), _traco(_menta, 2));
    }

    // caule
    final h = 84 * cresce;
    final topo = Offset(100 + mexe, 152 - h);
    final caule = Path()
      ..moveTo(100, 153)
      ..cubicTo(100, 153 - h * .4, 100 + mexe * .2, 152 - h * .7, topo.dx, topo.dy);
    c.drawPath(caule, _traco(const Color(0xFF2FB36C), 6.5));

    void folha(Offset base, double ang, double comp, double larg, double s) {
      if (s <= 0) return;
      c.save();
      c.translate(base.dx, base.dy);
      c.rotate(ang);
      c.scale(s);
      final f = Path()
        ..moveTo(0, 0)
        ..cubicTo(comp * .3, -larg, comp * .75, -larg * .9, comp, 0)
        ..cubicTo(comp * .7, larg * .55, comp * .3, larg * .5, 0, 0)
        ..close();
      c.drawPath(f, _grad(Rect.fromLTWH(0, -larg, comp, larg * 2), const [_lima, _menta, _verde], ini: Alignment.centerLeft, fim: Alignment.centerRight));
      c.drawLine(Offset.zero, Offset(comp * .85, -larg * .08), _traco(Colors.white.withValues(alpha: .35), 1.2));
      c.restore();
    }

    // folhas de baixo (aparecem depois) e as de cima
    final meio = Offset(100 + mexe * .45, 152 - h * .5);
    folha(meio, -2.6 + mexe * .01, 24, 9, _saida((t - 1.2) / .9));
    folha(meio, -.5 + mexe * .01, 22, 8, _saida((t - 1.35) / .9));
    folha(topo, -2.75 + mexe * .015, 40, 14, folhas);
    folha(topo, -.35 + mexe * .015, 46, 16, folhas);
    c.drawCircle(topo, 4.5 * folhas, _p(_lima));

    if (fx) {
      // pontinhos de luz subindo
      for (var k = 0; k < 7; k++) {
        final f = (t * .35 + _rnd(k)) % 1;
        final p = Offset(70 + _rnd(k + 9) * 60 + math.sin(t * 2 + k) * 4, 140 - f * 110);
        c.drawCircle(p, 1.6 + _rnd(k + 3) * 1.4, _p(_lima.withValues(alpha: (1 - f) * .8 * cresce)));
      }
    }
  }

  // ------------------------------------------------------------- 3. foguete
  void _foguete(Canvas c, double t, bool fx) {
    final sobe = _saida(t / 1.5);
    if (fx) {
      // estrelas passando (sensação de subida)
      for (var k = 0; k < 18; k++) {
        final x = _rnd(k) * 200;
        final v = 70 + _rnd(k + 30) * 110;
        final y = (_rnd(k + 60) * 230 + t * v) % 230 - 15;
        final l = 4 + _rnd(k + 90) * 12;
        c.drawLine(Offset(x, y), Offset(x, y - l), _traco(Colors.white.withValues(alpha: .18 + _rnd(k + 5) * .3), 1.4));
      }
      // fumaça embaixo
      for (var k = 0; k < 6; k++) {
        final f = (t * .9 + k / 6) % 1;
        final p = Offset(100 + (_rnd(k) - .5) * 70 * f, 150 + 36 * f);
        c.drawCircle(p, 6 + 18 * f, _p(Colors.white.withValues(alpha: .16 * (1 - f) * sobe)));
      }
    }
    final flutua = math.sin(t * 2.3) * 4;
    c.save();
    c.translate(100, 92 + (1 - sobe) * 120 + flutua);
    c.rotate(math.sin(t * 1.3) * .05);
    _desenhaFoguete(c, t, fx, chama: true);
    c.restore();
  }

  void _desenhaFoguete(Canvas c, double t, bool fx, {bool chama = true}) {
    if (chama) {
      final f = .82 + .14 * math.sin(t * 31) + .08 * math.sin(t * 47);
      final fora = Path()
        ..moveTo(-12, 31)
        ..quadraticBezierTo(-14, 52 * f + 18, 0, 70 * f + 10)
        ..quadraticBezierTo(14, 52 * f + 18, 12, 31)
        ..close();
      c.drawPath(fora, _grad(Rect.fromLTWH(-14, 30, 28, 50 * f + 20), const [Color(0xFFFFE08A), Color(0xFFFF9F43), Color(0x00FF5A3D)], stops: const [0, .45, 1]));
      final dentro = Path()
        ..moveTo(-6, 31)
        ..quadraticBezierTo(-7, 44 * f + 10, 0, 54 * f + 6)
        ..quadraticBezierTo(7, 44 * f + 10, 6, 31)
        ..close();
      c.drawPath(dentro, _p(Colors.white.withValues(alpha: .9)));
    }
    // aletas
    c.drawPath(Path()..moveTo(-16, 10)..lineTo(-33, 33)..quadraticBezierTo(-33, 42, -26, 40)..lineTo(-15, 31)..close(), _p(_verde));
    c.drawPath(Path()..moveTo(16, 10)..lineTo(33, 33)..quadraticBezierTo(33, 42, 26, 40)..lineTo(15, 31)..close(), _p(_verde));
    // corpo
    final corpo = Path()
      ..moveTo(0, -58)
      ..cubicTo(19, -42, 21, -10, 18, 31)
      ..lineTo(-18, 31)
      ..cubicTo(-21, -10, -19, -42, 0, -58)
      ..close();
    c.drawPath(corpo, _grad(const Rect.fromLTWH(-21, -58, 42, 90), const [Colors.white, Color(0xFFE6E9EE), Color(0xFFB9BFC8)], ini: Alignment.centerLeft, fim: Alignment.centerRight, stops: const [0, .55, 1]));
    // ponta
    c.save();
    c.clipRect(const Rect.fromLTRB(-30, -62, 30, -32));
    c.drawPath(corpo, _p(_lima));
    c.restore();
    // aleta do meio e faixa
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3, 14, 6, 26), const Radius.circular(3)), _p(const Color(0xFF178A55)));
    c.drawRect(const Rect.fromLTWH(-18.5, 18, 37, 6), _p(_verde));
    // janela
    c.drawCircle(const Offset(0, -10), 11.5, _p(const Color(0xFFCDD2DA)));
    final vidro = Rect.fromCircle(center: const Offset(0, -10), radius: 8.5);
    c.drawCircle(const Offset(0, -10), 8.5, _grad(vidro, const [Color(0xFF3B6FD8), Color(0xFF14254A)]));
    c.drawCircle(const Offset(-3, -13), 2.6, _p(Colors.white.withValues(alpha: .75)));
  }

  // ----------------------------------------------------------- 4. alpinista
  void _alpinista(Canvas c, double t, bool fx) {
    if (fx) {
      // nuvens passando
      for (var k = 0; k < 2; k++) {
        final x = (t * (7 + k * 5) + k * 120) % 270 - 40;
        final y = 46.0 + k * 30;
        final p = _p(Colors.white.withValues(alpha: .10 + k * .05));
        c.drawCircle(Offset(x, y), 10, p);
        c.drawCircle(Offset(x + 12, y - 5), 13, p);
        c.drawCircle(Offset(x + 26, y), 10, p);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 6, y, 40, 9), const Radius.circular(5)), p);
      }
    }
    _montanhas(c, pico: const Offset(112, 40));
    // trilha pontilhada e o alpinista quase no topo
    const ini = Offset(46, 166), fim = Offset(108, 47);
    final ida = _saida(t / 2.4) * .84;
    final passo = math.sin(t * 7);
    final pos = Offset.lerp(ini, fim, ida + passo.abs() * .004)!;
    final dir = (fim - ini) / (fim - ini).distance;
    for (var d = 0.0; d < (pos - ini).distance - 6; d += 7) {
      c.drawCircle(ini + dir * d + const Offset(-3, -1), 1.4, _p(_lima.withValues(alpha: .65)));
    }
    _pessoa(c, pos + const Offset(-6, -2), passo, bracosAlto: false);
    // bandeira no pico (ainda sem ninguém)
    c.drawLine(const Offset(112, 40), const Offset(112, 20), _traco(Colors.white, 2));
    final onda = math.sin(t * 5) * 2;
    c.drawPath(Path()..moveTo(112, 20)..quadraticBezierTo(119, 22 + onda, 127, 24)..lineTo(112, 31)..close(), _p(_lima));
    if (fx) {
      for (var k = 0; k < 3; k++) {
        final a = math.sin(t * 3 + k * 2) * .5 + .5;
        _estrela(c, [const Offset(132, 30), const Offset(92, 26), const Offset(140, 52)][k], 2 + 3 * a, _ouroClaro.withValues(alpha: a));
      }
    }
  }

  void _montanhas(Canvas c, {required Offset pico}) {
    c.drawPath(
      Path()
        ..moveTo(0, 176)
        ..lineTo(62, 92)
        ..lineTo(96, 128)
        ..lineTo(150, 76)
        ..lineTo(200, 140)
        ..lineTo(200, 176)
        ..close(),
      _p(const Color(0xFF243630)),
    );
    final frente = Path()
      ..moveTo(14, 178)
      ..lineTo(pico.dx, pico.dy)
      ..lineTo(192, 178)
      ..close();
    c.drawPath(frente, _grad(Rect.fromLTWH(14, pico.dy, 178, 178 - pico.dy), const [Color(0xFF4A6B5C), Color(0xFF2B4038)]));
    // lado de sombra
    c.drawPath(Path()..moveTo(pico.dx, pico.dy)..lineTo(192, 178)..lineTo(pico.dx + 18, 178)..close(), _p(Colors.black.withValues(alpha: .16)));
    // neve
    final dx = pico.dx, dy = pico.dy;
    c.drawPath(
      Path()
        ..moveTo(dx, dy)
        ..lineTo(dx - 19, dy + 27)
        ..lineTo(dx - 10, dy + 22)
        ..lineTo(dx - 4, dy + 30)
        ..lineTo(dx + 4, dy + 21)
        ..lineTo(dx + 12, dy + 28)
        ..lineTo(dx + 20, dy + 26)
        ..close(),
      _p(const Color(0xFFEFF3F6)),
    );
  }

  /// Bonequinho: cabeça, mochila verde, pernas andando (ou braços para cima).
  void _pessoa(Canvas c, Offset pe, double passo, {required bool bracosAlto}) {
    c.save();
    c.translate(pe.dx, pe.dy);
    final perna = _traco(const Color(0xFF1B1C20), 3);
    c.drawLine(const Offset(0, -10), Offset(-3 + passo * 3, 0), perna);
    c.drawLine(const Offset(0, -10), Offset(3 - passo * 3, 0), perna);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-6.5, -21, 7, 10), const Radius.circular(2.5)), _p(_verde)); // mochila
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3.5, -22, 7, 13), const Radius.circular(3.5)), _p(_lima));
    final braco = _traco(const Color(0xFFF2C9A0), 2.4);
    if (bracosAlto) {
      c.drawLine(const Offset(-2, -19), Offset(-9, -30 - passo.abs() * 2), braco);
      c.drawLine(const Offset(2, -19), Offset(9, -30 - passo.abs() * 2), braco);
    } else {
      c.drawLine(const Offset(2, -18), const Offset(9, -14), braco);
      c.drawLine(const Offset(9, -14), const Offset(12, -24), _traco(const Color(0xFFCDD2DA), 1.6)); // piolet
    }
    c.drawCircle(const Offset(0, -27), 4.6, _p(const Color(0xFFF2C9A0)));
    c.drawPath(Path()..addArc(Rect.fromCircle(center: const Offset(0, -27.5), radius: 4.8), math.pi, math.pi)..close(), _p(const Color(0xFFFF7A59))); // gorro
    c.restore();
  }

  // -------------------------------------------------------------- 5. troféu
  void _raios(Canvas c, Offset centro, double t, Color cor, {double alcance = 118}) {
    c.save();
    c.translate(centro.dx, centro.dy);
    c.rotate(t * .22);
    for (var k = 0; k < 16; k++) {
      c.rotate(math.pi / 8);
      c.drawPath(Path()..moveTo(0, 0)..lineTo(-9, -alcance)..lineTo(9, -alcance)..close(), _p(cor.withValues(alpha: k.isEven ? .10 : .05)));
    }
    c.restore();
  }

  void _trofeuCena(Canvas c, double t, bool fx) {
    if (fx) {
      _raios(c, const Offset(100, 88), t, _ouro);
      for (var k = 0; k < 4; k++) {
        final fase = ((t + k * .72) % 2.6) / 1.9;
        final centro = [const Offset(42, 40), const Offset(160, 46), const Offset(30, 110), const Offset(170, 112)][k];
        _fogos(c, centro, fase, [_lima, _ouroClaro, _menta, Colors.white][k], semente: k * 20);
      }
    }
    _sombra(c, const Offset(100, 176), 40, .35);
    c.save();
    c.translate(100, 100);
    final s = _elastico(t / 1.1);
    c.scale(s);
    _trofeu(c, t, fx, estrela: true);
    c.restore();
    if (fx) {
      for (var k = 0; k < 5; k++) {
        final a = math.sin(t * 2.8 + k * 1.7) * .5 + .5;
        _estrela(c, [const Offset(58, 52), const Offset(146, 60), const Offset(140, 138), const Offset(62, 142), const Offset(100, 24)][k], 2.5 + 4 * a, Colors.white.withValues(alpha: a));
      }
    }
  }

  void _trofeu(Canvas c, double t, bool fx, {bool estrela = true, String? texto}) {
    // base
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-34, 58, 68, 17), const Radius.circular(4)), _p(const Color(0xFF2C2D33)));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-34, 58, 68, 4), const Radius.circular(2)), _p(const Color(0xFF45474F)));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-15, 63, 30, 8), const Radius.circular(2)), _p(_ouro));
    // haste
    final haste = Path()..moveTo(-7, 22)..lineTo(7, 22)..lineTo(12, 52)..lineTo(-12, 52)..close();
    c.drawPath(haste, _grad(const Rect.fromLTWH(-12, 22, 24, 30), const [_ouroClaro, _ouro, _ouroEsc], ini: Alignment.centerLeft, fim: Alignment.centerRight));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-18, 50, 36, 9), const Radius.circular(3)), _p(_ouroEsc));
    c.drawOval(const Rect.fromLTWH(-13, 40, 26, 7), _p(_ouro));
    // alças
    final alca = _traco(const Color(0xFFE6B832), 7);
    c.drawPath(Path()..moveTo(-33, -37)..cubicTo(-60, -38, -58, -4, -24, 3), alca);
    c.drawPath(Path()..moveTo(33, -37)..cubicTo(60, -38, 58, -4, 24, 3), alca);
    // taça
    final taca = Path()
      ..moveTo(-37, -47)
      ..lineTo(37, -47)
      ..cubicTo(37, -6, 22, 22, 0, 24)
      ..cubicTo(-22, 22, -37, -6, -37, -47)
      ..close();
    c.drawPath(taca, _grad(const Rect.fromLTWH(-37, -47, 74, 71), const [_ouroClaro, _ouro, _ouroEsc, _ouro], ini: Alignment.centerLeft, fim: Alignment.centerRight, stops: const [0, .35, .7, 1]));
    // reflexo passando
    if (fx) {
      final f = (t % 2.8) / 2.8;
      c.save();
      c.clipPath(taca);
      c.translate(-90 + 180 * f, 0);
      c.rotate(.35);
      c.drawRect(const Rect.fromLTWH(-7, -80, 14, 160), _p(Colors.white.withValues(alpha: .42)));
      c.restore();
    }
    // boca
    c.drawOval(const Rect.fromLTWH(-39, -53, 78, 13), _p(const Color(0xFFFFEDB0)));
    c.drawOval(const Rect.fromLTWH(-33, -51, 66, 8), _p(const Color(0xFFB8860B).withValues(alpha: .75)));
    if (estrela) c.drawPath(_estrela5(const Offset(0, -15), 12.5), _p(const Color(0xFFFFF4C7)));
    if (texto != null) {
      final tp = TextPainter(
        text: TextSpan(text: texto, style: const TextStyle(fontFamily: 'Outfit', fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF8A6410))),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(-tp.width / 2, -15 - tp.height / 2));
    }
  }

  // -------------------------------------------------------------- 6. portal
  void _portal(Canvas c, double t, bool fx) {
    const centro = Offset(100, 116);
    final arco = Path()
      ..moveTo(62, 172)
      ..lineTo(62, 98)
      ..arcToPoint(const Offset(138, 98), radius: const Radius.circular(38))
      ..lineTo(138, 172)
      ..close();
    _sombra(c, const Offset(100, 176), 56, .3);
    // dentro do portal: luz que pulsa
    c.drawPath(arco, _p(const Color(0xFF0B0C0E)));
    final abre = _saida((t - .35) / 1.3);
    final pulso = .75 + math.sin(t * 2.4) * .25;
    c.save();
    c.clipPath(arco);
    c.drawCircle(centro, 70, Paint()..shader = RadialGradient(colors: [Colors.white.withValues(alpha: abre * pulso), _destaque.withValues(alpha: abre * .9), _verde.withValues(alpha: abre * .5), Colors.transparent], stops: const [0, .25, .6, 1]).createShader(Rect.fromCircle(center: centro, radius: 70)));
    if (fx) {
      // anéis girando
      for (var k = 0; k < 3; k++) {
        c.save();
        c.translate(centro.dx, centro.dy);
        c.rotate(t * (k.isEven ? 1.3 : -1.0) + k);
        final r = 14.0 + k * 11;
        for (var j = 0; j < 3; j++) {
          c.drawArc(Rect.fromCircle(center: Offset.zero, radius: r), j * 2.1, 1.1, false, _traco((k == 1 ? _menta : _lima).withValues(alpha: .8 * abre), 2.2));
        }
        c.restore();
      }
    }
    // portas se abrindo
    final larg = 38 * (1 - abre);
    if (larg > .5) {
      final porta = _p(const Color(0xFF3A3C43));
      c.drawRect(Rect.fromLTWH(62, 56, larg, 120), porta);
      c.drawRect(Rect.fromLTWH(138 - larg, 56, larg, 120), porta);
      c.drawLine(Offset(62 + larg, 56), Offset(62 + larg, 176), _traco(const Color(0xFF55575F), 1.5));
      c.drawLine(Offset(138 - larg, 56), Offset(138 - larg, 176), _traco(const Color(0xFF55575F), 1.5));
    }
    c.restore();
    // moldura de pedra
    c.drawPath(arco, _traco(const Color(0xFFB9BCC4), 9));
    c.drawPath(arco, _traco(Colors.white.withValues(alpha: .35), 2));
    if (fx) {
      // faíscas saindo
      for (var k = 0; k < 18; k++) {
        final f = (t * .55 + _rnd(k)) % 1;
        final ang = _rnd(k + 20) * math.pi * 2;
        final p = centro + Offset(math.cos(ang), math.sin(ang) * .8) * (10 + 92 * f);
        final cor = [_lima, _menta, Colors.white][k % 3];
        c.drawCircle(p, .8 + 2.6 * f, _p(cor.withValues(alpha: (1 - f) * abre)));
      }
    }
    // selo do nível flutuando
    final y = 34 + math.sin(t * 2) * 3;
    final s = _elastico((t - 1.2) / .8);
    if (s > 0) {
      c.save();
      c.translate(100, y);
      c.scale(s);
      c.drawCircle(Offset.zero, 17, _p(_destaque));
      c.drawCircle(Offset.zero, 17, _traco(Colors.white.withValues(alpha: .6), 1.5));
      final tp = TextPainter(
        text: TextSpan(text: '${marco.nivel}', style: const TextStyle(fontFamily: 'Outfit', fontSize: 19, fontWeight: FontWeight.w800, color: _escuro)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      c.restore();
    }
  }

  // -------------------------------------------------------------- 7. árvore
  void _arvore(Canvas c, double t, bool fx) {
    c.drawOval(const Rect.fromLTWH(28, 162, 144, 18), _p(const Color(0xFF1E5E3A)));
    c.drawOval(const Rect.fromLTWH(44, 163, 112, 10), _p(const Color(0xFF2E7D4F)));
    // tronco
    final tronco = Path()..moveTo(91, 170)..lineTo(109, 170)..lineTo(105, 104)..lineTo(95, 104)..close();
    c.drawPath(tronco, _grad(const Rect.fromLTWH(91, 104, 18, 66), const [Color(0xFF9C6B43), Color(0xFF6B4429)], ini: Alignment.centerLeft, fim: Alignment.centerRight));
    c.drawLine(const Offset(100, 128), const Offset(80, 110), _traco(const Color(0xFF7A5235), 5));
    c.drawLine(const Offset(101, 120), const Offset(121, 104), _traco(const Color(0xFF7A5235), 5));
    // copa crescendo
    final s = _saida(t / 1.4);
    c.save();
    c.translate(100, 100);
    c.rotate(math.sin(t * 1.3) * .025);
    c.scale(.2 + .8 * s);
    c.translate(-100, -100);
    const bolas = [Offset(100, 78), Offset(68, 94), Offset(132, 94), Offset(82, 58), Offset(120, 58), Offset(100, 104)];
    const raios = [40.0, 28.0, 28.0, 26.0, 26.0, 24.0];
    for (var k = 0; k < bolas.length; k++) {
      final r = Rect.fromCircle(center: bolas[k], radius: raios[k]);
      c.drawCircle(bolas[k], raios[k], _grad(r, const [Color(0xFF7BE8A8), _menta, Color(0xFF1E9E63)], stops: const [0, .4, 1]));
    }
    for (var k = 0; k < 4; k++) {
      c.drawCircle(bolas[k] + const Offset(-8, -10), raios[k] * .35, _p(Colors.white.withValues(alpha: .13)));
    }
    // frutos aparecendo um a um
    const frutos = [Offset(84, 72), Offset(116, 66), Offset(100, 92), Offset(70, 100), Offset(132, 100), Offset(96, 54), Offset(122, 86)];
    for (var k = 0; k < frutos.length; k++) {
      final e = _elastico((t - 1.0 - k * .17) / .6);
      if (e <= 0) continue;
      final p = frutos[k];
      c.save();
      c.translate(p.dx, p.dy);
      c.scale(e);
      final cor = k.isEven ? _ouro : _lima;
      c.drawCircle(Offset.zero, 6.2, _p(cor));
      c.drawCircle(const Offset(-2, -2), 2, _p(Colors.white.withValues(alpha: .7)));
      c.drawOval(const Rect.fromLTWH(-1, -10, 6, 3.4), _p(const Color(0xFF178A55)));
      c.restore();
    }
    c.restore();
    if (fx) {
      // folha caindo
      final f = (t % 3.4) / 3.4;
      final p = Offset(126 + math.sin(f * 9) * 12, 96 + f * 70);
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(f * 8);
      c.drawOval(const Rect.fromLTWH(-5, -2.5, 10, 5), _p(_menta.withValues(alpha: 1 - f * .6)));
      c.restore();
      for (var k = 0; k < 3; k++) {
        final a = math.sin(t * 2.6 + k * 2) * .5 + .5;
        _estrela(c, [const Offset(52, 60), const Offset(150, 52), const Offset(156, 130)][k], 2 + 3.5 * a, _ouroClaro.withValues(alpha: a));
      }
    }
  }

  // -------------------------------------------------------------- 8. órbita
  void _orbita(Canvas c, double t, bool fx) {
    if (fx) {
      for (var k = 0; k < 26; k++) {
        final a = .25 + .75 * (math.sin(t * 1.6 + k * 1.3) * .5 + .5);
        c.drawCircle(Offset(_rnd(k) * 200, _rnd(k + 40) * 200), .7 + _rnd(k + 7) * 1.3, _p(Colors.white.withValues(alpha: a * .8)));
      }
    }
    const centro = Offset(100, 104);
    const inclina = -.28;
    final s = _elastico(t / 1.1);
    const rx = 80.0, ry = 25.0;
    Offset naOrbita(double a) {
      final x = rx * math.cos(a), y = ry * math.sin(a);
      return centro + Offset(x * math.cos(inclina) - y * math.sin(inclina), x * math.sin(inclina) + y * math.cos(inclina));
    }

    final ang = t * 1.15;
    final atras = math.sin(ang) < 0;
    void foguetinho() {
      final p = naOrbita(ang);
      final q = naOrbita(ang + .05);
      final dir = math.atan2(q.dy - p.dy, q.dx - p.dx);
      // rastro
      for (var k = 1; k <= 10; k++) {
        c.drawCircle(naOrbita(ang - k * .09), 2.6 - k * .2, _p(_lima.withValues(alpha: .55 - k * .05)));
      }
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(dir + math.pi / 2);
      c.scale(.3);
      _desenhaFoguete(c, t, fx);
      c.restore();
    }

    // trilho da órbita
    c.save();
    c.translate(centro.dx, centro.dy);
    c.rotate(inclina);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2), _traco(Colors.white.withValues(alpha: .14), 1.2));
    c.restore();
    if (atras) foguetinho();
    c.save();
    c.translate(centro.dx, centro.dy);
    c.scale(s);
    c.translate(-centro.dx, -centro.dy);
    // anel de trás
    void anel(bool frente) {
      c.save();
      c.translate(centro.dx, centro.dy);
      c.rotate(inclina);
      c.clipRect(frente ? const Rect.fromLTRB(-90, 0, 90, 40) : const Rect.fromLTRB(-90, -40, 90, 0));
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: 120, height: 28), _traco(_destaque.withValues(alpha: .85), 5));
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: 132, height: 34), _traco(_destaque.withValues(alpha: .35), 2));
      c.restore();
    }

    anel(false);
    // planeta
    final pr = Rect.fromCircle(center: centro, radius: 38);
    c.drawCircle(centro, 38, Paint()..shader = RadialGradient(center: const Alignment(-.4, -.45), colors: const [Color(0xFF9AF5C9), _menta, Color(0xFF138A55), Color(0xFF0A4A2F)], stops: const [0, .35, .75, 1]).createShader(pr));
    c.save();
    c.clipPath(Path()..addOval(pr));
    c.drawOval(Rect.fromCenter(center: centro + const Offset(0, -10), width: 90, height: 10), _p(Colors.white.withValues(alpha: .10)));
    c.drawOval(Rect.fromCenter(center: centro + const Offset(0, 12), width: 90, height: 8), _p(Colors.black.withValues(alpha: .12)));
    c.restore();
    anel(true);
    c.restore();
    if (!atras) foguetinho();
  }

  // ------------------------------------------------------------ 9. bandeira
  void _bandeira(Canvas c, double t, bool fx) {
    // sol nascendo atrás do pico
    final sobe = _saida(t / 1.8);
    final sol = Offset(100, 96 + (1 - sobe) * 40);
    if (fx) _raios(c, sol, t, const Color(0xFFFFB547), alcance: 110);
    c.drawCircle(sol, 40, _grad(Rect.fromCircle(center: sol, radius: 40), const [Color(0xFFFFE08A), Color(0xFFFF9F43)]));
    _montanhas(c, pico: const Offset(100, 56));
    // bandeira fincada (cai do alto e quica)
    final cai = _elastico((t - .5) / .9);
    final dy = (1 - cai) * -60;
    c.save();
    c.translate(0, dy);
    c.drawLine(const Offset(100, 57), const Offset(100, 14), _traco(Colors.white, 3));
    final onda = Path()..moveTo(101, 15);
    for (var x = 0.0; x <= 36; x += 3) {
      onda.lineTo(101 + x, 15 + math.sin(x * .22 - t * 6) * 3 * (x / 36));
    }
    for (var x = 36.0; x >= 0; x -= 3) {
      onda.lineTo(101 + x, 35 + math.sin(x * .22 - t * 6) * 3 * (x / 36));
    }
    onda.close();
    c.drawPath(onda, _grad(const Rect.fromLTWH(101, 12, 37, 26), [_destaque, Color.lerp(_destaque, _verde, .5)!], ini: Alignment.centerLeft, fim: Alignment.centerRight));
    c.drawPath(_estrela5(Offset(116, 25 + math.sin(15 * .22 - t * 6) * 1.2), 5.5), _p(Colors.white.withValues(alpha: .9)));
    c.restore();
    // alpinista comemorando ao lado
    final pulo = (math.sin(t * 5)).abs() * 3;
    _pessoa(c, Offset(84, 74 - pulo), math.sin(t * 5) * .4, bracosAlto: true);
    if (fx) {
      for (var k = 0; k < 4; k++) {
        final a = math.sin(t * 3.2 + k * 1.6) * .5 + .5;
        _estrela(c, [const Offset(70, 40), const Offset(146, 44), const Offset(60, 82), const Offset(150, 84)][k], 2.5 + 3.5 * a, Colors.white.withValues(alpha: a));
      }
    }
  }

  // ------------------------------------------------------- 10. dois troféus
  void _doisTrofeus(Canvas c, double t, bool fx) {
    if (fx) {
      _raios(c, const Offset(100, 92), t, _menta);
      // confete verde caindo
      for (var k = 0; k < 40; k++) {
        final v = 26 + _rnd(k + 11) * 40;
        final y = (_rnd(k) * 230 + t * v) % 230 - 15;
        final x = _rnd(k + 70) * 200 + math.sin(t * 2 + k) * 6;
        c.save();
        c.translate(x, y);
        c.rotate(t * (2 + _rnd(k + 3) * 3) + k);
        c.drawRect(const Rect.fromLTWH(-3, -1.4, 6, 2.8), _p([_lima, _menta, _ouro, Colors.white, _verde][k % 5].withValues(alpha: .9)));
        c.restore();
      }
    }
    _sombra(c, const Offset(100, 178), 64, .32);
    final s1 = _elastico(t / 1.0), s2 = _elastico((t - .25) / 1.0);
    c.save();
    c.translate(66, 116 + math.sin(t * 2.2) * 2);
    c.scale(.66 * s1);
    _trofeu(c, t, fx, estrela: true);
    c.restore();
    c.save();
    c.translate(134, 108 + math.sin(t * 2.2 + 1.5) * 2);
    c.scale(.76 * s2);
    _trofeu(c, t + 1.3, fx, estrela: true);
    c.restore();
    // selo "2x"
    final p = 1 + math.sin(t * 3) * .06;
    final e = _elastico((t - .9) / .7);
    if (e > 0) {
      c.save();
      c.translate(100, 36);
      c.scale(e * p);
      c.drawCircle(Offset.zero, 19, _p(_destaque));
      c.drawCircle(Offset.zero, 19, _traco(Colors.white.withValues(alpha: .6), 1.5));
      final tp = TextPainter(
        text: const TextSpan(text: '2x', style: TextStyle(fontFamily: 'Outfit', fontSize: 17, fontWeight: FontWeight.w800, color: _escuro)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      c.restore();
    }
  }

  // ------------------------------------------------------ 11. diamante (1 mi)
  void _diamante(Canvas c, double t, bool fx) {
    if (fx) {
      _raios(c, const Offset(100, 96), t, const Color(0xFF7FD8FF));
      for (var k = 0; k < 5; k++) {
        final fase = ((t + k * .6) % 2.6) / 1.9;
        final centro = [const Offset(36, 36), const Offset(164, 40), const Offset(28, 120), const Offset(172, 124), const Offset(100, 18)][k];
        _fogos(c, centro, fase, [_lima, const Color(0xFF7FD8FF), _ouroClaro, const Color(0xFFF472B6), Colors.white][k], semente: k * 13);
      }
    }
    _sombra(c, const Offset(100, 172), 44, .35);
    final s = _elastico(t / 1.1);
    c.save();
    c.translate(100, 98 + math.sin(t * 2) * 3);
    c.scale(s);
    // facetas
    const coroa = [Offset(-46, -18), Offset(-26, -40), Offset(26, -40), Offset(46, -18)];
    const fundo = Offset(0, 52);
    final cores = [const Color(0xFFBFF3FF), const Color(0xFF7FD8FF), const Color(0xFFE8FBFF), const Color(0xFF5BC4F0), const Color(0xFFA6ECFF), const Color(0xFF3FA9DB)];
    double luz(int k) => .75 + .25 * math.sin(t * 2.4 + k * 1.1);
    // topo (mesa)
    c.drawPath(Path()..moveTo(-26, -40)..lineTo(26, -40)..lineTo(14, -18)..lineTo(-14, -18)..close(), _p(Color.lerp(cores[2], Colors.white, 1 - luz(0))!));
    c.drawPath(Path()..moveTo(coroa[0].dx, coroa[0].dy)..lineTo(coroa[1].dx, coroa[1].dy)..lineTo(-14, -18)..close(), _p(cores[0].withValues(alpha: luz(1))));
    c.drawPath(Path()..moveTo(coroa[3].dx, coroa[3].dy)..lineTo(coroa[2].dx, coroa[2].dy)..lineTo(14, -18)..close(), _p(cores[3].withValues(alpha: luz(2))));
    // pavilhão
    final pts = [const Offset(-46, -18), const Offset(-14, -18), const Offset(14, -18), const Offset(46, -18)];
    for (var k = 0; k < 3; k++) {
      c.drawPath(Path()..moveTo(pts[k].dx, pts[k].dy)..lineTo(pts[k + 1].dx, pts[k + 1].dy)..lineTo(fundo.dx, fundo.dy)..close(), _p(cores[(k + 3) % 6].withValues(alpha: luz(k + 3))));
    }
    final contorno = _traco(Colors.white.withValues(alpha: .7), 1.2);
    c.drawPath(Path()..moveTo(-46, -18)..lineTo(-26, -40)..lineTo(26, -40)..lineTo(46, -18)..lineTo(0, 52)..close(), contorno);
    c.drawLine(const Offset(-46, -18), const Offset(46, -18), contorno);
    // reflexo passando
    final f = (t % 2.4) / 2.4;
    c.save();
    c.clipPath(Path()..moveTo(-46, -18)..lineTo(-26, -40)..lineTo(26, -40)..lineTo(46, -18)..lineTo(0, 52)..close());
    c.translate(-80 + 160 * f, 0);
    c.rotate(.4);
    c.drawRect(const Rect.fromLTWH(-6, -80, 12, 160), _p(Colors.white.withValues(alpha: .55)));
    c.restore();
    c.restore();
    if (fx) {
      for (var k = 0; k < 6; k++) {
        final a = math.sin(t * 3 + k * 1.4) * .5 + .5;
        _estrela(c, [const Offset(52, 60), const Offset(150, 58), const Offset(144, 140), const Offset(58, 136), const Offset(100, 30), const Offset(128, 36)][k], 2.5 + 4.5 * a, Colors.white.withValues(alpha: a));
      }
    }
  }

  @override
  bool shouldRepaint(PintorCena o) => o.marco.i != marco.i || o.silhueta != silhueta || o.escuro != escuro || o.zoom != zoom;
}
