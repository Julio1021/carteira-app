import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/avisos.dart';
import '../dados/conferir.dart';
import '../dados/modelos.dart';
import '../dados/patrimonio.dart';
import '../dados/planejar.dart';
import '../dados/repo.dart';
import '../util/fmt.dart';
import '../widgets/animado.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/largo.dart';
import '../widgets/pecas.dart';
import '../widgets/site.dart';
import '../widgets/vidro.dart';
import 'classificar.dart';
import 'contas.dart' show FolhaPagar;
import 'lancar.dart';
import 'lancar_valores.dart';
import 'limites.dart';
import 'planejar.dart' show confirmarRecebido;
import 'patrimonio.dart' show abrirInvestidosSemAtivo, abrirConferenciaAportes;
import '../widgets/minimal.dart';

/// Abre a lista "Para conferir".
Future<void> abrirConferir(BuildContext context, {void Function(String cat)? verCategoria}) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaConferir(verCategoria: verCategoria)));

/// Tudo que pede uma ação sua, num lugar só: resolva um por um até zerar.
class TelaConferir extends StatelessWidget {
  final void Function(String cat)? verCategoria;
  const TelaConferir({super.key, this.verCategoria});

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final ps = pendencias(repo);
    final grupos = <String, List<Pendencia>>{};
    for (final p in ps) {
      (grupos[p.tipo] ??= []).add(p);
    }
    final n = ps.where((p) => p.tipo != 'aviso').length;
    final lista = ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 44),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            n == 0 ? 'Nada pendente. Tudo em dia.' : (n == 1 ? '1 coisa pede sua atenção.' : '$n coisas pedem sua atenção.'),
            style: TextStyle(fontSize: 15.5, color: S.muted, height: 1.4),
          ),
        ),
        if (ps.isEmpty) ...[
          const SizedBox(height: 40),
          Center(child: Gema(cor: S.pos, tam: 84, raio: 42, esp: 4, child: const Icon(Icons.check_rounded, size: 46, color: Colors.white))),
          const SizedBox(height: 20),
          Text('Tudo conferido', textAlign: TextAlign.center, style: TextStyle(fontFamily: S.fonteNum, fontSize: 20, fontWeight: FontWeight.w700, color: S.ink)),
          const SizedBox(height: 4),
          Text('Quando importar o extrato ou chegar uma data, o que precisar de você aparece aqui.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: S.muted, height: 1.4)),
        ],
        for (final g in gruposConferir.keys)
          if (grupos[g] case final itens?) ...[
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(children: [
                Expanded(child: Text(gruposConferir[g]!, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: S.ink, height: 1.3))),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                  decoration: S.poco(raio: 99),
                  child: Text('${itens.length}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: S.ink2)),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            for (final p in itens) ...[
              _Item(p: p, verCategoria: verCategoria),
              const SizedBox(height: 14),
            ],
          ],
      ],
    );
    return Scaffold(
      backgroundColor: S.fundoTela,
      appBar: const BarraTopo(titulo: 'Para conferir'),
      body: ComNevoa(child: telaLarga(context) ? Centralizar(max: 760, child: lista) : lista),
    );
  }
}

class _Item extends StatelessWidget {
  final Pendencia p;
  final void Function(String cat)? verCategoria;
  const _Item({required this.p, this.verCategoria});

  Color get _cor => switch (p.sev) { 3 => S.neg, 2 => S.second, 0 => S.pos, _ => S.accent };

  IconData get _icone => switch (p.tipo) {
        'transf' => Icons.sync_alt_rounded,
        'receber' => Icons.south_west_rounded,
        'conta' => Icons.receipt_long_rounded,
        'semcat' => Icons.label_outline_rounded,
        'rend' => Icons.show_chart_rounded,
        'invsem' => Icons.link_off_rounded,
        'confap' => Icons.rule_rounded,
        'fixos' => Icons.event_repeat_rounded,
        _ => Icons.info_outline_rounded,
      };

  /// Botão principal: resolve a pendência.
  (String, VoidCallback) _acao(BuildContext context, Repo repo) => switch (p.tipo) {
        'transf' => ('Conferir', () => abrirClassificar(context, p.obj as Entrada)),
        'receber' => (
            'Já entrou',
            () {
              final x = p.obj as ({Renda r, StatusRenda st});
              confirmarRecebido(context, x.r, x.st.data, valorEsperado(repo, x.r));
            }
          ),
        'conta' => ('Pagar', () => abrirFolha(context, FolhaPagar(p.obj as InstConta))),
        'semcat' => ('Escolher categoria', () => abrirFormLanc(context, doc: (p.obj as Gasto).d)),
        'invsem' => ('Ligar ao investimento', () => abrirInvestidosSemAtivo(context)),
        'confap' => ('Ver os meses', () => abrirConferenciaAportes(context)),
        'rend' => (
            'Corrigir este dia',
            () => abrirLancarValores(context, data: (p.obj as ({Lancamento l, Ativo a, double rend, double pc})).l.data),
          ),
        'fixos' => (
            'Lançar fixos',
            () async {
              final docs = docsLancarFixos(repo, ymDe(hojeIso()));
              await repo.salvarVarios(docs);
              if (context.mounted) avisar(context, '${docs.length} gasto${docs.length == 1 ? '' : 's'} fixo${docs.length == 1 ? '' : 's'} lançado${docs.length == 1 ? '' : 's'}.');
            }
          ),
        _ => (
            (p.obj as Aviso).cat != null ? 'Ver gastos' : 'Ver limites',
            () async {
              final a = p.obj as Aviso;
              if (a.cat != null && verCategoria != null) {
                Navigator.pop(context);
                verCategoria!(a.cat!);
              } else {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaLimites(ym: ymDe(hojeIso()))));
              }
            }
          ),
      };

  /// O título sem repetir o que o nome do grupo já diz.
  String get _titulo {
    switch (p.tipo) {
      case 'transf':
        return 'Chegou ${brl((p.obj as Entrada).valor)}';
      case 'receber':
        final x = p.obj as ({Renda r, StatusRenda st});
        final m = ymDe(x.st.data);
        return m == ymDe(hojeIso()) ? x.r.nome : '${x.r.nome} de ${mesLongo(m).split(' ').first.toLowerCase()}';
      default:
        return p.titulo;
    }
  }

  String get _ignorar => switch (p.tipo) {
        'receber' => 'Não veio',
        'semcat' => 'Fica em Outros',
        'rend' => 'Está certo',
        'confap' => 'Está certo',
        _ => 'Dispensar',
      };

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final (rotulo, fazer) = _acao(context, repo);
    Widget icone = PastilhaVidro(cor: _cor, child: Icon(_icone, size: 22, color: PastilhaVidro.tinta(_cor)));
    if (p.tipo == 'transf') icone = Balanca(child: icone);
    return CartaoSite(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 17),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          icone,
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(_titulo, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: S.ink, height: 1.3))),
                if (p.valor != null) ...[
                  const SizedBox(width: 8),
                  Text(brl(p.valor!), style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: S.ink, height: 1.3)),
                ],
              ]),
              const SizedBox(height: 2),
              // a explicação usa a largura toda, sem dividir espaço com o valor
              Text(p.sub, style: TextStyle(fontSize: 14.5, color: S.muted, height: 1.4)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: FilledButton(
              clipBehavior: Clip.none,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), minimumSize: const Size(40, 46), textStyle: const TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w600, fontSize: 15)),
              onPressed: () {
                HapticFeedback.selectionClick();
                fazer();
              },
              child: Text(rotulo, textAlign: TextAlign.center),
            ),
          ),
          if (p.podeIgnorar) ...[
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                clipBehavior: Clip.none,
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), minimumSize: const Size(40, 46), textStyle: const TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w600, fontSize: 15)),
                onPressed: () => ignorarPendencia(repo, p),
                child: Text(_ignorar, textAlign: TextAlign.center),
              ),
            ),
          ],
        ]),
      ]),
    );
  }
}

/// Cartão do Início: quantas coisas para conferir e as primeiras delas.
/// Quando chegou dinheiro de outra conta sua, o ícone balança e o celular
/// vibra uma vez ao aparecer.
class ConferirSite extends StatelessWidget {
  final void Function(String cat)? verCategoria;
  const ConferirSite({super.key, this.verCategoria});
  static bool _vibrou = false;

  @override
  Widget build(BuildContext context) {
    final ps = pendencias(RepoScope.of(context)).where((p) => p.tipo != 'aviso').toList();
    if (ps.isEmpty) return const SizedBox.shrink();
    final transf = ps.any((p) => p.tipo == 'transf');
    final urgente = ps.any((p) => p.sev >= 3);
    if (transf && !_vibrou && animacoesLigadas(context)) {
      _vibrou = true;
      HapticFeedback.heavyImpact();
    }
    final cor = urgente ? S.neg : S.accent;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: CartaoSite(
        onTap: () => abrirConferir(context, verCategoria: verCategoria),
        padding: const EdgeInsets.fromLTRB(16, 15, 18, 17),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Balanca(
              ligado: transf,
              child: Gema(
                cor: cor,
                tam: 46,
                esp: 3.5,
                child: Text('${ps.length}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: urgente ? Colors.white : S.c('accent-ink'))),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(ps.length == 1 ? 'Uma coisa para conferir' : 'Coisas para conferir', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -.2, color: S.ink, height: 1.3))),
            const SizedBox(width: 8),
            IconeSite(Ico.dir, tam: 17, cor: S.muted),
          ]),
          const SizedBox(height: 13),
          for (final t in resumoPendencias(ps).take(4))
            Padding(
              padding: const EdgeInsets.only(top: 3, left: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 7.5), child: PontoLuz(S.muted, tam: 6)),
                const SizedBox(width: 11),
                Expanded(child: Text(t, style: TextStyle(fontSize: 15, color: S.ink2, height: 1.42))),
              ]),
            ),
        ]),
      ),
    );
  }
}
