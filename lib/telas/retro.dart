// Retrospectiva do mês: o resumo contado em telas cheias, como "stories". Cada
// tela é uma lâmina grossa de vidro sobre uma cena escura; a cor das luzes muda
// com o assunto, e a lâmina nova chega pela frente enquanto a antiga recua.
// Toque à direita para avançar, à esquerda para voltar; segure para pausar.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/analise.dart';
import '../dados/categorias.dart';
import '../dados/modelos.dart';
import '../dados/patrimonio.dart';
import '../dados/repo.dart';
import '../dados/resumo.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/movimento.dart';
import '../widgets/vidro.dart';
import 'objetivos.dart' show Anel;

void abrirRetro(BuildContext context, String ym, {int inicial = 0, bool parado = false}) {
  Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
    opaque: true,
    transitionDuration: const Duration(milliseconds: 380),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, __, ___) => TelaRetro(ym: ym, inicial: inicial, parado: parado),
    transitionsBuilder: (_, a, __, child) {
      final v = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
      return FadeTransition(opacity: v, child: ScaleTransition(scale: Tween(begin: .94, end: 1.0).animate(v), child: child));
    },
  ));
}

/// Mês que faz mais sentido mostrar: o próprio mês se já acabou; senão o
/// anterior (quando tem dados), ou o atual mesmo.
String mesDaRetro(Repo repo, String ym) {
  final atual = ymDe(hojeIso());
  if (ym.compareTo(atual) < 0) return ym;
  final ant = ymAdd(atual, -1);
  return repo.gastos.any((g) => g.data.startsWith(ant)) ? ant : atual;
}

class _Dados {
  final String ym;
  final ResumoMes r, ant;
  final List<MapEntry<String, double>> cats;
  final Gasto? maior;
  final int? diaCaro;
  final double valorDiaCaro;
  final int diasSemGasto, diasContados;
  final MesPat? pat;
  _Dados(this.ym, this.r, this.ant, this.cats, this.maior, this.diaCaro, this.valorDiaCaro, this.diasSemGasto, this.diasContados, this.pat);

  factory _Dados.de(Repo repo, String ym) {
    final r = ResumoMes.de(repo, ym), ant = ResumoMes.de(repo, ymAdd(ym, -1));
    final cats = r.porCategoria.entries.where((e) => e.key != 'cartao').toList()..sort((a, b) => b.value.compareTo(a.value));
    Gasto? maior;
    for (final g in r.gastos) {
      if (g.cat == 'cartao') continue;
      if (maior == null || g.valor > maior.valor) maior = g;
    }
    final porDia = gastosPorDia(repo, ym);
    int? dia;
    var vDia = 0.0;
    porDia.forEach((d, v) {
      if (v > vDia) {
        vDia = v;
        dia = d;
      }
    });
    final h = hojeIso();
    final ate = ymDe(h) == ym ? int.parse(h.substring(8, 10)) : diasNoMes(ym);
    var sem = 0;
    for (var d = 1; d <= ate; d++) {
      if ((porDia[d] ?? 0) <= 0) sem++;
    }
    MesPat? pat;
    for (final m in calcularCarteira(repo).meses) {
      if (m.ym == ym) pat = m;
    }
    return _Dados(ym, r, ant, cats, maior, dia, vDia, sem, ate, pat);
  }

  String get mes => mesesLongos[int.parse(ym.substring(5, 7)) - 1];
  String get mesAnt => mesesLongos[int.parse(ymAdd(ym, -1).substring(5, 7)) - 1];
}

class TelaRetro extends StatefulWidget {
  final String ym;
  final int inicial;
  final bool parado;
  const TelaRetro({super.key, required this.ym, this.inicial = 0, this.parado = false});
  @override
  State<TelaRetro> createState() => _TelaRetroState();
}

class _TelaRetroState extends State<TelaRetro> with TickerProviderStateMixin {
  late final AnimationController tempo = AnimationController(vsync: this, duration: const Duration(seconds: 7));
  late final AnimationController fundo = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  _Dados? dados;
  List<int> slides = const [0];
  int i = 0;

  int sentido = 1;

  /// As duas luzes da cena de cada assunto.
  static const _luzes = <List<Color>>[
    [limaVidro, verdeVidro],
    [verdeVidro, mentaVidro],
    [Color(0xFF25A79C), limaVidro],
    [Color(0xFFF5B544), Color(0xFFE8623F)],
    [limaVidro, verdeVidro],
    [mentaVidro, Color(0xFF25A79C)],
    [limaVidro, mentaVidro],
  ];

  @override
  void initState() {
    super.initState();
    tempo.addStatusListener((s) {
      if (s == AnimationStatus.completed) _ir(1, automatico: true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (dados != null) return;
    final d = _Dados.de(RepoScope.ler(context), widget.ym);
    dados = d;
    slides = [
      0,
      1,
      if (d.cats.isNotEmpty) 2,
      if (d.maior != null) 3,
      if (d.r.investiu != 0 || d.pat != null) 4,
      if (d.ant.saiu > 0 && d.r.saiu > 0) 5,
      6,
    ];
    i = widget.inicial.clamp(0, slides.length - 1).toInt();
    if (!widget.parado && !semAnimacao(context)) {
      tempo.forward();
      fundo.repeat();
    }
  }

  @override
  void dispose() {
    tempo.dispose();
    fundo.dispose();
    super.dispose();
  }

  void _ir(int passo, {bool automatico = false}) {
    final n = i + passo;
    if (n < 0) {
      tempo.forward(from: 0);
      return;
    }
    if (n >= slides.length) {
      if (automatico) return; // fica na última tela
      Navigator.of(context).maybePop();
      return;
    }
    if (!automatico) HapticFeedback.selectionClick();
    setState(() {
      sentido = passo;
      i = n;
    });
    if (!widget.parado) tempo.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final d = dados!;
    final tipo = slides[i];
    final luzes = _luzes[tipo];
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: LayoutBuilder(builder: (context, cons) {
            final largo = MediaQuery.sizeOf(context).width > 520;
            return ClipRRect(
              borderRadius: BorderRadius.circular(largo ? 28 : 0),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (t) => _ir(t.localPosition.dx < cons.maxWidth * .3 ? -1 : 1),
                onLongPressStart: (_) => tempo.stop(),
                onLongPressEnd: (_) {
                  if (!widget.parado) tempo.forward();
                },
                child: Stack(fit: StackFit.expand, children: [
                  TweenAnimationBuilder<_Luzes>(
                    tween: _LuzesTween(end: _Luzes(luzes[0], luzes[1])),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (_, l, __) => AnimatedBuilder(animation: fundo, builder: (_, __) => CustomPaint(painter: _Cena(fundo.value, l.a, l.b))),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        // quanto falta de cada tela
                        AnimatedBuilder(
                          animation: tempo,
                          builder: (context, __) => CustomPaint(
                            size: const Size(double.infinity, 8),
                            painter: _Progresso(slides.length, i, widget.parado ? 1 : tempo.value, 1 / MediaQuery.devicePixelRatioOf(context)),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(children: [
                          Expanded(child: Text('Retrospectiva de ${d.mes.toLowerCase()}', style: const TextStyle(fontFamily: 'Outfit', color: Colors.white, fontWeight: FontWeight.w600, fontSize: 18, letterSpacing: -.2))),
                          Vidro(
                            tipo: TipoVidro.botao,
                            escuro: true,
                            raio: 22,
                            esp: 2.5,
                            forca: .75,
                            cor: const Color(0x33FFFFFF),
                            largura: 44,
                            altura: 44,
                            alinhar: Alignment.center,
                            onTap: () => Navigator.of(context).maybePop(),
                            child: const Icon(Icons.close_rounded, size: 21, color: Colors.white, semanticLabel: 'Fechar'),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: semAnimacao(context) ? Duration.zero : const Duration(milliseconds: 520),
                            reverseDuration: semAnimacao(context) ? Duration.zero : const Duration(milliseconds: 340),
                            transitionBuilder: (child, a) {
                              final nova = child.key == ValueKey(tipo);
                              return AnimatedBuilder(
                                animation: a,
                                child: child,
                                builder: (_, child) {
                                  final v = Curves.easeOutCubic.transform(a.value);
                                  // a que chega vem da frente; a que sai recua e escurece
                                  final frente = nova == (sentido > 0);
                                  final escala = frente ? 1 + .16 * (1 - v) : .86 + .14 * v;
                                  return Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, (frente ? 46 : -26) * (1 - v)), child: Transform.scale(scale: escala, child: child)));
                                },
                              );
                            },
                            child: Center(
                              key: ValueKey(tipo),
                              child: SingleChildScrollView(
                                clipBehavior: Clip.none,
                                child: Vidro(
                                  escuro: true,
                                  raio: 34,
                                  esp: 7,
                                  bisel: 10,
                                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 30),
                                  child: SizedBox(width: double.infinity, child: _slide(tipo, d)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ]),
              ),
            );
          }),
        ),
      ),
    );
  }

  // ---------- estilos ----------
  static const _rot = TextStyle(fontFamily: 'Outfit', color: Color(0xA8FFFFFF), fontSize: 16.5, height: 1.35);
  static const _grande = TextStyle(fontFamily: 'Outfit', color: Colors.white, fontSize: 48, fontWeight: FontWeight.w600, letterSpacing: -1.6, height: 1.1, shadows: [Shadow(color: Color(0x80000000), offset: Offset(0, 5), blurRadius: 14)]);
  static const _medio = TextStyle(fontFamily: 'Outfit', color: Colors.white, fontSize: 25, fontWeight: FontWeight.w600, letterSpacing: -.5, height: 1.2);
  static const _texto = TextStyle(fontFamily: 'Outfit', color: Color(0xD9FFFFFF), fontSize: 17, height: 1.42);

  Widget _coluna(List<Widget> filhos) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (var k = 0; k < filhos.length; k++) _Sobe(atraso: 90 + k * 130, child: filhos[k])],
      );

  Widget _valor(double v, {TextStyle estilo = _grande, bool sinal = false}) =>
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: ValorAnimado(v, estilo: estilo, sinal: sinal));

  Widget _slide(int tipo, _Dados d) {
    final r = d.r;
    switch (tipo) {
      case 0:
        final n = r.gastos.length + r.entradas.length + r.investimentos.length;
        return _coluna([
          const Text('Seu mês em números', style: _rot),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(d.mes, style: _grande.copyWith(fontSize: 60, letterSpacing: -2.2))),
          Text(d.ym.substring(0, 4), style: _grande.copyWith(fontSize: 60, letterSpacing: -2.2, color: const Color(0x73FFFFFF))),
          const SizedBox(height: 22),
          Text(n == 0 ? 'Ainda não há lançamentos neste mês.' : '$n lançamento${n == 1 ? '' : 's'} contam a história deste mês.', style: _texto),
          const SizedBox(height: 28),
          const Row(children: [
            Icon(Icons.touch_app_rounded, size: 18, color: limaVidro),
            SizedBox(width: 9),
            Expanded(child: Text('Toque para avançar, segure para pausar', style: TextStyle(fontFamily: 'Outfit', color: Color(0xA8FFFFFF), fontSize: 14.5))),
          ]),
        ]);
      case 1:
        final taxa = r.entrou > 0 ? r.sobra / r.entrou : null;
        if (taxa == null) {
          // sem entradas lançadas: não dá para falar em sobra
          return _coluna([
            const Text('Saiu', style: _rot),
            const SizedBox(height: 4),
            _valor(r.saiu),
            const SizedBox(height: 14),
            Text('em ${r.gastos.length} gasto${r.gastos.length == 1 ? '' : 's'} · média de ${brl(r.saiu / d.diasContados)} por dia.', style: _texto),
            const SizedBox(height: 22),
            const _Fato(icone: Icons.south_west_rounded, titulo: 'Nenhuma entrada lançada', texto: 'Lance o que você recebeu para ver quanto sobrou.'),
          ]);
        }
        return _coluna([
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Entrou', style: _rot),
                _valor(r.entrou, estilo: _medio),
              ]),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Saiu', style: _rot),
                _valor(r.saiu, estilo: _medio),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          TuboVidro(r.entrou > 0 ? r.saiu / r.entrou : 1, escuro: true, altura: 14, cor: r.sobra >= 0 ? mentaVidro : const Color(0xFFFF7A59)),
          const SizedBox(height: 26),
          Text(r.sobra >= 0 ? 'Sobrou' : 'Faltou', style: _rot),
          _valor(r.sobra.abs(), estilo: _grande.copyWith(color: r.sobra >= 0 ? limaVidro : const Color(0xFFFF9B80))),
          const SizedBox(height: 10),
          Text(
            r.sobra >= 0 ? 'Você ficou com ${(taxa * 100).round()}% de tudo o que entrou.' : 'Os gastos passaram das entradas em ${(-taxa * 100).round()}%.',
            style: _texto,
          ),
        ]);
      case 2:
        final total = d.cats.fold<double>(0, (a, e) => a + e.value);
        final top = d.cats.first;
        final cat = catGasto(top.key);
        final frac = total > 0 ? top.value / total : 0.0;
        return _coluna([
          const Text('Para onde mais foi', style: _rot),
          const SizedBox(height: 16),
          Row(children: [
            Anel(
              frac: frac,
              cor: limaVidro,
              escuro: true,
              tam: 118,
              espessura: 20,
              centro: Text('${(frac * 100).round()}%', style: _medio),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _Pastilha(cat.icone, cor: limaVidro),
                const SizedBox(height: 10),
                Text(cat.nome, style: _medio.copyWith(fontSize: 22)),
                const SizedBox(height: 2),
                _valor(top.value, estilo: _texto),
              ]),
            ),
          ]),
          const SizedBox(height: 26),
          for (final e in d.cats.skip(1).take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _BarraRetro(nome: catGasto(e.key).nome, valor: e.value, frac: top.value > 0 ? e.value / top.value : 0.0),
            ),
        ]);
      case 3:
        final g = d.maior!;
        final dia = d.diaCaro;
        return _coluna([
          const Text('Maior gasto', style: _rot),
          const SizedBox(height: 4),
          Text(g.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: _medio),
          _valor(g.valor, estilo: _grande.copyWith(color: const Color(0xFFFFCF73))),
          const SizedBox(height: 4),
          Text('${catGasto(g.cat).nome} · ${rotuloDia(g.data)}', style: _texto.copyWith(fontSize: 15.5)),
          const SizedBox(height: 24),
          if (dia != null)
            _Fato(
              icone: Icons.local_fire_department_rounded,
              cor: const Color(0xFFF5B544),
              titulo: 'Dia mais caro: ${diasSemana[dataDe('${d.ym}-${doisDig(dia)}').weekday - 1].toLowerCase()}, $dia',
              texto: '${brl(d.valorDiaCaro)} num dia só',
            ),
          const SizedBox(height: 10),
          _Fato(
            icone: Icons.spa_rounded,
            titulo: '${d.diasSemGasto} dia${d.diasSemGasto == 1 ? '' : 's'} sem gastar nada',
            texto: 'de ${d.diasContados} dia${d.diasContados == 1 ? '' : 's'} do mês',
          ),
        ]);
      case 4:
        final pct = r.pctInvestido;
        final p = d.pat;
        return _coluna([
          Text(r.investiu >= 0 ? 'Você investiu' : 'Você resgatou', style: _rot),
          _valor(r.investiu.abs(), estilo: _grande.copyWith(color: limaVidro)),
          if (pct != null && r.investiu > 0) ...[
            const SizedBox(height: 8),
            Text('${(pct * 100).round()}% de tudo o que entrou foi para o seu futuro.', style: _texto),
          ],
          if (p != null) ...[
            const SizedBox(height: 24),
            _Fato(
              icone: Icons.trending_up_rounded,
              titulo: 'Seus investimentos renderam ${brl(p.ganho, sinal: true)}',
              texto: '${pct_(p.rent)} no mês · patrimônio em ${brl(p.fim)}',
            ),
          ],
        ]);
      case 5:
        final v = r.saiu / d.ant.saiu - 1;
        final menos = v < 0;
        final mx = math.max(r.saiu, d.ant.saiu);
        return _coluna([
          Text('Contra ${d.mesAnt.toLowerCase()}, você gastou', style: _rot),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${(v.abs() * 100).round()}% ${menos ? 'menos' : 'a mais'}', style: _grande.copyWith(color: menos ? limaVidro : const Color(0xFFFFCF73)))),
          const SizedBox(height: 24),
          SizedBox(
            height: 206,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: _Coluna(nome: d.mesAnt, valor: d.ant.saiu, frac: d.ant.saiu / mx, cor: const Color(0xFF8D949B))),
              const SizedBox(width: 18),
              Expanded(child: _Coluna(nome: d.mes, valor: r.saiu, frac: r.saiu / mx, cor: menos ? mentaVidro : const Color(0xFFF5B544))),
            ]),
          ),
          const SizedBox(height: 20),
          Text(menos ? 'São ${brl(d.ant.saiu - r.saiu)} que ficaram com você.' : 'Foram ${brl(r.saiu - d.ant.saiu)} a mais que no mês anterior.', style: _texto),
        ]);
      default:
        final semEntrada = r.entrou <= 0;
        final bom = r.sobra >= 0;
        return _coluna([
          _Pastilha(semEntrada ? Icons.task_alt_rounded : (bom ? Icons.emoji_events_rounded : Icons.flag_rounded), cor: bom || semEntrada ? limaVidro : const Color(0xFFF5B544), tam: 68),
          const SizedBox(height: 20),
          Text(semEntrada ? 'Mês anotado.\nBom trabalho.' : (bom ? 'Mês fechado\nno azul.' : 'Mês apertado.\nO próximo é seu.'), style: _grande.copyWith(fontSize: 40)),
          const SizedBox(height: 16),
          Text(
            semEntrada
                ? 'Você registrou ${r.gastos.length} gasto${r.gastos.length == 1 ? '' : 's'}. Quem anota, enxerga para onde o dinheiro vai.'
                : (bom
                    ? (r.investiu > 0 ? 'Sobrou ${brl(r.sobra)} e ${brl(r.investiu)} foram investidos. Continue assim.' : 'Sobrou ${brl(r.sobra)}. Que tal investir uma parte?')
                    : 'Faltaram ${brl(r.sobra.abs())}. Dê uma olhada nos limites por categoria para o próximo mês.'),
            style: _texto,
          ),
          const SizedBox(height: 28),
          Vidro(
            tipo: TipoVidro.gema,
            escuro: true,
            raio: 99,
            esp: 3.5,
            cor: Colors.white,
            altura: 54,
            onTap: () => Navigator.of(context).maybePop(),
            alinhar: Alignment.center,
            child: const Text('Fechar', style: TextStyle(fontFamily: 'Outfit', fontSize: 17, fontWeight: FontWeight.w600, color: Color(0xFF14161A))),
          ),
        ]);
    }
  }
}

String pct_(double v) => '${v >= 0 ? '+' : '−'}${(v.abs() * 100).toStringAsFixed(2).replaceAll('.', ',')}%';

/// Sobe e aparece depois de [atraso] ms.
class _Sobe extends StatefulWidget {
  final int atraso;
  final Widget child;
  const _Sobe({required this.atraso, required this.child});
  @override
  State<_Sobe> createState() => _SobeState();
}

class _SobeState extends State<_Sobe> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: Duration(milliseconds: 520 + widget.atraso));
  late final Animation<double> a = CurvedAnimation(parent: c, curve: Interval(widget.atraso / (520 + widget.atraso), 1, curve: Curves.easeOutCubic));
  @override
  void initState() {
    super.initState();
    c.forward();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (semAnimacao(context)) return widget.child;
    return AnimatedBuilder(
      animation: a,
      child: widget.child,
      builder: (_, child) => Opacity(opacity: a.value, child: Transform.translate(offset: Offset(0, 26 * (1 - a.value)), child: child)),
    );
  }
}

/// Ícone numa pastilha de vidro tingida (sempre no escuro).
class _Pastilha extends StatelessWidget {
  final IconData icone;
  final Color cor;
  final double tam;
  const _Pastilha(this.icone, {required this.cor, this.tam = 46});
  @override
  Widget build(BuildContext context) => Vidro(
        tipo: TipoVidro.botao,
        escuro: true,
        raio: tam * .32,
        esp: tam > 50 ? 4 : 2.5,
        forca: .7,
        cor: Color.lerp(cor, Colors.black, .30)!.withValues(alpha: .62),
        largura: tam,
        altura: tam,
        alinhar: Alignment.center,
        child: Icon(icone, size: tam * .5, color: Color.lerp(cor, Colors.white, .72)),
      );
}

class _Fato extends StatelessWidget {
  final IconData icone;
  final String titulo, texto;
  final Color cor;
  const _Fato({required this.icone, required this.titulo, required this.texto, this.cor = mentaVidro});
  @override
  Widget build(BuildContext context) => Vidro(
        tipo: TipoVidro.poco,
        escuro: true,
        raio: 22,
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 15),
        child: Row(children: [
          _Pastilha(icone, cor: cor, tam: 42),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo, style: const TextStyle(fontFamily: 'Outfit', color: Colors.white, fontWeight: FontWeight.w500, fontSize: 16, height: 1.3)),
              const SizedBox(height: 1),
              Text(texto, style: const TextStyle(fontFamily: 'Outfit', color: Color(0xA8FFFFFF), fontSize: 14.5, height: 1.35)),
            ]),
          ),
        ]),
      );
}

class _BarraRetro extends StatelessWidget {
  final String nome;
  final double valor, frac;
  const _BarraRetro({required this.nome, required this.valor, required this.frac});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Outfit', color: Colors.white, fontSize: 16))),
          Text(brl(valor), style: const TextStyle(fontFamily: 'Outfit', color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16)),
        ]),
        const SizedBox(height: 8),
        TuboVidro(frac, escuro: true, cor: mentaVidro, altura: 11),
      ]);
}

/// Coluna de vidro cheia de cor, que sobe até a altura do valor.
class _Coluna extends StatelessWidget {
  final String nome;
  final double valor, frac;
  final Color cor;
  const _Coluna({required this.nome, required this.valor, required this.frac, required this.cor});
  @override
  Widget build(BuildContext context) => Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FittedBox(fit: BoxFit.scaleDown, child: Text(brl(valor), style: const TextStyle(fontFamily: 'Outfit', color: Colors.white, fontWeight: FontWeight.w600, fontSize: 17))),
        const SizedBox(height: 9),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: frac.clamp(0.08, 1.0).toDouble()),
          duration: semAnimacao(context) ? Duration.zero : const Duration(milliseconds: 1000),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => Vidro(tipo: TipoVidro.gema, escuro: true, raio: 18, esp: 4, cor: cor, altura: 132 * math.max(.08, v), child: const SizedBox.expand()),
        ),
        const SizedBox(height: 13),
        Text(nome, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Outfit', color: Color(0xCCFFFFFF), fontSize: 15)),
      ]);
}

/// As duas luzes da cena, para uma cor virar a outra aos poucos.
class _Luzes {
  final Color a, b;
  const _Luzes(this.a, this.b);
}

class _LuzesTween extends Tween<_Luzes> {
  _LuzesTween({required _Luzes super.end});
  @override
  _Luzes lerp(double t) => begin == null ? end! : _Luzes(Color.lerp(begin!.a, end!.a, t)!, Color.lerp(begin!.b, end!.b, t)!);
}

/// Fundo da retrospectiva: grafite com três luzes que passeiam devagar.
class _Cena extends CustomPainter {
  final double t;
  final Color a, b;
  _Cena(this.t, this.a, this.b);
  @override
  void paint(Canvas canvas, Size s) {
    final tudo = Offset.zero & s;
    canvas.drawRect(tudo, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF15181B), Color(0xFF0A0C0D)]).createShader(tudo));
    void luz(double fx, double fy, double raio, double fase, Color c, double alfa) {
      final g = (t + fase) * math.pi * 2;
      final centro = Offset(s.width * fx + math.cos(g) * 26, s.height * fy + math.sin(g) * 34);
      final r = s.width * raio;
      canvas.drawCircle(centro, r, Paint()..shader = RadialGradient(colors: [c.withValues(alpha: alfa), c.withValues(alpha: alfa * .42), c.withValues(alpha: 0)], stops: const [0, .45, 1]).createShader(Rect.fromCircle(center: centro, radius: r)));
    }

    luz(.96, .12, .78, 0, Color.lerp(a, Colors.black, .30)!, .50);
    luz(.00, .52, .86, .37, Color.lerp(b, Colors.black, .30)!, .46);
    luz(.92, .94, .74, .71, Color.lerp(a, b, .5)!, .26);
  }

  @override
  bool shouldRepaint(_Cena o) => o.t != t || o.a != a || o.b != b;
}

/// Tubinhos do alto: um por tela, enchendo com o tempo.
class _Progresso extends CustomPainter {
  final int n, atual;
  final double v, px;
  _Progresso(this.n, this.atual, this.v, this.px);
  @override
  void paint(Canvas canvas, Size s) {
    const vao = 6.0;
    final w = (s.width - vao * (n - 1)) / n;
    for (var k = 0; k < n; k++) {
      canvas.save();
      canvas.translate(k * (w + vao), 0);
      pintarVidro(canvas, Size(w, s.height), ReceitaVidro(tipo: TipoVidro.poco, escuro: true, raio: s.height / 2, esp: 0), px: px);
      final f = k < atual ? 1.0 : (k == atual ? v : 0.0);
      if (f > 0) {
        final h = s.height - 2;
        canvas.translate(1, 1);
        pintarVidro(canvas, Size(math.max(h, (w - 2) * f), h), ReceitaVidro(tipo: TipoVidro.gema, escuro: true, raio: h / 2, esp: 0, bisel: h * .45, cor: Colors.white), px: px);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Progresso o) => o.v != v || o.atual != atual || o.n != n;
}
