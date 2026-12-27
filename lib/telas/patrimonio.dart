import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/modelos.dart';
import '../dados/patrimonio.dart';
import '../dados/planejar.dart' show diasEntre;
import '../dados/invest_pat.dart';
import 'analise_inv.dart';
import '../dados/categorias.dart';
import '../dados/repo.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/site.dart';
import '../widgets/minimal.dart';
import '../widgets/movimento.dart';
import '../widgets/largo.dart';
import '../widgets/painel.dart';
import 'patrimonio_site.dart';
import 'lancar_valores.dart';
import 'marcos.dart';
import '../widgets/formulario.dart';
import '../widgets/graficos.dart';
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';

class TelaPatrimonio extends StatefulWidget {
  final int subInicial;
  const TelaPatrimonio({super.key, this.subInicial = 0});
  @override
  State<TelaPatrimonio> createState() => _TelaPatrimonioState();
}

class _TelaPatrimonioState extends State<TelaPatrimonio> {
  @override
  void initState() {
    super.initState();
    // atalhos antigos (URL/menu): 1 lançar, 3/4 desempenho e relatório, 5 histórico
    final s = widget.subInicial;
    if (s == 0 || s == 2) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switch (s) {
        case 1:
          abrirLancarValores(context);
        case 3:
          abrirRelatorioInvest(context);
        case 4:
          abrirDesempenhoInvest(context);
        case 5:
          abrirHistoricoInvest(context);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final c = calcularCarteira(repo);
    final largo = telaLarga(context);
    final corpo = c.vazia ? const _Comeco() : _Principal(c: c);
    if (!largo) return corpo; // o título e o menu ficam no cabeçalho da aba
    return Column(children: [
      Centralizar(
        max: 760,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 16, 20, 4),
          child: Row(children: [
            Expanded(child: Text('Investimentos', maxLines: 1, style: TextStyle(fontSize: 23, fontWeight: FontWeight.w600, letterSpacing: -.3, color: S.ink))),
            const MenuInvest(),
          ]),
        ),
      ),
      Expanded(child: Centralizar(max: 760, child: corpo)),
    ]);
  }
}

/// Menu discreto (⋮) com os detalhes que não precisam ficar na tela.
class MenuInvest extends StatelessWidget {
  final double tam;
  const MenuInvest({super.key, this.tam = 46});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final tem = repo.doTipo('lanc').isNotEmpty, temInvestidos = repo.investidos.isNotEmpty;
    PopupMenuItem<int> item(int v, IconData ic, String t, String sub) => PopupMenuItem<int>(
          value: v,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            Icon(ic, size: 21, color: S.accent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(t, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: S.ink)),
                Text(sub, style: TextStyle(fontSize: 13, color: S.muted, height: 1.3)),
              ]),
            ),
          ]),
        );
    return PopupMenuButton<int>(
      tooltip: 'Mais opções',
      borderRadius: BorderRadius.circular(23),
      constraints: const BoxConstraints(minWidth: 270, maxWidth: 320),
      position: PopupMenuPosition.under,
      offset: const Offset(0, 8),
      onSelected: (v) => switch (v) {
        0 => abrirDesempenhoInvest(context),
        1 => abrirHistoricoInvest(context),
        2 => abrirRelatorioInvest(context),
        3 => abrirConferenciaAportes(context),
        _ => abrirFolha(context, const FormAtivo()),
      },
      itemBuilder: (_) => [
        if (tem) ...[
          item(0, Icons.insights_rounded, 'Desempenho', 'Comparação com o CDI e renda passiva'),
          item(1, Icons.swap_vert_rounded, 'Aportes e resgates', 'Tudo que você colocou e tirou'),
          item(2, Icons.calendar_month_rounded, 'Relatório e projeção', 'Mês a mês e quanto pode chegar'),
        ],
        if (tem && temInvestidos) item(3, Icons.rule_rounded, 'Conferir aportes', 'O que saiu da conta x o que foi lançado'),
        if (tem) const PopupMenuDivider(),
        item(4, Icons.add_rounded, 'Novo investimento', 'CDB, Tesouro, caixinha...'),
      ],
      child: BotaoRedondo(iconData: Icons.more_horiz_rounded, tam: tam),
    );
  }
}

Future<void> _abrirPagina(BuildContext context, String titulo, Widget Function(Carteira c) corpo) => Navigator.of(context).push(MaterialPageRoute(
      builder: (ctx) => Scaffold(
        backgroundColor: S.fundoTela,
        appBar: BarraTopo(titulo: titulo),
        body: ComNevoa(child: Builder(builder: (ctx) {
          final c = calcularCarteira(RepoScope.of(ctx));
          final b = corpo(c);
          return telaLarga(ctx) ? Centralizar(max: 900, child: b) : b;
        })),
      ),
    ));

Future<void> abrirDesempenhoInvest(BuildContext context) => _abrirPagina(context, 'Desempenho', (c) => AnaliseInvest(c: c));
Future<void> abrirHistoricoInvest(BuildContext context) => _abrirPagina(context, 'Aportes e resgates', (c) => _MovsTodas(c: c));
Future<void> abrirRelatorioInvest(BuildContext context) => _abrirPagina(context, 'Relatório e projeção', (c) => _Relatorios(c: c));
Future<void> abrirConferenciaAportes(BuildContext context) => abrirFolha(context, _FolhaConferencia(c: calcularCarteira(RepoScope.ler(context))));
Future<void> abrirInvestidosSemAtivo(BuildContext context) => abrirFolha(context, const _FolhaSemAtivo());

/// Tela principal: o valor de hoje, o botão de lançar, a lista e a evolução.
class _Principal extends StatelessWidget {
  final Carteira c;
  const _Principal({required this.c});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final ult = c.ultimo!;
    final h = hojeIso();
    final quando = ult.data == h ? 'hoje' : (ult.data == addDias(h, -1) ? 'ontem' : 'em ${dataCurta(ult.data)}');
    final dias = diasEntre(ult.data, h) - 1;
    final posicoes = c.posicoes.where((p) => p.valor > 0.005).toList()..sort((a, b) => b.valor.compareTo(a.valor));
    final zerados = c.posicoes.where((p) => p.valor <= 0.005).toList();
    final ocultos = repo.doTipo('ativo').where((d) => d['oculto'] == true).map(Ativo.new).toList();
    final amostra = amostrarDias(c.dias, 90);
    final cAplic = coresComparacao(1).first;
    final pctTotal = c.investido > 0 ? c.rendeu / c.investido : null;

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 110), children: emSequencia([
      // ---- quanto vale hoje (número grande) e o botão de lançar
      Vidro(
        esp: 5.5,
        bisel: 8,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Valor dos seus investimentos', style: TextStyle(fontSize: 17, color: S.muted)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(brl(c.total), style: TextStyle(fontSize: 50, fontWeight: FontWeight.w600, letterSpacing: -1.5, color: S.ink, height: 1.1, shadows: S.escuro ? const [Shadow(color: Color(0x80000000), offset: Offset(0, 5), blurRadius: 12)] : null)),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: c.rendeu >= 0 ? 'Rendeu ' : 'Perdeu '),
              TextSpan(text: '${brl(c.rendeu, sinal: true)}${pctTotal != null ? ' (${pct(pctTotal, sinal: true)})' : ''}', style: TextStyle(fontWeight: FontWeight.w600, color: c.rendeu >= 0 ? S.pos : S.neg)),
              TextSpan(text: ' sobre os ${brl(c.investido)} que você aplicou.'),
            ]),
            style: TextStyle(fontSize: 16, color: S.muted, height: 1.4),
          ),
          const SizedBox(height: 4),
          Text(
            dias > 7 ? 'Último lançamento $quando, há $dias dias.' : 'Último lançamento $quando.',
            style: TextStyle(fontSize: 15, color: dias > 7 ? S.second : S.muted, fontWeight: dias > 7 ? FontWeight.w600 : FontWeight.w400),
          ),
          const SizedBox(height: 18),
          BotaoPilula('Lançar valores', icone: Ico.mais, onTap: () {
            HapticFeedback.selectionClick();
            abrirLancarValores(context);
          }),
        ]),
      ),
      const SizedBox(height: 18),
      // ---- próximo marco (e a comemoração quando passa de um)
      CartaoMarcos(c: c),
      const SizedBox(height: 26),
      // ---- lista
      const RotuloSecao('Seus investimentos'),
      CartaoSite(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [
          for (var i = 0; i < posicoes.length; i++) _LinhaInvest(p: posicoes[i], primeira: i == 0),
          for (var i = 0; i < zerados.length; i++) _LinhaInvest(p: zerados[i], primeira: posicoes.isEmpty && i == 0),
        ]),
      ),
      if (ocultos.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 16, left: 4),
          child: Wrap(spacing: 8, runSpacing: 9, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('Ocultos, fora dos totais:', style: TextStyle(fontSize: 14, color: S.muted)),
            for (final a in ocultos) BotaoSm('Mostrar ${a.nome}', seta: false, onTap: () => repo.salvar({...a.d, 'oculto': false})),
          ]),
        ),
      // ---- evolução
      if (amostra.length >= 2) ...[
        const SizedBox(height: 26),
        const RotuloSecao('Evolução'),
        CartaoSite(
          padding: const EdgeInsets.fromLTRB(14, 18, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            GraficoLinha(
              series: [amostra.map((d) => d.total).toList(), amostra.map((d) => d.investido).toList()],
              cores: [S.accent, cAplic],
              tracejada: const [false, true],
              formatoY: curto,
              altura: 190,
              rotulosX: [dataCurta(amostra.first.data), dataCurta(amostra[amostra.length ~/ 2].data), dataCurta(amostra.last.data)],
              nomes: const ['Valor', 'Aplicado'],
              rotuloToque: (i) => dataBr(amostra[i.clamp(0, amostra.length - 1).toInt()].data),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 16, runSpacing: 6, children: [
              _Legenda(S.accent, 'Quanto você tem'),
              _Legenda(cAplic, 'Quanto aplicou'),
            ]),
          ]),
        ),
      ],
    ]));
  }
}

/// Um investimento: nome e quanto rendeu à esquerda, valor à direita.
class _LinhaInvest extends StatelessWidget {
  final PosAtivo p;
  final bool primeira;
  const _LinhaInvest({required this.p, required this.primeira});
  @override
  Widget build(BuildContext context) {
    final rendeu = p.valor - p.investido;
    return Column(children: [
      if (!primeira) const Sulco(antes: 56),
      InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaAtivo(id: p.a.id))),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(children: [
            PastilhaVidro(cor: p.cor, tam: 42, child: Icon(iconeClasse(p.a.classe), size: 21, color: PastilhaVidro.tinta(p.cor))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.a.nome, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500, color: S.ink, height: 1.3)),
                const SizedBox(height: 2),
                Text(
                  p.valor <= 0.005 ? 'Sem saldo' : (p.investido > 0 ? '${rendeu >= 0 ? 'Rendeu' : 'Perdeu'} ${pct(p.rent.abs(), casas: 1)}' : 'Primeiro lançamento'),
                  style: TextStyle(fontSize: 14, height: 1.35, color: S.muted),
                ),
              ]),
            ),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(brl(p.valor), style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: S.ink, height: 1.3)),
              if (p.valor > 0.005 && p.investido > 0) ...[
                const SizedBox(height: 2),
                Text(brl(rendeu, sinal: true), style: TextStyle(fontSize: 14, height: 1.35, fontWeight: FontWeight.w500, color: rendeu >= 0 ? S.pos : S.neg)),
              ],
            ]),
          ]),
        ),
      ),
    ]);
  }
}

/// Ícone do tipo de investimento.
IconData iconeClasse(String classe) => switch (classe) {
      'Tesouro Direto' => Icons.account_balance_rounded,
      'Ações' => Icons.show_chart_rounded,
      'Fundos Imobiliários' => Icons.apartment_rounded,
      'Fundos de Investimento' => Icons.pie_chart_rounded,
      'Previdência' => Icons.elderly_rounded,
      'Criptomoedas' => Icons.currency_bitcoin_rounded,
      'Exterior' => Icons.public_rounded,
      'Poupança' => Icons.savings_rounded,
      'Outros' => Icons.category_rounded,
      _ => Icons.lock_rounded,
    };

/// Ainda sem investimentos: o primeiro passo.
class _Comeco extends StatelessWidget {
  const _Comeco();
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
        Cartao(
          destaque: true,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Comece pelos seus investimentos', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -.2, height: 1.3)),
            const SizedBox(height: 8),
            Text('Cadastre cada aplicação (CDB, Tesouro, caixinha…) e lance o saldo de cada uma de tempos em tempos. O app separa o que você aplicou do que rendeu.', style: TextStyle(fontSize: 15, color: G.texto2, height: 1.45)),
            const SizedBox(height: 20),
            BotaoPilula('Cadastrar o primeiro', icone: Ico.mais, onTap: () => abrirFolha(context, const FormAtivo())),
            const SizedBox(height: 12),
            BotaoPilula('Importar backup', icone: Ico.importar, primario: false, onTap: () => Navigator.of(context).pushNamed('/ajustes')),
          ]),
        ),
      ]);
}

// =====================================================================
// Histórico: tudo que você colocou e tirou, de todos os investimentos
// =====================================================================

class _MovsTodas extends StatelessWidget {
  final Carteira c;
  const _MovsTodas({required this.c});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final todos = repo.doTipo('lanc').map(Lancamento.new).toList();
    final itens = <({MovHist h, PosAtivo p})>[];
    for (final p in c.posicoes) {
      final ids = p.filhos == null ? {p.a.id} : {for (final f in p.filhos!) f.a.id};
      for (final h in historicoMovs(todos.where((l) => ids.contains(l.ativo)).toList(), grupo: p.filhos != null)) {
        itens.add((h: h, p: p));
      }
    }
    itens.sort((a, b) => b.h.data.compareTo(a.h.data));
    if (itens.isEmpty) {
      return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 44), children: [
        CartaoSite(child: Text('Quando você lançar valores, cada vez que colocar ou tirar dinheiro aparece aqui.', style: TextStyle(fontSize: 15, color: S.ink2, height: 1.45))),
      ]);
    }
    final colocou = itens.where((x) => !x.h.m.tirou).fold<double>(0, (t, x) => t + x.h.m.valor);
    final tirou = itens.where((x) => x.h.m.tirou).fold<double>(0, (t, x) => t + x.h.m.valor);
    final porMes = <String, List<({MovHist h, PosAtivo p})>>{};
    for (final x in itens) {
      (porMes[x.h.data.substring(0, 7)] ??= []).add(x);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 44), children: [
      _DoisTotais(colocou: colocou, tirou: tirou),
      const SizedBox(height: 12),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('Inclui o valor inicial de cada investimento.', style: TextStyle(fontSize: 14, color: S.muted))),
      for (final e in porMes.entries) ...[
        const SizedBox(height: 22),
        Builder(builder: (_) {
          final liq = e.value.fold<double>(0, (t, x) => t + x.h.m.comSinal);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(children: [
              Expanded(child: Text(mesLongo(e.key), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: S.ink))),
              Text('líquido ', style: TextStyle(fontSize: 14, color: S.muted)),
              Text(brl(liq, sinal: true), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: liq >= 0 ? S.pos : S.neg)),
            ]),
          );
        }),
        const SizedBox(height: 11),
        CartaoSite(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            for (var k = 0; k < e.value.length; k++) ...[
              if (k > 0) const Sulco(antes: 54),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaAtivo(id: e.value[k].p.a.id))),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Row(children: [
                    PastilhaVidro(cor: e.value[k].p.cor, tam: 40, child: Icon(iconeClasse(e.value[k].p.a.classe), size: 20, color: PastilhaVidro.tinta(e.value[k].p.cor))),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.value[k].p.a.nome, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: S.ink, height: 1.3)),
                        Builder(builder: (_) {
                          final m = e.value[k].h.m;
                          final t = e.value[k].h.inicial ? 'Valor inicial' : (m.liquido ? 'Líquido do dia' : (m.nome.isNotEmpty ? m.nome : (m.tirou ? 'Tirou' : 'Colocou')));
                          return Text('${dataCurta(e.value[k].h.data)} · $t', style: TextStyle(fontSize: 13.5, color: S.muted, height: 1.35));
                        }),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    Text(brl(e.value[k].h.m.comSinal, sinal: true), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: e.value[k].h.m.tirou ? S.neg : S.pos)),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ],
    ]);
  }
}

/// "Você já colocou" e "Você já tirou", lado a lado.
class _DoisTotais extends StatelessWidget {
  final double colocou, tirou;
  const _DoisTotais({required this.colocou, required this.tirou});
  @override
  Widget build(BuildContext context) => Vidro(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Expanded(child: BlocoValor(rotulo: 'Já colocou', ponto: S.pos, valor: Text(brl(colocou)))),
          const SizedBox(width: 10),
          Expanded(child: BlocoValor(rotulo: 'Já tirou', ponto: S.neg, valor: Text(brl(tirou)))),
        ]),
      );
}

class _Legenda extends StatelessWidget {
  final Color cor;
  final String t;
  const _Legenda(this.cor, this.t);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        PontoLuz(cor, tam: 10),
        const SizedBox(width: 7),
        Flexible(child: Text(t, style: TextStyle(color: G.apagado, fontSize: 14))),
      ]);
}

class _Mini extends StatelessWidget {
  final String t, v;
  final Color cor;
  const _Mini(this.t, this.v, this.cor);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Legenda(cor, t),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18, color: cor == G.pos ? G.pos : G.texto))),
      ]);
}

/// Tela de um ativo: saldo, gráfico da evolução e histórico agrupado por mês.
/// Histórico de movimentações de um investimento: quanto você já colocou e
/// tirou, e cada operação com data e nome.
class _Movimentacoes extends StatefulWidget {
  final List<MovHist> hist;
  final Map<String, String>? nomes;
  const _Movimentacoes({required this.hist, this.nomes});
  @override
  State<_Movimentacoes> createState() => _MovimentacoesState();
}

class _MovimentacoesState extends State<_Movimentacoes> {
  int mostrar = 6;
  @override
  Widget build(BuildContext context) {
    final h = widget.hist;
    if (h.isEmpty) return const SizedBox.shrink();
    final colocou = h.where((x) => !x.m.tirou).fold<double>(0, (t, x) => t + x.m.valor);
    final tirou = h.where((x) => x.m.tirou).fold<double>(0, (t, x) => t + x.m.valor);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TituloSecao('Movimentações · ${h.length}'),
      _DoisTotais(colocou: colocou, tirou: tirou),
      const SizedBox(height: 16),
      CaixaLista([
        for (final x in h.take(mostrar))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(children: [
              PastilhaVidro(cor: x.m.tirou ? G.neg : G.pos, tam: 38, child: Icon(x.m.tirou ? Icons.south_rounded : Icons.north_rounded, size: 19, color: PastilhaVidro.tinta(x.m.tirou ? G.neg : G.pos))),
              const SizedBox(width: 13),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x.inicial ? 'Valor inicial' : (x.m.tirou ? 'Tirou' : 'Colocou'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, height: 1.3)),
                  Text(
                    [
                      dataBr(x.data),
                      if (!x.inicial && x.m.liquido) 'líquido do dia' else if (!x.inicial && x.m.nome.isNotEmpty) x.m.nome,
                      if (widget.nomes != null && x.ativo.isNotEmpty && x.inicial) widget.nomes![x.ativo] ?? '',
                    ].where((t) => t.isNotEmpty).join(' · '),
                    style: TextStyle(fontSize: 13.5, color: G.apagado, height: 1.35),
                  ),
                ]),
              ),
              const SizedBox(width: 10),
              Text(brl(x.m.valor), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: G.texto)),
            ]),
          ),
      ]),
      if (h.length > mostrar) Padding(padding: const EdgeInsets.only(top: 14), child: Center(child: BotaoSm('Ver mais ${h.length - mostrar}', seta: false, onTap: () => setState(() => mostrar += 20)))),
    ]);
  }
}

class TelaAtivo extends StatefulWidget {
  final String id;
  const TelaAtivo({super.key, required this.id});
  @override
  State<TelaAtivo> createState() => _TelaAtivoState();
}

class _PontoAtivo {
  final String data;
  final double saldo, aplicado;
  const _PontoAtivo(this.data, this.saldo, this.aplicado);
}

class _TelaAtivoState extends State<TelaAtivo> {
  String periodo = '6m';
  int vista = 0; // 0 = saldo, 1 = rendimento por mês
  int mostrar = 40; // linhas do histórico
  int? mesSel;

  static const _opcoes = [('1m', '1 mês'), ('3m', '3 meses'), ('6m', '6 meses'), ('12m', '12 meses'), ('tudo', 'Tudo')];

  String _inicio(String hoje) {
    final meses = switch (periodo) { '1m' => 1, '3m' => 3, '6m' => 6, '12m' => 12, _ => 0 };
    if (meses == 0) return '0000-00-00';
    final d = DateTime.parse(hoje);
    final ini = DateTime(d.year, d.month - meses, d.day);
    return '${ini.year.toString().padLeft(4, '0')}-${ini.month.toString().padLeft(2, '0')}-${ini.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final d = repo.porId(widget.id);
    if (d == null) return const Scaffold(body: Center(child: Text('Ativo excluído.')));
    final a = Ativo(d);
    final c = calcularCarteira(repo);
    final filhos = c.ativos.where((x) => x.pai == widget.id).map((x) => x.id).toSet();
    final ids = filhos.isEmpty ? {widget.id} : filhos;
    final nomes = {for (final x in c.ativos) x.id: x.nome};
    final lancs = repo.doTipo('lanc').map(Lancamento.new).where((l) => ids.contains(l.ativo)).toList()..sort((x, y) => x.data.compareTo(y.data));

    // variação de cada lançamento em relação ao anterior do mesmo ativo (sem o aporte)
    final variacao = <String, double?>{};
    final ultimoDe = <String, Lancamento>{};
    for (final l in lancs) {
      final ant = ultimoDe[l.ativo];
      variacao[l.id] = ant == null ? null : l.saldo - ant.saldo - l.aporte;
      ultimoDe[l.ativo] = l;
    }

    // série diária do ativo (soma dos filhos, se for um grupo)
    final serie = <_PontoAtivo>[];
    for (final dia in c.dias) {
      final s = ids.fold<double>(0, (t, i) => t + (dia.porAtivo[i] ?? 0));
      final ap = ids.fold<double>(0, (t, i) => t + (dia.investidoPorAtivo[i] ?? 0));
      if (serie.isEmpty && s == 0 && ap == 0) continue;
      serie.add(_PontoAtivo(dia.data, s, ap));
    }

    return Scaffold(
      appBar: BarraTopo(titulo: a.nome, acoes: [BotaoRedondo(iconData: Icons.edit_outlined, tam: 44, tooltip: 'Editar', onTap: () => abrirFolha(context, FormAtivo(doc: d)))]),
      body: lancs.isEmpty
          ? Center(child: Vazio(icone: Icons.show_chart_rounded, titulo: 'Nenhum saldo lançado', texto: 'Lance o saldo deste ativo para ver a evolução aqui.'))
          : ComNevoa(child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 44), children: [
              _resumo(serie),
              const SizedBox(height: 18),
              if (serie.length >= 2) ...[_grafico(serie), const SizedBox(height: 22)],
              _Movimentacoes(hist: historicoMovs(lancs, grupo: filhos.isNotEmpty), nomes: filhos.isEmpty ? null : nomes),
              const SizedBox(height: 24),
              ..._historico(context, repo, lancs.reversed.toList(), variacao, filhos.isEmpty ? null : nomes),
            ])),
    );
  }

  // --- saldo de hoje e o que rendeu desde o começo
  Widget _resumo(List<_PontoAtivo> serie) {
    final ult = serie.isEmpty ? null : serie.last;
    final saldo = ult?.saldo ?? 0, aplicado = ult?.aplicado ?? 0;
    final rendeu = saldo - aplicado;
    return Cartao(
      destaque: true,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Saldo', style: TextStyle(color: G.apagado, fontSize: 16)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: ValorBrl(saldo, estilo: TextStyle(fontSize: 44, fontWeight: FontWeight.w600, letterSpacing: -1.3, height: 1.12, color: G.texto)),
        ),
        if (ult != null) Text('em ${dataBr(ult.data)}', style: TextStyle(color: G.apagado, fontSize: 15)),
        FaixaNumeros([
          ('Você aplicou', brl(aplicado), null),
          ('Rendeu', brl(rendeu, sinal: true), rendeu >= 0 ? G.pos : G.neg),
          ('Em %', aplicado > 0 ? pct(rendeu / aplicado, sinal: true) : '—', rendeu >= 0 ? G.pos : G.neg),
        ]),
      ]),
    );
  }

  // --- gráfico: saldo × aplicado, ou rendimento de cada mês
  Widget _grafico(List<_PontoAtivo> tudo) {
    final hoje = tudo.last.data;
    final ini = _inicio(hoje);
    var pts = tudo.where((p) => p.data.compareTo(ini) >= 0).toList();
    // começa no último ponto antes do período, para a linha não "pular"
    final antes = tudo.lastIndexWhere((p) => p.data.compareTo(ini) < 0);
    if (antes >= 0) pts = [tudo[antes], ...pts];
    if (pts.length < 2) pts = tudo.length >= 2 ? tudo.sublist(tudo.length - 2) : tudo;
    final amostra = amostrarDias([for (final p in pts) LinhaDia(p.data, p.saldo, 0, p.aplicado, 0, 0, 0, const {}, const {})], 90);

    // rendimento por mês = variação do saldo − o que foi aplicado no mês
    final meses = <String>[], ganhos = <double>[];
    _PontoAtivo? fimAnt;
    String? ymAtual;
    _PontoAtivo? fimAtual;
    void fechar() {
      if (ymAtual != null && fimAtual != null && fimAnt != null) {
        meses.add(ymAtual!);
        ganhos.add((fimAtual!.saldo - fimAnt!.saldo) - (fimAtual!.aplicado - fimAnt!.aplicado));
      }
    }
    for (final p in tudo) {
      final ym = p.data.substring(0, 7);
      if (ym != ymAtual) {
        fechar();
        if (fimAtual != null) fimAnt = fimAtual;
        ymAtual = ym;
      }
      fimAtual = p;
    }
    fechar();
    final nMeses = switch (periodo) { '1m' => 3, '3m' => 3, '6m' => 6, '12m' => 12, _ => meses.length };
    final ms = meses.length > nMeses ? meses.sublist(meses.length - nMeses) : meses;
    final gs = ganhos.length > nMeses ? ganhos.sublist(ganhos.length - nMeses) : ganhos;

    final p0 = pts.first, p1 = pts.last;
    final aportes = p1.aplicado - p0.aplicado;
    final rendeuPer = (p1.saldo - p0.saldo) - aportes;
    final sel = mesSel != null && mesSel! < ms.length ? mesSel : null;

    return Cartao(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Text('Evolução', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -.2))),
          BotaoPeriodo(valor: periodo, opcoes: _opcoes, onMudar: (v) => setState(() {
                periodo = v;
                mesSel = null;
              })),
        ]),
        const SizedBox(height: 14),
        Segmentos(nomes: const ['Saldo', 'Mês a mês'], sel: vista, onSel: (i) => setState(() => vista = i)),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: vista == 0
              ? Column(key: const ValueKey('saldo'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  GraficoLinha(
                    titulo: 'Evolução do saldo',
                    series: [amostra.map((d) => d.total).toList(), amostra.map((d) => d.investido).toList()],
                    cores: [S.accent, coresComparacao(1).first],
                    tracejada: const [false, true],
                    formatoY: curto,
                    rotulosX: [dataCurta(amostra.first.data), dataCurta(amostra[amostra.length ~/ 2].data), dataCurta(amostra.last.data)],
                    nomes: const ['Saldo', 'Aplicado'],
                    rotuloToque: (i) => dataBr(amostra[i.clamp(0, amostra.length - 1).toInt()].data),
                  ),
                  const SizedBox(height: 8),
                  Wrap(spacing: 16, runSpacing: 6, children: [Legenda(S.accent, 'Saldo'), Legenda(coresComparacao(1).first, 'Quanto você aplicou')]),
                ])
              : ms.isEmpty
                  ? Padding(
                      key: const ValueKey('vazio'),
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text('Precisa de pelo menos 2 meses de lançamentos.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: G.apagado)),
                    )
                  : GraficoBarras(
                      key: const ValueKey('mes'),
                      titulo: 'Rendimento por mês',
                      rotulos: [for (final m in ms) mesesAbr[int.parse(m.substring(5)) - 1]],
                      valores: [for (final g in gs) [g]],
                      cores: [G.pos],
                      nomes: const ['Rendeu'],
                      formatoY: curto,
                      selecionado: sel,
                      onToque: (i) => setState(() => mesSel = mesSel == i ? null : i),
                    ),
        ),
        FaixaNumeros(vista == 1 && sel != null
            ? [
                ('Rendeu em ${mesesAbr[int.parse(ms[sel].substring(5)) - 1]}', brl(gs[sel], sinal: true), gs[sel] >= 0 ? G.pos : G.neg),
                ('Média por mês', brl(gs.fold<double>(0, (a, b) => a + b) / gs.length), null),
              ]
            : [
                ('Rendeu', brl(rendeuPer, sinal: true), rendeuPer >= 0 ? G.pos : G.neg),
                ('Aportes', brl(aportes, sinal: true), null),
                if (vista == 1 && gs.isNotEmpty)
                  ('Média por mês', brl(gs.fold<double>(0, (a, b) => a + b) / gs.length), null)
                else
                  // rendimento sem contar o dinheiro novo
                  ('Rentabilidade', p0.saldo > 0 ? pct(rendeuPer / p0.saldo, sinal: true) : '—', rendeuPer >= 0 ? G.pos : G.neg),
              ]),
      ]),
    );
  }

  // --- histórico agrupado por mês; tocar numa linha mostra os detalhes
  List<Widget> _historico(BuildContext context, Repo repo, List<Lancamento> lancs, Map<String, double?> variacao, Map<String, String>? nomes) {
    final vis = lancs.take(mostrar).toList();
    final porMes = <String, List<Lancamento>>{};
    for (final l in vis) {
      porMes.putIfAbsent(l.data.substring(0, 7), () => []).add(l);
    }
    final out = <Widget>[TituloSecao('Histórico · ${lancs.length} lançamento${lancs.length == 1 ? '' : 's'}')];
    for (final e in porMes.entries) {
      final ganhoMes = lancs.where((l) => l.data.startsWith(e.key)).fold<double>(0, (t, l) => t + (variacao[l.id] ?? 0));
      out.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
        child: Row(children: [
          Expanded(child: Text(mesLongo(e.key), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
          Text('${ganhoMes >= 0 ? 'rendeu' : 'variou'} ${brl(ganhoMes, sinal: true)}', style: TextStyle(color: ganhoMes >= 0 ? G.pos : G.neg, fontSize: 14, fontWeight: FontWeight.w500)),
        ]),
      ));
      out.add(CaixaLista([
        for (final l in e.value)
          InkWell(
            onTap: () => _detalhe(context, repo, l, variacao[l.id], nomes?[l.ativo]),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(children: [
                SizedBox(
                  width: 46,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.data.substring(8, 10), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18, height: 1.15)),
                    Text(_semana(l.data), style: TextStyle(color: G.apagado, fontSize: 13)),
                  ]),
                ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(brl(l.saldo), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                    if (nomes != null || l.aporte != 0)
                      Text(
                        [
                          if (nomes != null) nomes[l.ativo] ?? '',
                          if (l.aporte != 0)
                            (l.movsSalvas?.length ?? 1) > 1 ? '${l.movsSalvas!.length} movimentações, líquido ${brl(l.aporte, sinal: true)}' : '${l.aporte > 0 ? 'colocou' : 'tirou'} ${brl(l.aporte.abs())}',
                        ].where((s) => s.isNotEmpty).join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: l.aporte > 0 ? G.lavanda : G.apagado, fontSize: 13.5, height: 1.35),
                      ),
                  ]),
                ),
                Builder(builder: (_) {
                  final v = variacao[l.id];
                  if (v == null) return Text('início', style: TextStyle(color: G.apagado, fontSize: 14));
                  return Text(brl(v, sinal: true), style: TextStyle(color: v >= 0 ? G.pos : G.neg, fontWeight: FontWeight.w500, fontSize: 15));
                }),
              ]),
            ),
          ),
      ]));
      out.add(const SizedBox(height: 16));
    }
    if (lancs.length > mostrar) {
      out.add(Center(child: BotaoSm('Mostrar mais ${lancs.length - mostrar}', seta: false, onTap: () => setState(() => mostrar += 60))));
    }
    return out;
  }

  static String _semana(String iso) => const ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'][DateTime.parse(iso).weekday - 1];

  void _detalhe(BuildContext context, Repo repo, Lancamento l, double? v, String? nomeFilho) {
    abrirFolha(
      context,
      CorpoFolha([
        TituloFolha(dataBr(l.data)),
        if (nomeFilho != null) Text(nomeFilho, style: TextStyle(fontSize: 15, color: G.texto2)),
        FaixaNumeros([
          ('Saldo', brl(l.saldo), null),
          ('Rendeu no dia', v == null ? '—' : brl(v, sinal: true), v == null ? null : (v >= 0 ? G.pos : G.neg)),
          ('Colocou/tirou', l.aporte == 0 ? '—' : brl(l.aporte, sinal: true), null),
        ]),
        if (l.movs.isNotEmpty) ...[
          const Rotulo('Movimentações do dia'),
          for (final m in l.movs)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(children: [
                Icon(m.tirou ? Icons.remove_circle_outline_rounded : Icons.add_circle_outline_rounded, size: 20, color: m.tirou ? G.neg : G.pos),
                const SizedBox(width: 8),
                Expanded(child: Text(m.liquido ? 'Líquido do dia' : (m.nome.isEmpty ? (m.tirou ? 'Tirou' : 'Colocou') : m.nome), style: TextStyle(fontSize: 15, color: G.texto2))),
                Text(brl(m.comSinal, sinal: true), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ]),
            ),
        ],
        const SizedBox(height: 20),
        OutlinedButton.icon(
          clipBehavior: Clip.none,
          onPressed: () async {
            final nav = Navigator.of(context);
            if (await confirmar(context, 'Excluir lançamento?', 'Saldo de ${brl(l.saldo)} em ${dataBr(l.data)}.')) {
              await repo.apagar(l.id);
              nav.pop();
            }
          },
          style: OutlinedButton.styleFrom(foregroundColor: G.neg),
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('Excluir lançamento'),
        ),
      ]),
    );
  }
}

class FormAtivo extends StatefulWidget {
  final Doc? doc;
  const FormAtivo({super.key, this.doc});
  @override
  State<FormAtivo> createState() => _FormAtivoState();
}

class _FormAtivoState extends State<FormAtivo> {
  late final Ativo? base = widget.doc == null ? null : Ativo(widget.doc!);
  late final nomeC = TextEditingController(text: base?.nome ?? '');
  late final instC = TextEditingController(text: base?.inst ?? '');
  late String classe = classesAtivo.contains(base?.classe) ? base!.classe : 'Renda Fixa';
  late int cor = base?.d['cor'] is num ? (base!.d['cor'] as num).toInt() % 8 : (base == null ? 0 : -1);

  @override
  void dispose() {
    nomeC.dispose();
    instC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CorpoFolha([
      TituloFolha(base != null ? 'Editar ativo' : 'Novo ativo', onExcluir: base != null ? _excluir : null),
      const SizedBox(height: 12),
      TextField(controller: nomeC, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Nome', hintText: 'Ex.: CDB Inter, Caixinha Nubank')),
      const SizedBox(height: 12),
      TextField(controller: instC, decoration: const InputDecoration(labelText: 'Banco ou corretora (opcional)')),
      const Rotulo('Tipo'),
      Opcoes<String>(itens: [for (final c in classesAtivo) (c, c)], valor: classe, onMudar: (v) => setState(() => classe = v)),
      const Rotulo('Cor'),
      Wrap(spacing: 11, runSpacing: 12, children: [
        for (var i = 0; i < coresSerie.length; i++)
          Vidro(
            tipo: TipoVidro.gema,
            raio: 21,
            esp: 3,
            cor: coresSerie[i],
            largura: 42,
            altura: 42,
            onTap: () => setState(() => cor = i),
            child: i == cor ? const Icon(Icons.check_rounded, size: 22, color: Colors.white) : null,
          ),
      ]),
      const SizedBox(height: 18),
      FilledButton(
        clipBehavior: Clip.none,
        onPressed: () async {
          final nome = nomeC.text.trim();
          if (nome.isEmpty) return avisar(context, 'Dê um nome ao ativo.');
          await RepoScope.ler(context).salvar({
            ...?widget.doc,
            'kind': 'ativo',
            'id': base?.id ?? novoId('a'),
            'nome': nome,
            'classe': classe,
            'inst': instC.text.trim(),
            if (cor >= 0) 'cor': cor,
            'ordem': widget.doc?['ordem'] ?? DateTime.now().millisecondsSinceEpoch,
          });
          if (!context.mounted) return;
          Navigator.pop(context);
          avisar(context, base != null ? 'Ativo atualizado.' : '$nome cadastrado. Agora lance o saldo dele.');
        },
        child: Text(base != null ? 'Salvar alterações' : 'Cadastrar ativo'),
      ),
      if (base != null) ...[
        const SizedBox(height: 12),
        OutlinedButton(
          clipBehavior: Clip.none,
          onPressed: () async {
            await RepoScope.ler(context).salvar({...base!.d, 'oculto': true});
            if (!context.mounted) return;
            Navigator.pop(context);
            avisar(context, '${base!.nome} oculto: não entra mais nos totais.');
          },
          child: const Text('Ocultar (vendi ou não uso mais)'),
        ),
      ],
    ]);
  }

  Future<void> _excluir() async {
    final b = base!;
    if (!await confirmar(context, 'Excluir ${b.nome}?', 'O ativo e todos os lançamentos de saldo dele serão apagados. Se só não usa mais, prefira ocultar.')) return;
    if (!mounted) return;
    final repo = RepoScope.ler(context);
    final filhos = repo.doTipo('ativo').where((x) => x['pai'] == b.id).map((x) => str(x['id'])).toSet();
    final ids = {b.id, ...filhos};
    await repo.apagarVarios([...ids, ...repo.doTipo('lanc').where((l) => ids.contains(l['ativo'])).map((l) => str(l['id']))]);
    if (!mounted) return;
    Navigator.pop(context);
    avisar(context, 'Ativo excluído.');
  }
}

// =====================================================================
// Relatórios e projeção
// =====================================================================

class _Relatorios extends StatefulWidget {
  final Carteira c;
  const _Relatorios({required this.c});
  @override
  State<_Relatorios> createState() => _RelatoriosState();
}

class _RelatoriosState extends State<_Relatorios> {
  late String ano = widget.c.anos.isEmpty ? hojeIso().substring(0, 4) : widget.c.anos.last;
  final aporteC = TextEditingController();
  final metaC = TextEditingController(text: '1.000.000,00');
  String taxa = 'mod';
  int anos = 10;
  bool tabela = false;

  @override
  void initState() {
    super.initState();
    final h = historico(widget.c);
    aporteC.text = valorCampo(h.aporteMedio > 0 ? (h.aporteMedio / 50).round() * 50.0 : 500);
    if (h.taxaMedia != null) taxa = 'hist';
  }

  @override
  void dispose() {
    aporteC.dispose();
    metaC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final h = historico(c);
    final taxas = <(String, String, double)>[
      if (h.taxaMedia != null) ('hist', 'Sua média ${pct(h.taxaMedia!, casas: 1)}', h.taxaMedia!),
      ('cons', 'Conservador 8%', .08),
      ('mod', 'Moderado 10%', .10),
      ('arr', 'Arrojado 12%', .12),
    ];
    final tx = taxas.firstWhere((t) => t.$1 == taxa, orElse: () => taxas.firstWhere((t) => t.$1 == 'mod')).$3;
    final ap = lerValor(aporteC.text) ?? 0;
    final proj = projetar(c.total, ap, tx, anos * 12);
    final fim = proj.last;
    final meta = lerValor(metaC.text) ?? 0;
    final mm = meta > 0 ? mesesAteMeta(c.total, ap, tx, meta) : null;
    final meses = c.meses.where((m) => m.ym.startsWith(ano)).toList().reversed.toList();
    final amostra = [for (var i = 0; i < proj.length; i += (proj.length / 60).ceil().clamp(1, 1000).toInt()) proj[i], proj.last];

    final filhos = <Widget>[
      if (!c.vazia) ...[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(children: [
            for (final a in c.anos.reversed) Padding(padding: const EdgeInsets.only(right: 8, bottom: 3), child: ChipMinimal(texto: a, on: a == ano, onTap: () => setState(() => ano = a))),
          ]),
        ),
        const SizedBox(height: 18),
        Cartao(
          destaque: true,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Rendeu em $ano', style: TextStyle(fontSize: 16, color: S.muted)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(brl(c.rendimentoAno(ano), sinal: true), style: TextStyle(fontSize: 42, fontWeight: FontWeight.w600, letterSpacing: -1.2, height: 1.15, color: c.rendimentoAno(ano) >= 0 ? S.pos : S.neg)),
            ),
            FaixaNumeros([
              ('Rentabilidade', pct(c.rentAno(ano), sinal: true), c.rentAno(ano) >= 0 ? null : S.neg),
              ('Aportes', brl(c.aportesAno(ano), sinal: true), null),
            ]),
          ]),
        ),
        const SizedBox(height: 18),
        if (meses.isNotEmpty) ...[
          GradeRentMeses(meses: meses.reversed.toList(), sub: 'Em $ano, descontando aportes e resgates'),
          const SizedBox(height: 16),
        ],
        // tabela: um mês por linha; fica fechada até você abrir
        if (!tabela)
          CartaoSite(
            onTap: () => setState(() => tabela = true),
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 15),
            child: Row(children: [
              const IconePoco(null, iconData: Icons.table_rows_outlined, tam: 42),
              const SizedBox(width: 14),
              Expanded(child: Text('Tabela mês a mês', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: S.ink))),
              Icon(Icons.expand_more_rounded, color: S.muted),
            ]),
          )
        else
        Cartao(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
          child: Builder(builder: (context) {
            String n(double v, {bool sinal = false}) => brl(v, sinal: sinal).replaceFirst('R\$\u00A0', '');
            final cab = TextStyle(color: G.apagado, fontSize: 13);
            Widget cel(String t, {int flex = 3, TextStyle? estilo}) => Expanded(
                  flex: flex,
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(t, maxLines: 1, style: estilo ?? const TextStyle(fontSize: 14))),
                );
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const CabecalhoCartao('Mês a mês', sub: 'Valores em reais'),
              Row(children: [
                Expanded(flex: 3, child: Text('Mês', style: cab)),
                cel('Aportes', estilo: cab),
                cel('Rendeu', estilo: cab),
                cel('Saldo final', flex: 4, estilo: cab),
              ]),
              const SizedBox(height: 4),
              for (final m in meses) ...[
                const Sulco(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(children: [
                    Expanded(
                      flex: 3,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(mesesLongos[int.parse(m.ym.substring(5, 7)) - 1].substring(0, 3), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
                        Text(pct(m.rent, sinal: true), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: m.rent >= 0 ? G.pos : G.neg)),
                      ]),
                    ),
                    cel(m.aportes == 0 ? '—' : n(m.aportes, sinal: true), estilo: TextStyle(fontSize: 14, color: G.texto2)),
                    cel(n(m.ganho, sinal: true), estilo: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: m.ganho >= 0 ? G.texto : G.neg)),
                    cel(n(m.fim), flex: 4, estilo: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ],
            ]);
          }),
        ),
        const SizedBox(height: 18),
      ],
      Cartao(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const CabecalhoCartao('Projeção dos investimentos', sub: 'Quanto pode valer com o tempo, com juros compostos'),
          CampoValor(aporteC, rotulo: 'Aporte por mês'),
          if (h.aporteMedio > 0) Padding(padding: const EdgeInsets.only(top: 9), child: Text('Sua média dos últimos meses: ${brl(h.aporteMedio)}', style: TextStyle(color: G.apagado, fontSize: 14))),
          const Rotulo('Rentabilidade por ano'),
          Opcoes<String>(itens: [for (final t in taxas) (t.$1, t.$2)], valor: taxa, onMudar: (v) => setState(() => taxa = v)),
          const Rotulo('Prazo'),
          Opcoes<int>(itens: const [(5, '5 anos'), (10, '10 anos'), (20, '20 anos'), (30, '30 anos')], valor: anos, onMudar: (v) => setState(() => anos = v)),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
            decoration: S.poco(raio: 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Em $anos anos (${mesLongo(ymAdd(ymDe(hojeIso()), anos * 12)).toLowerCase()})', style: TextStyle(fontSize: 14.5, color: G.apagado)),
              FittedBox(fit: BoxFit.scaleDown, child: ValorBrl(fim.saldo, estilo: TextStyle(fontSize: 36, fontWeight: FontWeight.w600, letterSpacing: -1, color: G.texto))),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _Mini('Você investiu', brl(fim.investido), G.neutroSerie)),
                Expanded(child: _Mini('Juros trabalharam', brl(fim.saldo - fim.investido), G.pos)),
              ]),
            ]),
          ),
          const SizedBox(height: 18),
          GraficoLinha(
            titulo: 'Projeção',
            series: [amostra.map((p) => p.saldo).toList(), amostra.map((p) => p.investido).toList()],
            cores: [S.accent, coresComparacao(1).first],
            tracejada: const [false, true],
            formatoY: curto,
            rotulosX: ['hoje', '${anos ~/ 2} anos', '$anos anos'],
            nomes: const ['Saldo', 'Investido'],
            rotuloToque: (i) => mesLongo(ymAdd(ymDe(hojeIso()), amostra[i.clamp(0, amostra.length - 1).toInt()].m)),
          ),
          const Rotulo('Quanto tempo até chegar em…'),
          CampoValor(metaC, rotulo: 'Meta'),
          const SizedBox(height: 12),
          Text(
            meta <= 0
                ? 'Informe uma meta.'
                : mm == null
                    ? 'Com esse aporte e essa taxa, a meta passa de 100 anos.'
                    : mm == 0
                        ? 'Você já chegou lá!'
                        : 'Em ${tempoTexto(mm)} (${mesLongo(ymAdd(ymDe(hojeIso()), mm)).toLowerCase()}).',
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: G.lavanda),
          ),
          const SizedBox(height: 14),
          BotaoPilula('Recalcular', primario: false, altura: 50, onTap: () => setState(() {})),
          const SizedBox(height: 16),
          Text('Estimativa com juros compostos mensais e aportes no fim de cada mês. Não considera impostos nem taxas, e não é garantia de rendimento.', style: TextStyle(color: G.apagado, fontSize: 13, height: 1.4)),
        ]),
      ),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 44), children: filhos);
  }
}

/// Conferência: o que saiu da conta para investir × aportes lançados.
class _FolhaConferencia extends StatelessWidget {
  final Carteira c;
  const _FolhaConferencia({required this.c});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final ms = conferenciaMeses(repo, c);
    final cab = TextStyle(color: G.apagado, fontSize: 13);
    return CorpoFolha([
      const TituloFolha('Conferência dos aportes'),
      Text('Compara o que saiu da conta para investir com os aportes lançados aqui.', style: TextStyle(color: G.texto2, fontSize: 14.5, height: 1.4)),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(flex: 3, child: Text('Mês', style: cab)),
        Expanded(flex: 4, child: Text('Saiu p/ investir', textAlign: TextAlign.right, style: cab)),
        Expanded(flex: 4, child: Text('Aportes', textAlign: TextAlign.right, style: cab)),
        Expanded(flex: 4, child: Text('Diferença', textAlign: TextAlign.right, style: cab)),
      ]),
      const SizedBox(height: 4),
      for (final m in ms) ...[
        const Sulco(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            Expanded(flex: 3, child: Text(mesLongo(m.ym).split(' ').first, style: const TextStyle(fontWeight: FontWeight.w600))),
            Expanded(flex: 4, child: Text(brl(m.saiuParaInvestir), textAlign: TextAlign.right)),
            Expanded(flex: 4, child: Text(brl(m.aportes), textAlign: TextAlign.right)),
            Expanded(
              flex: 4,
              child: Text(m.bate ? 'ok' : brl(m.diferenca, sinal: true), textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w600, color: m.bate ? G.pos : G.alerta)),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 12),
      Dica('Diferença positiva: falta lançar um aporte. Negativa: falta registrar um Investido (ou veio de outra conta).', icone: Icons.info_outline_rounded, cor: G.lavanda),
    ]);
  }
}

class _FolhaSemAtivo extends StatelessWidget {
  const _FolhaSemAtivo();
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final itens = investidosSemAtivo(repo);
    final c = calcularCarteira(repo);
    return CorpoFolha([
      const TituloFolha('Investimentos sem ativo'),
      Text('Toque no ativo onde o dinheiro foi aplicado. O valor entra como aporte nele (se o mesmo aporte já estiver lançado, só liga os dois).', style: TextStyle(color: G.texto2, fontSize: 14.5, height: 1.4)),
      const SizedBox(height: 16),
      if (itens.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Center(child: Text('Tudo certo: nenhum investimento sem ativo.', style: TextStyle(color: G.apagado)))),
      for (final i in itens.take(30))
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Cartao(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                IconeCategoria(i.resgate ? catResgate : catInvestido, tam: 40),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(i.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, height: 1.3)),
                    Text('${dataCurta(i.data)} · ${i.resgate ? 'resgate' : 'aplicação'}', style: TextStyle(color: G.apagado, fontSize: 13.5)),
                  ]),
                ),
                Text('${i.resgate ? '←' : '→'} ${brl(i.valor)}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: G.lavanda)),
              ]),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 10, children: [
                for (final a in c.ativos)
                  ChipVidro(
                    label: Text(a.nome),
                    onPressed: () async {
                      final m = Mudancas(repo);
                      final d = Map<String, dynamic>.from(i.d)..['ativo'] = a.id;
                      final msg = ligarAoPatrimonio(m, d, a.id);
                      m.poe(d);
                      await m.gravar();
                      if (context.mounted) avisar(context, msg);
                    },
                  ),
                ChipVidro(
                  avatar: Icon(Icons.block_rounded, color: S.muted),
                  label: const Text('Não é investimento meu'),
                  onPressed: () => repo.salvar({...i.d, 'semPat': true}),
                ),
              ]),
            ]),
          ),
        ),
    ]);
  }
}
