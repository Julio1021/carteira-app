// Início igual ao do site Diário da Carteira: cartão do mês, atalhos,
// previsão do mês, próximos recebimentos e últimos lançamentos.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';


import '../dados/categorias.dart';
import '../dados/limites.dart';
import '../dados/objetivos.dart';
import '../dados/patrimonio.dart';
import '../dados/planejar.dart';
import '../dados/repo.dart';
import '../dados/resumo.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/movimento.dart' show emSequencia;
import '../widgets/animado.dart';
import '../widgets/site.dart';
import '../widgets/minimal.dart';
import '../widgets/anel.dart';
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import 'classificar.dart';
import 'conferir.dart';
import 'documentos.dart';
import 'lancar.dart';
import 'planejar.dart';
import '../widgets/painel.dart';

/// Quanto ainda deve entrar no mês (recebimentos que não caíram) e quanto falta pagar.
({double aReceber, double faltaPagar}) previsaoMes(Repo repo, String ym) {
  final h = hojeIso();
  var rec = 0.0;
  for (final r in repo.rendas.where((r) => r.valor > 0)) {
    final st = statusRenda(repo, r, ym, hoje: h);
    if (st != null && st.rec == null) rec += valorEsperado(repo, r, hoje: h);
  }
  final falta = repo.doTipo('pagar').isEmpty ? 0.0 : mesContas(repo, ym, hoje: h).falta;
  return (aReceber: rec, faltaPagar: falta);
}

/// Pergunta o saldo em conta de hoje e grava na conta principal.
Future<void> ajustarSaldoConta(BuildContext context) async {
  final repo = RepoScope.ler(context);
  final contas = repo.contas..sort((a, b) => b.saldo.compareTo(a.saldo));
  final atual = saldoEmConta(repo);
  final c = TextEditingController(text: atual != 0 ? valorCampo(atual) : '');
  final v = await showDialog<double>(
    context: context,
    builder: (d) => JanelaVidro(
      title: const Text('Quanto tem em conta hoje?'),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        decoration: const InputDecoration(prefixText: 'R\$ ', hintText: '0,00'),
        onSubmitted: (t) => Navigator.pop(d, lerValor(t)),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
        FilledButton(clipBehavior: Clip.none, onPressed: () => Navigator.pop(d, lerValor(c.text)), child: const Text('Salvar')),
      ],
    ),
  );
  if (v == null || !context.mounted) return;
  final base = contas.isEmpty ? null : contas.first.d;
  await repo.salvar({
    ...?base,
    'kind': 'conta',
    'id': base?['id'] ?? 'ct_principal',
    'nome': base?['nome'] ?? 'Conta',
    'saldo': (v * 100).round() / 100,
    'data': hojeIso(),
    'ts': DateTime.now().millisecondsSinceEpoch,
  });
}

class InicioSite extends StatelessWidget {
  final String ym;
  final ValueChanged<String> onMes;
  final VoidCallback irExtrato, irLimites, irPlanejar, irCartao, irImportar, irBuscar;
  final void Function(String filtro) irExtratoFiltro;
  final void Function(String cat)? verCategoria;
  const InicioSite({
    super.key,
    required this.ym,
    required this.onMes,
    required this.irExtrato,
    required this.irLimites,
    required this.irPlanejar,
    required this.irCartao,
    required this.irImportar,
    required this.irBuscar,
    required this.irExtratoFiltro,
    this.verCategoria,
  });

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final r = ResumoMes.de(repo, ym);
    final prev = previsaoMes(repo, ym);
    const e = SizedBox(height: 18);
    final temReceb = repo.rendas.isNotEmpty || agendaRecebimentos(repo).isNotEmpty;
    return LayoutBuilder(builder: (context, cons) {
      if (cons.maxWidth >= 860) {
        // computador: cartão do mês, atalhos e recebimentos à esquerda;
        // previsão e lançamentos à direita (como o site no PC)
        return ListView(padding: const EdgeInsets.fromLTRB(28, 14, 28, 40), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 440,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    HeroSite(r: r, ym: ym, onMes: onMes, prev: prev, irEntradas: () => irExtratoFiltro('entradas'), irSaidas: () => irExtratoFiltro('saidas')),
                    ConferirSite(verCategoria: verCategoria),
                    const ComemoracaoSite(),
                    e,
                    _atalhos(context),
                  ]),
                ),
                const SizedBox(width: 20),
                Expanded(child: PrevisaoSite(r: r, prev: prev, irExtrato: irExtrato, irLimites: irLimites)),
              ]),
            ),
          ),
        ]);
      }
      return _lista(context, r, prev, temReceb);
    });
  }

  Widget _atalhos(BuildContext context) => AtalhosSite(itens: [
        (Ico.mais, 'Gasto', 'Lançar agora', S.limao, () => abrirFormLanc(context)),
        (Ico.cima, 'Entrada', 'Dinheiro que entrou', const Color(0xFF22B573), () => abrirFormLanc(context, entrada: true)),
        (Ico.cartao, 'Cartão', 'Faturas e limites', const Color(0xFF8A2BE2), irCartao),
        (icoDocumentos, 'Documentos', 'CNH, RG e outros', const Color(0xFFF57C00), () => abrirDocumentos(context)),
      ]);

  /// Celular: só o essencial. Quanto tem e quanto vai sobrar, o que pede
  /// sua atenção, atalhos e o ritmo dos gastos. Recebimentos ficam em
  /// Planejar e os lançamentos no Extrato.
  Widget _lista(BuildContext context, ResumoMes r, ({double aReceber, double faltaPagar}) prev, bool temReceb) {
    const e = SizedBox(height: 18);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 104),
      children: emSequencia([
        HeroSite(r: r, ym: ym, onMes: onMes, prev: prev, irEntradas: () => irExtratoFiltro('entradas'), irSaidas: () => irExtratoFiltro('saidas')),
        ConferirSite(verCategoria: verCategoria),
        const ComemoracaoSite(),
        e,
        _atalhos(context),
        e,
        PrevisaoSite(r: r, prev: prev, irExtrato: irExtrato, irLimites: irLimites),
      ]),
    );
  }
}

/// Cartão do topo (.hx): mês, saldo em conta, fim do mês, entrou/saiu e limite.
class HeroSite extends StatelessWidget {
  final ResumoMes r;
  final String ym;
  final ValueChanged<String> onMes;
  final ({double aReceber, double faltaPagar}) prev;
  final VoidCallback irEntradas, irSaidas;
  /// No Extrato o cartão é menor: só o mês e entrou/saiu.
  final bool mini;
  const HeroSite({super.key, required this.r, required this.ym, required this.onMes, required this.prev, required this.irEntradas, required this.irSaidas, this.mini = false});

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final emConta = r.emConta;
    final contas = repo.contas;
    String? atu;
    var velho = false;
    if (contas.isNotEmpty) {
      final d = (contas.map((c) => c.data).toList()..sort()).last;
      final dias = diasEntre(d, hojeIso()) - 1;
      velho = dias >= 2;
      atu = dias <= 0 ? 'atualizado hoje' : (dias == 1 ? 'atualizado ontem' : 'atualizado há $dias dias');
    }
    final grande = TextStyle(
      fontFamily: S.fonteNum,
      color: S.ink,
      fontSize: mini ? 44 : 52,
      fontWeight: FontWeight.w600,
      letterSpacing: -1.6,
      height: 1.08,
      fontFeatures: const [FontFeature.tabularFigures()],
      // o número flutua um pouco acima do vidro
      shadows: S.escuro ? const [Shadow(color: Color(0x80000000), offset: Offset(0, 5), blurRadius: 12)] : null,
    );
    final apoio = TextStyle(fontSize: 16, color: S.muted, height: 1.4);
    final olho = ValueListenableBuilder<bool>(
      valueListenable: privacidade,
      builder: (_, o, __) => _Toque(
        onTap: () => definirPrivacidade(!o),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4), child: IconeSite(o ? Ico.olhoFechado : Ico.olho, tam: 18, cor: S.muted)),
      ),
    );
    final cartao = Vidro(
      esp: 5.5,
      bisel: 8,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(mini ? 'Sobra neste mês' : (emConta != null ? 'Em conta' : 'Sobra do mês'), style: TextStyle(fontSize: 17, color: S.muted)),
          if (!mini) olho,
        ]),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: NumeroAnimado(mini ? r.sobra : (emConta ?? r.sobra), formato: brl, style: grande),
        ),
        if (!mini) ...[
          const SizedBox(height: 8),
          _Toque(
            onTap: () => ajustarSaldoConta(context),
            child: Row(children: [
              Flexible(
                child: Text(
                  atu != null ? '$atu · ajustar' : 'informar saldo em conta',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: apoio.copyWith(color: velho ? S.second : S.muted),
                ),
              ),
              const SizedBox(width: 4),
              IconeSite(Ico.dir, tam: 14, cor: velho ? S.second : S.muted),
            ]),
          ),
          if (emConta != null && ym == ymDe(hojeIso())) ...[
            const SizedBox(height: 2),
            Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'Fim do mês: '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: NumeroAnimado(emConta + prev.aReceber - prev.faltaPagar, formato: brl, style: apoio.copyWith(color: S.ink, fontWeight: FontWeight.w600)),
                ),
              ]),
              style: apoio,
            ),
          ],
        ],
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
            child: BlocoValor(
              rotulo: 'Entrou',
              ponto: S.pos,
              onTap: irEntradas,
              valor: NumeroAnimado(r.entrou, formato: brl, style: const TextStyle()),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BlocoValor(
              rotulo: 'Saiu',
              ponto: S.neg,
              onTap: irSaidas,
              valor: NumeroAnimado(r.saiu, formato: brl, style: const TextStyle()),
            ),
          ),
        ]),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TrocaMesMinimal(ym: ym, onMes: onMes),
      const SizedBox(height: 18),
      // arrastar o cartão para os lados também troca o mês
      TrocaMesArrastando(ym: ym, aoTrocar: (d) => onMes(ymAdd(ym, d)), child: cartao),
    ]);
  }
}

/// Atalhos em blocos (2 por linha): ícone num quadrado colorido, nome e uma linha de apoio.
class AtalhosSite extends StatelessWidget {
  final List<(String icone, String titulo, String sub, Color cor, VoidCallback onTap)> itens;
  const AtalhosSite({super.key, required this.itens});
  @override
  Widget build(BuildContext context) {
    final linhas = <Widget>[];
    for (var i = 0; i < itens.length; i += 2) {
      if (i > 0) linhas.add(const SizedBox(height: 16));
      Widget bloco(int k) {
        final it = itens[k];
        return TileAtalho(icone: it.$1, titulo: it.$2, sub: it.$3, cor: it.$4, onTap: it.$5);
      }

      linhas.add(IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: bloco(i)),
        const SizedBox(width: 12),
        Expanded(child: i + 1 < itens.length ? bloco(i + 1) : const SizedBox()),
      ])));
    }
    return Column(children: linhas);
  }
}

/// "Previsão do mês" em vidro: anel do limite com a marca do ideal de hoje,
/// quanto ainda pode gastar, a previsão de fechamento e entradas/saídas/sobra.
class PrevisaoSite extends StatelessWidget {
  final ResumoMes r;
  final ({double aReceber, double faltaPagar}) prev;
  final VoidCallback irExtrato, irLimites;
  const PrevisaoSite({super.key, required this.r, required this.prev, required this.irExtrato, required this.irLimites});

  @override
  Widget build(BuildContext context) {
    final esc = S.escuro;
    final lim = r.limiteTotal, g = r.gastoComLimite;
    final hoje = hojeIso();
    final ymHoje = ymDe(hoje);
    final mesAtual = ymHoje == r.ym, passado = r.ym.compareTo(ymHoje) < 0;
    final fracDia = mesAtual ? int.parse(hoje.substring(8, 10)) / diasNoMes(r.ym) : (passado ? 1.0 : 0.0);
    final uso = lim > 0 ? g / lim : 0.0;
    final ritmo = fracDia > 0 ? uso / fracDia : uso;
    final proj = lim > 0 ? projecaoMes(g, r.ym) : null;
    final restam = diasRestantes(r.ym);
    final folga = lim - g;
    final ideal = lim * fracDia;
    final mes = mesesLongos[int.parse(r.ym.substring(5, 7)) - 1];
    final entradas = r.entrou + (mesAtual ? prev.aReceber : 0), saidas = r.saiu + r.agendado + (mesAtual ? prev.faltaPagar : 0);

    // cores (no claro, versões mais escuras para dar leitura no vidro clarinho)
    final lima = esc ? limaVidro : const Color(0xFF3F6212);
    final menta = esc ? mentaVidro : const Color(0xFF15803D);
    final ambar = esc ? const Color(0xFFF5B544) : const Color(0xFFB45309);
    final vermelho = esc ? const Color(0xFFFF6B6B) : const Color(0xFFDC2626);

    final (titulo, sub) = mesAtual
        ? ('Previsão do mês', '$mes · ${restam <= 1 ? 'último dia' : 'faltam $restam dias'}')
        : (passado ? ('Como foi ${mes.toLowerCase()}', 'Mês fechado') : ('Previsão de ${mes.toLowerCase()}', 'Começa em 1º de ${mes.toLowerCase()}'));

    final (selo, corSelo) = lim <= 0
        ? (null, lima)
        : uso > 1
            ? ('Passou do limite', vermelho)
            : passado
                ? ('Dentro do limite', lima)
                : !mesAtual
                    ? ('Ainda não começou', S.muted)
                    : ritmo <= .9
                        ? ('Tranquilo', lima)
                        : ritmo <= 1.15
                            ? ('No limite do ritmo', ambar)
                            : ('Rápido demais', vermelho);

    final msg = lim <= 0
        ? ''
        : passado
            ? (folga >= 0 ? 'Fechou $mes com ${brl(folga)} de folga no limite.' : 'Fechou $mes ${brl(-folga)} acima do limite.')
            : !mesAtual
                ? 'O mês ainda não começou.'
                : proj != null
                    ? 'No ritmo atual, o mês fecha em ${brl(proj)}${proj > lim ? ', ${brl(proj - lim)} acima do limite.' : ', dentro do limite.'}'
                    : 'O ideal até hoje é ter gasto no máximo ${brl(ideal)}.';

    // os dois números de apoio embaixo do anel
    final (r1, v1, c1) = passado
        ? ('Gastou', brl(g), S.ink)
        : !mesAtual
            ? ('Limite', brl(lim), S.ink)
            : (folga >= 0 ? ('Ainda pode gastar', brl(folga), lima) : ('Passou', brl(-folga), vermelho));
    final (r2, v2) = passado
        ? (folga >= 0 ? ('Sobrou do limite', brl(folga)) : ('Passou', brl(-folga)))
        : !mesAtual
            ? ('Já lançado', brl(g))
            : (folga > 0 && restam > 0 ? ('Por dia, até o fim', brl(folga / restam)) : ('Faltam', restam == 1 ? '1 dia' : '$restam dias'));

    Widget mini(String rot, String val, Color cor) => Container(
          padding: const EdgeInsets.fromLTRB(15, 13, 14, 13),
          decoration: S.poco(raio: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(rot, maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 13, color: S.muted))),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(val, maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -.3, color: cor)),
            ),
          ]),
        );

    // os três do mesmo tamanho: o que couber para o maior
    final tres = [entradas, saidas, entradas - saidas];
    Widget coluna(String rot, double v, Color ponto, Color cor, double tamNum) => Expanded(
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              PontoLuz(ponto, tam: 8.5),
              const SizedBox(width: 6),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(rot, maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 13, color: S.muted)))),
            ]),
            const SizedBox(height: 5),
            Text(brl(v), maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: tamNum, letterSpacing: 0, fontWeight: FontWeight.w600, color: cor)),
          ]),
        );
    Widget fio() => Container(width: 1, height: 34, color: esc ? Colors.white.withValues(alpha: .10) : Colors.black.withValues(alpha: .07));

    return CartaoVidro(
      esp: 5,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(titulo, style: TextStyle(fontFamily: 'Outfit', fontSize: 21, fontWeight: FontWeight.w600, letterSpacing: -.3, color: S.ink, height: 1.2)),
        const SizedBox(height: 3),
        Text(sub, style: TextStyle(fontFamily: 'Outfit', fontSize: 13.5, color: S.muted)),
        if (lim > 0) ...[
          const SizedBox(height: 14),
          Semantics(
            button: true,
            label: 'Limite do mês: ${(uso * 100).round()}% usado. Toque para ver os limites.',
            child: GestureDetector(
              onTap: irLimites,
              behavior: HitTestBehavior.opaque,
              child: AnelLimite(
                uso: uso,
                ideal: mesAtual ? fracDia : null,
                // o selo fica no vão de baixo do anel
                rodape: selo == null
                    ? null
                    : Container(
                        padding: const EdgeInsets.fromLTRB(11, 6.5, 13, 6.5),
                        decoration: botaoVidro(esp: 2, forca: .6, cor: corSelo.withValues(alpha: esc ? .22 : .26)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          PontoLuz(corSelo, tam: 8),
                          const SizedBox(width: 7),
                          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(selo, maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 13, fontWeight: FontWeight.w600, color: corSelo)))),
                        ]),
                      ),
                centro: Column(mainAxisSize: MainAxisSize.min, children: [
                  NumeroAnimado(
                    uso * 100,
                    formato: (v) => '${v.round()}%',
                    style: TextStyle(fontFamily: 'Outfit', fontSize: 52, fontWeight: FontWeight.w700, letterSpacing: -2, color: S.ink, height: 1),
                  ),
                  const SizedBox(height: 4),
                  Text('do limite usado', style: TextStyle(fontFamily: 'Outfit', fontSize: 14, color: S.muted)),
                  const SizedBox(height: 10),
                  Text(brl(g), style: TextStyle(fontFamily: 'Outfit', fontSize: 16, fontWeight: FontWeight.w600, color: S.ink)),
                  Text('de ${brl(lim)}', style: TextStyle(fontFamily: 'Outfit', fontSize: 13, color: S.muted)),
                ]),
              ),
            ),
          ),
          if (mesAtual)
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 2),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(width: 3, height: 13, decoration: BoxDecoration(color: S.ink, borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 8),
                Flexible(child: Text('A marca é o ideal até hoje: ${brl(ideal)}', style: TextStyle(fontFamily: 'Outfit', fontSize: 13, color: S.muted))),
              ]),
            ),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: mini(r1, v1, c1)),
              const SizedBox(width: 10),
              Expanded(child: mini(r2, v2, S.ink)),
            ]),
          ),
          const SizedBox(height: 14),
          Text(msg, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Outfit', fontSize: 14, color: S.ink2, height: 1.45)),
        ] else ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: S.poco(raio: 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Defina um limite para o mês e acompanhe aqui o ritmo dos seus gastos.', style: TextStyle(fontFamily: 'Outfit', fontSize: 14.5, color: S.ink, height: 1.4)),
              const SizedBox(height: 12),
              BotaoPilula('Definir limite', onTap: irLimites),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: S.poco(raio: 22),
          child: LayoutBuilder(builder: (context, k) {
            final t = tamanhoQueCabe(context, [for (final v in tres) brl(v)], const TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w600), (k.maxWidth - 2) / 3 - 12, max: 17);
            return Row(children: [
              coluna('Entradas', entradas, menta, menta, t),
              fio(),
              coluna('Saídas', saidas, vermelho, S.ink, t),
              fio(),
              coluna('Sobra', entradas - saidas, lima, entradas - saidas >= 0 ? lima : vermelho, t),
            ]);
          }),
        ),
        const SizedBox(height: 12),
        Row(children: [
          if (lim > 0) ...[Expanded(child: BotaoPilula('Ver limites', icone: Ico.ajustes, primario: false, altura: 50, onTap: irLimites)), const SizedBox(width: 10)],
          Expanded(child: BotaoPilula('Ver extrato', icone: Ico.lista, primario: false, altura: 50, onTap: irExtrato)),
        ]),
      ]),
    );
  }
}

/// Toque num ponto da linha do tempo: recebimento já lançado abre para
/// corrigir (valor, dia, dividir); o que ainda não entrou abre para marcar.
/// Parcelas de empréstimo vão para a lista completa.
void _tocarRecebimento(BuildContext context, ItemAgenda x, VoidCallback irLista) {
  final r = x.renda;
  if (r == null) return irLista();
  final repo = RepoScope.ler(context);
  StatusRenda? st;
  for (final ym in [ymDe(x.data), ymAdd(ymDe(x.data), -1), ymAdd(ymDe(x.data), 1)]) {
    final s = statusRenda(repo, r, ym);
    if (s != null && (s.rec?.data == x.data || s.data == x.data)) {
      st = s;
      break;
    }
  }
  confirmarRecebido(context, r, st?.data ?? x.data, x.valor, rec: x.recebido ? st?.rec : null);
}

/// "Próximos recebimentos": linha do tempo com até 3 datas.
class RecebimentosSite extends StatelessWidget {
  final VoidCallback irPlanejar;
  const RecebimentosSite({super.key, required this.irPlanejar});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final ag = agendaRecebimentos(repo).take(3).toList();
    return CartaoSite(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Próximos recebimentos', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -.2, color: S.ink, height: 1.3))),
          const SizedBox(width: 8),
          BotaoSm('Ajustar', onTap: irPlanejar),
        ]),
        const SizedBox(height: 14),
        if (ag.isEmpty)
          Text('Cadastre seus recebimentos em Planejar.', style: TextStyle(color: S.muted, fontSize: 12.5))
        else
          Builder(builder: (context) {
            final h = hojeIso();
            final n = ag.length;
            // até onde a linha vai: o centro do último ponto que já passou + parte do caminho até o próximo
            var prog = 0.0;
            for (var k = 0; k < n; k++) {
              if (ag[k].data.compareTo(h) <= 0 || ag[k].recebido) prog = (k + .5) / n;
            }
            final passados = ag.where((x) => x.data.compareTo(h) <= 0 || x.recebido).length;
            if (passados < n) {
              final ini = passados == 0 ? null : ag[passados - 1].data;
              final fim = ag[passados].data;
              final tot = ini == null ? 30 : diasEntre(ini, fim);
              final foi = ini == null ? math.max(0, 30 - diasEntre(h, fim)) : diasEntre(ini, h);
              final parte = tot <= 0 ? 0.0 : (foi / tot).clamp(0.0, 1.0);
              prog = passados == 0 ? .5 / n * parte : prog + parte / n;
            }
            final proximo = ag.indexWhere((x) => !x.recebido && !x.atrasado && x.data.compareTo(h) >= 0);
            return Stack(children: [
            // o trilho que liga os pontos; o gel mostra a parte já percorrida
            Positioned(left: 0, right: 0, top: 68, child: TuboVidro(prog, cor: S.accent, altura: 9)),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var k = 0; k < n; k++)
                Expanded(
                  child: Builder(builder: (_) {
                    final x = ag[k];
                    return _Toque(
                    onTap: () => _tocarRecebimento(context, x, irPlanejar),
                    child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(children: [
                      Text('${x.data.substring(8, 10)}/${x.data.substring(5, 7)}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: S.ink, height: 1.5)),
                      // altura fixa de 2 linhas: os pontos ficam todos na mesma altura da linha
                      SizedBox(
                        height: 35,
                        child: Text(x.nome, maxLines: 2, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: x.atrasado ? S.neg : S.ink2, fontWeight: x.atrasado ? FontWeight.w600 : FontWeight.w400, height: 1.35)),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: x.recebido
                            ? _CheckEstoura(cor: S.pos)
                            : _Ponto(cor: x.atrasado ? S.neg : (k == proximo ? S.accent : S.muted), cheio: x.atrasado, pulsa: k == proximo),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: S.poco(raio: 99, cor: x.atrasado ? S.neg.withValues(alpha: .14) : (x.recebido ? S.pos.withValues(alpha: .14) : null)),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(brl(x.valor), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: x.atrasado ? S.neg : (x.recebido ? S.pos : S.ink2))),
                        ),
                      ),
                    ]),
                  ));
                  }),
                ),
            ]),
          ]);
          }),
        if (ag.any((x) => x.renda != null && !x.recebido && x.data.compareTo(hojeIso()) <= 0)) ...[
          const SizedBox(height: 12),
          Text('Toque num recebimento para marcar que entrou, ou para corrigir se veio junto com outro valor.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: S.muted, height: 1.4)),
        ],
      ]),
    );
  }
}

/// Texto de baixo de uma linha de lançamento, como no site ("Mercado · Débito").
String subLancSite(Repo repo, Lanc l) {
  if (l.ehInvest) return 'Investido';
  if (l.ehEntrada) return catEntrada(l.e!.cat).nome;
  final g = l.g!;
  final cc = g.d['cartao'];
  if (cc is String) {
    final c = repo.porId(cc);
    if (c != null) return '${catGasto(g.cat).nome} · Cartão ${c['nome'] ?? ''}';
  }
  return '${catGasto(g.cat).nome} · ${g.pag}';
}

/// Valor com sinal, como no site: "− R$ 48,90" / "+ R$ 150,00".
String valorLancSite(Lanc l) => l.ehEntrada
    ? '${l.valor < 0 ? '−' : '+'} ${brl(l.valor.abs())}'
    : (l.ehGasto ? '− ${brl(l.valor)}' : brl(l.valor));

/// Lançamento que abre "o que foi esse dinheiro?" em vez do formulário:
/// transferência entre suas contas (que chegou) ou parte de um depósito dividido.
bool abreClassificar(Lanc l) => l.ehEntrada && ((l.e!.entreContas && l.e!.valor > 0) || l.e!.d['div'] is String);

/// Abre o lançamento: formulário ou, para transferências e divisões, a folha
/// "o que foi esse dinheiro?".
void abrirLancamento(BuildContext context, Lanc l) => abreClassificar(l) ? abrirClassificar(context, l.e!) : abrirFormLanc(context, doc: l.doc);

Widget linhaLancSite(BuildContext context, Repo repo, Lanc l, {VoidCallback? onTap}) {
  final e = l.e;
  final transf = e != null && e.entreContas;
  final pend = e != null && transfPendente(e);
  return LinhaTxSite(
    cat: l.ehEntrada ? catEntrada(l.e!.cat) : (l.ehGasto ? catGasto(l.g!.cat) : catGasto('outros')),
    entrada: l.ehEntrada,
    titulo: transf ? (e!.valor >= 0 ? 'Transferência de outra conta sua' : 'Transferência para outra conta sua') : l.desc,
    sub: pend
        ? 'Toque para conferir: foi salário, vale, 13º ou só troca de conta?'
        : (transf ? 'Entre suas contas · não conta como ${e!.valor >= 0 ? 'entrada' : 'gasto'}' : subLancSite(repo, l)),
    corSub: pend ? S.neg : null,
    valor: valorLancSite(l),
    corValor: transf ? S.muted : (l.ehEntrada ? S.pos : null),
    conferir: pend,
    onTap: onTap ?? () => abrirLancamento(context, l),
  );
}

/// Toque com leve encolhida, como os botões do site (:active scale).
class _Toque extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _Toque({required this.child, this.onTap});
  @override
  State<_Toque> createState() => _ToqueState();
}

class _ToqueState extends State<_Toque> {
  bool baixo = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => setState(() => baixo = true),
        onTapCancel: () => setState(() => baixo = false),
        onTapUp: (_) => setState(() => baixo = false),
        onTap: widget.onTap,
        child: AnimatedScale(scale: baixo ? .94 : 1, duration: const Duration(milliseconds: 120), child: widget.child),
      );
}


/// Ponto da linha do tempo; o próximo recebimento pulsa de leve.
class _Ponto extends StatefulWidget {
  final Color cor;
  final bool cheio, pulsa;
  const _Ponto({required this.cor, required this.cheio, required this.pulsa});
  @override
  State<_Ponto> createState() => _PontoState();
}

class _PontoState extends State<_Ponto> with SingleTickerProviderStateMixin {
  late final AnimationController an = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  bool _roda = false;

  // pulsa uma batida sim, outra não
  void _bate(int n) {
    if (n.isEven) an.forward(from: 0);
  }

  void _ajustar() {
    final roda = widget.pulsa && animacoesLigadas(context);
    if (roda == _roda) return;
    _roda = roda;
    roda ? Compasso.entrar(_bate) : Compasso.sair(_bate);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(_Ponto old) {
    super.didUpdateWidget(old);
    _ajustar();
  }

  @override
  void dispose() {
    if (_roda) Compasso.sair(_bate);
    an.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: an,
        builder: (_, __) => Stack(alignment: Alignment.center, children: [
          if (widget.pulsa)
            Container(
              width: 16 + 14 * an.value,
              height: 16 + 14 * an.value,
              decoration: BoxDecoration(shape: BoxShape.circle, color: widget.cor.withValues(alpha: .28 * (1 - an.value))),
            ),
          SizedBox.square(
            dimension: 18,
            child: DecoratedBox(
              decoration: gemaVidro(widget.cor, esp: 2, forca: .6),
              child: widget.cheio ? null : Center(child: SizedBox.square(dimension: 7, child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: S.solido)))),
            ),
          ),
        ]),
      );
}

/// Recebimento que já entrou: a bolinha vira um check verde com um "estouro".
class _CheckEstoura extends StatelessWidget {
  final Color cor;
  const _CheckEstoura({required this.cor});
  @override
  Widget build(BuildContext context) {
    final liga = animacoesLigadas(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: liga ? 0 : 1, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.elasticOut,
      builder: (_, v, __) => Transform.scale(
        scale: v,
        child: DecoratedBox(
          decoration: gemaVidro(cor, esp: 2),
          child: const Center(child: Icon(Icons.check_rounded, size: 15, color: Colors.white)),
        ),
      ),
    );
  }
}


/// Comemoração: mês anterior fechado dentro do limite e objetivos alcançados.
/// O confete sai uma vez só; o cartão fica até a pessoa fechar.
class ComemoracaoSite extends StatefulWidget {
  const ComemoracaoSite({super.key});
  @override
  State<ComemoracaoSite> createState() => _ComemoracaoSiteState();
}

class _ComemoracaoSiteState extends State<ComemoracaoSite> {
  bool soltou = false;

  List<(String chave, String titulo, String texto)> _motivos(Repo repo) {
    final out = <(String, String, String)>[];
    final hoje = hojeIso();
    final ant = ymAdd(ymDe(hoje), -1);
    if (int.parse(hoje.substring(8, 10)) <= 10) {
      final r = ResumoMes.de(repo, ant);
      final lim = r.limiteTotal, g = r.gastoComLimite;
      if (lim > 0 && g > 0 && g <= lim) {
        final mes = mesesLongos[int.parse(ant.substring(5)) - 1];
        out.add(('lim:$ant', '$mes fechou dentro do limite!', 'Você gastou ${brl(g)} de ${brl(lim)} e sobraram ${brl(lim - g)}.'));
      }
    }
    final objs = objetivosDe(repo);
    if (objs.isNotEmpty) {
      final c = calcularCarteira(repo);
      for (final o in objs) {
        final p = progressoDe(o, c);
        if (p.concluido) out.add(('obj:${o.id}', 'Objetivo alcançado: ${o.nome}!', 'Você chegou a ${brl(p.atual)} de ${brl(o.alvo)}.'));
      }
    }
    final fechados = repo.lista('comemorou.fechado').toSet();
    return out.where((m) => !fechados.contains(m.$1)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final ms = _motivos(repo);
    if (ms.isEmpty) return const SizedBox.shrink();
    final jaSoltou = repo.lista('comemorou').toSet();
    final novos = ms.where((m) => !jaSoltou.contains(m.$1)).toList();
    if (novos.isNotEmpty && !soltou) {
      soltou = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        soltarConfete(context);
        await repo.guardarLista('comemorou', {...jaSoltou, ...novos.map((m) => m.$1)}.toList());
      });
    }
    final m = ms.first;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Vidro(
        padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Gema(cor: Color(0xFFC2F23C), tam: 50, child: Icon(Icons.emoji_events_outlined, color: Color(0xFF131416), size: 24)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.$2, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: S.ink, height: 1.3)),
              const SizedBox(height: 3),
              Text(m.$3, style: TextStyle(fontSize: 14.5, color: S.muted, height: 1.4)),
            ]),
          ),
          const SizedBox(width: 6),
          BotaoRedondo(
            icone: IcoM.fechar,
            tam: 34,
            tooltip: 'Fechar',
            corIcone: S.muted,
            onTap: () => repo.guardarLista('comemorou.fechado', {...repo.lista('comemorou.fechado'), m.$1}.toList()),
          ),
        ]),
      ),
    );
  }
}
