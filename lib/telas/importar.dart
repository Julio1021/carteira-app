import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../dados/categorias.dart';
import '../dados/importar.dart';
import '../dados/inter.dart';
import '../dados/modelos.dart';
import '../dados/pdf_texto.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import '../widgets/site.dart';
import '../widgets/minimal.dart';

Future<Uint8List?> _escolherArquivo() async {
  final f = await FilePicker.pickFile(type: FileType.any);
  if (f == null) return null;
  return f.readAsBytes();
}

String _texto(Uint8List b) {
  try {
    return utf8.decode(b);
  } catch (_) {
    return latin1.decode(b);
  }
}

// =====================================================================
// Extrato do banco (OFX)
// =====================================================================

class TelaImportarExtrato extends StatefulWidget {
  const TelaImportarExtrato({super.key});
  @override
  State<TelaImportarExtrato> createState() => _TelaImportarExtratoState();
}

class _TelaImportarExtratoState extends State<TelaImportarExtrato> {
  Ofx? ofx;
  String nome = '';
  String dono = '';
  final over = <String, String>{};
  bool pularDup = true, verIgn = false, ocupado = false;
  final donoC = TextEditingController();

  @override
  void dispose() {
    donoC.dispose();
    super.dispose();
  }

  Future<void> _abrir() async {
    final b = await _escolherArquivo();
    if (b == null) return;
    final t = _texto(b);
    if (!t.toUpperCase().contains('<STMTTRN>') && !t.toUpperCase().contains('<OFX>')) {
      if (mounted) avisar(context, 'Esse arquivo não parece um extrato OFX. No app do banco, exporte o extrato no formato OFX.');
      return;
    }
    final o = lerOfx(t);
    if (!mounted) return;
    final repo = RepoScope.ler(context);
    final conta = repo.porId(contaIdOfx(o));
    final d = conta != null && conta['dono'] is String ? conta['dono'] as String : adivinhaDono(o.tx);
    setState(() {
      ofx = o;
      dono = d;
      donoC.text = d;
      over.clear();
    });
  }

  Future<void> _importar(PlanoImport p) async {
    final repo = RepoScope.ler(context);
    setState(() => ocupado = true);
    final docs = docsImportacao(repo, ofx!, p, dono: dono, over: over, pularDup: pularDup);
    final ni = docs.where((d) => d['kind'] == 'invest').length;
    if (p.apagarEntradas.isNotEmpty) await repo.apagarVarios(p.apagarEntradas);
    await repo.salvarVarios([...docs, ...p.salvarDocs]);
    if (!mounted) return;
    final ng = docs.where((d) => d['kind'] == 'gasto').length, ne = docs.where((d) => d['kind'] == 'entrada').length;
    setState(() {
      ocupado = false;
      ofx = null;
    });
    avisar(context, '$ng gasto(s), $ne entrada(s)${ni > 0 ? ' e $ni investimento(s)' : ''} importados.');
  }

  Future<void> _trocarCat(ItemImport x, bool entrada) async {
    final cats = entrada ? categoriasEntrada : categoriasGasto;
    final v = await folhaOuJanela<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .75),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(14, 0, 14, 20), children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: TituloFolha(x.desc)),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 3, 4, 12),
              child: Text('Vale para todos deste estabelecimento, agora e nas próximas importações.', style: TextStyle(fontSize: 14.5, color: S.muted, height: 1.4)),
            ),
            for (final cat in cats)
              OpcaoFolha(frente: IconeCatSite(cat, entrada: entrada, tam: 42), titulo: cat.nome, fim: cat.id == x.cat ? IconeSite(Ico.certo, tam: 19, cor: S.accent) : null, onTap: () => Navigator.pop(c, cat.id)),
            OpcaoFolha(iconData: Icons.block_rounded, titulo: 'Não é gasto (ignorar)', onTap: () => Navigator.pop(c, 'ignorar')),
          ]),
        ),
      ),
    );
    if (v != null) setState(() => over[entrada ? 'E|${x.ch}' : x.ch] = v);
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final o = ofx;
    return Scaffold(
      appBar: const BarraTopo(titulo: 'Importar extrato'),
      body: ComNevoa(child: o == null ? _inicio(repo) : _previa(repo, o)),
    );
  }

  Widget _inicio(dynamic repo) {
    final feitas = importacoesFeitas(RepoScope.of(context));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 44), children: [
      Cartao(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Traga os gastos e entradas do banco de uma vez', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.3)),
          const SizedBox(height: 6),
          Text(
              'No app do banco (Inter, Nubank, Mercado Pago…), exporte o extrato da conta no formato OFX e escolha o arquivo aqui. O app separa gastos e entradas, sugere a categoria, reconhece salário e vale, pagamento de fatura e transferências entre suas contas, e não duplica o que já foi importado ou lançado à mão.',
              style: TextStyle(fontSize: 15, color: G.texto2, height: 1.45)),
          const SizedBox(height: 18),
          FilledButton.icon(clipBehavior: Clip.none, onPressed: _abrir, icon: const Icon(Icons.file_open_outlined), label: const Text('Escolher arquivo OFX')),
        ]),
      ),
      if (feitas.isNotEmpty) ...[
        const Rotulo('Extratos importados'),
        CaixaLista([
          for (final f in feitas)
            ListTile(
              title: Text('${f.n} lançamento(s)', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${dataBr(f.ini)} a ${dataBr(f.fim)}${f.quando > 0 ? ' · importado em ${dataBr(isoDe(DateTime.fromMillisecondsSinceEpoch(f.quando)))}' : ''}', style: TextStyle(color: G.apagado, fontSize: 12.5)),
              trailing: BotaoSm('Desfazer', seta: false, onTap: () async {
                  final r = RepoScope.ler(context);
                  if (!await confirmar(context, 'Desfazer esta importação?', 'Apaga os ${f.n} lançamentos que vieram desse arquivo. O que você lançou à mão continua.', sim: 'Desfazer')) return;
                  await r.apagarVarios([for (final d in [...r.doTipo('gasto'), ...r.doTipo('entrada'), ...r.doTipo('invest'), ...r.doTipo('cpag')]) if (d['imp'] == f.id) str(d['id'])]);
                  if (mounted) avisar(this.context, 'Importação desfeita.');
                }),
            ),
        ]),
      ],
    ]);
  }

  Widget _previa(dynamic repo, Ofx o) {
    final rp = RepoScope.of(context);
    final propInv = propriasSaoInvestimento(rp);
    final p = planoImport(rp, o, dono: dono, over: over, propInvest: propInv);
    final gastos = p.gastos.where((x) => x.cat != 'ignorar').toList();
    final entram = gastos.where((x) => !(x.dup && pularDup)).toList();
    final ents = p.entradas.where((x) => x.cat != 'ignorar' && x.cat != 'proprias').toList();
    final props = p.entradas.where((x) => x.cat == 'proprias').toList();
    final candidatos = candidatosDono(o.tx);
    return Stack(children: [
      ListView(padding: EdgeInsets.fromLTRB(16, 4, 16, 118 + MediaQuery.paddingOf(context).bottom), children: [
        Cartao(
          destaque: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nomeBanco(o), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text('${o.inicio != null ? dataBr(o.inicio!) : '?'} a ${o.fim != null ? dataBr(o.fim!) : '?'} · ${o.tx.length} movimentações', style: TextStyle(fontSize: 14.5, color: G.texto2, height: 1.4)),
            if (o.saldo != null) Text('Saldo em ${dataBr(o.saldoData!)}: ${brl(o.saldo!)} (atualiza "Em conta")', style: TextStyle(color: G.texto2, fontSize: 14, height: 1.4)),
            const SizedBox(height: 16),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _Num('${entram.length}', 'gastos novos')),
              Expanded(child: _Num('${ents.length}', 'entradas')),
              if (props.isNotEmpty) Expanded(child: _Num('${props.length}', 'entre contas')),
              if (p.invest.isNotEmpty) Expanded(child: _Num('${p.invest.length}', 'investidos')),
              Expanded(child: _Num('${p.jaImportados}', 'já estavam')),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        Cartao(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Seu nome no extrato', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 3),
            Text('Pix entre suas próprias contas aparecem separados e não contam como gasto nem entrada. Depois você confere se algum foi salário, vale ou 13º.', style: TextStyle(color: G.apagado, fontSize: 14, height: 1.4)),
            const SizedBox(height: 14),
            TextField(controller: donoC, decoration: const InputDecoration(hintText: 'Nome completo, como aparece no Pix'), onSubmitted: (v) => setState(() => dono = v.trim())),
            if (candidatos.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 10, children: [
                for (final c in candidatos)
                  ChipVidro(
                    selected: nomeIgual(c.nome, dono),
                    label: Text(c.nome),
                    onSelected: (_) => setState(() {
                      dono = c.nome;
                      donoC.text = c.nome;
                    }),
                  ),
              ]),
            ],
          ]),
        ),
        if (p.duplicados > 0) ...[
          const SizedBox(height: 14),
          Cartao(padding: const EdgeInsets.symmetric(vertical: 6), child: LinhaChave(
            value: pularDup,
            onChanged: (v) => setState(() => pularDup = v),
            title: Text('Pular ${p.duplicados} que parecem já lançados à mão'),
            subtitle: const Text('Mesmo dia e mesmo valor de um gasto que você já tinha lançado.'),
          )),
        ],
        if (gastos.isNotEmpty) ...[
          const Rotulo('Gastos (toque para trocar a categoria)'),
          CaixaLista([
            for (final x in gastos)
              ListTile(
                onTap: () => _trocarCat(x, false),
                leading: IconeCategoria(catGasto(x.cat), tam: 40),
                title: Text(x.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: x.dup && pularDup ? G.apagado : G.texto)),
                subtitle: Text('${dataCurta(x.t.data)} · ${catGasto(x.cat).nome}${x.dup ? ' · já lançado?' : ''}', style: TextStyle(color: x.dup ? G.alerta : G.apagado, fontSize: 13.5)),
                trailing: Text(brl(-x.valor), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, decoration: x.dup && pularDup ? TextDecoration.lineThrough : null)),
              ),
          ]),
        ],
        if (ents.isNotEmpty) ...[
          const Rotulo('Entradas'),
          CaixaLista([
            for (final x in ents)
              ListTile(
                onTap: x.ch.startsWith('__') ? null : () => _trocarCat(x, true),
                leading: IconeCategoria(catEntrada(x.cat), tam: 40),
                title: Text(x.desc, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text('${dataCurta(x.t.data)} · ${catEntrada(x.cat).nome}', style: TextStyle(color: G.apagado, fontSize: 13.5)),
                trailing: Text(brl(x.valor, sinal: true), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: G.pos)),
              ),
          ]),
        ],
        if (props.isNotEmpty) ...[
          const Rotulo('Entre suas contas (você confere depois)'),
          CaixaLista([
            for (final x in props)
              ListTile(
                leading: IconeCategoria(catEntrada('proprias'), tam: 40),
                title: Text(x.valor >= 0 ? 'De outra conta sua' : 'Para outra conta sua', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${dataCurta(x.t.data)} · não conta como ${x.valor >= 0 ? 'entrada' : 'gasto'}', style: TextStyle(color: G.apagado, fontSize: 13.5)),
                trailing: Text('${x.valor >= 0 ? '+' : '−'} ${brl(x.valor.abs())}', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: G.apagado)),
              ),
          ]),
        ],
        if (p.propSaidas > 0) ...[
          const SizedBox(height: 14),
          Cartao(padding: const EdgeInsets.symmetric(vertical: 6), child: LinhaChave(
            value: propInv,
            onChanged: (v) => rp.salvar(docPropriasInvest(rp, v)),
            title: Text('Os ${p.propSaidas} Pix para suas próprias contas foram para investir'),
            subtitle: const Text('Ex.: mandar dinheiro para o Nubank ou o Mercado Pago para aplicar. Ligado, eles aparecem como Investido. A escolha fica salva para as próximas importações.'),
          )),
        ],
        if (p.invest.isNotEmpty) ...[
          const Rotulo('Investido (não conta como gasto)'),
          CaixaLista([
            for (final x in p.invest)
              ListTile(
                leading: IconeCategoria(x.cat == 'resgate' ? catResgate : catInvestido, tam: 40),
                title: Text(x.desc, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text('${dataCurta(x.t.data)} · ${x.cat == 'resgate' ? 'Resgate' : 'Aplicação'}', style: TextStyle(color: G.apagado, fontSize: 13.5)),
                trailing: Text('${x.cat == 'resgate' ? '←' : '→'} ${brl(x.valor)}', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: G.lavanda)),
              ),
          ]),
        ],
        if (p.ignorados.isNotEmpty) ...[
          const Rotulo('Ficaram de fora'),
          CaixaLista([
            for (final e in p.ignorados.entries)
              ListTile(dense: true, title: Text(e.key), trailing: Text('${e.value.n} · ${brl(e.value.v)}', style: TextStyle(color: G.apagado))),
          ]),
        ],
      ]),
      // a lista passa por trás da barra de vidro
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: VidroFlutuante(
          folha: true,
          raio: 30,
          alfa: S.escuro ? .74 : .82,
          desfoque: 20,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Row(children: [
                Expanded(flex: 2, child: BotaoPilula('Cancelar', primario: false, altura: 54, onTap: ocupado ? null : () => setState(() => ofx = null))),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: BotaoPilula(
                    ocupado ? 'Importando…' : 'Importar ${entram.length + ents.length + p.invest.length}',
                    altura: 54,
                    carregando: ocupado,
                    onTap: ocupado || (entram.isEmpty && ents.isEmpty && p.invest.isEmpty && p.pagFatura.isEmpty) ? null : () => _importar(p),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _Num extends StatelessWidget {
  final String n, t;
  const _Num(this.n, this.t);
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(n, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600)),
        Text(t, textAlign: TextAlign.center, style: TextStyle(color: G.apagado, fontSize: 13, height: 1.25)),
      ]);
}

// =====================================================================
// Investimentos do Inter (PDF)
// =====================================================================

class TelaImportarInter extends StatefulWidget {
  const TelaImportarInter({super.key});
  @override
  State<TelaImportarInter> createState() => _TelaImportarInterState();
}

class _TelaImportarInterState extends State<TelaImportarInter> {
  Uint8List? pdf;
  ExtratoInter? ex;
  List<GrupoInter> grupos = [];
  String modo = 'separado';
  String? alvo; // null = criar "Inter"
  String? erro;
  bool ocupado = false;
  final saldoC = TextEditingController();

  @override
  void dispose() {
    saldoC.dispose();
    super.dispose();
  }

  Future<void> _abrir({String? senha}) async {
    final b = senha == null ? await _escolherArquivo() : pdf;
    if (b == null) return;
    setState(() {
      ocupado = true;
      erro = null;
      pdf = b;
    });
    try {
      final pgs = textoDoPdf(b, senha: senha);
      final e = lerExtratoInter(pgs);
      if (e.rows.isEmpty) {
        setState(() {
          ocupado = false;
          erro = 'Não encontrei movimentações nesse PDF. Confira se é o "Extrato de movimentações" de investimentos do Inter.';
        });
        return;
      }
      if (!mounted) return;
      final repo = RepoScope.ler(context);
      final inter = ativoInter(repo);
      final temFilhos = inter != null && repo.doTipo('ativo').any((a) => a['pai'] == inter.id && a['oculto'] != true);
      final temLanc = inter != null && repo.doTipo('lanc').any((l) => l['ativo'] == inter.id);
      setState(() {
        ex = e;
        grupos = interPorTipo(e.rows);
        alvo = inter?.id;
        modo = temLanc && !temFilhos ? 'junto' : 'separado';
        ocupado = false;
        pdf = null;
      });
    } on SenhaPdf catch (s) {
      setState(() => ocupado = false);
      if (!mounted) return;
      final c = TextEditingController();
      final v = await showDialog<String>(
        context: context,
        builder: (d) => JanelaVidro(
          title: Text(s.errada ? 'Senha incorreta' : 'PDF com senha'),
          content: TextField(controller: c, autofocus: true, obscureText: true, decoration: const InputDecoration(labelText: 'Senha do arquivo', helperText: 'No Inter, costuma ser parte do seu CPF.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
            FilledButton(clipBehavior: Clip.none, onPressed: () => Navigator.pop(d, c.text), child: const Text('Abrir')),
          ],
        ),
      );
      if (v != null && v.isNotEmpty) await _abrir(senha: v);
    } catch (_) {
      setState(() {
        ocupado = false;
        erro = 'Não foi possível ler o PDF. Verifique se o arquivo abre normalmente.';
      });
    }
  }

  Future<void> _importar() async {
    final repo = RepoScope.ler(context);
    setState(() => ocupado = true);
    final docs = docsImportInter(repo, ex!, grupos, modo: modo, alvo: alvo, saldoFinal: lerValor(saldoC.text));
    await repo.salvarVarios(docs);
    if (!mounted) return;
    setState(() {
      ocupado = false;
      ex = null;
    });
    avisar(context, 'Importação concluída: ${docs.where((d) => d['kind'] == 'lanc').length} lançamento(s).');
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final e = ex;
    final feitas = importacoesInter(repo);
    final topos = repo.doTipo('ativo').where((a) => a['oculto'] != true && a['pai'] == null).toList();
    return Scaffold(
      appBar: const BarraTopo(titulo: 'Investimentos do Inter'),
      body: ComNevoa(child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 44), children: [
        if (e == null) ...[
          Cartao(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Importe o extrato de movimentações', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.3)),
              const SizedBox(height: 6),
              Text('No app do Inter: Investimentos → Extrato de movimentações → escolha o período → exportar PDF. O app lê as aplicações e os resgates e monta o histórico de cada tipo (CDB, LCI/LCA, Tesouro…).',
                  style: TextStyle(fontSize: 15, color: G.texto2, height: 1.45)),
              const SizedBox(height: 18),
              FilledButton.icon(clipBehavior: Clip.none, onPressed: ocupado ? null : _abrir, icon: const Icon(Icons.picture_as_pdf_outlined), label: Text(ocupado ? 'Lendo o PDF…' : 'Escolher PDF')),
              if (erro != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(erro!, style: TextStyle(color: G.neg))),
            ]),
          ),
          if (feitas.isNotEmpty) ...[
            const Rotulo('Importações feitas'),
            CaixaLista([
              for (final f in feitas)
                ListTile(
                  title: Text('${f.lanc} lançamento(s)', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(f.quando > 0 ? 'em ${dataBr(isoDe(DateTime.fromMillisecondsSinceEpoch(f.quando)))}' : '', style: TextStyle(color: G.apagado)),
                  trailing: BotaoSm('Desfazer', seta: false, onTap: () async {
                      if (!await confirmar(context, 'Desfazer esta importação?', 'Apaga os ativos e lançamentos que vieram desse PDF.', sim: 'Desfazer')) return;
                      await repo.apagarVarios(idsDaImportacaoInter(repo, f.id));
                    }),
                ),
            ]),
          ],
        ] else ...[
          Cartao(
            destaque: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${e.rows.length} movimentações', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              Text('${e.inicio != null ? dataBr(e.inicio!) : '?'} a ${e.fim != null ? dataBr(e.fim!) : '?'}${e.posicaoTotal != null && e.posicaoTotal!.isFinite ? ' · posição total ${brl(e.posicaoTotal!)}' : ''}',
                  style: TextStyle(color: G.texto2)),
            ]),
          ),
          const Rotulo('O que encontrei'),
          CaixaLista([
            for (final g in grupos)
              ListTile(
                title: Text(g.tipo.nome),
                subtitle: Text('Aplicado ${brl(g.aplicado)} · resgatado ${brl(g.resgatado)}${g.ganho != 0 ? ' · rendeu ${brl(g.ganho, sinal: true)}' : ''}', style: TextStyle(color: G.apagado, fontSize: 13.5)),
                trailing: Text(brl(g.saldoFinal), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
          ]),
          const Rotulo('Onde guardar'),
          Opcoes<String>(itens: const [('separado', 'Um ativo por tipo'), ('junto', 'Tudo num ativo só')], valor: modo, onMudar: (v) => setState(() => modo = v)),
          const SizedBox(height: 10),
          DropdownButtonFormField<String?>(
            initialValue: alvo,
            isExpanded: true,
            dropdownColor: G.fundo2,
            decoration: InputDecoration(labelText: modo == 'junto' ? 'Ativo' : 'Dentro do ativo'),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Criar novo "Inter"')),
              for (final a in topos) DropdownMenuItem<String?>(value: str(a['id']), child: Text(str(a['nome']))),
            ],
            onChanged: (v) => setState(() => alvo = v),
          ),
          if (modo == 'junto') ...[
            const SizedBox(height: 12),
            CampoValor(saldoC, rotulo: 'Saldo no fim do período (opcional)'),
            Text('Com o saldo atual do app do Inter, o rendimento do período fica certo.', style: TextStyle(color: G.apagado, fontSize: 14, height: 1.4)),
          ],
          const SizedBox(height: 16),
          FilledButton(clipBehavior: Clip.none, onPressed: ocupado ? null : _importar, child: Text(ocupado ? 'Importando…' : 'Importar')),
          const SizedBox(height: 12),
          OutlinedButton(clipBehavior: Clip.none, onPressed: ocupado ? null : () => setState(() => ex = null), child: const Text('Cancelar')),
          const SizedBox(height: 14),
          Text('Dias em que você já lançou um saldo à mão não são sobrescritos.', style: TextStyle(color: G.apagado, fontSize: 14, height: 1.4)),
        ],
      ])),
    );
  }
}
