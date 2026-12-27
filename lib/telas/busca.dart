import 'package:flutter/material.dart';

import '../dados/categorias.dart';
import '../dados/resumo.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import 'lancar.dart';
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import '../widgets/site.dart';
import '../widgets/painel.dart';

/// Busca em todo o histórico de gastos e entradas.
class TelaBusca extends StatefulWidget {
  final String inicial;
  const TelaBusca({super.key, this.inicial = ''});
  @override
  State<TelaBusca> createState() => _TelaBuscaState();
}

class _TelaBuscaState extends State<TelaBusca> {
  late final c = TextEditingController(text: widget.inicial);
  String tipo = 'tudo';
  String? cat;

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final q = c.text.trim().toLowerCase();
    final v = lerValor(q);
    final todos = <Lanc>[
      if (tipo != 'entradas') ...repo.gastos.map(Lanc.gasto),
      if (tipo != 'saidas') ...repo.entradas.map(Lanc.entrada),
    ];
    final ativo = q.isNotEmpty || cat != null;
    final res = ativo
        ? (todos.where((l) {
            if (cat != null && (l.ehEntrada || l.g!.cat != cat)) return false;
            if (q.isEmpty) return true;
            if (l.desc.toLowerCase().contains(q)) return true;
            final nomeCat = l.ehEntrada ? catEntrada(l.e!.cat).nome : catGasto(l.g!.cat).nome;
            if (nomeCat.toLowerCase().contains(q)) return true;
            return v != null && (l.valor - v).abs() < .005;
          }).toList()
          ..sort(ordemLanc))
        : <Lanc>[];
    final meses = <String, List<Lanc>>{};
    for (final l in res) {
      (meses[ymDe(l.data)] ??= []).add(l);
    }
    final totG = res.where((l) => !l.ehEntrada).fold<double>(0, (a, l) => a + l.valor);
    final totE = res.where((l) => l.ehEntrada && !l.e!.entreContas).fold<double>(0, (a, l) => a + l.valor);
    return Scaffold(
      appBar: BarraTopo(
        meio: TextField(
          controller: c,
          autofocus: widget.inicial.isEmpty,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
            hintText: 'Buscar em todos os meses',
            prefixIcon: Padding(padding: const EdgeInsets.fromLTRB(15, 12, 11, 12), child: IconeSite(Ico.buscar, tam: 18, cor: S.muted)),
            prefixIconConstraints: const BoxConstraints(),
            suffixIcon: c.text.isEmpty ? null : IconButton(tooltip: 'Limpar', icon: Icon(Icons.close_rounded, size: 20, color: S.muted), onPressed: () => setState(() => c.clear())),
          ),
        ),
      ),
      body: ComNevoa(child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 44), children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none, // a fileira vai até a beirada da tela
          child: Row(children: [
            for (final f in const [['tudo', 'Tudo'], ['saidas', 'Saídas'], ['entradas', 'Entradas']])
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 3),
                child: ChipVidro(
                  selected: tipo == f[0],
                  label: Text(f[1]),
                  onSelected: (_) => setState(() => tipo = f[0]),
                ),
              ),
            if (tipo != 'entradas')
              for (final cg in categoriasGasto)
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 3),
                  child: ChipVidro(
                    selected: cat == cg.id,
                    avatar: Icon(cg.icone, color: cat == cg.id ? null : PastilhaVidro.tinta(cg.cor)),
                    label: Text(cg.nome),
                    onSelected: (s) => setState(() => cat = s ? cg.id : null),
                  ),
                ),
          ]),
        ),
        const SizedBox(height: 18),
        if (!ativo)
          Padding(
            padding: EdgeInsets.all(24),
            child: Text('Digite uma descrição (ex.: "ifood"), uma categoria ou um valor (ex.: 120,00). A busca olha todos os meses.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, color: G.apagado, height: 1.45)),
          )
        else if (res.isEmpty)
          Padding(padding: EdgeInsets.all(24), child: Text('Nada encontrado.', textAlign: TextAlign.center, style: TextStyle(color: G.apagado)))
        else ...[
          Cartao(
            destaque: true,
            child: LayoutBuilder(builder: (context, k) {
              final itens = [('${res.length}', res.length == 1 ? 'lançamento' : 'lançamentos', S.ink), (brl(totG), 'em gastos', S.ink), (brl(totE), 'em entradas', totE > 0 ? S.pos : S.ink)];
              const num = TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w600, letterSpacing: 0);
              final tam = tamanhoQueCabe(context, [for (final i in itens) i.$1], num, k.maxWidth / 3 - 8, max: 20);
              return Row(children: [
                for (final (v, t, cor) in itens)
                  Expanded(
                    child: Column(children: [
                      Text(v, maxLines: 1, style: num.copyWith(fontSize: tam, color: cor)),
                      const SizedBox(height: 2),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: TextStyle(color: S.muted, fontSize: 14))),
                    ]),
                  ),
              ]);
            }),
          ),
          const SizedBox(height: 20),
          for (final e in meses.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Row(children: [
                Expanded(child: Text(mesLongo(e.key), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600))),
                Text('${e.value.length} · ${brl(e.value.where((l) => !l.ehEntrada).fold<double>(0, (a, l) => a + l.valor))}', style: TextStyle(color: G.apagado, fontSize: 14)),
              ]),
            ),
            CaixaLista([for (final l in e.value) LinhaLanc(l, onTap: () => abrirFormLanc(context, doc: l.doc))]),
            const SizedBox(height: 18),
          ],
        ],
      ])),
    );
  }
}
