import 'package:flutter/material.dart';

import '../dados/analise.dart';
import '../dados/categorias.dart';
import '../dados/resumo.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/painel.dart';
import '../widgets/graficos.dart';
import 'analise_extras.dart';
import 'analise_site.dart';
import 'limites.dart';
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import '../widgets/site.dart';

Color get corEntrada => G.pos;
Color get corSaida => G.saida;
Color get corInvest => G.lavanda;
Color get corAnterior => S.muted;

/// Aba "Análise" do Extrato: gráficos que contam a história do mês.
class AnaliseExtrato extends StatefulWidget {
  final String ym;
  final ValueChanged<String> onMes;
  final ValueChanged<String> verCategoria;
  final VoidCallback? irLista, irLimites;
  final ValueChanged<String>? buscar;
  const AnaliseExtrato({super.key, required this.ym, required this.onMes, required this.verCategoria, this.irLista, this.irLimites, this.buscar});
  @override
  State<AnaliseExtrato> createState() => _AnaliseExtratoState();
}

class _AnaliseExtratoState extends State<AnaliseExtrato> {

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final r = ResumoMes.de(repo, widget.ym);
    final rit = ritmoDoMes(repo, widget.ym);
    final comp = comparativoCategorias(repo, widget.ym);
    final mesNome = mesesLongos[int.parse(widget.ym.substring(5)) - 1].toLowerCase();
    final hoje = hojeIso();
    final atual = ymDe(hoje) == widget.ym;
    final meses = [for (var i = 5; i >= 0; i--) i == 0 ? r : ResumoMes.de(repo, ymAdd(widget.ym, -i))];
    final hist12 = historicoMeses(repo, widget.ym, 12);
    final limites = widget.irLimites ?? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaLimites(ym: widget.ym)));
    // o principal fica à vista; o resto, a um toque em "Mais detalhes"
    final extras = <(String, Widget)>[
      ('Onde mais gastou', OndeMaisGastouSite(r: r, buscar: widget.buscar ?? (_) {})),
      ('Forma de pagamento', FormaPagamentoSite(r: r)),
      ('Destaques', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DestaquesMes(ym: widget.ym),
        _RitmoCard(rit: rit, mesNome: mesNome),
      ])),
      ('Fluxo', FluxoDinheiro(r: r)),
      ('Calendário', CalendarioCalor(ym: widget.ym)),
      ('Comparar', _Comparativo(comp: comp, verCategoria: widget.verCategoria, atual: atual)),
    ];
    final per = mesLongo(widget.ym);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SecaoSite('Para onde foi o dinheiro', per, primeira: true),
      DistribuicaoSite(r: r, meses: meses),
      const SizedBox(height: 18),
      GastosCategoriaSite(r: r, verCategoria: widget.verCategoria, ajustarLimites: limites),
      SecaoSite('Ao longo do tempo', 'Últimos 12 meses'),
      EntradasGastosSite(hist: hist12, limite: r.limiteTotal, ymAtual: widget.ym, onMes: widget.onMes),
      SecaoSite('Mais detalhes', per),
      ChipsAssunto(nomes: [for (final a in extras) a.$1], construir: (_, i) => extras[i].$2),
    ]);
  }
}

/// 2. Ritmo dos gastos no mês.
class _RitmoCard extends StatelessWidget {
  final Ritmo rit;
  final String mesNome;
  const _RitmoCard({required this.rit, required this.mesNome});
  @override
  Widget build(BuildContext context) {
    final temMedia = rit.media.isNotEmpty;
    final ant = mesesLongos[int.parse(ymAdd(rit.ym, -1).substring(5)) - 1].toLowerCase();
    final atual = rit.gastoAteHoje, med = rit.mediaMesmoDia;
    final projecao = rit.diaHoje > 0 && rit.diaHoje >= 3 ? atual / rit.diaHoje * rit.dias : null;
    String frase;
    if (rit.diaHoje > 0 && temMedia && med > 0) {
      final v = atual / med - 1;
      frase = v.abs() < .08 ? 'Você está no seu ritmo normal de gastos.' : 'Você está gastando ${(v.abs() * 100).round()}% ${v > 0 ? 'mais rápido' : 'mais devagar'} que a sua média.';
    } else {
      frase = 'Quanto já tinha saído até cada dia do mês.';
    }
    return Cartao(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Ritmo dos gastos', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -.2)),
        const SizedBox(height: 2),
        Text(frase, style: TextStyle(color: G.texto2, fontSize: 14.5, height: 1.4)),
        const SizedBox(height: 14),
        GraficoLinha(
          titulo: 'Ritmo dos gastos',
          series: [rit.atual, rit.anterior, if (temMedia) rit.media],
          cores: [corSaida, corAnterior, if (temMedia) G.lavanda],
          tracejada: [false, true, true],
          nomes: [mesNome, ant, if (temMedia) 'média'],
          pontosX: rit.dias,
          rotulosX: const ['1', '10', '20', 'fim'],
          rotuloToque: (i) => 'Dia ${i + 1}',
          formatoY: curto,
          linhaH: rit.limite > 0 ? rit.limite : null,
          nomeLinhaH: rit.limite > 0 ? 'limite' : null,
          altura: 240,
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 16, runSpacing: 7, children: [
          Legenda(corSaida, mesNome),
          Legenda(corAnterior, ant, tracejada: true),
          if (temMedia) Legenda(G.lavanda, 'sua média', tracejada: true),
          if (rit.limite > 0) Legenda(G.neg, 'limite', tracejada: true),
        ]),
        if (rit.diaHoje > 0)
          FaixaNumeros([
            ('Até hoje', brl(atual), corSaida),
            if (projecao != null) ('Previsão do mês', brl(projecao), rit.limite > 0 && projecao > rit.limite ? G.neg : null),
            if (rit.limite > 0) ('Limite', brl(rit.limite), null),
          ]),
      ]),
    );
  }
}

/// 4. Este mês × sua média, por categoria.
class _Comparativo extends StatelessWidget {
  final ({List<CompCategoria> itens, int ateDia, int nMeses}) comp;
  final ValueChanged<String> verCategoria;
  final bool atual;
  const _Comparativo({required this.comp, required this.verCategoria, required this.atual});
  @override
  Widget build(BuildContext context) {
    if (comp.nMeses == 0 || comp.itens.isEmpty) return const SizedBox.shrink();
    final itens = comp.itens.take(8).toList();
    final mx = itens.fold<double>(1, (a, c) => [a, c.atual, c.media].reduce((x, y) => x > y ? x : y));
    return Cartao(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Este mês × sua média', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -.2)),
        const SizedBox(height: 2),
        Text(
          atual ? 'Do dia 1 ao dia ${comp.ateDia}, comparado ao mesmo trecho ${comp.nMeses == 1 ? 'do mês anterior' : 'dos ${comp.nMeses} meses anteriores'}.' : 'Comparado ${comp.nMeses == 1 ? 'ao mês anterior' : 'à média dos ${comp.nMeses} meses anteriores'}.',
          style: TextStyle(color: G.apagado, fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: 10),
        for (final c in itens)
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => verCategoria(c.cat),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Icon(catGasto(c.cat).icone, size: 19, color: PastilhaVidro.tinta(catGasto(c.cat).cor)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(catGasto(c.cat).nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500))),
                  _Seta(c),
                ]),
                const SizedBox(height: 9),
                _BarraDupla(atual: c.atual / mx, media: c.media / mx, cor: catGasto(c.cat).cor),
                const SizedBox(height: 7),
                Text('${brl(c.atual)} agora · média ${brl(c.media)}', style: TextStyle(color: G.apagado, fontSize: 13.5)),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _Seta extends StatelessWidget {
  final CompCategoria c;
  const _Seta(this.c);
  @override
  Widget build(BuildContext context) {
    final v = c.var_;
    if (v == null) return const SeloVidro('novo');
    final sobe = v > .03, desce = v < -.03;
    return SeloVidro(
      '${(v.abs() * 100).round()}%',
      cor: sobe ? corSaida : (desce ? G.pos : null),
      icone: sobe ? Icons.arrow_upward_rounded : (desce ? Icons.arrow_downward_rounded : Icons.remove_rounded),
    );
  }
}

/// Este mês em gel; a média, num fio embaixo.
class _BarraDupla extends StatelessWidget {
  final double atual, media;
  final Color cor;
  const _BarraDupla({required this.atual, required this.media, required this.cor});
  @override
  Widget build(BuildContext context) => Column(children: [
        TuboVidro(atual, cor: cor, altura: 11),
        const SizedBox(height: 5),
        TuboVidro(media, cor: corAnterior, altura: 6),
      ]);
}
