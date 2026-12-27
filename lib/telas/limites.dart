import 'package:flutter/material.dart';

import '../widgets/animado.dart';
import 'package:flutter/services.dart';

import '../dados/categorias.dart';
import '../dados/limites.dart';
import '../dados/resumo.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/movimento.dart';
import '../widgets/painel.dart';
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import '../widgets/site.dart';

/// Limites de gastos: um teto geral para o mês e limites por categoria
/// (registros "orc" do site), com sobra para o mês seguinte, ritmo e histórico.
class TelaLimites extends StatelessWidget {
  final String ym;
  const TelaLimites({super.key, required this.ym});

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final r = ResumoMes.de(repo, ym);
    final lm = r.lim;
    final med = mediaGastos(repo, ym);
    final cats = [...categoriasGasto.where((c) => c.id != 'cartao')]..sort((a, b) {
        final la = lm.cat.containsKey(a.id) ? 1 : 0, lb = lm.cat.containsKey(b.id) ? 1 : 0;
        if (la != lb) return lb - la;
        final ga = (r.porCategoria[a.id] ?? 0) + (med.cat[a.id] ?? 0), gb = (r.porCategoria[b.id] ?? 0) + (med.cat[b.id] ?? 0);
        return gb.compareTo(ga);
      });
    final hist = historicoLimite(repo, ym);
    return Scaffold(
      appBar: const BarraTopo(titulo: 'Limites de gastos'),
      body: ComNevoa(child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 44),
        children: [
          _Resumo(r: r),
          const SizedBox(height: 22),
          const TituloSecao('Limite geral'),
          Cartao(
            padding: EdgeInsets.zero,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              InkWell(
                onTap: () => editarLimiteGeral(context, mediaTotal: med.total),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 15, 14, 14),
                  child: Row(children: [
                    const IconePoco(Ico.ajustes),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Teto do mês', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, height: 1.3)),
                        const SizedBox(height: 1),
                        if (lm.geral != null) Text(brl(lm.geralBase), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600, letterSpacing: -.4, height: 1.3, color: G.texto)),
                        Text(
                          lm.geral == null
                              ? (med.total > 0 ? 'Você gasta em média ${brl(med.total)} por mês' : 'Toque para definir quanto quer gastar no mês')
                              : (lm.sobraGeral > 0 ? 'Mais ${brl(lm.sobraGeral)} de sobra' : 'Vale para tudo o que sair no mês'),
                          style: TextStyle(fontSize: 14, color: G.apagado, height: 1.35),
                        ),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    if (lm.geral == null) Text('Definir', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: G.lavanda)),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, color: G.apagado),
                  ]),
                ),
              ),
              const Sulco(antes: 16, depois: 16),
              LinhaChave(
                value: lm.acumula,
                onChanged: (v) => _salvarGeral(context, acumula: v),
                contentPadding: const EdgeInsets.fromLTRB(16, 4, 14, 6),
                title: const Text('Levar a sobra para o mês seguinte'),
                subtitle: const Text('O que não gastar do limite (geral e de cada categoria) soma no mês seguinte, até metade do limite.'),
              ),
            ]),
          ),
          if (lm.categoriasPassamGeral)
            Dica('A soma dos limites por categoria (${brl(lm.somaCategorias)}) passa do limite geral (${brl(lm.geralBase)}).', icone: Icons.warning_amber_rounded),
          const SizedBox(height: 22),
          TituloSecao('Por categoria', direita: lm.catBase.isEmpty ? null : Text('${lm.catBase.length} com limite', style: TextStyle(fontSize: 14, color: G.apagado))),
          _ListaCategorias(
            linhas: [
              for (final c in cats)
                _LinhaLimite(cat: c, gasto: r.porCategoria[c.id] ?? 0, limite: lm.cat[c.id], base: lm.catBase[c.id], media: med.cat[c.id] ?? 0, ym: ym),
            ],
          ),
          const Rodape('Toque numa categoria para definir ou mudar o limite.'),
          if (hist.isNotEmpty) ...[
            const SizedBox(height: 22),
            TituloSecao(lm.geral != null ? 'Histórico · limite geral' : 'Histórico · categorias com limite'),
            Cartao(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final m in hist.reversed) _LinhaHistorico(m: m),
                Rodape('Comparado com os limites de hoje. ${hist.where((m) => m.dentro).length} de ${hist.length} meses dentro.'),
              ]),
            ),
          ],
        ],
      )),
    );
  }
}

/// Categorias com limite ou com gastos primeiro; as paradas ficam num "mostrar mais".
class _ListaCategorias extends StatefulWidget {
  final List<_LinhaLimite> linhas;
  const _ListaCategorias({required this.linhas});
  @override
  State<_ListaCategorias> createState() => _ListaCategoriasState();
}

class _ListaCategoriasState extends State<_ListaCategorias> {
  bool todas = false;
  @override
  Widget build(BuildContext context) {
    bool ativa(_LinhaLimite l) => l.limite != null || l.gasto > 0 || l.media > 0;
    final principais = widget.linhas.where(ativa).toList();
    final resto = widget.linhas.where((l) => !ativa(l)).toList();
    return CaixaLista([
      ...principais,
      if (todas) ...resto,
      if (resto.isNotEmpty)
        InkWell(
          onTap: () => setState(() => todas = !todas),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(todas ? 'Mostrar menos' : 'Outras ${resto.length} categorias sem gastos', style: TextStyle(color: G.lavanda, fontWeight: FontWeight.w600, fontSize: 14.5)),
              Icon(todas ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: G.lavanda, size: 20),
            ]),
          ),
        ),
    ]);
  }
}

/// Cartão do topo: quanto já foi do limite, quanto sobra por dia e o ritmo.
class _Resumo extends StatelessWidget {
  final ResumoMes r;
  const _Resumo({required this.r});
  @override
  Widget build(BuildContext context) {
    final t2 = G.apagado;
    final lim = r.limiteTotal, gasto = r.gastoComLimite;
    final tem = lim > 0;
    final resta = lim - gasto;
    final dias = diasRestantes(r.ym);
    final proj = tem ? projecaoMes(gasto, r.ym) : null;
    final uso = tem ? gasto / lim : 0.0;
    return Cartao(
      destaque: true,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(mesLongo(r.ym), style: TextStyle(color: t2, fontSize: 15))),
          if (tem) Text(r.temLimiteGeral ? 'Limite geral' : 'Soma das categorias', style: TextStyle(color: t2, fontSize: 14)),
        ]),
        const SizedBox(height: 6),
        if (!tem) ...[
          const Text('Nenhum limite definido', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('Defina um teto para o mês inteiro, limites por categoria ou os dois.', style: TextStyle(color: t2, fontSize: 15, height: 1.4)),
        ] else ...[
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              ValorBrl(gasto, estilo: TextStyle(fontSize: 38, fontWeight: FontWeight.w600, letterSpacing: -1.1, color: G.texto)),
              Text('  de ${brl(lim)}', style: TextStyle(fontSize: 16, color: t2)),
            ]),
          ),
          const SizedBox(height: 12),
          Builder(builder: (_) {
            final h = hojeIso();
            final atual = ymDe(h) == r.ym;
            final frac = atual ? int.parse(h.substring(8, 10)) / diasNoMes(r.ym) : null;
            return TuboLimite(uso: uso, limite: lim, hoje: frac, rotuloHoje: atual ? 'hoje, dia ${int.parse(h.substring(8, 10))}' : null);
          }),
          const SizedBox(height: 4),
          FaixaNumeros([
            (resta >= 0 ? 'Pode gastar' : 'Passou', brl(resta.abs()), resta < 0 ? G.negTexto : null),
            if (dias > 0 && resta > 0) ('Por dia', brl(resta / dias), null),
            if (proj != null) ('Fecha em', brl(proj), proj > lim * 1.005 ? G.alerta : null),
          ]),
          if (proj != null) ...[
            const SizedBox(height: 14),
            Text(
              proj > lim * 1.005
                  ? 'Mantendo o ritmo, você passa ${brl(proj - lim)} do limite. Para fechar dentro, gaste até ${brl(resta > 0 && dias > 0 ? resta / dias : 0)} por dia.'
                  : 'Mantendo o ritmo, sobram ${brl(lim - proj)} no fim do mês.',
              style: TextStyle(color: G.texto2, fontSize: 14.5, height: 1.45),
            ),
          ],
          if (r.lim.sobraGeral > 0 && r.temLimiteGeral) ...[
            const SizedBox(height: 4),
            Text('Inclui ${brl(r.lim.sobraGeral)} que sobrou do mês passado.', style: TextStyle(color: t2, fontSize: 14)),
          ],
        ],
      ]),
    );
  }
}

class _LinhaHistorico extends StatelessWidget {
  final MesLimite m;
  const _LinhaHistorico({required this.m});
  @override
  Widget build(BuildContext context) {
    final frac = m.limite > 0 ? m.gasto / m.limite : 0.0;
    final nome = mesesLongos[int.parse(m.ym.substring(5, 7)) - 1];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        SizedBox(width: 60, child: Text('${nome.substring(0, 3)}/${m.ym.substring(2, 4)}', style: TextStyle(fontWeight: FontWeight.w500, color: G.texto2, fontSize: 14))),
        Expanded(child: Barra(frac, cor: m.dentro ? G.pos : G.neg, altura: 9)),
        const SizedBox(width: 10),
        SizedBox(
          width: 96,
          child: Text(brl(m.gasto), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        ),
        const SizedBox(width: 7),
        Icon(m.dentro ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 17, color: m.dentro ? G.pos : G.neg),
      ]),
    );
  }
}

Future<void> _salvarGeral(BuildContext context, {double? valor, bool? acumula}) async {
  final repo = RepoScope.ler(context);
  final atual = repo.limiteGeral;
  await repo.salvar({
    ...?atual?.d,
    'kind': 'limgeral',
    'id': 'limgeral',
    'valor': valor ?? atual?.valor ?? 0,
    'acumula': acumula ?? atual?.acumula ?? false,
  });
}

/// Pergunta o limite geral (com a média como sugestão) e salva.
Future<void> editarLimiteGeral(BuildContext context, {required double mediaTotal}) async {
  final repo = RepoScope.ler(context);
  final atual = repo.limiteGeral?.valor ?? 0;
  final v = await pedirLimite(context, titulo: 'Limite geral do mês', atual: atual > 0 ? atual : null, media: mediaTotal,
      explica: 'Um teto para tudo o que sair no mês, somando todas as categorias.');
  if (v == null || !context.mounted) return;
  await _salvarGeral(context, valor: v < 0 ? 0 : v);
}

/// Janela para digitar um limite. Devolve o valor, -1 para remover ou null se cancelou.
Future<double?> pedirLimite(BuildContext context, {required String titulo, double? atual, double media = 0, String? explica}) {
  final c = TextEditingController(text: atual != null ? valorCampo(atual) : '');
  final sug = media > 0 ? redondo(media) : 0.0;
  return showDialog<double?>(
    context: context,
    builder: (d) => JanelaVidro(
      title: Text(titulo),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (explica != null) ...[Text(explica), const SizedBox(height: 14)],
        TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: const InputDecoration(prefixText: 'R\$ ', labelText: 'Limite por mês', hintText: '0,00'),
          onSubmitted: (t) => Navigator.pop(d, lerValor(t) ?? 0),
        ),
        if (sug > 0) ...[
          const SizedBox(height: 16),
          Text('Sua média nos últimos meses: ${brl(media)}', style: TextStyle(color: G.apagado, fontSize: 14)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 10, children: [
            for (final (rot, v) in [('Igual à média', sug), ('10% a menos', redondo(media * .9))])
              ChipVidro(
                label: Text('$rot · ${brl(v)}'),
                onPressed: () => c.text = valorCampo(v),
              ),
          ]),
        ],
      ]),
      actions: [
        if (atual != null) TextButton(onPressed: () => Navigator.pop(d, -1.0), child: Text('Remover', style: TextStyle(color: G.neg))),
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
        FilledButton(clipBehavior: Clip.none, onPressed: () => Navigator.pop(d, lerValor(c.text) ?? 0), child: const Text('Salvar')),
      ],
    ),
  );
}

class _LinhaLimite extends StatelessWidget {
  final Categoria cat;
  final double gasto, media;
  final double? limite, base;
  final String ym;
  const _LinhaLimite({required this.cat, required this.gasto, required this.limite, required this.base, required this.media, required this.ym});

  Future<void> _editar(BuildContext context) async {
    final v = await pedirLimite(context, titulo: cat.nome, atual: base, media: media);
    if (v == null || !context.mounted) return;
    final repo = RepoScope.ler(context);
    final id = 'orc_${cat.id}';
    if (v <= 0) {
      await repo.apagar(id);
    } else {
      await repo.salvar({...?repo.porId(id), 'kind': 'orc', 'id': id, 'cat': cat.id, 'limite': (v * 100).round() / 100});
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = limite;
    final passou = l != null && gasto > l;
    final proj = l != null ? projecaoMes(gasto, ym) : null;
    // sem limite: o nome e o valor bastam
    String? nota;
    Color corNota = G.apagado;
    if (l != null && !passou) {
      if (proj != null && proj > l * 1.05) {
        nota = 'No ritmo atual, passa ${brl(proj - l)}';
        corNota = G.alerta;
      } else if (base != null && l > base! + .005) {
        nota = 'Inclui ${brl(l - base!)} de sobra';
      }
    } else if (l == null && media > 0 && (gasto - media).abs() > media * .25) {
      nota = 'Média ${brl(media)}';
    }
    final apoio = TextStyle(fontSize: 14, color: G.apagado, height: 1.35);
    return InkWell(
      onTap: () => _editar(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(children: [
          IconeCategoria(cat, tam: 42),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(cat.nome, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, height: 1.3))),
                const SizedBox(width: 8),
                Text(brl(gasto), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3)),
              ]),
              if (l != null) ...[
                const SizedBox(height: 7),
                Barra(gasto / l, cor: passou ? G.neg : (gasto / l >= .8 ? G.alerta : cat.cor), altura: 9),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(child: Text(passou ? 'Passou ${brl(gasto - l)}' : 'Restam ${brl(l - gasto)}', style: passou ? apoio.copyWith(color: G.neg) : apoio)),
                  const SizedBox(width: 8),
                  Text('de ${brl(l)}', style: apoio),
                ]),
              ],
              if (nota != null) Text(nota, style: apoio.copyWith(color: corNota)),
            ]),
          ),
        ]),
      ),
    );
  }
}
