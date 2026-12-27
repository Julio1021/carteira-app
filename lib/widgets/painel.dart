// Peças de organização: abas, chips que mostram um assunto por vez (com deslize),
// botão de período, faixa de números, dica e tela vazia.
import 'package:flutter/material.dart';
import 'site.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../tema.dart';
import '../util/fmt.dart' show brl;
import 'animado.dart' show NumeroAnimado;
import 'minimal.dart' show BlocoValor, PontoLuz;
import 'movimento.dart';
import 'vidro.dart';

/// Barra de abas simples (ex.: Lançamentos | Contas | Gastos): um trilho cavado
/// no vidro com a pílula branca que desliza até a aba escolhida.
class Segmentos extends StatelessWidget {
  final List<String> nomes;
  final List<String?>? marcas; // número pequeno ao lado do nome (ex.: atrasadas)
  final int sel;
  final ValueChanged<int> onSel;
  const Segmentos({super.key, required this.nomes, required this.sel, required this.onSel, this.marcas});
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 53,
      padding: const EdgeInsets.fromLTRB(5, 4, 5, 6),
      decoration: S.poco(raio: 99),
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / nomes.length;
        return Stack(children: [
          AnimatedPositioned(
            duration: semAnimacao(context) ? Duration.zero : const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            left: sel * w,
            top: 0,
            bottom: 0,
            width: w,
            child: DecoratedBox(decoration: gemaVidro(S.pilula, esp: 2.5, forca: .6)),
          ),
          Row(children: [
            for (var i = 0; i < nomes.length; i++)
              Expanded(
                child: Semantics(
                  selected: sel == i,
                  button: true,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onSel(i);
                      },
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Text(nomes[i], maxLines: 1, style: TextStyle(fontWeight: sel == i ? FontWeight.w600 : FontWeight.w500, fontSize: 15, color: sel == i ? S.pilulaInk : S.ink2)),
                              if (marcas != null && i < marcas!.length && marcas![i] != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: gemaVidro(S.neg, esp: 1.5),
                                  child: Text(marcas![i]!, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, height: 1.2)),
                                ),
                              ],
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ]);
      }),
    );
  }
}

/// Chips de assunto: mostra um assunto por vez. Toque no chip ou deslize
/// para o lado (a página acompanha o dedo).
class ChipsAssunto extends StatefulWidget {
  final List<String> nomes;
  final Widget Function(BuildContext, int) construir;
  final int inicial;
  const ChipsAssunto({super.key, required this.nomes, required this.construir, this.inicial = 0});
  @override
  State<ChipsAssunto> createState() => _ChipsAssuntoState();
}

class _ChipsAssuntoState extends State<ChipsAssunto> with SingleTickerProviderStateMixin {
  late int sel = widget.inicial;
  int? alvo; // página que entra durante o deslize/animação
  /// Quanto a página atual andou para o lado. Fica num ValueNotifier para o
  /// arrastar redesenhar só a posição, sem reconstruir as páginas (e os gráficos).
  final dx = ValueNotifier<double>(0);
  double larg = 1;
  late final AnimationController ac = AnimationController(vsync: this);
  final chaves = <int, GlobalKey>{};
  final paginas = <int, GlobalKey>{}; // cada página fica viva: não "recresce" a cada deslize
  final alturas = <int, double>{};
  final vistas = <int>{}; // páginas já montadas
  static const _gap = 12.0;

  int get n => widget.nomes.length;
  bool get _movendo => alvo != null || dx.value != 0;

  void _animar(double ate, {VoidCallback? fim}) {
    final de = dx.value;
    ac.stop();
    ac.value = 0;
    final dist = (ate - de).abs();
    final ms = semAnimacao(context) ? 1 : (dist / (larg + _gap) * 360).clamp(140, 360).round();
    void tick() => dx.value = de + (ate - de) * Curves.easeOutCubic.transform(ac.value);
    ac.addListener(tick);
    ac.animateTo(1, duration: Duration(milliseconds: ms)).whenComplete(() {
      ac.removeListener(tick);
      if (mounted) fim?.call();
    });
  }

  void _concluir(int i) {
    setState(() {
      sel = i;
      alvo = null;
    });
    dx.value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = chaves[i]?.currentContext;
      if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 250), alignment: .5);
    });
  }

  void _irPara(int i) {
    if (i < 0 || i >= n || i == sel || ac.isAnimating) return;
    HapticFeedback.selectionClick();
    setState(() {
      alvo = i;
      vistas.add(i);
    });
    _animar(i > sel ? -(larg + _gap) : (larg + _gap), fim: () => _concluir(i));
  }

  void _comecou(DragStartDetails _) {
    if (ac.isAnimating) return;
    // monta as vizinhas já no começo, para medir a altura antes de aparecerem
    final antes = vistas.length;
    if (sel + 1 < n) vistas.add(sel + 1);
    if (sel > 0) vistas.add(sel - 1);
    if (vistas.length != antes) setState(() {});
  }

  void _arrastou(DragUpdateDetails d) {
    if (ac.isAnimating) return;
    final temProx = sel + 1 < n, temAnt = sel > 0;
    var novo = dx.value + d.delta.dx;
    // resistência nas pontas
    if ((novo < 0 && !temProx) || (novo > 0 && !temAnt)) novo = dx.value + d.delta.dx * .3;
    novo = novo.clamp(-(larg + _gap), larg + _gap).toDouble();
    final novoAlvo = novo < 0 ? (temProx ? sel + 1 : null) : (novo > 0 ? (temAnt ? sel - 1 : null) : null);
    if (novoAlvo != alvo) setState(() => alvo = novoAlvo);
    dx.value = novo;
  }

  void _soltou(DragEndDetails d) {
    if (ac.isAnimating) return;
    final v = d.primaryVelocity ?? 0;
    final a = alvo, x = dx.value;
    final passou = x.abs() > larg * .25 || v.abs() > 450;
    final sentidoOk = a != null && ((a > sel && x < 0 && v <= 250) || (a < sel && x > 0 && v >= -250));
    if (passou && sentidoOk) {
      HapticFeedback.selectionClick();
      _animar(a > sel ? -(larg + _gap) : (larg + _gap), fim: () => _concluir(a));
    } else {
      _animar(0, fim: () => setState(() => alvo = null));
    }
  }

  void _mediu(int i, double h) {
    if (alturas[i] == h) return;
    alturas[i] = h;
    // só precisa redesenhar se estiver no meio de um deslize
    if (_movendo && mounted) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? setState(() {}) : null);
  }

  @override
  void didUpdateWidget(ChipsAssunto old) {
    super.didUpdateWidget(old);
    if (sel >= n) sel = n - 1;
    if (alvo != null && alvo! >= n) alvo = null;
    if (old.nomes.join('|') != widget.nomes.join('|')) {
      paginas.clear();
      alturas.clear();
      vistas.clear();
    }
  }

  @override
  void dispose() {
    ac.dispose();
    dx.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      if (cons.maxWidth >= 900) return _grade(context);
      return _umPorVez(context);
    });
  }

  /// Computador: todos os assuntos de uma vez, em duas colunas.
  Widget _grade(BuildContext context) {
    final col = [<Widget>[], <Widget>[]];
    for (var i = 0; i < n; i++) {
      final lado = col[i % 2];
      if (lado.isNotEmpty) lado.add(const SizedBox(height: 16));
      lado.add(widget.construir(context, i));
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: col[0])),
      const SizedBox(width: 16),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: col[1])),
    ]);
  }

  Widget _umPorVez(BuildContext context) {
    vistas.add(sel);
    // páginas montadas uma vez só; quem não aparece fica escondida e parada
    final montadas = vistas.where((i) => i < n).toList()..sort();
    final pagina = <int, Widget>{
      for (final i in montadas)
        i: KeyedSubtree(
          key: paginas.putIfAbsent(i, GlobalKey.new),
          child: RepaintBoundary(child: _Medir(aoMedir: (h) => _mediu(i, h), child: widget.construir(context, i))),
        ),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ValueListenableBuilder<double>(
        valueListenable: dx,
        builder: (context, x, _) {
          final a = alvo;
          final mostrado = a != null && x.abs() > (larg + _gap) / 2 ? a : sel;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(children: [
              for (var i = 0; i < n; i++)
                Padding(
                  key: chaves.putIfAbsent(i, GlobalKey.new),
                  padding: EdgeInsets.only(right: i < n - 1 ? 7 : 0),
                  child: Vidro(
                    tipo: i == mostrado ? TipoVidro.gema : TipoVidro.botao,
                    raio: 99,
                    esp: i == mostrado ? 2.5 : 2,
                    forca: .6,
                    cor: i == mostrado ? S.pilula : S.vidroBotao,
                    onTap: () => _irPara(i),
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
                    child: Text(widget.nomes[i], style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: i == mostrado ? S.pilulaInk : S.ink2)),
                  ),
                ),
            ]),
          );
        },
      ),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (context, cons) {
        larg = cons.maxWidth;
        final passo = larg + _gap;
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: _comecou,
          onHorizontalDragUpdate: _arrastou,
          onHorizontalDragEnd: _soltou,
          onHorizontalDragCancel: () {
            if (!ac.isAnimating && dx.value != 0) _animar(0, fim: () => setState(() => alvo = null));
          },
          child: ValueListenableBuilder<double>(
            valueListenable: dx,
            builder: (context, x, _) {
              final a = alvo;
              final movendo = a != null || x != 0;
              Widget escondida(int i) => Positioned(
                    top: 0,
                    left: 0,
                    width: larg,
                    child: Offstage(child: TickerMode(enabled: false, child: pagina[i]!)),
                  );
              if (!movendo) {
                // parado: a página atual dá a altura (sem medir nada)
                return Stack(clipBehavior: Clip.none, children: [
                  for (final i in montadas)
                    if (i == sel) pagina[i]! else escondida(i),
                ]);
              }
              // deslizando: a altura vai da atual para a próxima junto com o dedo,
              // e o que passa da altura é cortado (nada fica por cima do resto da tela)
              final p = (x.abs() / passo).clamp(0.0, 1.0);
              final hSel = alturas[sel] ?? 0, hAlvo = a == null ? hSel : (alturas[a] ?? hSel);
              final h = hSel + (hAlvo - hSel) * p;
              return SizedBox(
                height: h,
                child: ClipRect(
                  clipper: _CorteLateral(),
                  child: Stack(clipBehavior: Clip.none, children: [
                    for (final i in montadas)
                      if (i == sel)
                        Positioned(top: 0, left: x, width: larg, child: pagina[i]!)
                      else if (i == a)
                        Positioned(top: 0, left: (a! > sel ? passo : -passo) + x, width: larg, child: IgnorePointer(child: pagina[i]!))
                      else
                        escondida(i),
                  ]),
                ),
              );
            },
          ),
        );
      }),
      const SizedBox(height: 10),
      ValueListenableBuilder<double>(
        valueListenable: dx,
        builder: (context, x, _) {
          final a = alvo;
          final mostrado = a != null && x.abs() > (larg + _gap) / 2 ? a : sel;
          return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < n; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                width: i == mostrado ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(color: i == mostrado ? G.lavanda : G.v(0x22), borderRadius: BorderRadius.circular(3)),
              ),
          ]);
        },
      ),
    ]);
  }
}

/// Corta embaixo (para a página mais alta não passar por cima do resto) mas deixa
/// sobrar dos lados e em cima (sombra dos cartões e a página que entra).
class _CorteLateral extends CustomClipper<Rect> {
  @override
  Rect getClip(Size s) => Rect.fromLTRB(-60, -24, s.width + 60, s.height + 10);
  @override
  bool shouldReclip(_CorteLateral o) => false;
}

/// Informa a altura do filho depois de cada layout.
class _Medir extends SingleChildRenderObjectWidget {
  final ValueChanged<double> aoMedir;
  const _Medir({required this.aoMedir, required Widget super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMedir(aoMedir);
  @override
  void updateRenderObject(BuildContext context, _RenderMedir r) => r.aoMedir = aoMedir;
}

class _RenderMedir extends RenderProxyBox {
  ValueChanged<double> aoMedir;
  _RenderMedir(this.aoMedir);
  @override
  void performLayout() {
    super.performLayout();
    aoMedir(size.height);
  }
}

/// Botão pequeno de período: "12 meses ▾".
class BotaoPeriodo extends StatelessWidget {
  final String valor;
  final List<(String, String)> opcoes; // (valor, nome)
  final ValueChanged<String> onMudar;
  const BotaoPeriodo({super.key, required this.valor, required this.opcoes, required this.onMudar});
  @override
  Widget build(BuildContext context) {
    final nome = opcoes.firstWhere((o) => o.$1 == valor, orElse: () => opcoes.first).$2;
    return PopupMenuButton<String>(
      initialValue: valor,
      onSelected: (v) {
        HapticFeedback.selectionClick();
        onMudar(v);
      },
      position: PopupMenuPosition.under,
      itemBuilder: (_) => [
        for (final o in opcoes)
          PopupMenuItem(
            value: o.$1,
            child: Row(children: [
              Expanded(child: Text(o.$2, style: TextStyle(fontWeight: o.$1 == valor ? FontWeight.w700 : FontWeight.w500))),
              if (o.$1 == valor) Icon(Icons.check_rounded, size: 18, color: G.lavanda),
            ]),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 7, 9, 7),
        decoration: botaoVidro(esp: 2, forca: .6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(nome, style: TextStyle(color: S.accent, fontWeight: FontWeight.w600, fontSize: 13.5, height: 1.2)),
          Icon(Icons.expand_more_rounded, size: 18, color: S.accent),
        ]),
      ),
    );
  }
}

/// Título de seção fora do cartão, em letra pequena.
class TituloSecao extends StatelessWidget {
  final String texto;
  final Widget? direita;
  const TituloSecao(this.texto, {super.key, this.direita});
  @override
  Widget build(BuildContext context) => Padding(
        // mesmo estilo do título dentro dos cartões (CabecalhoCartao): um padrão só
        padding: const EdgeInsets.fromLTRB(4, 6, 2, 10),
        child: Row(children: [
          Expanded(child: Text(texto, style: TextStyle(fontFamily: S.fonteNum, fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -.2, color: S.ink))),
          if (direita != null) direita!,
        ]),
      );
}

/// Maior tamanho de letra (até [max]) em que todos os [textos] cabem em [largura].
double tamanhoQueCabe(BuildContext context, List<String> textos, TextStyle estilo, double largura, {required double max}) {
  final esc = MediaQuery.textScalerOf(context);
  var maior = 0.0;
  for (final t in textos) {
    final p = TextPainter(text: TextSpan(text: t, style: estilo.copyWith(fontSize: max, letterSpacing: estilo.letterSpacing ?? 0)), textDirection: TextDirection.ltr, textScaler: esc, maxLines: 1)..layout();
    if (p.width > maior) maior = p.width;
    p.dispose();
  }
  return maior <= largura || maior == 0 ? max : max * .985 * largura / maior;
}

/// Faixa de 2–3 números num rebaixo, lado a lado e todos do mesmo tamanho. Se
/// não couberem com folga, viram uma lista: um por linha, sem espremer nada.
class FaixaNumeros extends StatelessWidget {
  final List<(String, String, Color?)> itens;
  const FaixaNumeros(this.itens, {super.key});
  // verde de "deu certo" vira neutro; vermelho/alerta continuam chamando atenção
  static Color _cor(Color? c) => (c == null || c == G.pos) ? G.texto : c;
  @override
  Widget build(BuildContext context) {
    // sem espaço extra entre as letras (o do tema faria o texto passar do medido)
    const num = TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w600, letterSpacing: 0);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: LayoutBuilder(builder: (context, c) {
        final n = itens.length;
        final celula = ((c.maxWidth.isFinite ? c.maxWidth : 300.0) - 32 - 25 * (n - 1)) / n;
        final tam = tamanhoQueCabe(context, [for (final i in itens) i.$2], num, celula, max: 17.5);
        if (tam < 15) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
            decoration: S.poco(raio: 20),
            child: Column(children: [
              for (var i = 0; i < n; i++) ...[
                if (i > 0) const Sulco(),
                LinhaValor(itens[i].$1, itens[i].$2, cor: _cor(itens[i].$3)),
              ],
            ]),
          );
        }
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: S.poco(raio: 20),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < n; i++) ...[
              if (i > 0) Container(width: 1, height: 40, margin: const EdgeInsets.symmetric(horizontal: 12), color: G.borda),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // rótulo inteiro: encolhe um pouco se precisar
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(itens[i].$1, maxLines: 1, style: TextStyle(color: G.apagado, fontSize: 14))),
                  const SizedBox(height: 3),
                  Text(itens[i].$2, maxLines: 1, style: num.copyWith(fontSize: tam, color: _cor(itens[i].$3))),
                ]),
              ),
            ],
          ]),
        );
      }),
    );
  }
}

/// Uma linha de rebaixo: nome à esquerda, valor à direita e, se houver, um
/// [extra] menor ao lado dele ([abreExtra] de 0 a 1: quanto dele aparece).
class LinhaValor extends StatelessWidget {
  final String nome, valor;
  final String? extra;
  final double abreExtra;
  /// Cor do valor e do pontinho antes do nome.
  final Color? cor, ponto;
  /// Respiro em cima e embaixo, e dos lados (para a mancha do toque passar do texto).
  final double folga, lado;
  /// No lugar do [valor] escrito: um número que conta ao aparecer, por exemplo.
  final Widget? valorVivo;
  final VoidCallback? onTap;
  const LinhaValor(this.nome, this.valor, {super.key, this.extra, this.abreExtra = 1, this.cor, this.ponto, this.folga = 10, this.lado = 0, this.valorVivo, this.onTap});
  @override
  Widget build(BuildContext context) => onTap == null
      ? _linha()
      : Material(type: MaterialType.transparency, child: InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap, child: _linha()));

  Widget _linha() => Padding(
        padding: EdgeInsets.symmetric(vertical: folga, horizontal: lado),
        child: Row(children: [
          if (ponto != null) ...[PontoLuz(ponto!), const SizedBox(width: 8)],
          Text(nome, style: TextStyle(fontFamily: 'Outfit', color: G.apagado, fontSize: 15.5, height: 1.3)),
          const SizedBox(width: 12),
          Expanded(
            // encolhe um pouco se um valor muito grande não couber
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: DefaultTextStyle(
                style: TextStyle(fontFamily: 'Outfit', fontSize: 16.5, fontWeight: FontWeight.w600, letterSpacing: 0, height: 1.3, color: cor ?? G.texto),
                child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  valorVivo ?? Text(valor, maxLines: 1),
                  if (extra != null && abreExtra > 0)
                    ClipRect(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        widthFactor: abreExtra,
                        // apaga antes de encolher: nunca aparece pela metade
                        child: Opacity(opacity: ((abreExtra - .6) / .4).clamp(0.0, 1.0).toDouble(), child: Text('\u2002$extra', maxLines: 1, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500))),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ]),
      );
}

/// Dois números lado a lado, cada um no seu rebaixo e os dois do mesmo tamanho
/// (o mais comprido manda).
class DoisValores extends StatelessWidget {
  final List<({String nome, double valor, Color ponto, VoidCallback? onTap})> itens;
  /// Os números sobem do zero ao aparecer.
  final bool anima;
  const DoisValores(this.itens, {super.key, this.anima = false});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        const letra = TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w600, letterSpacing: -.2, fontFeatures: [FontFeature.tabularFigures()]);
        final tam = tamanhoQueCabe(context, [for (final i in itens) brl(i.valor)], letra, (c.maxWidth - 10) / 2 - 31, max: 21);
        return Row(children: [
          for (var k = 0; k < itens.length; k++) ...[
            if (k > 0) const SizedBox(width: 10),
            Expanded(
              child: BlocoValor(
                rotulo: itens[k].nome,
                ponto: itens[k].ponto,
                onTap: itens[k].onTap,
                valor: anima ? NumeroAnimado(itens[k].valor, formato: brl, style: TextStyle(fontSize: tam)) : Text(brl(itens[k].valor), style: TextStyle(fontSize: tam)),
              ),
            ),
          ],
        ]);
      });
}

/// Dica curta numa pílula colorida (uma ou duas linhas, no máximo).
class Dica extends StatelessWidget {
  final IconData icone;
  final String texto;
  final Color? cor;
  const Dica(this.texto, {super.key, this.icone = Icons.lightbulb_outline_rounded, this.cor});
  @override
  Widget build(BuildContext context) {
    final c = cor ?? G.alerta;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: S.poco(raio: 18, cor: c.withValues(alpha: .10)),
      child: Row(children: [
        Icon(icone, size: 18, color: c),
        const SizedBox(width: 10),
        Expanded(child: Text(texto, style: TextStyle(color: G.texto2, fontSize: 13.5, height: 1.35))),
      ]),
    );
  }
}

/// Nota de rodapé (fonte dos dados etc.).
class Rodape extends StatelessWidget {
  final String texto;
  const Rodape(this.texto, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(texto, style: TextStyle(color: G.apagado, fontSize: 12, height: 1.35)),
      );
}

/// Tela/área vazia: um desenho simples, uma frase e (opcional) o botão que
/// leva direto à ação.
class Vazio extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String? texto;
  final String? acao;
  final VoidCallback? onAcao;
  const Vazio({super.key, required this.icone, required this.titulo, this.texto, this.acao, this.onAcao});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // o ícone numa lente de vidro pousada num rebaixo
        Container(
          width: 92,
          height: 92,
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 11),
          decoration: S.poco(raio: 46),
          child: DecoratedBox(decoration: botaoVidro(esp: 3), child: Center(child: Icon(icone, size: 32, color: S.accent))),
        ),
        const SizedBox(height: 16),
        Text(titulo, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        if (texto != null) ...[
          const SizedBox(height: 4),
          Text(texto!, textAlign: TextAlign.center, style: TextStyle(color: G.apagado, fontSize: 14, height: 1.4)),
        ],
        if (acao != null && onAcao != null) ...[
          const SizedBox(height: 16),
          FilledButton.icon(clipBehavior: Clip.none, onPressed: onAcao, icon: const Icon(Icons.add_rounded), label: Text(acao!)),
        ],
      ]),
    );
  }
}
