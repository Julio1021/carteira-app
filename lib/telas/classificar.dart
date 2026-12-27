import 'package:flutter/material.dart';

import '../dados/categorias.dart';
import '../dados/modelos.dart';
import '../dados/planejar.dart';
import '../dados/repo.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/movimento.dart';
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import '../widgets/site.dart';
import '../widgets/minimal.dart';

/// Abre "o que foi esse dinheiro?" para um depósito. Com [pre], já começa
/// com esse recebimento na primeira parte (vindo de "Recebi: ...").
Future<void> abrirClassificar(BuildContext context, Entrada e, {Renda? pre}) async {
  final msg = await abrirFolha<String>(context, FolhaClassificar(e: e, pre: pre));
  if (msg != null && context.mounted) avisar(context, msg);
}

/// Transferência entre suas contas, depósito dividido ou depósito que você
/// quer dividir: diz o que foi cada parte do dinheiro.
class FolhaClassificar extends StatefulWidget {
  final Entrada e;
  final Renda? pre;
  const FolhaClassificar({super.key, required this.e, this.pre});
  @override
  State<FolhaClassificar> createState() => _FolhaClassificarState();
}

class _Parte {
  String? chave;
  final c = TextEditingController();
  /// O valor foi preenchido pelo app (troca junto quando muda o tipo).
  bool auto = true;
}

class _FolhaClassificarState extends State<FolhaClassificar> {
  Entrada get e => widget.e;
  bool get transf => e.entreContas && e.valor > 0;
  /// null = ainda não escolheu (só nas transferências); true = foi entrada.
  late bool? entrada = transf ? (widget.pre != null ? true : null) : true;
  final partes = <_Parte>[];
  bool salvando = false;
  /// O que foi feito da última vez com uma transferência parecida.
  ({String data, bool so, List<(Natureza, double)> partes})? sug;
  bool sugUsada = false;
  /// Tipos que vieram da sugestão e não estão na lista de hoje.
  final extras = <Natureza>[];

  List<Natureza> _ns(Repo repo) {
    final ns = naturezas(repo, e.data);
    return [...ns, ...extras.where((x) => !ns.any((n) => n.chave == x.chave))];
  }

  void _usarSugestao() {
    final s = sug!;
    setState(() {
      sugUsada = true;
      if (s.so) {
        entrada = false;
        return;
      }
      entrada = true;
      for (final p in partes) {
        p.c.dispose();
      }
      partes.clear();
      final ns = naturezas(RepoScope.ler(context), e.data);
      for (final (n, v) in s.partes) {
        final igual = ns.where((x) => x.desc.toLowerCase() == n.desc.toLowerCase() && x.cat == n.cat).firstOrNull;
        final nat = igual ?? n;
        if (igual == null && !extras.any((x) => x.chave == n.chave)) extras.add(n);
        final p = _Parte()
          ..chave = nat.chave
          ..auto = false
          ..c.text = valorCampo(v);
        _ouvir(p);
        partes.add(p);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (transf && widget.pre == null) sug = sugestaoTransf(RepoScope.ler(context), e);
    final ns = naturezas(RepoScope.ler(context), e.data);
    final p = _Parte();
    final pre = widget.pre == null ? null : ns.where((n) => n.rd == widget.pre!.id).firstOrNull;
    final n = pre ?? (transf ? null : ns.first);
    if (n != null) {
      p.chave = n.chave;
      p.c.text = valorCampo(_padrao(n, e.valor));
    }
    _ouvir(p);
    partes.add(p);
  }

  double _padrao(Natureza n, double livre) => n.valor != null && n.valor! > 0 && n.valor! <= livre + .009 ? n.valor! : livre;

  void _ouvir(_Parte p) => p.c.addListener(() => setState(() {}));

  @override
  void dispose() {
    for (final p in partes) {
      p.c.dispose();
    }
    super.dispose();
  }

  double get soma => partes.fold<double>(0, (a, p) => a + (lerValor(p.c.text) ?? 0));
  double get sobra => ((e.valor - soma) * 100).round() / 100;

  void _fechar(String msg) {
    mostrarConfirmacao(context);
    Navigator.pop(context, msg);
  }

  Future<void> _soTransferencia() async {
    await RepoScope.ler(context).salvarVarios([Map<String, dynamic>.from(e.d)..remove('pend'), docAprendeTransf(e, null)]);
    if (mounted) _fechar('Certo: foi só troca entre suas contas.');
  }

  Future<void> _confirmar(List<Natureza> ns) async {
    final repo = RepoScope.ler(context);
    final ps = <(Natureza, double)>[];
    for (var k = 0; k < partes.length; k++) {
      final p = partes[k];
      final n = ns.where((x) => x.chave == p.chave).firstOrNull;
      final v = lerValor(p.c.text);
      if (n == null) {
        avisar(context, partes.length == 1 ? 'Escolha o que foi esse dinheiro.' : 'Escolha o que foi a parte ${k + 1}.');
        return;
      }
      if (v == null || v <= 0) {
        avisar(context, 'Informe o valor de ${n.desc}.');
        return;
      }
      ps.add((n, v));
    }
    if (sobra < -.009) {
      avisar(context, 'As partes somam ${brl(soma)}, mais que os ${brl(e.valor)} do depósito.');
      return;
    }
    setState(() => salvando = true);
    final apagar = manuaisSubstituidos(repo, e, ps);
    await repo.salvarVarios([...docsPartes(e, ps), if (transf) docAprendeTransf(e, ps)]);
    if (apagar.isNotEmpty) await repo.apagarVarios(apagar);
    if (!mounted) return;
    _fechar(ps.length == 1 && sobra <= .009 ? 'Salvo como ${ps.first.$1.desc}.' : 'Dividido: ${ps.map((p) => '${p.$1.desc} ${brl(p.$2)}').join(' + ')}.');
  }

  Future<void> _desfazer() async {
    final repo = RepoScope.ler(context);
    final x = desfazerDivisao(repo, e.d['div'] as String);
    if (x.salvar.isNotEmpty) await repo.salvarVarios(x.salvar);
    if (x.apagar.isNotEmpty) await repo.apagarVarios(x.apagar);
    if (mounted) _fechar('Divisão desfeita: voltou a ser um lançamento só.');
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    if (e.d['div'] is String) return _dividido(repo);
    final ns = _ns(repo);
    final titulo = transf ? 'Transferência de outra conta sua' : e.desc;
    return CorpoFolha([
      TituloFolha(titulo),
      const SizedBox(height: 2),
      Text('${brl(e.valor)} em ${dataCurta(e.data)}${transf ? ' · ainda não conta como entrada' : ''}', style: TextStyle(color: G.apagado, fontSize: 15, height: 1.4)),
      if (sug != null && !sugUsada) _Sugestao(s: sug!, aoUsar: _usarSugestao),
      if (transf) ...[
        const Rotulo('O que foi esse dinheiro?'),
        IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: OpcaoCartao(sel: entrada == false, icone: Icons.sync_alt_rounded, titulo: 'Só mudei de conta', sub: 'Não conta como entrada', onTap: () => setState(() => entrada = false))),
          const SizedBox(width: 10),
          Expanded(child: OpcaoCartao(sel: entrada == true, icone: Icons.south_west_rounded, titulo: 'Foi uma entrada', sub: 'Salário, vale ou 13º', onTap: () => setState(() => entrada = true))),
        ])),
      ],
      if (entrada == true) ...[
        for (var k = 0; k < partes.length; k++) _parteUi(k, ns),
        if (partes.length < 4 && sobra > .009) ...[
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: ChipVidro(
              avatar: const Icon(Icons.add_rounded),
              label: Text(partes.length == 1 ? 'Veio mais uma coisa junto' : 'Mais uma parte'),
              onPressed: () => setState(() {
                final p = _Parte()..c.text = valorCampo(sobra);
                _ouvir(p);
                partes.add(p);
              }),
            ),
          ),
        ],
        if (soma > 0)
          _Resumo(e: e, partes: [
          for (final p in partes)
            (ns.where((n) => n.chave == p.chave).firstOrNull?.desc ?? 'Falta escolher o que foi', lerValor(p.c.text) ?? 0),
        ], sobra: sobra, transf: transf),
      ],
      const SizedBox(height: 18),
      if (entrada == false)
        FilledButton.icon(clipBehavior: Clip.none, icon: const Icon(Icons.check_rounded), onPressed: _soTransferencia, label: const Text('Confirmar'))
      else if (entrada == true)
        FilledButton.icon(clipBehavior: Clip.none, icon: const Icon(Icons.check_rounded), onPressed: salvando ? null : () => _confirmar(_ns(RepoScope.ler(context))), label: const Text('Confirmar')),
    ]);
  }

  Widget _parteUi(int k, List<Natureza> ns) {
    final p = partes[k];
    return Container(
      margin: const EdgeInsets.only(top: 16),
      child: Vidro(raio: 24, padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(partes.length == 1 ? 'Foi o quê?' : 'Parte ${k + 1}: foi o quê?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: G.texto))),
          if (k > 0)
            BotaoRedondo(icone: IcoM.fechar, tam: 34, corIcone: S.muted, tooltip: 'Tirar esta parte', onTap: () => setState(() => partes.removeAt(k).c.dispose())),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 10, children: [
          for (final n in ns)
            ChipVidro(
              selected: p.chave == n.chave,
              label: Text(n.rotulo),
              onSelected: (_) => setState(() {
                p.chave = n.chave;
                if (p.auto || p.c.text.isEmpty) {
                  final outras = soma - (lerValor(p.c.text) ?? 0);
                  p.c.text = valorCampo(_padrao(n, ((e.valor - outras) * 100).round() / 100));
                  p.auto = true;
                }
              }),
            ),
        ]),
        const SizedBox(height: 16),
        Focus(
          onFocusChange: (f) {
            if (f) p.auto = false;
          },
          child: CampoValor(p.c, rotulo: 'Valor'),
        ),
      ])),
    );
  }

  Widget _dividido(Repo repo) {
    final ps = partesDivisao(repo, e.d['div'] as String)..sort((a, b) => b.valor.compareTo(a.valor));
    return CorpoFolha([
      const TituloFolha('Depósito dividido'),
      const SizedBox(height: 2),
      Text('${brl(numD(e.d['divT']))} em ${dataCurta(e.data)}, separado em:', style: TextStyle(color: G.apagado, fontSize: 15, height: 1.4)),
      const SizedBox(height: 12),
      CaixaLista([
        for (final x in ps)
          ListTile(
            leading: IconeCategoria(catEntrada(x.cat), tam: 40),
            title: Text(x.entreContas ? 'Continua como transferência entre contas' : x.desc, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(catEntrada(x.cat).nome, style: TextStyle(color: G.apagado, fontSize: 13.5)),
            trailing: Text(brl(x.valor), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
          ),
      ]),
      const SizedBox(height: 16),
      OutlinedButton.icon(clipBehavior: Clip.none, icon: const Icon(Icons.undo_rounded), onPressed: _desfazer, label: const Text('Desfazer divisão')),
    ]);
  }
}

/// "Da última vez...": repete a classificação de uma transferência parecida.
class _Sugestao extends StatelessWidget {
  final ({String data, bool so, List<(Natureza, double)> partes}) s;
  final VoidCallback aoUsar;
  const _Sugestao({required this.s, required this.aoUsar});
  @override
  Widget build(BuildContext context) {
    final txt = s.so ? 'foi só troca entre suas contas' : 'foi ${s.partes.map((p) => '${p.$1.desc} ${brl(p.$2)}').join(' + ')}';
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 17),
      decoration: S.poco(raio: 24, cor: G.lavanda.withValues(alpha: .10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.auto_awesome_rounded, size: 18, color: G.lavandaIcone),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Parecida com a de ${dataCurta(s.data)}, que $txt.', style: TextStyle(fontSize: 14.5, color: G.texto, height: 1.4)),
          ),
        ]),
        const SizedBox(height: 14),
        FilledButton.icon(clipBehavior: Clip.none, onPressed: aoUsar, icon: const Icon(Icons.replay_rounded), label: Text(s.so ? 'Foi igual: só troca de conta' : 'Usar igual')),
      ]),
    );
  }
}

/// Barra e legenda de como o depósito fica.
class _Resumo extends StatelessWidget {
  final Entrada e;
  final List<(String, double)> partes;
  final double sobra;
  final bool transf;
  const _Resumo({required this.e, required this.partes, required this.sobra, required this.transf});
  static const _cores = [Color(0xFFE8A33A), Color(0xFF3F6FD8), Color(0xFF1F9D6B), Color(0xFFB57BFF)];
  @override
  Widget build(BuildContext context) {
    final passou = sobra < -.009;
    final itens = [
      for (var k = 0; k < partes.length; k++) (partes[k].$1, partes[k].$2, _cores[k % _cores.length]),
      if (sobra > .009) (transf ? 'Continua como transferência entre contas' : 'Continua como ${e.desc}', sobra, G.apagado),
    ];
    Widget leg(String n, double v, Color c) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 4), child: PontoLuz(c, tam: 10)),
            const SizedBox(width: 8),
            Expanded(child: Text(n, style: TextStyle(fontSize: 14, color: G.texto2, height: 1.35))),
            const SizedBox(width: 8),
            Text(brl(v), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: G.texto)),
          ]),
        );
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
      decoration: S.poco(raio: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Depósito de ${brl(e.valor)}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: G.texto)),
        const SizedBox(height: 10),
        if (passou)
          TuboVidro(1, cor: G.neg, altura: 14)
        else
          BarraPartes([for (final (_, v, c) in itens) (v, c)]),
        const SizedBox(height: 4),
        for (final (n, v, c) in itens) leg(n, v, c),
        const SizedBox(height: 8),
        Text(
          passou ? 'As partes passam do depósito em ${brl(-sobra)}.' : 'O total no extrato continua ${brl(e.valor)}: nada fica duplicado.',
          style: TextStyle(fontSize: 13.5, height: 1.4, color: passou ? G.negTexto : G.apagado),
        ),
      ]),
    );
  }
}

/// Cartão de escolha com rádio (ex.: "Só mudei de conta" / "Foi uma entrada").
class OpcaoCartao extends StatelessWidget {
  final bool sel;
  final IconData icone;
  final String titulo, sub;
  final VoidCallback onTap;
  const OpcaoCartao({super.key, required this.sel, required this.icone, required this.titulo, required this.sub, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        selected: sel,
        child: Vidro(
          // a escolhida sobe em vidro verde; a outra fica cavada
          tipo: sel ? TipoVidro.placa : TipoVidro.poco,
          viva: false,
          raio: 22,
          cor: sel ? S.accent.withValues(alpha: S.escuro ? .16 : .20) : null,
          onTap: onTap,
          padding: const EdgeInsets.all(15),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icone, size: 22, color: sel ? G.lavandaIcone : G.apagado),
              const Spacer(),
              Icon(sel ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, size: 20, color: sel ? G.lavanda : G.apagado),
            ]),
            const SizedBox(height: 10),
            Text(titulo, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5, color: G.texto, height: 1.25)),
            const SizedBox(height: 3),
            Text(sub, style: TextStyle(fontSize: 13.5, color: G.apagado, height: 1.3)),
          ]),
        ),
      );
}
