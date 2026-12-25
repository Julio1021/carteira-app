import 'package:flutter/material.dart';

import '../dados/avisos.dart';
import '../dados/conferir.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/site.dart';
import '../widgets/minimal.dart';
import 'busca.dart';
import 'conferir.dart';
import 'limites.dart';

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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Avisos do mês', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        Text(l.isEmpty ? 'Nada pedindo atenção agora.' : '${l.length} ${l.length > 1 ? 'coisas merecem' : 'coisa merece'} sua atenção', style: TextStyle(color: G.apagado)),
        const SizedBox(height: 12),
        Flexible(
          child: ListView(shrinkWrap: true, children: [
            for (final a in l) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: G.v(0x0B), borderRadius: BorderRadius.circular(16), border: Border.all(color: G.borda)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(color: _cor(a.sev).withValues(alpha: .18), borderRadius: BorderRadius.circular(11)),
                    child: Icon(_ico(a.sev), size: 18, color: _cor(a.sev)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a.texto, style: const TextStyle(height: 1.35)),
                      const SizedBox(height: 6),
                      Wrap(spacing: 8, children: [
                        if (a.fixos)
                          FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size(10, 34)),
                            onPressed: () async {
                              final docs = docsLancarFixos(repo, ymDe(hojeIso()));
                              await repo.salvarVarios(docs);
                              if (context.mounted) avisar(context, '${docs.length} gasto(s) fixo(s) lançado(s).');
                            },
                            child: const Text('Lançar fixos'),
                          ),
                        if (RegExp(r'^(limg|projg|quaseg|lim|proj|quase)\+').hasMatch(a.k))
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaLimites(ym: ymDe(hojeIso()))));
                            },
                            child: const Text('ver limites'),
                          ),
                        if (a.cat != null)
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                              verCategoria(a.cat!);
                            },
                            child: const Text('ver gastos'),
                          ),
                        if (a.busca != null)
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaBusca(inicial: a.busca!)));
                            },
                            child: const Text('ver'),
                          ),
                      ]),
                    ]),
                  ),
                  IconButton(
                    tooltip: 'Dispensar aviso',
                    icon: Icon(Icons.close_rounded, size: 18, color: G.apagado),
                    onPressed: () => repo.guardarLista('av.ocultos', [...repo.lista('av.ocultos'), a.k].reversed.take(300).toList()),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
            ],
          ]),
        ),
      ]),
    );
  }

  static Color _cor(int s) => switch (s) { 3 => G.neg, 2 => G.alerta, 0 => G.pos, _ => G.lavanda };
  static IconData _ico(int s) => switch (s) { 3 => Icons.warning_amber_rounded, 2 => Icons.trending_up_rounded, 0 => Icons.check_rounded, _ => Icons.info_outline_rounded };
}



/// Faixa de avisos no Início (no lugar do botão flutuante, que cobria conteúdo).
class FaixaAvisosSite extends StatelessWidget {
  final void Function(String cat) verCategoria;
  const FaixaAvisosSite({super.key, required this.verCategoria});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final l = avisosDoMes(repo);
    if (l.isEmpty) return const SizedBox.shrink();
    final ord = [...l]..sort((a, b) => b.sev.compareTo(a.sev));
    final grave = ord.first.sev >= 3;
    final atencao = ord.first.sev >= 2;
    final cor = grave ? S.neg : (atencao ? S.second : S.accent);
    final vistos = repo.lista('av.vistos').toSet();
    final novos = l.where((a) => !vistos.contains(a.k)).length;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Material(
        color: cor.withValues(alpha: .10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: cor.withValues(alpha: .35))),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            await repo.guardarLista('av.vistos', {...vistos, ...l.map((a) => a.k)}.toList().reversed.take(300).toList());
            if (context.mounted) abrirAvisos(context, verCategoria);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: const IconeSite(Ico.lampada, tam: 19, cor: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    l.length == 1 ? '1 aviso para você' : '${l.length} avisos para você${novos > 0 ? ' · $novos novo${novos == 1 ? '' : 's'}' : ''}',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: S.ink),
                  ),
                  const SizedBox(height: 1),
                  Text(ord.first.texto, style: TextStyle(fontSize: 12.5, color: S.ink2, height: 1.35)),
                ]),
              ),
              const SizedBox(width: 6),
              IconeSite(Ico.dir, tam: 16, cor: S.ink2),
            ]),
          ),
        ),
      ),
    );
  }
}
