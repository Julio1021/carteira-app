import 'package:flutter/material.dart';

import '../dados/categorias.dart';
import '../dados/modelos.dart';
import '../dados/planejar.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/site.dart';
import '../dados/repo.dart';
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import '../widgets/minimal.dart';

const coresCartao = ['#820ad1', '#ff7a00', '#00a868', '#1f6feb', '#cc092f', '#3a3f5e', '#c9a227', '#e8467c'];

Color corDe(String hex) {
  final h = hex.replaceAll('#', '');
  return Color(int.tryParse('FF${h.padLeft(6, '0').substring(0, 6)}', radix: 16) ?? 0xFF820AD1);
}

/// Cartões no formato do site: pílulas dos cartões, o cartão escolhido, a
/// fatura (com as outras faturas em pílulas) e o que já está comprometido.
class TelaCartoes extends StatefulWidget {
  final String? inicial;
  const TelaCartoes({super.key, this.inicial});
  @override
  State<TelaCartoes> createState() => _TelaCartoesState();
}

/// Abre direto num cartão (atalhos antigos).
class TelaCartao extends StatelessWidget {
  final String id;
  const TelaCartao({super.key, required this.id});
  @override
  Widget build(BuildContext context) => TelaCartoes(inicial: id);
}

const _icoLapis = '<path d="M12 20h9"/><path d="M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z"/>';
const _icoSol = '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>';

class _TelaCartoesState extends State<TelaCartoes> {
  late String? selId = widget.inicial;
  String? fat;

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final ccs = cartoes(repo);
    final c = ccs.isEmpty ? null : ccs.firstWhere((x) => x.id == selId, orElse: () => ccs.first);
    return Scaffold(
      backgroundColor: S.fundoTela,
      appBar: const BarraTopo(titulo: 'Cartões de crédito'),
      body: ComNevoa(child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 44), children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none, // a fileira vai até a beirada da tela
          child: Row(children: [
            for (final x in ccs) Padding(padding: const EdgeInsets.only(right: 8, bottom: 3), child: _pilulaCartao(x, x.id == c?.id)),
            Padding(padding: const EdgeInsets.only(bottom: 3), child: ChipVidro(avatar: const Icon(Icons.add_rounded), label: const Text('Novo cartão'), onPressed: () => abrirFolha(context, const FormCartao()))),
          ]),
        ),
        const SizedBox(height: 16),
        if (c == null)
          CartaoSite(
            padding: const EdgeInsets.all(18),
            child: Text('Cadastre seus cartões para ver a fatura atual, o limite disponível e as parcelas dos próximos meses.', style: TextStyle(color: S.ink2, fontSize: 15, height: 1.45)),
          )
        else
          ..._conteudo(context, repo, c, ccs),
      ])),
    );
  }

  List<Widget> _conteudo(BuildContext context, Repo repo, CartaoCredito c, List<CartaoCredito> ccs) {
          final r = resumoCartao(repo, c);
    final sel = r.faturas.firstWhere((f) => f.ym == (fat ?? r.atual), orElse: () => r.faturaAtual);
    return [
      _CartaoGrande(c: c, r: r),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: BotaoSite('Compra', icone: Ico.mais, onTap: () => abrirFolha(context, FormCompra(cartao: c)))),
        const SizedBox(width: 10),
        Expanded(child: BotaoSite('Editar cartão', icone: _icoLapis, primario: false, onTap: () => abrirFolha(context, FormCartao(doc: c.d)))),
      ]),
      const SizedBox(height: 20),
      _fatura(context, repo, c, r, sel),
      const SizedBox(height: 18),
      _Comprometido(ccs: ccs),
    ];
  }

  Widget _pilulaCartao(CartaoCredito x, bool on) => ChipVidro(
        avatar: PontoLuz(corDe(x.cor), tam: 12),
        label: Text(x.nome),
        selected: on,
        onPressed: () => setState(() {
          selId = x.id;
          fat = null;
        }),
      );

  Widget _fatura(BuildContext context, Repo repo, CartaoCredito c, ResumoCartao r, Fatura sel) {
    final porCat = <String, double>{};
    for (final it in sel.itens) {
      porCat[it.cat] = (porCat[it.cat] ?? 0) + it.valor;
    }
    final cats = porCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final corSt = switch (sel.st) { 'aberta' => S.accent, 'paga' => S.pos, 'vencida' => S.neg, _ => S.ink2 };
    final pags = repo.doTipo('cpag').where((p) => p['cartao'] == c.id && p['fat'] == sel.ym).toList();
    return CartaoSite(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Fatura de ${mesLongo(sel.ym).toLowerCase()}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -.2, color: S.ink, height: 1.3)),
        const SizedBox(height: 2),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'Fecha ${dataCurta(sel.fech)} · vence ${dataCurta(sel.venc)} · '),
            TextSpan(text: sel.stTexto, style: TextStyle(fontWeight: FontWeight.w600, color: corSt)),
          ]),
          style: TextStyle(fontSize: 14, color: S.muted, height: 1.4),
        ),
        const SizedBox(height: 14),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(brl(sel.total), style: TextStyle(fontSize: 34, fontWeight: FontWeight.w600, letterSpacing: -.9, height: 1.15, color: S.ink))),
        if (sel.pago > 0) Text('Pago ${brl(sel.pago)} · falta ${brl(sel.falta)}', style: TextStyle(color: S.pos, fontSize: 14.5, fontWeight: FontWeight.w500)),
        if (sel.itens.any((i) => i.prevista)) Text('Inclui parcelas previstas, que ainda vão entrar.', style: TextStyle(color: S.muted, fontSize: 14)),
        const SizedBox(height: 16),
        FilaLado([
          for (final f in r.faturas)
            ChipVidro(
              selected: f.ym == sel.ym,
              label: Text('${mesesAbr[int.parse(f.ym.substring(5)) - 1]}/${f.ym.substring(2, 4)}${f.ym == r.atual ? ' · atual' : ''}'),
              onPressed: () => setState(() => fat = f.ym),
            ),
        ]),
        if (sel.falta > 0 && sel.st != 'futura') ...[
          const SizedBox(height: 16),
          BotaoPilula('Registrar pagamento', icone: Ico.certo, primario: false, altura: 52, onTap: () => _pagar(context, c, sel)),
        ],
        if (cats.isNotEmpty) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: S.poco(raio: 20),
            child: Column(children: [
              for (final e in cats)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    PontoLuz(catGasto(e.key).cor, tam: 10),
                    const SizedBox(width: 9),
                    Expanded(child: Text(catGasto(e.key).nome, style: TextStyle(fontSize: 14.5, color: S.ink2))),
                    Text(brl(e.value), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: S.ink)),
                  ]),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 8),
        if (sel.itens.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text('Nenhuma compra nesta fatura.', style: TextStyle(color: S.muted, fontSize: 14.5)))
        else
          for (final (k, it) in sel.itens.indexed) ...[
            if (k > 0) const Sulco(antes: 54),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: it.g == null ? null : () => _opcoesCompra(context, it),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(children: [
                  Opacity(opacity: it.prevista ? .55 : 1, child: IconeCatSite(catGasto(it.cat), tam: 40)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(it.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, height: 1.3, color: S.ink)),
                      const SizedBox(height: 1),
                      Text(
                        [if (it.g != null) dataCurta(it.g!.data), catGasto(it.cat).nome, if (it.parcN != null && it.parcN! > 1) 'parcela ${it.parcI}/${it.parcN}', if (it.prevista) 'prevista'].join(' · '),
                        style: TextStyle(color: it.prevista ? S.accent : S.muted, fontSize: 13.5, height: 1.35),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Text(brl(it.valor), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: it.prevista ? S.muted : S.ink)),
                ]),
              ),
            ),
          ],
        if (pags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Pagamentos desta fatura', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: S.ink)),
          for (final p in pags)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [
                Icon(Icons.check_circle_rounded, color: S.pos, size: 20),
                const SizedBox(width: 9),
                Expanded(child: Text('${brl(numD(p['valor']))} em ${dataBr(str(p['data'], sel.venc))}', style: TextStyle(fontSize: 14.5, color: S.ink))),
                BotaoSm('Desfazer', seta: false, onTap: () async {
                  if (await confirmar(context, 'Desfazer este pagamento?', 'O valor volta a faltar na fatura.', sim: 'Desfazer')) await repo.apagar(str(p['id']));
                }),
              ]),
            ),
        ],
      ]),
    );
  }

  Future<void> _pagar(BuildContext context, CartaoCredito c, Fatura f) async {
    final vc = TextEditingController(text: valorCampo(f.falta));
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => JanelaVidro(
        title: Text('Pagar fatura de ${mesLongo(f.ym).toLowerCase()}'),
        content: CampoValor(vc, rotulo: 'Valor pago', autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(clipBehavior: Clip.none, onPressed: () => Navigator.pop(d, true), child: const Text('Registrar')),
        ],
      ),
    );
    final v = lerValor(vc.text);
    if (ok != true || v == null || v <= 0 || !context.mounted) return;
    await RepoScope.ler(context).salvar({
      'kind': 'cpag',
      'id': novoId('cp'),
      'cartao': c.id,
      'fat': f.ym,
      'valor': (v * 100).round() / 100,
      'data': hojeIso(),
      'criado': DateTime.now().millisecondsSinceEpoch,
    });
    if (context.mounted) avisar(context, 'Pagamento de ${brl(v)} registrado.');
  }

  Future<void> _opcoesCompra(BuildContext context, ItemFatura it) async {
    final repo = RepoScope.ler(context);
    final g = it.g!;
    final parcelada = it.parcN != null && it.parcN! > 1;
    final escolha = await folhaOuJanela<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: TituloFolha(g.desc)),
            Padding(padding: const EdgeInsets.fromLTRB(4, 2, 4, 12), child: Text('${brl(g.valor)} · ${dataBr(g.data)}', style: TextStyle(fontSize: 15, color: S.muted))),
            OpcaoFolha(icone: Ico.lixo, cor: S.neg, titulo: parcelada ? 'Excluir só esta parcela' : 'Excluir compra', onTap: () => Navigator.pop(c, 'uma')),
            if (parcelada) OpcaoFolha(icone: Ico.lixo, cor: S.neg, titulo: 'Excluir todas as parcelas', onTap: () => Navigator.pop(c, 'todas')),
          ]),
        ),
      ),
    );
    if (escolha == null) return;
    final ids = escolha == 'todas' ? idsDaCompra(repo, g) : [g.id];
    await repo.apagarVarios(ids);
    if (context.mounted) avisar(context, ids.length > 1 ? '${ids.length} parcelas excluídas.' : 'Compra excluída.');
  }
}

/// O cartão: uma lâmina de vidro na cor do banco, com fatura atual, limite e
/// melhor dia de compra.
class _CartaoGrande extends StatelessWidget {
  final CartaoCredito c;
  final ResumoCartao r;
  const _CartaoGrande({required this.c, required this.r});
  @override
  Widget build(BuildContext context) {
    final f = r.faturaAtual;
    final cor = corDe(c.cor);
    final hoje = DateTime.parse(hojeIso());
    final dias = DateTime.parse(f.fech).difference(hoje).inDays;
    const branco = Colors.white;
    final suave = Colors.white.withValues(alpha: .80);
    return Vidro(
      escuro: true,
      esp: 6,
      bisel: 10,
      forca: 1.1,
      cor: cor.withValues(alpha: .66),
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(c.nome, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 20, letterSpacing: -.2, color: branco))),
          // chip
          Container(
            width: 42,
            height: 31,
            decoration: const VidroDeco(ReceitaVidro(tipo: TipoVidro.gema, escuro: true, raio: 8, esp: 1.5, bisel: 4, forca: .3, cor: Color(0xFFE2BF6B))),
            child: CustomPaint(painter: _LinhasChip()),
          ),
        ]),
        const SizedBox(height: 24),
        Text('Fatura atual · ${mesLongo(f.ym).toLowerCase()}', style: TextStyle(color: suave, fontSize: 14.5)),
        const SizedBox(height: 1),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(brl(f.total), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w600, letterSpacing: -1.2, height: 1.12, color: branco, shadows: [Shadow(color: Color(0x59000000), offset: Offset(0, 4), blurRadius: 10)])),
        ),
        const SizedBox(height: 4),
        Text(
          dias > 0
              ? 'Fecha em $dias dia${dias == 1 ? '' : 's'} (${dataCurta(f.fech)}) · vence ${dataCurta(f.venc)}'
              : 'Fechou em ${dataCurta(f.fech)} · vence ${dataCurta(f.venc)}',
          style: TextStyle(color: suave, fontSize: 14, height: 1.35),
        ),
        if (c.limite > 0) ...[
          const SizedBox(height: 18),
          TuboVidro(r.usado / c.limite, cor: branco, altura: 11, escuro: true),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text('Usado\n${brl(r.usado)}', style: TextStyle(color: suave, fontSize: 14, height: 1.4))),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: 'Disponível de ${brl(c.limite)}\n'),
                TextSpan(text: brl(r.disponivel ?? 0), style: const TextStyle(fontWeight: FontWeight.w600, color: branco)),
              ]),
              textAlign: TextAlign.right,
              style: TextStyle(color: suave, fontSize: 14, height: 1.4),
            ),
          ]),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
          decoration: const VidroDeco(ReceitaVidro(tipo: TipoVidro.poco, escuro: true, raio: 20, esp: 0)),
          child: Row(children: [
            const IconeSite(_icoSol, tam: 17, cor: branco),
            const SizedBox(width: 11),
            Expanded(child: Text('Melhor dia de compra: ${c.fecha}. Só paga no vencimento seguinte.', style: TextStyle(color: suave, fontSize: 14, height: 1.35))),
          ]),
        ),
      ]),
    );
  }
}

/// Os contatos do chip do cartão.
class _LinhasChip extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0x8A6B4E12);
    final m = Rect.fromCenter(center: s.center(Offset.zero), width: s.width * .34, height: s.height * .42);
    canvas.drawRRect(RRect.fromRectAndRadius(m, const Radius.circular(4)), p);
    for (final y in [s.height * .36, s.height * .64]) {
      canvas.drawLine(Offset(3, y), Offset(m.left, y), p);
      canvas.drawLine(Offset(m.right, y), Offset(s.width - 3, y), p);
    }
    canvas.drawLine(Offset(s.width / 2, 3), Offset(s.width / 2, m.top), p);
    canvas.drawLine(Offset(s.width / 2, m.bottom), Offset(s.width / 2, s.height - 3), p);
  }

  @override
  bool shouldRepaint(_LinhasChip o) => false;
}

/// Faturas de todos os cartões nos próximos 12 meses.
class _Comprometido extends StatelessWidget {
  final List<CartaoCredito> ccs;
  const _Comprometido({required this.ccs});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final por = <String, double>{};
    String? inicio;
    for (final c in ccs) {
      final r = resumoCartao(repo, c);
      if (inicio == null || r.atual.compareTo(inicio) < 0) inicio = r.atual;
      for (final f in r.faturas) {
        if (f.st == 'paga') continue;
        por[f.ym] = (por[f.ym] ?? 0) + f.falta;
      }
    }
    final ini = inicio ?? ymDe(hojeIso());
    final yms = [for (var i = 0; i < 12; i++) ymAdd(ini, i)];
    final max = yms.fold<double>(0, (a, y) => (por[y] ?? 0) > a ? por[y]! : a);
    final depois = yms.skip(1).fold<double>(0, (a, y) => a + (por[y] ?? 0));
    return CartaoSite(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const CabecalhoSite('Já comprometido nos próximos meses', sub: 'Faturas de todos os cartões, com as parcelas que ainda vão vir'),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(brl(depois), style: TextStyle(fontSize: 30, fontWeight: FontWeight.w600, letterSpacing: -.7, height: 1.15, color: S.ink))),
        Text('depois da fatura atual', style: TextStyle(fontSize: 14.5, color: S.muted)),
        const SizedBox(height: 14),
        for (final y in yms)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              SizedBox(width: 58, child: Text('${mesesAbr[int.parse(y.substring(5)) - 1]}/${y.substring(2, 4)}', style: TextStyle(fontSize: 14.5, color: S.ink2))),
              Expanded(child: Barra(max > 0 ? (por[y] ?? 0) / max : 0, cor: S.accent, altura: 10)),
              SizedBox(
                width: 100,
                child: Text((por[y] ?? 0) > 0 ? brl(por[y]!) : '—', textAlign: TextAlign.right, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: S.ink)),
              ),
            ]),
          ),
      ]),
    );
  }
}

class FormCompra extends StatefulWidget {
  final CartaoCredito cartao;
  const FormCompra({super.key, required this.cartao});
  @override
  State<FormCompra> createState() => _FormCompraState();
}

class _FormCompraState extends State<FormCompra> {
  final descC = TextEditingController(), valorC = TextEditingController();
  int parc = 1;
  String data = hojeIso(), cat = 'compras';
  String? erro;

  @override
  void dispose() {
    descC.dispose();
    valorC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = lerValor(valorC.text) ?? 0;
    final f0 = widget.cartao.faturaDe(data);
    return CorpoFolha([
      TituloFolha('Compra no ${widget.cartao.nome}'),
      const SizedBox(height: 12),
      CampoValor(valorC, rotulo: 'Valor total', grande: true, erro: erro),
      const SizedBox(height: 12),
      TextField(controller: descC, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Descrição', hintText: 'Ex.: Geladeira')),
      const Rotulo('Parcelas'),
      DropdownButtonFormField<int>(
        initialValue: parc,
        isExpanded: true,
        dropdownColor: G.fundo2,
        decoration: const InputDecoration(),
        items: [for (var q = 1; q <= 24; q++) DropdownMenuItem(value: q, child: Text(q == 1 ? 'À vista' : '$q vezes'))],
        onChanged: (x) => setState(() => parc = x ?? 1),
      ),
      if (parc > 1 && v > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text('$parc × ${brl(v / parc)}', style: TextStyle(color: G.lavanda, fontWeight: FontWeight.w600))),
      const Rotulo('Data da compra'),
      CampoData(data: data, onMudar: (x) => setState(() => data = x)),
      Padding(padding: const EdgeInsets.only(top: 12), child: Text('Entra na fatura de ${mesLongo(f0).toLowerCase()}', style: TextStyle(color: G.apagado, fontSize: 14))),
      const Rotulo('Categoria'),
      DropdownButtonFormField<String>(
        initialValue: cat,
        isExpanded: true,
        dropdownColor: G.fundo2,
        decoration: const InputDecoration(),
        items: [for (final c in categoriasGasto) DropdownMenuItem(value: c.id, child: Row(children: [Icon(c.icone, size: 18, color: c.cor), const SizedBox(width: 10), Text(c.nome)]))],
        onChanged: (x) => setState(() => cat = x ?? cat),
      ),
      const SizedBox(height: 16),
      FilledButton(
        clipBehavior: Clip.none,
        onPressed: () async {
          final val = lerValor(valorC.text), desc = descC.text.trim();
          if (val == null || val <= 0) return setState(() => erro = 'Informe o valor.');
          final docs = docsCompra(widget.cartao, desc: desc.isEmpty ? catGasto(cat).nome : desc, valor: val, parcelas: parc, data: data, cat: cat);
          await RepoScope.ler(context).salvarVarios(docs);
          if (!context.mounted) return;
          Navigator.pop(context);
          avisar(context, parc > 1 ? 'Compra lançada em $parc parcelas.' : 'Compra lançada.');
        },
        child: const Text('Lançar compra'),
      ),
    ]);
  }
}

class FormCartao extends StatefulWidget {
  final Doc? doc;
  const FormCartao({super.key, this.doc});
  @override
  State<FormCartao> createState() => _FormCartaoState();
}

class _FormCartaoState extends State<FormCartao> {
  late final CartaoCredito? base = widget.doc == null ? null : CartaoCredito(widget.doc!);
  late final nomeC = TextEditingController(text: base?.nome ?? '');
  late final bancoC = TextEditingController(text: base?.banco ?? '');
  late final limC = TextEditingController(text: base != null && base!.limite > 0 ? valorCampo(base!.limite) : '');
  late int fecha = base?.fecha ?? 3, vence = base?.vence ?? 10;
  late String cor = base?.cor ?? coresCartao.first;

  @override
  void dispose() {
    nomeC.dispose();
    bancoC.dispose();
    limC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CorpoFolha([
      TituloFolha(base != null ? 'Editar cartão' : 'Novo cartão', onExcluir: base != null ? _excluir : null),
      const SizedBox(height: 12),
      TextField(controller: nomeC, decoration: const InputDecoration(labelText: 'Nome do cartão', hintText: 'Ex.: Nubank, Inter')),
      const SizedBox(height: 12),
      TextField(controller: bancoC, decoration: const InputDecoration(labelText: 'Banco (opcional)')),
      const SizedBox(height: 12),
      CampoValor(limC, rotulo: 'Limite (opcional)'),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: CampoDia(dia: fecha, rotulo: 'Fecha no dia', onMudar: (v) => setState(() => fecha = v))),
        const SizedBox(width: 10),
        Expanded(child: CampoDia(dia: vence, rotulo: 'Vence no dia', onMudar: (v) => setState(() => vence = v))),
      ]),
      const Rotulo('Cor'),
      Wrap(spacing: 11, runSpacing: 12, children: [
        for (final c in coresCartao)
          Vidro(
            tipo: TipoVidro.gema,
            raio: 21,
            esp: 3,
            cor: corDe(c),
            largura: 42,
            altura: 42,
            onTap: () => setState(() => cor = c),
            child: c == cor ? const Icon(Icons.check_rounded, size: 22, color: Colors.white) : null,
          ),
      ]),
      const SizedBox(height: 18),
      FilledButton(
        clipBehavior: Clip.none,
        onPressed: () async {
          final nome = nomeC.text.trim();
          if (nome.isEmpty) return avisar(context, 'Dê um nome ao cartão.');
          final lim = lerValor(limC.text) ?? 0;
          await RepoScope.ler(context).salvar({
            ...?widget.doc,
            'kind': 'cartao',
            'id': base?.id ?? novoId('cc'),
            'nome': nome,
            'banco': bancoC.text.trim(),
            'limite': lim > 0 ? (lim * 100).round() / 100 : 0,
            'fecha': fecha,
            'vence': vence,
            'desde': widget.doc?['desde'] ?? hojeIso(),
            'cor': cor,
            'criado': base?.criado ?? DateTime.now().millisecondsSinceEpoch,
          });
          if (!context.mounted) return;
          Navigator.pop(context);
          avisar(context, base != null ? 'Cartão atualizado.' : 'Cartão $nome adicionado.');
        },
        child: Text(base != null ? 'Salvar alterações' : 'Adicionar cartão'),
      ),
    ]);
  }

  Future<void> _excluir() async {
    final b = base!;
    if (!await confirmar(context, 'Excluir o cartão ${b.nome}?', 'O cartão, as compras e os pagamentos de fatura dele serão apagados.')) return;
    if (!mounted) return;
    final repo = RepoScope.ler(context);
    await repo.apagarVarios([
      b.id,
      ...repo.gastos.where((g) => g.d['cartao'] == b.id).map((g) => g.id),
      ...repo.doTipo('cpag').where((p) => p['cartao'] == b.id).map((p) => str(p['id'])),
    ]);
    if (!mounted) return;
    Navigator.pop(context);
    avisar(context, 'Cartão excluído.');
  }
}
