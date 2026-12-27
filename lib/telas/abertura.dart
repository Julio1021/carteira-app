// Animação de abertura: a carteira surge, moedas caem dentro dela, o gráfico do
// seu patrimônio cresce acima e tudo vira o ícone do cabeçalho.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dados/patrimonio.dart';
import '../tema.dart';
import '../widgets/minimal.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/vidro.dart';

/// Preferências da abertura (Ajustes → Abertura).
final aberturaLigada = ValueNotifier<bool>(true);
final aberturaValor = ValueNotifier<bool>(false);

Future<void> carregarAbertura() async {
  try {
    final sp = await SharedPreferences.getInstance();
    aberturaLigada.value = sp.getBool('abertura') ?? true;
    aberturaValor.value = sp.getBool('aberturaValor') ?? false;
  } catch (_) {}
}

Future<void> definirAbertura({bool? ligada, bool? valor}) async {
  if (ligada != null) aberturaLigada.value = ligada;
  if (valor != null) aberturaValor.value = valor;
  try {
    final sp = await SharedPreferences.getInstance();
    if (ligada != null) await sp.setBool('abertura', ligada);
    if (valor != null) await sp.setBool('aberturaValor', valor);
  } catch (_) {}
}

/// Pontos do gráfico (0..1) a partir da evolução do patrimônio; null sem dados.
List<double>? curvaDoPatrimonio(Carteira c) {
  final ts = c.dias.map((d) => d.total).where((v) => v.isFinite).toList();
  if (ts.length < 3) return null;
  const n = 14;
  final amostra = [for (var i = 0; i < n; i++) ts[(i * (ts.length - 1) / (n - 1)).round()]];
  final mn = amostra.reduce(math.min), mx = amostra.reduce(math.max);
  if (mx - mn < 1) return null;
  return [for (final v in amostra) (v - mn) / (mx - mn)];
}

class Abertura extends StatefulWidget {
  final VoidCallback onFim;
  /// Só para prints: para a animação neste ponto (0..1).
  final double? congelar;
  const Abertura({super.key, required this.onFim, this.congelar});
  @override
  State<Abertura> createState() => _AberturaState();
}

class _AberturaState extends State<Abertura> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2300));
  bool vibrou = false;

  @override
  void initState() {
    super.initState();
    if (widget.congelar != null) {
      c.value = widget.congelar!;
      return;
    }
    c.addListener(() {
      if (!vibrou && c.value > .6) {
        vibrou = true;
        HapticFeedback.lightImpact();
      }
    });
    c.forward().whenComplete(widget.onFim);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void _pular() {
    if (widget.congelar != null) return;
    if (c.value < .76) {
      c.animateTo(1, duration: const Duration(milliseconds: 380), curve: Curves.easeIn);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final cart = calcularCarteira(repo);
    final curva = curvaDoPatrimonio(cart);
    final total = cart.total;
    final mostrarValor = aberturaValor.value && total > 0;
    final mq = MediaQuery.of(context);
    // onde está o ícone do cabeçalho
    final alvo = Rect.fromLTWH(16, mq.padding.top + 10, 46, 46);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _pular,
      child: AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final t = c.value;
          double fase(double a, double b, [Curve cv = Curves.linear]) => cv.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
          final saida = fase(.76, 1, Curves.easeInOutCubic);
          final lado = math.min(mq.size.width * .46, 190.0);
          final centro = Rect.fromCenter(center: Offset(mq.size.width / 2, mq.size.height * .42), width: lado, height: lado);
          final r = Rect.lerp(centro, alvo, saida)!;
          final surgir = fase(0, .2, Curves.easeOutBack);
          final textoOp = fase(.5, .64) * (1 - fase(.76, .86));
          return Stack(children: [
            Positioned.fill(
              child: Opacity(
                opacity: 1 - fase(.82, 1),
                child: const FundoMinimal(child: SizedBox.expand()),
              ),
            ),
            Positioned.fromRect(
              rect: r,
              child: Opacity(
                // some ao pousar, no lugar do ícone de verdade
                opacity: fase(0, .08) * (1 - fase(.94, 1)),
                child: Transform.scale(
                  // chega de trás, como se subisse até a tela
                  scale: .4 + .6 * surgir,
                  child: CustomPaint(painter: _Carteira(t: t, curva: curva, px: 1 / mq.devicePixelRatio)),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: centro.bottom + 30,
              child: Opacity(
                opacity: textoOp,
                child: Transform.translate(
                  offset: Offset(0, 10 * (1 - fase(.5, .64, Curves.easeOut))),
                  child: Column(children: [
                    Text('Diário da Carteira', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: G.texto, letterSpacing: -.5)),
                    const SizedBox(height: 4),
                    if (mostrarValor)
                      Text(brl(total * fase(.5, .72, Curves.easeOutCubic)), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: G.pos, fontFeatures: const [FontFeature.tabularFigures()]))
                    else
                      Text('seus investimentos em evolução', style: TextStyle(fontSize: 16, color: G.apagado)),
                  ]),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// Desenha o ícone (mesmo desenho do assets/icone.png) em quadros.
class _Carteira extends CustomPainter {
  final double t, px;
  final List<double>? curva;
  _Carteira({required this.t, required this.curva, required this.px});

  double _f(double a, double b, [Curve cv = Curves.linear]) => cv.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 512;
    // a base: uma lâmina grossa de vidro escuro, com a borda verde embaixo
    pintarVidro(canvas, size, ReceitaVidro(tipo: TipoVidro.placa, escuro: true, raio: size.width * .27, esp: 2.5 + size.width * .024, bisel: 4 + size.width * .03, cor: const Color(0x8C121517)), px: px);
    canvas.save();
    canvas.scale(s);
    final fundo = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 512, 512), const Radius.circular(116));

    // moedas caindo de cima da tela para dentro da carteira (somem atrás dela)
    const moedas = [(x: 190.0, ini: .08), (x: 268.0, ini: .17), (x: 228.0, ini: .26)];
    var tranco = 0.0;
    for (final m in moedas) {
      final p = _f(m.ini, m.ini + .14, Curves.easeInQuad);
      if (p <= 0 || p >= 1) {
        if (p >= 1) tranco = math.max(tranco, 1 - _f(m.ini + .14, m.ini + .2));
        continue;
      }
      final y = -420 + (290 - -420) * p;
      final giro = math.cos(p * math.pi * 2).abs() * .45 + .55;
      final op = (1 - _f(m.ini + .12, m.ini + .14)).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(m.x, y);
      canvas.scale(giro, 1);
      const borda = Rect.fromLTRB(-46, -46, 46, 46), face = Rect.fromLTRB(-35, -35, 35, 35);
      canvas.drawCircle(const Offset(0, 6), 46, Paint()..color = const Color(0xFF8A5A10).withValues(alpha: op));
      canvas.drawCircle(Offset.zero, 46, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xFFFFE09A).withValues(alpha: op), const Color(0xFFD2932A).withValues(alpha: op)]).createShader(borda));
      canvas.drawCircle(Offset.zero, 35, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xFFE2A53C).withValues(alpha: op), const Color(0xFFFFD27E).withValues(alpha: op)]).createShader(face));
      final tp = TextPainter(
        text: const TextSpan(text: r'$', style: TextStyle(fontSize: 46, fontWeight: FontWeight.w900, color: Color(0xFFB07A1E))),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    canvas.clipRRect(fundo);
    // carteira (dá um pulinho quando a moeda cai)
    final dy = -10 * math.sin(tranco * math.pi);
    canvas.save();
    canvas.translate(0, dy);
    // sombra da carteira na lâmina
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(121, 262, 270, 156), const Radius.circular(38)), Paint()..color = const Color(0x8C000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(113, 220, 286, 174), const Radius.circular(38)), Paint()..color = const Color(0xFF8B9097));
    canvas.drawRRect(
      RRect.fromRectAndCorners(const Rect.fromLTWH(113, 259, 286, 135), bottomLeft: const Radius.circular(38), bottomRight: const Radius.circular(38)),
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFDDE3E3)]).createShader(const Rect.fromLTWH(113, 259, 286, 135)),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(297, 284, 113, 56), const Radius.circular(26)), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD6FA6A), Color(0xFFA6DA22)]).createShader(const Rect.fromLTWH(297, 284, 113, 56)));
    canvas.drawCircle(const Offset(335, 312), 11, Paint()..color = const Color(0xFF141517));
    canvas.restore();

    // gráfico crescendo acima da carteira
    final pts = <Offset>[];
    final c = curva;
    if (c != null) {
      for (var i = 0; i < c.length; i++) {
        pts.add(Offset(130 + (348 - 130) * i / (c.length - 1), 190 - 92 * c[i]));
      }
    } else {
      pts.addAll(const [Offset(144, 182), Offset(212, 134), Offset(264, 168), Offset(348, 106)]);
    }
    final linha = _f(.42, .64, Curves.easeOutCubic);
    if (linha > 0) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      final m = path.computeMetrics().first;
      final parcial = m.extractPath(0, m.length * linha);
      canvas.drawPath(
        parcial.shift(const Offset(0, 12)),
        Paint()
          ..color = const Color(0x73000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 26
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawPath(
        parcial,
        Paint()
          ..color = const Color(0xFFC2F23C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 26
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      // ponto verde no topo
      final pop = _f(.62, .7, Curves.elasticOut);
      if (pop > 0) {
        final fim = pts.last + const Offset(10, -6);
        canvas.drawCircle(fim, 23 * pop, Paint()..color = const Color(0xFFC2F23C));
        canvas.drawCircle(fim, 10 * pop, Paint()..color = Colors.white);
        final halo = _f(.64, .8);
        if (halo > 0 && halo < 1) {
          canvas.drawCircle(
            fim,
            22 + 40 * halo,
            Paint()
              ..color = const Color(0xFFC2F23C).withValues(alpha: .5 * (1 - halo))
              ..style = PaintingStyle.stroke
              ..strokeWidth = 6,
          );
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Carteira old) => old.t != t || old.curva != curva;
}
