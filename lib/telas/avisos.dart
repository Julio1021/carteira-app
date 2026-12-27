import 'package:flutter/material.dart';

import '../dados/avisos.dart';
import '../dados/conferir.dart';
import '../dados/repo.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/site.dart';
import '../widgets/minimal.dart';
import 'busca.dart';
import 'conferir.dart';
import 'limites.dart';
import '../widgets/vidro.dart';

/// Botão do sininho: abre "Para conferir", com o número de pendências.
class BotaoAvisos extends StatelessWidget {
  final void Function(String cat) verCategoria;
  const BotaoAvisos({super.key, required this.verCategoria});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final ps = pendencias(repo).where((p) => p.tipo != 'aviso').toList();
    return BotaoRedondo(
      icone: IcoM.sino,
      tooltip: ps.isEmpty ? 'Para conferir' : 'Para conferir: ${ps.length}',
      badge: ps.length,
      onTap: () => abrirConferir(context, verCategoria: verCategoria),
    );
  }
}

Future<void> abrirAvisos(BuildContext context, void Function(String cat) verCategoria) {
  return folhaOuJanela(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (c) => _FolhaAvisos(verCategoria: verCategoria),
  );
}

class _FolhaAvisos extends StatelessWidget {
  final void Function(String cat) verCategoria;
  const _FolhaAvisos({required this.verCategoria});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final l = avisosDoMes(repo);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const TituloFolha('Avisos do mês'),
            const SizedBox(height: 2),
            Text(l.isEmpty ? 'Nada pedindo atenção agora.' : '${l.length} ${l.length > 1 ? 'coisas merecem' : 'coisa merece'} sua atenção', style: TextStyle(fontSize: 15, color: G.apagado)),
          ]),
        ),
        Flexible(
          // o respiro fica dentro da lista, para as sombras não serem cortadas
          child: ListView(shrinkWrap: true, padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom), children: [
            for (final a in l) ...[
              Vidro(
                raio: 24,
                padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    PastilhaVidro(cor: _cor(a.sev), tam: 40, child: Icon(_ico(a.sev), size: 20, color: PastilhaVidro.tinta(_cor(a.sev)))),
                    const SizedBox(width: 13),
                    Expanded(child: Padding(padding: const EdgeInsets.only(top: 1), child: Text(a.texto, style: const TextStyle(fontSize: 15.5, height: 1.4)))),
                    const SizedBox(width: 8),
                    BotaoRedondo(
                      icone: IcoM.fechar,
                      tam: 34,
                      corIcone: S.muted,
                      tooltip: 'Dispensar aviso',
                      onTap: () => repo.guardarLista('av.ocultos', [...repo.lista('av.ocultos'), a.k].reversed.take(300).toList()),
                    ),
                  ]),
                  if (_acoes(context, repo, a) case final acoes when acoes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    // alinhados com o texto do aviso
                    Padding(padding: const EdgeInsets.only(left: 53), child: Wrap(spacing: 8, runSpacing: 9, children: acoes)),
                  ],
                ]),
              ),
              const SizedBox(height: 13),
            ],
          ]),
        ),
      ]);
  }

  /// O que dá para fazer com cada aviso.
  List<Widget> _acoes(BuildContext context, Repo repo, Aviso a) => [
        if (a.fixos)
          BotaoSm('Lançar fixos', seta: false, primario: true, onTap: () async {
            final docs = docsLancarFixos(repo, ymDe(hojeIso()));
            await repo.salvarVarios(docs);
            if (context.mounted) avisar(context, '${docs.length} gasto(s) fixo(s) lançado(s).');
          }),
        if (RegExp(r'^(limg|projg|quaseg|lim|proj|quase)\+').hasMatch(a.k))
          BotaoSm('Ver limites', onTap: () {
            Navigator.pop(context);
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaLimites(ym: ymDe(hojeIso()))));
          }),
        if (a.cat != null)
          BotaoSm('Ver gastos', onTap: () {
            Navigator.pop(context);
            verCategoria(a.cat!);
          }),
        if (a.busca != null)
          BotaoSm('Ver', onTap: () {
            Navigator.pop(context);
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaBusca(inicial: a.busca!)));
          }),
      ];

  static Color _cor(int s) => switch (s) { 3 => G.neg, 2 => G.alerta, 0 => G.pos, _ => G.lavanda };
  static IconData _ico(int s) => switch (s) { 3 => Icons.warning_amber_rounded, 2 => Icons.trending_up_rounded, 0 => Icons.check_rounded, _ => Icons.info_outline_rounded };
}
