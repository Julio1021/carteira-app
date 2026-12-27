import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/categorias.dart';
import '../dados/modelos.dart';
import '../dados/planejar.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/site.dart';
import '../dados/resumo.dart';
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import '../widgets/minimal.dart';

/// Cartão "Contas a pagar" da aba Planejar.
class CartaoContas extends StatefulWidget {
  const CartaoContas({super.key});
  @override
  State<CartaoContas> createState() => _CartaoContasState();
}

class _CartaoContasState extends State<CartaoContas> {
  String ym = ymDe(hojeIso());
  bool verAtrasadas = false, verPagas = false;

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final temContas = repo.doTipo('pagar').isNotEmpty;
    final m = mesContas(repo, ym);
    final ab = m.abertas;
    final atr = ab.where((i) => i.st == 'atrasada').toList();
    final pct = m.total > 0 ? m.pago / m.total : 0.0;
    final grupos = <(String, String, Color)>[
      ('atrasada', 'Atrasadas', S.neg),
      ('hoje', 'Vencem hoje', S.second),
      ('breve', 'Próximos 7 dias', S.ink2),
      ('futura', ym == ymDe(hojeIso()) ? 'Mais adiante' : 'A pagar', S.ink2),
    ];
    final emConta = repo.contas.isEmpty ? null : saldoEmConta(repo);
    TextStyle b([Color? c]) => TextStyle(fontWeight: FontWeight.w600, color: c ?? S.ink);
    final antTot = m.atrasoAnt.fold<double>(0, (a, i) => a + i.valor);
    final sobra = emConta == null ? null : emConta - m.falta;
    return CartaoSite(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Contas a pagar', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -.2, color: S.ink, height: 1.3)),
              Text(temContas ? mesLongo(ym) : 'Aluguel, luz, internet e boletos', style: TextStyle(fontSize: 14, color: S.muted, height: 1.4)),
            ]),
          ),
          const SizedBox(width: 10),
          BotaoSm('Nova conta', seta: false, onTap: () => abrirFolha(context, const FormConta())),
        ]),
        if (!temContas) ...[
          const SizedBox(height: 12),
          Text('O app mostra o que vence primeiro, avisa o que está atrasado e calcula quanto falta pagar.', style: TextStyle(color: S.ink2, fontSize: 14.5, height: 1.45)),
        ] else ...[
          const SizedBox(height: 16),
          // resumo: um número só, explicado
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
            decoration: S.poco(raio: 22, cor: atr.isNotEmpty ? S.neg.withValues(alpha: .10) : null),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text('Falta pagar', style: TextStyle(fontSize: 14.5, color: S.muted))),
                Text('${ab.length} conta${ab.length == 1 ? '' : 's'}', style: TextStyle(fontSize: 14.5, color: S.ink2)),
              ]),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(brl(m.falta), style: TextStyle(fontSize: 34, fontWeight: FontWeight.w600, letterSpacing: -.9, height: 1.15, color: S.ink)),
              ),
              if (atr.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(children: [
                  PontoLuz(S.neg),
                  const SizedBox(width: 7),
                  Text('${atr.length} atrasada${atr.length > 1 ? 's' : ''}', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: S.neg)),
                ]),
              ],
              const SizedBox(height: 13),
              TuboVidro(pct, cor: S.pos, altura: 11),
              const SizedBox(height: 10),
              Text.rich(TextSpan(children: [
                TextSpan(text: 'Pagou ${brl(m.pago)} de ${brl(m.total)} das contas de ${mesesLongos[int.parse(ym.substring(5)) - 1].toLowerCase()}'),
                if (antTot > 0) TextSpan(text: '. Mais ${brl(antTot)} atrasados de meses anteriores', style: b(S.neg)),
                const TextSpan(text: '.'),
              ]), style: TextStyle(fontSize: 14, color: S.ink2, height: 1.45)),
              if (sobra != null && ym == ymDe(hojeIso()))
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: sobra >= 0 ? 'Pagando tudo, sobram ' : 'Pagando tudo, faltam '),
                    TextSpan(text: brl(sobra.abs()), style: b(sobra >= 0 ? S.pos : S.neg)),
                    const TextSpan(text: ' em conta.'),
                  ]), style: TextStyle(fontSize: 14, color: S.ink2, height: 1.45)),
                ),
            ]),
          ),
          for (final (st, nome, cor) in grupos)
            if (ab.any((i) => i.st == st)) ...[
              const SizedBox(height: 20),
              Row(children: [
                Expanded(child: Text(nome, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: cor))),
                Text('${ab.where((i) => i.st == st).length} · ${brl(ab.where((i) => i.st == st).fold<double>(0, (a, i) => a + i.valor))}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: cor)),
              ]),
              const SizedBox(height: 6),
              for (final (k, i) in ab.where((i) => i.st == st).indexed) ...[if (k > 0) const Sulco(antes: 58), LinhaConta(i)],
            ],
          if (m.pagas.isNotEmpty) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: () => setState(() => verPagas = !verPagas),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Expanded(
                    child: Text.rich(TextSpan(children: [
                      const TextSpan(text: 'Pagas'),
                      TextSpan(text: '   ${m.pagas.length} · ${brl(m.pagas.fold<double>(0, (a, i) => a + i.valor))}', style: const TextStyle(fontWeight: FontWeight.w500)),
                    ]), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: S.pos)),
                  ),
                  IconeSite(verPagas ? '<path d="M18 15l-6-6-6 6"/>' : Ico.baixo, tam: 16, cor: S.muted),
                ]),
              ),
            ),
            if (verPagas) for (final (k, i) in m.pagas.indexed) ...[if (k > 0) const Sulco(antes: 58), LinhaConta(i)],
          ],
          if (ab.isEmpty && m.pagas.isEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Nenhuma conta em ${mesLongo(ym).toLowerCase()}.', style: TextStyle(color: S.muted))),
        ],
      ]),
    );
  }
}

const _icoLapis = '<path d="M12 20h9"/><path d="M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z"/>';

/// Uma conta na lista, com o botão Pagar e a sugestão de gasto encontrado.
class LinhaConta extends StatelessWidget {
  final InstConta i;
  const LinhaConta(this.i, {super.key});

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final pago = i.st == 'pago';
    final atr = i.st == 'atrasada';
    final corSt = switch (i.st) { 'atrasada' => S.neg, 'hoje' => S.second, 'pago' => S.pos, _ => S.muted };
    final meta = <String>[
      catGasto(i.b.cat).nome,
      i.b.pag,
    ].join(' · ');
    final mesAnt = !pago && i.ym.compareTo(ymDe(hojeIso())) < 0;
    final mes = mesesLongos[int.parse(i.venc.substring(5, 7)) - 1].substring(0, 3).toLowerCase();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 46,
            height: 48,
            decoration: atr || pago ? botaoVidro(raio: 15, esp: 2, forca: .6, cor: (atr ? S.neg : S.pos).withValues(alpha: .28)) : S.poco(raio: 15),
            alignment: Alignment.center,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(i.venc.substring(8, 10), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1, color: S.ink)),
              const SizedBox(height: 3),
              Text(mes, style: TextStyle(fontSize: 11.5, height: 1, color: atr || pago ? S.ink : S.muted)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: i.b.nome),
                if (i.b.rep == 'parcelas') TextSpan(text: ' ${i.n}/${i.b.parc}', style: TextStyle(fontWeight: FontWeight.w500, color: S.muted)),
              ]), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: S.ink, height: 1.3)),
              const SizedBox(height: 1),
              Text(i.statusTexto + (mesAnt ? ' (mês anterior)' : ''), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: corSt, height: 1.35)),
            ]),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(brl(i.valor), style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: S.ink, height: 1.3)),
            if (i.b.variavel && !pago) Text('estimado', style: TextStyle(fontSize: 13, color: S.muted, height: 1.35)),
          ]),
        ]),
        Padding(
          padding: const EdgeInsets.only(left: 58, top: 9),
          child: Row(children: [
            Expanded(child: Text(meta, style: TextStyle(fontSize: 13.5, color: S.muted, height: 1.35))),
            const SizedBox(width: 8),
            BotaoRedondo(icone: _icoLapis, tam: 38, corIcone: S.muted, tooltip: 'Editar conta', onTap: () => abrirFolha(context, FormConta(doc: i.b.d))),
            const SizedBox(width: 8),
            if (!pago)
              BotaoSm('Pagar', seta: false, primario: true, onTap: () => abrirFolha(context, FolhaPagar(i)))
            else if (i.fonte != 'extrato')
              BotaoSm('Desfazer', seta: false, onTap: () async {
                if (!await confirmar(context, 'Desfazer pagamento?', '${i.b.nome} volta a ficar em aberto${i.p?['criouGasto'] == true ? ' e o gasto lançado junto é apagado' : ''}.', sim: 'Desfazer')) return;
                final ids = [i.idPagto, if (i.p?['criouGasto'] == true && i.p?['gasto'] is String) i.p!['gasto'] as String];
                await repo.apagarVarios(ids);
                if (context.mounted) avisar(context, 'Pagamento desfeito.');
              }),
          ]),
        ),
        if (!pago && i.sug != null)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
            decoration: S.poco(raio: 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 2), child: IconeSite('<path d="M10 13a5 5 0 0 0 7.5.5l3-3a5 5 0 0 0-7-7l-1.7 1.7"/><path d="M14 11a5 5 0 0 0-7.5-.5l-3 3a5 5 0 0 0 7 7l1.7-1.7"/>', tam: 14, cor: S.accent)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    const TextSpan(text: 'Já foi paga? Encontrei '),
                    TextSpan(text: i.sug!.desc, style: const TextStyle(fontWeight: FontWeight.w600)),
                    TextSpan(text: ' de ${brl(i.sug!.valor)} em ${dataCurta(i.sug!.data)}.'),
                  ]), style: TextStyle(fontSize: 14, color: S.ink2, height: 1.45)),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                BotaoSm('Sim, é esta', seta: false, onTap: () async {
                  await repo.salvarVarios(docsVincular(i, i.sug!));
                  if (context.mounted) avisar(context, '${i.b.nome} marcada como paga.');
                }),
                const SizedBox(width: 8),
                BotaoSm('Não é', seta: false, onTap: () => repo.salvar(docRejeitar(i, i.sug!.id))),
              ]),
            ]),
          ),
      ]),
    );
  }
}

/// Folha "Pagar conta": valor, data, lançar nos gastos ou vincular a um gasto existente.
class FolhaPagar extends StatefulWidget {
  final InstConta i;
  const FolhaPagar(this.i, {super.key});
  @override
  State<FolhaPagar> createState() => _FolhaPagarState();
}

class _FolhaPagarState extends State<FolhaPagar> {
  late final valorC = TextEditingController(text: valorCampo(widget.i.valor));
  late String data = hojeIso().compareTo('${widget.i.ym}-01') < 0 ? widget.i.venc : hojeIso();
  late bool lancar = widget.i.b.chave.isEmpty;
  String? erro;

  @override
  void dispose() {
    valorC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final perto = gastosParecidos(repo, widget.i);
    return CorpoFolha([
      TituloFolha('Pagar ${widget.i.b.nome}'),
      Text('Vencimento ${dataBr(widget.i.venc)}', style: TextStyle(color: G.apagado)),
      const SizedBox(height: 14),
      CampoValor(valorC, rotulo: 'Valor pago', grande: true, erro: erro),
      const Rotulo('Data do pagamento'),
      CampoData(data: data, onMudar: (v) => setState(() => data = v)),
      const SizedBox(height: 6),
      LinhaChave(
        contentPadding: EdgeInsets.zero,
        value: lancar,
        onChanged: (v) => setState(() => lancar = v),
        title: const Text('Lançar também nos gastos'),
        subtitle: Text(
          widget.i.b.chave.isNotEmpty ? 'Desligado porque esta conta é reconhecida no extrato: ao importar, o gasto entra sozinho.' : 'Cria o gasto no extrato do mês, já ligado a esta conta.',
          style: TextStyle(color: G.apagado),
        ),
      ),
      const SizedBox(height: 12),
      FilledButton.icon(
        clipBehavior: Clip.none,
        icon: const Icon(Icons.check_rounded),
        label: const Text('Confirmar pagamento'),
        onPressed: () async {
          final v = lerValor(valorC.text);
          if (v == null || v <= 0) {
            setState(() => erro = 'Informe o valor pago.');
            return;
          }
          await repo.salvarVarios(docsPagamento(widget.i, (v * 100).round() / 100, data, lancarGasto: lancar));
          HapticFeedback.lightImpact();
          if (!context.mounted) return;
          Navigator.pop(context);
          avisar(context, '${widget.i.b.nome} paga${lancar ? ' e lançada nos gastos' : ''}.');
        },
      ),
      if (perto.isNotEmpty) ...[
        const Rotulo('Já está nos seus gastos? Vincule em vez de lançar de novo:'),
        Wrap(spacing: 8, runSpacing: 10, children: [
          for (final g in perto)
            ChipVidro(
              avatar: Icon(catGasto(g.cat).icone),
              label: Text('${g.desc} · ${brl(g.valor)} · ${dataCurta(g.data)}'),
              onPressed: () async {
                await repo.salvarVarios(docsVincular(widget.i, g));
                if (!context.mounted) return;
                Navigator.pop(context);
                avisar(context, '${widget.i.b.nome} marcada como paga.');
              },
            ),
        ]),
      ],
    ]);
  }
}

/// Formulário de conta a pagar (nova ou editar).
class FormConta extends StatefulWidget {
  final Doc? doc;
  const FormConta({super.key, this.doc});
  @override
  State<FormConta> createState() => _FormContaState();
}

class _FormContaState extends State<FormConta> {
  final nomeC = TextEditingController(), valorC = TextEditingController(), chaveC = TextEditingController();
  String rep = 'mensal';
  int dia = 10, cada = 1, parc = 2;
  String ini = ymDe(hojeIso());
  String data = hojeIso();
  String cat = 'contas', pag = 'Boleto';
  bool variavel = false;
  String? erro;

  ContaPagar? get base => widget.doc == null ? null : ContaPagar(widget.doc!);

  @override
  void initState() {
    super.initState();
    final b = base;
    if (b != null) {
      nomeC.text = b.nome;
      valorC.text = valorCampo(b.valor);
      chaveC.text = b.chave;
      rep = b.rep;
      dia = b.dia;
      cada = b.cada;
      parc = b.parc < 2 ? 2 : b.parc;
      ini = b.ini == '0000-00' ? ini : b.ini;
      data = b.data ?? data;
      cat = b.cat;
      pag = b.pag;
      variavel = b.variavel;
    }
  }

  @override
  void dispose() {
    nomeC.dispose();
    valorC.dispose();
    chaveC.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final nome = nomeC.text.trim(), v = lerValor(valorC.text);
    if (nome.isEmpty) return setState(() => erro = 'Informe o nome da conta.');
    if (v == null || v <= 0) return setState(() => erro = 'Informe o valor, como 150,00.');
    final repo = RepoScope.ler(context);
    final doc = <String, dynamic>{
      ...?widget.doc,
      'kind': 'pagar',
      'id': base?.id ?? novoId('pg'),
      'nome': nome,
      'valor': (v * 100).round() / 100,
      'rep': rep,
      'cat': cat,
      'pag': pag,
      'chave': chaveC.text.trim(),
      'variavel': variavel,
      'criado': base?.criado ?? DateTime.now().millisecondsSinceEpoch,
    };
    doc.remove('data');
    doc.remove('parc');
    if (rep == 'mensal') {
      doc['dia'] = dia;
      doc['ini'] = ini;
      if (cada > 1) {
        doc['cada'] = cada;
      } else {
        doc.remove('cada');
      }
    } else if (rep == 'parcelas') {
      doc.remove('cada');
      doc.remove('fim');
      doc['dia'] = dia;
      doc['ini'] = ini;
      doc['parc'] = parc;
    } else {
      doc.remove('cada');
      doc.remove('fim');
      doc['data'] = data;
      doc['dia'] = int.parse(data.substring(8, 10));
      doc['ini'] = ymDe(data);
    }
    await repo.salvar(doc);
    if (!mounted) return;
    Navigator.pop(context);
    avisar(context, base != null ? 'Conta atualizada.' : '$nome adicionada às contas a pagar.');
  }

  Future<void> _excluir() async {
    final b = base!;
    if (!await confirmar(context, 'Excluir ${b.nome}?', 'A conta e o histórico de pagamentos dela serão apagados. Os gastos lançados continuam no extrato.')) return;
    if (!mounted) return;
    final repo = RepoScope.ler(context);
    await repo.apagarVarios([b.id, ...repo.doTipo('pagto').where((p) => p['conta'] == b.id).map((p) => str(p['id']))]);
    if (!mounted) return;
    Navigator.pop(context);
    avisar(context, 'Conta excluída.');
  }

  Future<void> _encerrar() async {
    final b = base!;
    final mesAnt = ymAdd(ymDe(hojeIso()), -1);
    await RepoScope.ler(context).salvar({...b.d, 'fim': b.fim == null ? mesAnt : ''});
    if (!mounted) return;
    Navigator.pop(context);
    avisar(context, b.fim == null ? '${b.nome} encerrada: não aparece mais a partir deste mês.' : '${b.nome} reaberta.');
  }

  @override
  Widget build(BuildContext context) {
    return CorpoFolha([
      TituloFolha(base != null ? 'Editar conta' : 'Nova conta', onExcluir: base != null ? _excluir : null),
      const SizedBox(height: 12),
      TextField(controller: nomeC, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Nome', hintText: 'Ex.: Aluguel, Luz, Internet')),
      const SizedBox(height: 12),
      CampoValor(valorC, rotulo: variavel ? 'Valor aproximado' : 'Valor'),
      if (erro != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(erro!, style: TextStyle(color: G.neg))),
      const Rotulo('Repete?'),
      Opcoes<String>(itens: const [('mensal', 'Todo mês'), ('parcelas', 'Parcelado'), ('unica', 'Uma vez')], valor: rep, onMudar: (v) => setState(() => rep = v)),
      const SizedBox(height: 14),
      if (rep == 'unica') ...[
        Text('Vencimento', style: TextStyle(fontWeight: FontWeight.w600, color: G.texto2)),
        const SizedBox(height: 8),
        CampoData(data: data, onMudar: (v) => setState(() => data = v), comOntem: false),
      ] else ...[
        Row(children: [
          Expanded(child: CampoDia(dia: dia, onMudar: (v) => setState(() => dia = v))),
          const SizedBox(width: 10),
          Expanded(
            child: rep == 'parcelas'
                ? DropdownButtonFormField<int>(
                    initialValue: parc,
                    isExpanded: true,
                    dropdownColor: G.fundo2,
                    decoration: const InputDecoration(labelText: 'Parcelas'),
                    items: [for (var q = 2; q <= 60; q++) DropdownMenuItem(value: q, child: Text('$q vezes'))],
                    onChanged: (v) => setState(() => parc = v ?? parc),
                  )
                : DropdownButtonFormField<int>(
                    initialValue: const [1, 2, 3, 6, 12].contains(cada) ? cada : 1,
                    isExpanded: true,
                    dropdownColor: G.fundo2,
                    decoration: const InputDecoration(labelText: 'Frequência'),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('Todo mês')),
                      DropdownMenuItem(value: 2, child: Text('A cada 2 meses')),
                      DropdownMenuItem(value: 3, child: Text('A cada 3 meses')),
                      DropdownMenuItem(value: 6, child: Text('A cada 6 meses')),
                      DropdownMenuItem(value: 12, child: Text('Uma vez por ano')),
                    ],
                    onChanged: (v) => setState(() => cada = v ?? 1),
                  ),
          ),
        ]),
        const SizedBox(height: 12),
        CampoMes(ym: ini, rotulo: rep == 'parcelas' ? 'Primeira parcela em' : 'A partir de', onMudar: (v) => setState(() => ini = v)),
      ],
      const Rotulo('Categoria'),
      DropdownButtonFormField<String>(
        initialValue: cat,
        isExpanded: true,
        dropdownColor: G.fundo2,
        decoration: const InputDecoration(),
        items: [
          for (final c in categoriasGasto)
            DropdownMenuItem(value: c.id, child: Row(children: [Icon(c.icone, size: 18, color: c.cor), const SizedBox(width: 10), Text(c.nome)])),
        ],
        onChanged: (v) => setState(() => cat = v ?? cat),
      ),
      const Rotulo('Como costuma pagar'),
      Opcoes<String>(itens: [for (final p in formasPagamento) (p, p)], valor: pag, onMudar: (v) => setState(() => pag = v)),
      const SizedBox(height: 14),
      TextField(
        controller: chaveC,
        decoration: const InputDecoration(labelText: 'Como aparece no extrato (opcional)', hintText: 'Ex.: VIVO, ENEL, CONDOMINIO', helperText: 'Quando um gasto com esse nome aparecer, a conta fica paga sozinha.'),
      ),
      LinhaChave(
        contentPadding: EdgeInsets.zero,
        value: variavel,
        onChanged: (v) => setState(() => variavel = v),
        title: const Text('Valor muda todo mês'),
        subtitle: const Text('Como luz e água: o app usa o último valor pago como estimativa.'),
      ),
      const SizedBox(height: 12),
      FilledButton(clipBehavior: Clip.none, onPressed: _salvar, child: Text(base != null ? 'Salvar alterações' : 'Adicionar conta')),
      if (base != null && base!.rep == 'mensal') ...[
        const SizedBox(height: 8),
        OutlinedButton(clipBehavior: Clip.none, onPressed: _encerrar, child: Text(base!.fim == null ? 'Encerrar esta conta (parou de pagar)' : 'Reabrir esta conta')),
      ],
    ]);
  }
}
