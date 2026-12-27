// O cartão com o que há em conta, no alto do Início, em três visuais: o clássico
// (Entrou e Saiu em dois blocos), o valor no fundo de um corte no vidro e o valor
// em cima, só com os detalhes no corte. Segurar o cartão abre a escolha
// (widgets/visuais.dart).

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../dados/planejar.dart' show diasEntre;
import '../dados/repo.dart';
import '../dados/resumo.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/animado.dart' show NumeroAnimado;
import '../widgets/comum.dart' show RepoScope;
import '../widgets/movimento.dart' show ToqueSimples;
import '../widgets/painel.dart';
import '../widgets/site.dart';
import '../widgets/vidro.dart';
import '../widgets/visuais.dart';
import 'inicio_site.dart' show ajustarSaldoConta;

/// Visual do cartão do Início.
final visualConta = EscolhaVisual('estiloConta', const [
  Visual('classico', 'Clássico', 'Entrou e Saiu em dois blocos'),
  Visual('noFundo', 'Valor no fundo', 'Tudo dentro do fundinho'),
  Visual('emCima', 'Valor em cima', 'Só os detalhes no fundinho'),
]);

/// O número grande dos cartões do alto.
TextStyle estiloNumerao(double tam) => TextStyle(
      fontFamily: S.fonteNum,
      color: S.ink,
      fontSize: tam,
      fontWeight: FontWeight.w600,
      letterSpacing: -1.6,
      height: 1.08,
      fontFeatures: const [FontFeature.tabularFigures()],
      // no escuro flutua um pouco acima do vidro; no claro, parece gravado nele
      shadows: S.escuro ? const [Shadow(color: Color(0x80000000), offset: Offset(0, 5), blurRadius: 12)] : const [Shadow(color: Color(0xF2FFFFFF), offset: Offset(0, 1.2))],
    );

class CartaoConta extends StatefulWidget {
  final ResumoMes r;
  final String ym;
  final ({double aReceber, double faltaPagar}) prev;
  final VoidCallback irEntradas, irSaidas;
  const CartaoConta({super.key, required this.r, required this.ym, required this.prev, required this.irEntradas, required this.irSaidas});
  @override
  State<CartaoConta> createState() => _CartaoContaState();
}

class _CartaoContaState extends State<CartaoConta> {
  /// Os números só contam do zero quando o cartão aparece, não a cada troca de visual.
  bool _conta = true;

  void _trocou() => setState(() => _conta = false);

  @override
  void initState() {
    super.initState();
    visualConta.addListener(_trocou);
  }

  @override
  void dispose() {
    visualConta.removeListener(_trocou);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final d = _Dados.de(RepoScope.of(context), w.r, w.ym, w.prev);
    return CartaoDeVisuais(
      escolha: visualConta,
      titulo: 'Como mostrar o valor',
      tamanho: Size(328, d.fim == null ? 270 : 313),
      miniatura: (context, i) => _Corpo(d: d, f: _Forma.todas[i], parado: true),
      cartao: (context, esp, segurar) => segurar(TweenAnimationBuilder<_Forma>(
        tween: _PassaForma(end: _Forma.todas[visualConta.value]),
        duration: duracaoVisual(context),
        curve: curvaVisual,
        builder: (context, f, _) => _Corpo(
          d: d,
          f: f,
          esp: esp,
          conta: _conta,
          ajustar: () => ajustarSaldoConta(context),
          irEntradas: w.irEntradas,
          irSaidas: w.irSaidas,
        ),
      )),
    );
  }
}

/// O que o cartão mostra.
class _Dados {
  final String rotulo, link;
  final double valor, entrou, saiu;
  /// Quanto deve sobrar em conta no fim do mês (só no mês atual).
  final double? fim;
  /// O saldo foi informado há dias: chama atenção para atualizar.
  final bool velho;
  const _Dados({required this.rotulo, required this.link, required this.valor, required this.entrou, required this.saiu, this.fim, this.velho = false});

  factory _Dados.de(Repo repo, ResumoMes r, String ym, ({double aReceber, double faltaPagar}) prev) {
    final emConta = r.emConta;
    final contas = repo.contas;
    var link = 'informar saldo em conta';
    var velho = false;
    if (contas.isNotEmpty) {
      final data = (contas.map((c) => c.data).toList()..sort()).last;
      final dias = diasEntre(data, hojeIso()) - 1;
      velho = dias >= 2;
      link = '${dias <= 0 ? 'atualizado hoje' : (dias == 1 ? 'atualizado ontem' : 'atualizado há $dias dias')} · ajustar';
    }
    return _Dados(
      rotulo: emConta != null ? 'Em conta' : 'Sobra do mês',
      link: link,
      velho: velho,
      valor: emConta ?? r.sobra,
      entrou: r.entrou,
      saiu: r.saiu,
      fim: emConta != null && ym == ymDe(hojeIso()) ? emConta + prev.aReceber - prev.faltaPagar : null,
    );
  }
}

/// A forma do cartão em cada visual. Trocar de visual é passar de uma forma para
/// a outra aos poucos.
class _Forma {
  /// Quanto o corte no vidro aparece.
  final double corte;
  /// Onde começa o corte: 0 = em volta de tudo, 1 = só dos detalhes.
  final double beirada;
  /// Quanto os textos do alto entram para caber dentro do corte.
  final double recuo;
  /// Os detalhes em linhas (1) ou em dois blocos (0).
  final double linhas;
  const _Forma(this.corte, this.beirada, this.recuo, this.linhas);

  static const todas = [_Forma(0, 1, 0, 0), _Forma(1, 0, 1, 1), _Forma(1, 1, 0, 1)];

  static _Forma entre(_Forma a, _Forma b, double t) {
    double v(double x, double y) => ui.lerpDouble(x, y, t)!;
    return _Forma(v(a.corte, b.corte), v(a.beirada, b.beirada), v(a.recuo, b.recuo), v(a.linhas, b.linhas));
  }
}

class _PassaForma extends Tween<_Forma> {
  _PassaForma({super.end});
  @override
  _Forma lerp(double t) => t == 0 ? begin! : (t == 1 ? end! : _Forma.entre(begin!, end!, t));
}

class _Corpo extends StatelessWidget {
  final _Dados d;
  final _Forma f;
  final double esp;
  /// Miniatura: tudo parado, sem atender a toques.
  final bool parado;
  /// Os números contam do zero ao aparecer.
  final bool conta;
  final VoidCallback? ajustar, irEntradas, irSaidas;
  const _Corpo({required this.d, required this.f, this.esp = 5.5, this.parado = false, this.conta = false, this.ajustar, this.irEntradas, this.irSaidas});

  Widget _numero(double v, TextStyle estilo, {bool sempre = false}) => parado || !(conta || sempre) ? Text(brl(v), maxLines: 1, style: estilo) : NumeroAnimado(v, formato: brl, style: estilo);

  /// Um dos dois jeitos dos detalhes, com quanto dele está valendo (0 a 1): o que
  /// sai apaga subindo, o que entra acende só depois, vindo de baixo.
  Widget _parte(double quanto, double vemDe, Widget Function() filho) {
    if (quanto <= 0) return const SizedBox.shrink();
    return Transform.translate(
      offset: Offset(0, vemDe * (1 - quanto)),
      child: Opacity(opacity: ((quanto - .5) / .5).clamp(0.0, 1.0).toDouble(), child: filho()),
    );
  }

  @override
  Widget build(BuildContext context) {
    double entre(double a, double b, double t) => ui.lerpDouble(a, b, t)!;
    // alturas fixas: é por elas que a beirada do corte sabe até onde descer
    final letra = MediaQuery.textScalerOf(context);
    final altRotulo = math.max(26.0, letra.scale(17) * 1.26), altNumero = letra.scale(52) * 1.08, altLink = letra.scale(16) * 1.4;
    final fimDoAlto = 8 + altRotulo + 4 + altNumero + 8 + altLink;
    final apoio = TextStyle(fontSize: 16, color: S.muted, height: 1.4);
    final corLink = d.velho ? S.second : S.muted;

    Widget olho(bool fechado) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: IconeSite(fechado ? Ico.olhoFechado : Ico.olho, tam: 18, cor: S.muted),
        );

    final alto = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: altRotulo,
        child: Row(children: [
          Text(d.rotulo, style: TextStyle(fontSize: 17, color: S.muted)),
          if (parado)
            olho(privacidade.value)
          else
            ValueListenableBuilder<bool>(
              valueListenable: privacidade,
              builder: (_, o, __) => ToqueSimples(onTap: () => definirPrivacidade(!o), child: olho(o)),
            ),
        ]),
      ),
      const SizedBox(height: 4),
      SizedBox(
        height: altNumero,
        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _numero(d.valor, estiloNumerao(52), sempre: true)),
      ),
      const SizedBox(height: 8),
      ToqueSimples(
        onTap: ajustar,
        child: SizedBox(
          height: altLink,
          child: Row(children: [
            Flexible(child: Text(d.link, maxLines: 1, overflow: TextOverflow.ellipsis, style: apoio.copyWith(color: corLink))),
            const SizedBox(width: 4),
            IconeSite(Ico.dir, tam: 14, cor: corLink),
          ]),
        ),
      ),
    ]);

    // ---- visual clássico: o fim do mês numa frase e dois blocos
    Widget blocos() => Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (d.fim != null) ...[
              const SizedBox(height: 2),
              Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'Fim do mês: '),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    child: _numero(d.fim!, apoio.copyWith(color: S.ink, fontWeight: FontWeight.w600)),
                  ),
                ]),
                style: apoio,
              ),
            ],
            const SizedBox(height: 18),
            DoisValores(anima: conta && !parado, [
              (nome: 'Entrou', valor: d.entrou, ponto: S.pos, onTap: irEntradas),
              (nome: 'Saiu', valor: d.saiu, ponto: S.neg, onTap: irSaidas),
            ]),
          ]),
        );

    // ---- visuais com o corte: uma linha para cada número
    Widget linhas() {
      const risco = Sulco(antes: 8, depois: 8);
      Widget linha(String nome, double v, {Color? ponto, VoidCallback? onTap}) =>
          LinhaValor(nome, '', valorVivo: _numero(v, const TextStyle()), ponto: ponto, lado: 8, onTap: onTap);
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(height: entre(11, 21, f.beirada)),
          Opacity(opacity: 1 - f.beirada, child: risco),
          linha('Entrou', d.entrou, ponto: S.pos, onTap: irEntradas),
          risco,
          linha('Saiu', d.saiu, ponto: S.neg, onTap: irSaidas),
          if (d.fim != null) ...[risco, linha('Fim do mês', d.fim!)],
        ]),
      );
    }

    return Vidro(
      esp: esp,
      bisel: 8,
      padding: const EdgeInsets.all(12),
      child: Stack(children: [
        if (f.corte > 0)
          Positioned(
            left: 0,
            right: 0,
            top: (fimDoAlto + 15) * f.beirada,
            bottom: 0,
            child: Opacity(opacity: f.corte, child: Vidro(tipo: TipoVidro.poco, raio: 20, fundo: 5)),
          ),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(height: entre(8, 17, f.recuo)),
          Padding(padding: EdgeInsets.symmetric(horizontal: entre(8, 18, f.recuo)), child: alto),
          _Passagem(t: f.linhas, children: [_parte(1 - f.linhas, -14, blocos), _parte(f.linhas, 14, linhas)]),
        ]),
      ]),
    );
  }
}

/// Dois conteúdos no mesmo lugar. A altura vai da do primeiro ([t] = 0) à do
/// segundo ([t] = 1) sem cortar nenhum dos dois no caminho.
class _Passagem extends MultiChildRenderObjectWidget {
  final double t;
  const _Passagem({required this.t, required super.children});
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPassagem(t);
  @override
  void updateRenderObject(BuildContext context, _RenderPassagem ro) => ro.t = t;
}

class _LugarPassagem extends ContainerBoxParentData<RenderBox> {}

class _RenderPassagem extends RenderBox with ContainerRenderObjectMixin<RenderBox, _LugarPassagem>, RenderBoxContainerDefaultsMixin<RenderBox, _LugarPassagem> {
  double _t;
  _RenderPassagem(this._t);

  set t(double v) {
    if (v == _t) return;
    _t = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _LugarPassagem) child.parentData = _LugarPassagem();
  }

  @override
  void performLayout() {
    final a = firstChild!, b = lastChild!;
    final c = BoxConstraints(minWidth: constraints.maxWidth, maxWidth: constraints.maxWidth);
    a.layout(c, parentUsesSize: true);
    b.layout(c, parentUsesSize: true);
    size = constraints.constrain(Size(constraints.maxWidth, ui.lerpDouble(a.size.height, b.size.height, _t)!));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  // só o que está valendo atende ao toque
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => (_t < .5 ? firstChild! : lastChild!).hitTest(result, position: position);
}
