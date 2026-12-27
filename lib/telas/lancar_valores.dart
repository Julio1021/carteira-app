import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/invest_pat.dart';
import '../dados/modelos.dart';
import '../dados/patrimonio.dart';
import '../dados/rapido.dart' show semAcento;
import 'marcos.dart' show verificarMarcos;
import '../dados/repo.dart';
import '../util/fmt.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/largo.dart';
import '../widgets/site.dart';
import '../widgets/minimal.dart';
import '../widgets/painel.dart' show Vazio;
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import 'patrimonio.dart' show FormAtivo, iconeClasse;

/// Abre a tela de lançar os valores dos investimentos.
Future<void> abrirLancarValores(BuildContext context, {String? data}) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaLancarValores(dataInicial: data)));

/// Lançar o saldo de cada investimento num dia. A data fica fixa no topo e o
/// botão Salvar fixo embaixo (com o resultado), para nunca precisar rolar
/// a tela para achar um ou outro.
class TelaLancarValores extends StatefulWidget {
  final String? dataInicial;
  const TelaLancarValores({super.key, this.dataInicial});
  @override
  State<TelaLancarValores> createState() => _TelaLancarValoresState();
}

class _TelaLancarValoresState extends State<TelaLancarValores> {
  late String data = widget.dataInicial ?? hojeIso();
  late Carteira c;
  final saldoC = <String, TextEditingController>{};
  /// Movimentações de cada ativo (colocou/tirou), uma por linha.
  final movs = <String, List<_MovEd>>{};
  /// Investidos do Extrato que já estavam ligados quando a data foi aberta.
  final invCarregados = <String, Set<String>>{};
  final aporteAberto = <String>{}; // campo de colocar/tirar aberto para editar
  final foco = <String, FocusNode>{};
  // Saldo digitado à mão? Enquanto não, o saldo acompanha o aporte (saldo sem o
  // aporte do dia + aporte), para o aporte não virar "perda".
  final saldoMexido = <String, bool>{};
  final saldoBase = <String, double?>{};
  final saldoOrig = <String, String>{};
  /// Ativos que você já mexeu: trocar a data não apaga o que foi digitado.
  final tocado = <String>{};
  int periodo = 0; // 0 = desde o último lançamento, 1 = semana, 2 = mês
  // investidos do Extrato que vão virar aporte neste lançamento (id do investido → ativo)
  final usarInvest = <String, String>{};
  // investidos do Extrato mais antigos que o último lançamento do ativo: vão para
  // o próprio dia deles quando salvar (id do investido → ativo)
  final ligarPassado = <String, String>{};
  // investidos que já receberam a sugestão automática (desmarcar não remarca)
  final _sugeridos = <String>{};
  // já salvou ou escolheu sair sem salvar: a seta volta sem perguntar
  bool _saindo = false;
  final rolagem = ScrollController();
  bool ajuda = false;

  @override
  void initState() {
    super.initState();
    c = calcularCarteira(RepoScope.ler(context));
    _preencher(todos: true);
    _sugerirNovos(RepoScope.ler(context));
  }

  @override
  void dispose() {
    for (final x in saldoC.values) {
      x.dispose();
    }
    for (final l in movs.values) {
      for (final m in l) {
        m.dispose();
      }
    }
    for (final f in foco.values) {
      f.dispose();
    }
    rolagem.dispose();
    super.dispose();
  }

  TextEditingController _sc(String id) => saldoC.putIfAbsent(id, () => TextEditingController());
  List<_MovEd> _ms(String id) => movs.putIfAbsent(id, () => []);
  FocusNode _fo(String id) => foco.putIfAbsent(id, () => FocusNode());

  /// Aporte com sinal: soma do que colocou menos o que tirou.
  double _ap(String id) => _ms(id).fold<double>(0, (t, m) => t + m.comSinal);

  void _carregarMovs(String id, List<Mov> ms) {
    for (final m in _ms(id)) {
      m.dispose();
    }
    movs[id] = [for (final m in ms) _MovEd.de(m)];
    invCarregados[id] = {for (final m in ms) if (m.inv != null) m.inv!};
  }

  void _addMov(String id, {required bool tirou, double? valor, String nome = '', String? inv}) {
    _ms(id).add(_MovEd(tirou, valor: valor, nome: nome, inv: inv));
  }

  /// Movimentações válidas (com valor) para salvar.
  List<Mov> _movsFinais(String id) => [
        for (final m in _ms(id))
          if ((lerValor(m.v.text) ?? 0) > 0) Mov(m.tirou, lerValor(m.v.text)!, nome: m.n.text, inv: m.inv),
      ];

  /// Preenche com o que já foi lançado na data (ou vazio). Com [todos] falso,
  /// mantém o que você já digitou.
  void _preencher({bool todos = false}) {
    final repo = RepoScope.ler(context);
    for (final p in c.posicoes) {
      final id = p.a.id;
      String s = '';
      var ms = const <Mov>[];
      double? base;
      if (c.pais.contains(id)) {
        final g = estadoGrupo(repo, c, id, data);
        if (g.totalDoDia != null) {
          s = valorCampo(g.totalDoDia!);
          final ap = g.aporteDoDia ?? 0;
          // a lista do grupo fica num dos filhos; nos antigos, só o líquido
          final comLista = g.doDia.whereType<Lancamento>().where((l) => l.d['movsG'] is List).firstOrNull;
          ms = comLista?.movsSalvas ?? (ap.abs() >= .005 ? [Mov(ap < 0, ap.abs(), liquido: true)] : const []);
          base = g.totalDoDia! - ap;
        }
      } else {
        final ex = repo.porId('l_${id}_$data');
        if (ex != null) {
          final l = Lancamento(ex);
          s = valorCampo(l.saldo);
          ms = l.movs;
          base = l.saldo - l.aporte;
        }
      }
      saldoBase[id] = base ?? _anterior(repo, p);
      if (!todos && tocado.contains(id)) continue;
      _sc(id).text = s;
      aporteAberto.remove(id);
      _carregarMovs(id, ms);
      saldoMexido[id] = false;
      saldoOrig[id] = s;
    }
  }

  void _mudarData(String v) {
    if (v == data) return;
    final repo = RepoScope.ler(context);
    setState(() {
      data = v;
      // as escolhas do Extrato são refeitas para a nova data: o que vem depois dela
      // sai, e o resto vai para este lançamento ou para o dia dele, conforme couber
      final escolhas = {...ligarPassado, ...usarInvest};
      for (final e in [...usarInvest.entries]) {
        final inv = repo.porId(e.key);
        if (inv != null) _usarInvestido(Investido(inv), e.value);
      }
      ligarPassado.clear();
      // movimentações do Extrato que pertencem ao lançamento da data anterior ficam lá
      for (final id in tocado) {
        final antigos = invCarregados[id] ?? const <String>{};
        _ms(id).removeWhere((m) {
          final sai = m.inv != null && antigos.contains(m.inv);
          if (sai) m.dispose();
          return sai;
        });
        invCarregados[id] = {};
      }
      _preencher();
      escolhas.forEach((invId, ativoId) {
        final inv = repo.porId(invId);
        if (inv != null && Investido(inv).data.compareTo(data) <= 0) _escolher(repo, Investido(inv), ativoId);
      });
      _sugerirNovos(repo);
    });
    HapticFeedback.selectionClick();
  }

  /// Aporte mudou: se o saldo não foi digitado à mão, ele passa a incluir o aporte.
  void _aporteMudou(String id) {
    tocado.add(id);
    if (saldoMexido[id] == true) return;
    final b = saldoBase[id];
    final ap = _ap(id);
    if (b == null) return;
    if (ap == 0) {
      _sc(id).text = saldoOrig[id] ?? '';
    } else {
      final v = b + ap;
      _sc(id).text = v < 0 ? '0,00' : valorCampo(v);
    }
  }

  double? _anterior(Repo repo, PosAtivo p) {
    if (c.pais.contains(p.a.id)) {
      final g = estadoGrupo(repo, c, p.a.id, data);
      return g.dataAnterior == null ? null : g.totalAnterior;
    }
    return anteriorDe(c, p.a.id, data)?.saldo;
  }

  String? _dataAnterior(Repo repo, PosAtivo p) {
    if (c.pais.contains(p.a.id)) return estadoGrupo(repo, c, p.a.id, data).dataAnterior;
    return anteriorDe(c, p.a.id, data)?.data;
  }

  Future<void> _salvar() async {
    FocusScope.of(context).unfocus();
    final repo = RepoScope.ler(context);
    final ops = <Doc>[];
    final apagar = <String>[];
    final erros = <String>[];
    for (final p in c.posicoes) {
      final id = p.a.id;
      final ts = _sc(id).text.trim();
      final s = lerValor(ts);
      final primeiro = _anterior(repo, p) == null;
      // no primeiro lançamento o saldo já é o valor aplicado: não há o que colocar/tirar
      final ms = primeiro ? <Mov>[] : _movsFinais(id);
      final ap = liquidoMovs(ms);
      if (c.pais.contains(id)) {
        if (ts.isEmpty) continue;
        if (s == null || s < 0) {
          erros.add(p.a.nome);
          continue;
        }
        ops.addAll(docsGrupo(estadoGrupo(repo, c, id, data), data, s, ap, movs: ms));
      } else {
        final ex = repo.porId('l_${id}_$data');
        if (ts.isEmpty) {
          if (ex != null) apagar.add(ex['id'] as String);
          continue;
        }
        if (s == null || s < 0) {
          erros.add(p.a.nome);
          continue;
        }
        ops.add(docLanc(id, data, s, ap, movs: ms));
      }
    }
    if (erros.isNotEmpty) return avisar(context, 'Confira o saldo de ${erros.join(', ')}: use números como 1.234,56.');
    if (ops.isEmpty && apagar.isEmpty) return avisar(context, 'Preencha o saldo de pelo menos um investimento.');
    if (apagar.isNotEmpty) await repo.apagarVarios(apagar);
    if (ops.isNotEmpty) await repo.salvarVarios(ops);
    // movimentação do Extrato apagada da lista: o investido volta a ficar solto
    final soltar = <Doc>[];
    for (final p in c.posicoes) {
      final ficaram = {for (final m in _ms(p.a.id)) if (m.inv != null && (lerValor(m.v.text) ?? 0) > 0) m.inv!};
      for (final inv in invCarregados[p.a.id] ?? const <String>{}) {
        if (ficaram.contains(inv)) continue;
        final d = repo.porId(inv);
        if (d != null) soltar.add(Map<String, dynamic>.from(d)..remove('pat')..remove('patV')..remove('patNovo')..remove('ativo'));
      }
    }
    if (soltar.isNotEmpty) await repo.salvarVarios(soltar);
    if (usarInvest.isNotEmpty) {
      final ligar = <Doc>[];
      usarInvest.forEach((invId, ativoId) {
        final inv = repo.porId(invId);
        if (inv == null) return;
        final filhos = [for (final a in c.ativos) if (a.pai == ativoId) a.id];
        final alvo = filhos.isEmpty ? ativoId : filhos.first;
        ligar.add({...inv, 'ativo': alvo, 'pat': 'l_${alvo}_$data', 'patV': 0, 'patNovo': false});
      });
      await repo.salvarVarios(ligar);
    }
    // um de cada vez, em ordem de data: cada um parte do saldo que o anterior deixou
    final falhas = <String>[];
    var ligadas = usarInvest.length;
    final antigos = [
      for (final e in ligarPassado.entries)
        if (repo.porId(e.key) case final d?) (d, e.value),
    ]..sort((a, b) => Investido(a.$1).data.compareTo(Investido(b.$1).data));
    for (final (d, ativoId) in antigos) {
      final filhos = [for (final a in c.ativos) if (a.pai == ativoId) a.id];
      final alvo = filhos.isEmpty ? ativoId : filhos.first;
      final m = Mudancas(repo);
      final doc = Map<String, dynamic>.from(d)..['ativo'] = alvo;
      final msg = ligarAoPatrimonio(m, doc, alvo);
      m.poe(doc);
      await m.gravar();
      if (doc['pat'] == null) {
        falhas.add('${Investido(d).desc} (${dataCurta(Investido(d).data)}): $msg');
      } else {
        ligadas++;
      }
    }
    HapticFeedback.mediumImpact();
    if (!mounted) return;
    final txtLig = ligadas == 0 ? '' : (ligadas == 1 ? ' e 1 movimentação do Extrato ligada' : ' e $ligadas movimentações do Extrato ligadas');
    if (falhas.isNotEmpty) {
      avisar(context, 'Valores salvos$txtLig, mas ficou de fora: ${falhas.join('; ')}');
    } else {
      avisar(context, 'Valores de ${dataBr(data)} salvos$txtLig.');
    }
    // passou de um marco? comemora depois que esta tela fecha
    final nav = Navigator.of(context, rootNavigator: true);
    _sair();
    if (!WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      Future<void>.delayed(const Duration(milliseconds: 650), () => verificarMarcos(nav, repo));
    }
  }

  /// Fecha a tela sem perguntar nada (depois de salvar ou de confirmar a saída).
  void _sair() {
    setState(() => _saindo = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  /// Tem algo que se perde ao sair: ligação do Extrato ou valor digitado/mudado.
  bool get _pendente {
    if (_saindo) return false;
    if (usarInvest.isNotEmpty || ligarPassado.isNotEmpty || tocado.isNotEmpty) return true;
    return c.posicoes.any((p) => _sc(p.a.id).text.trim() != (saldoOrig[p.a.id] ?? '').trim());
  }

  Future<void> _perguntarSaida() async {
    final n = usarInvest.length + ligarPassado.length;
    final r = await showDialog<String>(
      context: context,
      builder: (c) => JanelaVidro(
        title: const Text('Sair sem salvar?'),
        content: Text(
          n == 0
              ? 'Os valores digitados vão se perder.'
              : '${n == 1 ? 'A ligação da movimentação do Extrato' : 'As $n ligações das movimentações do Extrato'} e os valores digitados vão se perder.',
          style: const TextStyle(height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'sair'), child: const Text('Sair sem salvar')),
          FilledButton(clipBehavior: Clip.none, onPressed: () => Navigator.pop(c, 'salvar'), child: const Text('Salvar')),
        ],
      ),
    );
    if (!mounted) return;
    if (r == 'salvar') {
      await _salvar();
    } else if (r == 'sair') {
      _sair();
    }
  }

  /// Início do período escolhido (segunda-feira da semana ou dia 1 do mês).
  String _inicioPeriodo() {
    final d = DateTime.parse(data);
    if (periodo == 1) return isoDe(d.subtract(Duration(days: d.weekday - 1)));
    return '${data.substring(0, 8)}01';
  }

  /// Base de comparação do resultado: saldo de partida, a data dele e os aportes
  /// já lançados no período (o aporte digitado agora é somado à parte).
  ({double base, String dBase, double apAntes, double apPeso})? _base(Repo repo, PosAtivo p) {
    if (periodo == 0) {
      final ant = _anterior(repo, p);
      return ant == null ? null : (base: ant, dBase: _dataAnterior(repo, p)!, apAntes: 0, apPeso: 0);
    }
    final ini = _inicioPeriodo();
    final ids = c.pais.contains(p.a.id) ? [for (final a in c.ativos) if (a.pai == p.a.id) a.id] : [p.a.id];
    var base = 0.0, ap = 0.0;
    String? dBase;
    var achou = false;
    final movs = <Lancamento>[];
    for (final id in ids) {
      final ls = (c.porAtivo[id] ?? const <Lancamento>[]).where((l) => l.data.compareTo(data) < 0).toList();
      if (ls.isEmpty) continue;
      final antes = ls.where((l) => l.data.compareTo(ini) < 0).toList();
      final dentro = ls.where((l) => l.data.compareTo(ini) >= 0).toList();
      Lancamento partida;
      if (antes.isNotEmpty) {
        partida = antes.last;
        movs.addAll(dentro);
      } else {
        // o ativo começou dentro do período: parte do primeiro lançamento dele
        partida = dentro.first;
        movs.addAll(dentro.skip(1));
      }
      ap += movs.where((l) => l.ativo == id).fold<double>(0, (t, l) => t + l.aporte);
      achou = true;
      base += partida.saldo;
      if (dBase == null || partida.data.compareTo(dBase) < 0) dBase = partida.data;
    }
    if (!achou) return null;
    // % pelo método de Dietz: cada aporte pesa pelo tempo que ficou aplicado no período
    final fim = DateTime.parse(data);
    final total = fim.difference(DateTime.parse(dBase!)).inDays;
    var peso = 0.0;
    if (total > 0) {
      for (final l in movs) {
        peso += l.aporte * fim.difference(DateTime.parse(l.data)).inDays / total;
      }
    }
    return (base: base, dBase: dBase, apAntes: ap, apPeso: peso);
  }

  List<({Lancamento l, Ativo a, double rend, double pc})> _suspeitos() => rendimentosSuspeitos(c);

  /// O investido é mais antigo que o último lançamento do ativo? Então não entra
  /// no lançamento desta tela: vai para o próprio dia dele (corrige aquela época).
  bool _vaiProDia(Repo repo, Investido i, String ativoId) {
    final p = c.posicoes.where((x) => x.a.id == ativoId).firstOrNull;
    if (p == null) return false;
    return (_dataAnterior(repo, p) ?? '0000').compareTo(i.data) >= 0;
  }

  /// Investimento escolhido para o investido (aqui ou no dia dele).
  String? _escolhaDe(String invId) => usarInvest[invId] ?? ligarPassado[invId];

  /// Marca o investimento de um investido. Tocar no que já está marcado não
  /// desmarca (é fácil tocar só para confirmar); para trocar, toca em outro.
  void _escolher(Repo repo, Investido i, String ativoId) {
    if (_escolhaDe(i.id) == ativoId) return;
    final noLanc = usarInvest[i.id];
    if (noLanc != null) _usarInvestido(i, noLanc); // tirar o que estava
    ligarPassado.remove(i.id);
    if (_vaiProDia(repo, i, ativoId)) {
      ligarPassado[i.id] = ativoId;
    } else {
      _usarInvestido(i, ativoId);
    }
  }

  /// Investidos do Extrato (até a data da tela) que ainda não foram para o Patrimônio.
  List<Investido> _soltos(Repo repo) => investidosSemAtivo(repo).where((i) => i.data.compareTo(data) <= 0).toList();

  static String _so(String s) => semAcento(s).replaceAll(RegExp(r'[^a-z0-9]'), '');
  static const _comuns = {'banco', 'bank', 'conta', 'cdb', 'lci', 'lca', 'liq', 'pos', 'pre', 'invest', 'investimento', 'investimentos', 'aplicacao', 'resgate'};

  /// Sugestão de investimento: o mesmo de antes para essa descrição, ou o que o
  /// nome indica ("...Banco Inter S A" → BANCO INTER). Nulo se não der para saber.
  ({String id, String motivo})? _sugestao(Repo repo, Investido i) {
    final ids = {for (final p in c.posicoes) p.a.id};
    String topo(String id) {
      final pai = c.ativos.where((x) => x.id == id).firstOrNull?.pai;
      return (pai != null && ids.contains(pai)) ? pai : id;
    }

    // 1) já ligou um com a mesma descrição antes
    final chave = _so(i.desc);
    for (final o in repo.investidos) {
      if (o.id == i.id || o.d['pat'] == null) continue;
      final at = o.d['ativo'];
      if (at is! String || _so(o.desc) != chave) continue;
      final t = topo(at);
      if (ids.contains(t)) return (id: t, motivo: 'como da última vez');
    }
    // 2) o nome do investimento aparece na descrição
    final desc = _so(i.desc);
    final palavras = semAcento(i.desc).split(RegExp(r'[^a-z0-9]+')).toSet();
    final inteiro = [for (final p in c.posicoes) if (_so(p.a.nome).length >= 4 && desc.contains(_so(p.a.nome))) p];
    if (inteiro.isNotEmpty) {
      inteiro.sort((a, b) => _so(b.a.nome).length.compareTo(_so(a.a.nome).length));
      return (id: inteiro.first.a.id, motivo: 'pelo nome');
    }
    final porPalavra = [
      for (final p in c.posicoes)
        if (semAcento(p.a.nome).split(RegExp(r'[^a-z0-9]+')).any((w) => w.length >= 3 && !_comuns.contains(w) && palavras.contains(w))) p,
    ];
    if (porPalavra.length == 1) return (id: porPalavra.first.a.id, motivo: 'pelo nome');
    return null;
  }

  /// Marca a sugestão nos investidos que aparecem pela primeira vez na tela.
  void _sugerirNovos(Repo repo) {
    for (final i in _soltos(repo)) {
      if (!_sugeridos.add(i.id) || _escolhaDe(i.id) != null) continue;
      final s = _sugestao(repo, i);
      if (s != null) _escolher(repo, i, s.id);
    }
  }

  void _usarInvestido(Investido i, String ativoId) {
    final ant = usarInvest[i.id];
    if (ant != null) {
      _ms(ant).removeWhere((m) {
        if (m.inv != i.id) return false;
        m.dispose();
        return true;
      });
      _aporteMudou(ant);
    }
    if (ant == ativoId) {
      usarInvest.remove(i.id);
    } else {
      usarInvest[i.id] = ativoId;
      _addMov(ativoId, tirou: i.liquido < 0, valor: i.liquido.abs(), nome: i.desc, inv: i.id);
      _aporteMudou(ativoId);
    }
  }

  /// Resultado de um ativo (null sem base ou sem saldo digitado).
  ({double rend, double? pc, double ant, String dAnt, double aporte, double saldo})? _resultado(Repo repo, PosAtivo p) {
    final b = _base(repo, p);
    final s = lerValor(_sc(p.a.id).text);
    if (b == null || s == null) return null;
    final aporte = _ap(p.a.id) + b.apAntes;
    final rend = s - b.base - aporte;
    final capital = b.base + b.apPeso;
    return (rend: rend, pc: capital > 0 ? rend / capital : null, ant: b.base, dAnt: b.dBase, aporte: aporte, saldo: s);
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final ps = c.posicoes;
    final largo = telaLarga(context);
    if (ps.isEmpty) {
      return Scaffold(
        backgroundColor: S.fundoTela,
        appBar: const BarraTopo(titulo: 'Lançar valores'),
        body: Center(
          child: Vazio(
            icone: Icons.savings_outlined,
            titulo: 'Nenhum investimento ainda',
            texto: 'Cadastre um investimento para lançar o saldo dele.',
            acao: 'Novo investimento',
            onAcao: () => abrirFolha(context, const FormAtivo()),
          ),
        ),
      );
    }
    final soltos = _soltos(repo);
    final suspeitos = _suspeitos();
    final preenchidos = ps.where((p) => _sc(p.a.id).text.trim().isNotEmpty).length;

    // total do resultado (para a barra de baixo e o resumo)
    var rendeu = 0.0, aportes = 0.0, antes = 0.0, depois = 0.0, peso = 0.0;
    var n = 0;
    for (final p in ps) {
      final b = _base(repo, p);
      final sv = lerValor(_sc(p.a.id).text);
      if (b == null || sv == null) continue;
      final ap = _ap(p.a.id) + b.apAntes;
      rendeu += sv - b.base - ap;
      aportes += ap;
      peso += b.apPeso;
      antes += b.base;
      depois += sv;
      n++;
    }

    final lista = ListView(
      controller: rolagem,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      // embaixo sobra o espaço da barra de salvar, que fica por cima da lista
      padding: EdgeInsets.fromLTRB(16, 12, 16, 118 + MediaQuery.paddingOf(context).bottom),
      children: [
        _ComoPreencher(aberto: ajuda),
        if (soltos.isNotEmpty) ...[
          _InvestSoltos(
            itens: soltos,
            ativos: c.posicoes,
            data: data,
            escolha: _escolhaDe,
            sugestao: (i) => _sugestao(repo, i),
            vaiProDia: (i, id) => _vaiProDia(repo, i, id),
            aoEscolher: (i, p) {
              HapticFeedback.selectionClick();
              setState(() => _escolher(repo, i, p.a.id));
            },
          ),
          const SizedBox(height: 16),
        ],
        for (var k = 0; k < ps.length; k++) ...[
          _cartaoAtivo(repo, ps[k], proximo: k + 1 < ps.length ? ps[k + 1].a.id : null),
          const SizedBox(height: 16),
        ],
        if (n > 0) ...[
          const SizedBox(height: 8),
          _SeletorPeriodo(valor: periodo, aoMudar: (v) => setState(() => periodo = v)),
          const SizedBox(height: 16),
          _ResumoLanc(n: n, rendeu: rendeu, aportes: aportes, antes: antes, depois: depois, peso: peso, periodo: periodo, data: data),
        ],
        if (suspeitos.isNotEmpty) ...[
          const SizedBox(height: 16),
          _Suspeitos(
            itens: suspeitos,
            corrigir: (l) {
              setState(() {
                periodo = 0;
                data = l.data;
                tocado.clear();
                _preencher(todos: true);
              });
              rolagem.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
            },
            estaCerto: (l) => repo.salvar({...l.d, 'okRend': true}),
          ),
        ],
      ],
    );

    return PopScope(
      canPop: !_pendente,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) _perguntarSaida();
      },
      child: Scaffold(
      backgroundColor: S.fundoTela,
      appBar: BarraTopo(titulo: 'Lançar valores', acoes: [
        BotaoRedondo(
          iconData: Icons.question_mark_rounded,
          tam: 44,
          corIcone: ajuda ? S.accent : null,
          tooltip: 'Como preencher',
          onTap: () {
            setState(() => ajuda = !ajuda);
            if (ajuda && rolagem.hasClients) rolagem.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
          },
        ),
      ]),
      body: Column(children: [
        // data sempre à vista
        _BarraData(data: data, preenchidos: preenchidos, total: ps.length, aoMudar: _mudarData),
        Expanded(
          child: Stack(children: [
            Positioned.fill(child: ComNevoa(child: largo ? Centralizar(max: 760, child: lista) : lista)),
            // salvar sempre à vista (sobe junto com o teclado); a lista passa por trás
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _BarraSalvar(n: n, rendeu: rendeu, pc: antes + peso > 0 ? rendeu / (antes + peso) : null, periodo: periodo, data: data, preenchidos: preenchidos, aoSalvar: _salvar),
            ),
          ]),
        ),
      ]),
      ),
    );
  }

  Widget _cartaoAtivo(Repo repo, PosAtivo p, {String? proximo}) {
    final id = p.a.id;
    final ant = _anterior(repo, p);
    final dAnt = _dataAnterior(repo, p);
    final s = lerValor(_sc(id).text);
    final ap = _ap(id);
    final rend = (s != null && ant != null) ? s - ant - ap : null;
    final res = _resultado(repo, p);
    final abertoAp = aporteAberto.contains(id);
    final cheio = _sc(id).text.trim().isNotEmpty;

    Widget? aviso;
    // 1) o saldo parece não incluir o aporte/resgate (o "rendimento" fica perto de −aporte)
    if (rend != null && s != null && ap != 0 && (rend + ap).abs() < ap.abs() * .5) {
      aviso = _Aviso(
        texto: ap > 0
            ? 'O saldo parece não incluir o dinheiro que você colocou. Digite o total do banco já com ele.'
            : 'O saldo parece ainda incluir o dinheiro que você tirou. Digite o total do banco depois de tirar.',
        botao: ap > 0 ? 'Somar ${brl(ap)} ao saldo' : 'Descontar ${brl(-ap)} do saldo',
        aoTocar: () => setState(() {
          final v = s + ap;
          _sc(id).text = valorCampo(v < 0 ? 0 : v);
          saldoMexido[id] = true;
          tocado.add(id);
        }),
      );
    }
    // 2) rendeu (ou caiu) demais: provável aporte/resgate não informado
    else if (rend != null && s != null && ant! > 0 && (rend / ant).abs() > .02 && rend.abs() >= 20) {
      aviso = _Aviso(
        texto: rend > 0
            ? 'Subiu ${pct(rend / ant)} desde ${dataCurta(dAnt!)}, muito acima do normal. Você colocou dinheiro nesse período?'
            : 'Caiu ${pct(-rend / ant)} desde ${dataCurta(dAnt!)}, muito acima do normal. Você tirou dinheiro nesse período?',
        botao: ap == 0 ? (rend > 0 ? 'Sim, coloquei ${brl(rend)}' : 'Sim, tirei ${brl(-rend)}') : (rend > 0 ? 'Somar ${brl(rend)} ao que coloquei' : 'Somar ${brl(-rend)} ao que tirei'),
        aoTocar: () => setState(() {
          saldoMexido[id] = true;
          tocado.add(id);
          _addMov(id, tirou: rend < 0, valor: rend.abs());
        }),
      );
    }

    return CartaoSite(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          PastilhaVidro(cor: p.cor, tam: 42, child: Icon(iconeClasse(p.a.classe), size: 21, color: PastilhaVidro.tinta(p.cor))),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.a.nome, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: S.ink, height: 1.3)),
              Text(
                ant == null ? 'Primeiro lançamento: o saldo vira o valor aplicado' : 'Era ${brl(ant)} em ${dataCurta(dAnt!)}${p.filhos != null ? ' · ${p.filhos!.length} itens' : ''}',
                style: TextStyle(fontSize: 14, color: S.muted, height: 1.35),
              ),
            ]),
          ),
          // preenchido: acende uma bolinha verde
          AnimatedScale(
            scale: cheio ? 1 : 0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            child: Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(left: 10),
              decoration: gemaVidro(verdeVidro, esp: 2),
              child: const Icon(Icons.done_rounded, size: 17, color: Colors.white),
            ),
          ),
        ]),
        const SizedBox(height: 15),
        TextField(
          controller: _sc(id),
          focusNode: _fo(id),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: proximo != null ? TextInputAction.next : TextInputAction.done,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          scrollPadding: const EdgeInsets.only(bottom: 190),
          style: TextStyle(fontFamily: S.fonteNum, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -.4, color: S.ink),
          decoration: InputDecoration(
            labelText: data == hojeIso() ? 'Saldo no banco agora' : 'Saldo no banco em ${dataCurta(data)}',
            prefixText: 'R\$ ',
            hintText: ant == null ? '0,00' : valorCampo(ant),
            hintStyle: TextStyle(color: S.muted.withValues(alpha: .55)),
          ),
          onChanged: (_) => setState(() {
            saldoMexido[id] = true;
            tocado.add(id);
          }),
          onSubmitted: (_) {
            if (proximo != null) {
              _fo(proximo).requestFocus();
            } else {
              FocusScope.of(context).unfocus();
            }
          },
        ),
        // primeiro lançamento: o saldo já é o valor aplicado
        if (ant == null)
          const SizedBox.shrink()
        else if (!abertoAp && _movsFinais(id).isNotEmpty)
          _ResumoAporte(ms: _movsFinais(id), aoAlterar: () => setState(() => aporteAberto.add(id)))
        else if (!abertoAp)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Vidro(
              tipo: TipoVidro.botao,
              raio: 99,
              esp: 2.5,
              forca: .7,
              cor: S.vidroBotao,
              onTap: () => setState(() {
                if (_ms(id).isEmpty) _addMov(id, tirou: false);
                aporteAberto.add(id);
              }),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(children: [
                Icon(Icons.swap_vert_rounded, size: 19, color: S.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text('Coloquei ou tirei dinheiro desde ${dataCurta(dAnt!)}', maxLines: 1, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: S.ink)),
                  ),
                ),
              ]),
            ),
          )
        else
          _EditorMovs(
            ms: _ms(id),
            desde: dAnt,
            aoMudar: () => setState(() => _aporteMudou(id)),
            aoAdicionar: () => setState(() => _addMov(id, tirou: false)),
            aoTirar: (m) => setState(() {
              _ms(id).remove(m);
              m.dispose();
              _aporteMudou(id);
            }),
            aoFechar: () => setState(() {
              _carregarMovs(id, const []);
              aporteAberto.remove(id);
              _aporteMudou(id);
            }),
            aoPronto: () => setState(() {
              _ms(id).removeWhere((m) {
                final vazio = (lerValor(m.v.text) ?? 0) <= 0;
                if (vazio) m.dispose();
                return vazio;
              });
              aporteAberto.remove(id);
            }),
          ),
        if (res != null) _LinhaRend(rend: res.rend, pc: res.pc, ant: res.ant, dAnt: res.dAnt, aporte: res.aporte, saldo: res.saldo, data: data, periodo: periodo),
        if (aviso != null) aviso,
      ]),
    );
  }
}

/// Data do lançamento, sempre à vista no topo: hoje, ontem ou outro dia.
class _BarraData extends StatelessWidget {
  final String data;
  final int preenchidos, total;
  final ValueChanged<String> aoMudar;
  const _BarraData({required this.data, required this.preenchidos, required this.total, required this.aoMudar});

  static const _dias = ['segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado', 'domingo'];

  @override
  Widget build(BuildContext context) {
    final h = hojeIso(), o = addDias(h, -1);
    final semana = _dias[DateTime.parse(data).weekday - 1];
    Future<void> escolher() async {
      final d = await showDatePicker(
        context: context,
        initialDate: dataDe(data),
        firstDate: DateTime(2015),
        lastDate: dataDe(h),
        helpText: 'Dia dos valores',
        cancelText: 'Cancelar',
        confirmText: 'Escolher',
      );
      if (d != null) aoMudar(isoDe(d));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SegmentoMinimal<int>(
          compacto: true,
          repete: true,
          opcoes: [(0, 'Hoje'), (1, 'Ontem'), (2, data == h || data == o ? 'Outro dia' : (data.substring(0, 4) == h.substring(0, 4) ? dataCurta(data) : dataBr(data)))],
          valor: data == h ? 0 : (data == o ? 1 : 2),
          onMudar: (i) => switch (i) { 0 => aoMudar(h), 1 => aoMudar(o), _ => escolher() },
        ),
        const SizedBox(height: 13),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(children: [
            Expanded(child: Text('Valores de $semana, ${dataCurta(data)}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: S.ink))),
            const SizedBox(width: 8),
            Text('$preenchidos de $total', style: TextStyle(fontSize: 14, color: preenchidos == total ? S.pos : S.muted)),
          ]),
        ),
        const SizedBox(height: 9),
        TuboVidro(total == 0 ? 0 : preenchidos / total, cor: S.pos, altura: 9, duracao: const Duration(milliseconds: 420)),
      ]),
    );
  }
}

/// Barra de baixo: resultado do que já foi digitado e o botão Salvar.
class _BarraSalvar extends StatelessWidget {
  final int n, periodo, preenchidos;
  final double rendeu;
  final double? pc;
  final String data;
  final VoidCallback aoSalvar;
  const _BarraSalvar({required this.n, required this.rendeu, required this.pc, required this.periodo, required this.data, required this.preenchidos, required this.aoSalvar});
  @override
  Widget build(BuildContext context) {
    final cor = rendeu.abs() < .005 ? S.ink2 : (rendeu > 0 ? S.pos : S.neg);
    return VidroFlutuante(
      folha: true,
      raio: 30,
      alfa: S.escuro ? .74 : .82,
      desfoque: 20,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 16, 16),
          child: Row(children: [
            Expanded(
              child: n == 0
                  ? Text(preenchidos == 0 ? 'Digite o saldo de cada investimento' : 'Pronto para salvar', style: TextStyle(fontSize: 15, color: S.ink2, height: 1.35))
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(rendeu.abs() < .005 ? 'Resultado' : (rendeu > 0 ? 'Rendeu' : 'Perdeu') + _noPeriodo(periodo, data), style: TextStyle(fontSize: 14, color: S.muted)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: rendeu.abs() < .005 ? 'Não rendeu nada' : brl(rendeu, sinal: true)),
                            if (pc != null && rendeu.abs() >= .005) TextSpan(text: '  ${pct(pc!, sinal: true)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, letterSpacing: 0)),
                          ]),
                          maxLines: 1,
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -.3, height: 1.25, color: cor),
                        ),
                      ),
                    ]),
            ),
            const SizedBox(width: 14),
            FilledButton(
              clipBehavior: Clip.none,
              style: FilledButton.styleFrom(minimumSize: const Size(116, 54), padding: const EdgeInsets.symmetric(horizontal: 26)),
              onPressed: aoSalvar,
              child: const Text('Salvar'),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Ajuda curta, que o "?" do alto da tela mostra e esconde.
class _ComoPreencher extends StatelessWidget {
  final bool aberto;
  const _ComoPreencher({required this.aberto});
  @override
  Widget build(BuildContext context) {
    Widget linha(String r, String t) => Padding(
          padding: const EdgeInsets.only(top: 9),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$r ', style: TextStyle(fontWeight: FontWeight.w600, color: S.ink)),
              TextSpan(text: t),
            ]),
            style: TextStyle(color: S.ink2, fontSize: 14.5, height: 1.42),
          ),
        );
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: !aberto
          ? const SizedBox(width: double.infinity)
          : Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.fromLTRB(17, 15, 17, 18),
              decoration: S.poco(raio: 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Como preencher', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: S.ink)),
                linha('1. Saldo no banco agora:', 'o total que o app do banco mostra para aquele investimento, já com o que você colocou ou tirou.'),
                linha('2. Coloquei ou tirei dinheiro:', 'só se você mexeu no dinheiro desde o último lançamento. Se só rendeu, não precisa.'),
                linha('3. Salvar:', 'o app separa o que foi dinheiro seu do que foi rendimento.'),
                linha('Dica:', 'deixe em branco o que não quiser atualizar agora.'),
              ]),
            ),
    );
  }
}

/// Uma movimentação em edição.
class _MovEd {
  bool tirou;
  final TextEditingController v, n;
  final String? inv;
  final bool liquido;
  _MovEd(this.tirou, {double? valor, String nome = '', this.inv, this.liquido = false})
      : v = TextEditingController(text: valor == null || valor <= 0 ? '' : valorCampo(valor)),
        n = TextEditingController(text: nome);
  factory _MovEd.de(Mov m) => _MovEd(m.tirou, valor: m.valor, nome: m.nome, inv: m.inv, liquido: m.liquido);
  double get comSinal => (lerValor(v.text) ?? 0) * (tirou ? -1 : 1);
  void dispose() {
    v.dispose();
    n.dispose();
  }
}

/// Lista de movimentações: cada uma com Coloquei/Tirei, valor e um nome
/// opcional (sem precisar digitar sinal de menos).
class _EditorMovs extends StatelessWidget {
  final List<_MovEd> ms;
  final String? desde;
  final VoidCallback aoMudar, aoAdicionar, aoFechar, aoPronto;
  final ValueChanged<_MovEd> aoTirar;
  const _EditorMovs({required this.ms, required this.desde, required this.aoMudar, required this.aoAdicionar, required this.aoTirar, required this.aoFechar, required this.aoPronto});

  @override
  Widget build(BuildContext context) {
    final liq = ms.fold<double>(0, (t, m) => t + m.comSinal);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Sulco(),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: Text('Desde ${dataCurta(desde!)}, você:', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: S.ink))),
          BotaoSm('Não mexi', seta: false, onTap: aoFechar),
        ]),
        for (final m in ms) ...[
          if (m != ms.first) const Padding(padding: EdgeInsets.only(top: 16), child: Sulco()),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: SegmentoMinimal<bool>(
                compacto: true,
                opcoes: const [(false, 'Coloquei'), (true, 'Tirei')],
                valor: m.tirou,
                onMudar: (v) {
                  m.tirou = v;
                  aoMudar();
                },
              ),
            ),
            if (ms.length > 1) ...[
              const SizedBox(width: 10),
              BotaoRedondo(icone: IcoM.fechar, tam: 42, tooltip: 'Tirar esta movimentação', onTap: () => aoTirar(m)),
            ],
          ]),
          const SizedBox(height: 11),
          TextField(
            controller: m.v,
            autofocus: m.v.text.isEmpty && m == ms.last,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            scrollPadding: const EdgeInsets.only(bottom: 190),
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: m.tirou ? S.neg : S.pos),
            decoration: const InputDecoration(prefixText: 'R\$ ', hintText: '0,00'),
            onChanged: (_) => aoMudar(),
          ),
          const SizedBox(height: 11),
          TextField(
            controller: m.n,
            textCapitalization: TextCapitalization.sentences,
            scrollPadding: const EdgeInsets.only(bottom: 190),
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              hintText: m.liquido ? 'Líquido do dia (lançamento antigo)' : (m.inv != null ? 'Do Extrato' : 'Para quê? (opcional)'),
              prefixIcon: Icon(m.inv != null ? Icons.link_rounded : Icons.edit_note_rounded, size: 20, color: S.muted),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(children: [
          BotaoSm('Outra movimentação', seta: false, onTap: aoAdicionar),
          const SizedBox(width: 10),
          if (ms.length > 1)
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: 'Líquido '),
                    TextSpan(text: brl(liq, sinal: true), style: TextStyle(fontWeight: FontWeight.w600, color: liq < 0 ? S.neg : S.pos)),
                  ]),
                  style: TextStyle(fontSize: 14.5, color: S.ink2),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        BotaoPilula('Pronto', primario: false, altura: 50, onTap: aoPronto),
        const SizedBox(height: 4),
      ]),
    );
  }
}

/// Resumo das movimentações quando o editor está fechado:
/// "Colocou R$ 600,00" ou "2 movimentações · líquido + R$ 700,00".
class _ResumoAporte extends StatelessWidget {
  final List<Mov> ms;
  final VoidCallback aoAlterar;
  const _ResumoAporte({required this.ms, required this.aoAlterar});
  @override
  Widget build(BuildContext context) {
    final liq = liquidoMovs(ms);
    final cor = liq < 0 ? S.neg : S.pos;
    final um = ms.length == 1;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Vidro(
        tipo: TipoVidro.poco,
        raio: 18,
        onTap: aoAlterar,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
        child: Row(children: [
          Icon(liq < 0 ? Icons.remove_circle_outline_rounded : Icons.add_circle_outline_rounded, size: 20, color: cor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(
                TextSpan(children: um
                    ? [
                        TextSpan(text: ms.first.tirou ? 'Tirou ' : 'Colocou '),
                        TextSpan(text: brl(ms.first.valor), style: TextStyle(fontWeight: FontWeight.w600, color: cor)),
                      ]
                    : [
                        TextSpan(text: '${ms.length} movimentações · líquido '),
                        TextSpan(text: brl(liq, sinal: true), style: TextStyle(fontWeight: FontWeight.w600, color: cor)),
                      ]),
                style: TextStyle(fontSize: 14.5, color: S.ink2, height: 1.35),
              ),
              if (!um || ms.first.nome.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    [for (final m in ms) '${m.tirou ? '−' : '+'} ${brl(m.valor)}${m.nome.isNotEmpty ? ' ${m.nome}' : ''}'].join(' · '),
                    style: TextStyle(fontSize: 13.5, color: S.muted, height: 1.38),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: 10),
          Text('Alterar', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: S.accent)),
        ]),
      ),
    );
  }
}

/// Uma linha com o resultado do ativo; toque para ver o caminho
/// saldo anterior → colocou/tirou → saldo de agora.
class _LinhaRend extends StatefulWidget {
  final double rend, ant, aporte, saldo;
  final double? pc;
  final String dAnt, data;
  final int periodo;
  const _LinhaRend({required this.rend, required this.pc, required this.ant, required this.dAnt, required this.aporte, required this.saldo, required this.data, required this.periodo});
  @override
  State<_LinhaRend> createState() => _LinhaRendState();
}

class _LinhaRendState extends State<_LinhaRend> {
  bool aberto = false;
  @override
  Widget build(BuildContext context) {
    final w = widget;
    final igual = w.rend.abs() < .005;
    final cor = igual ? S.ink2 : (w.rend > 0 ? S.pos : S.neg);
    final dias = DateTime.parse(w.data).difference(DateTime.parse(w.dAnt)).inDays;
    final varia = w.saldo - w.ant;
    Widget passo(String r, String v, {Color? c}) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r, style: TextStyle(fontSize: 13, color: S.muted)),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c ?? S.ink))),
          ]),
        );
    final seta = Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_forward_rounded, size: 15, color: S.muted));
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Vidro(
        tipo: TipoVidro.poco,
        raio: 18,
        cor: igual ? null : cor.withValues(alpha: .10),
        onTap: () => setState(() => aberto = !aberto),
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(igual ? Icons.remove_rounded : (w.rend > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded), color: cor, size: 20),
            const SizedBox(width: 9),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(igual ? 'Não rendeu nada' : '${w.rend > 0 ? 'Rendeu' : 'Perdeu'} ${brl(w.rend, sinal: true)}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: cor)),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              w.pc != null ? pct(w.pc!, sinal: true) : '',
              style: TextStyle(fontSize: 14.5, color: S.ink2),
            ),
            AnimatedRotation(turns: aberto ? .5 : 0, duration: const Duration(milliseconds: 200), child: Icon(Icons.expand_more_rounded, color: S.muted, size: 21)),
          ]),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: !aberto
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const Padding(padding: EdgeInsets.symmetric(vertical: 11), child: Sulco()),
                      Row(children: [
                        passo('Em ${dataCurta(w.dAnt)}', brl(w.ant)),
                        if (w.aporte != 0) ...[seta, passo(w.aporte > 0 ? 'Colocou' : 'Tirou', brl(w.aporte, sinal: true), c: S.accent)],
                        seta,
                        passo('Agora', brl(w.saldo)),
                      ]),
                      const SizedBox(height: 9),
                      Text(
                        'O saldo ${varia >= 0 ? 'subiu' : 'caiu'} ${brl(varia.abs())}${dias <= 0 ? '' : ' em $dias dia${dias == 1 ? '' : 's'}'}${w.aporte != 0 ? ': ${brl(w.aporte.abs())} foi dinheiro que você ${w.aporte > 0 ? 'colocou' : 'tirou'} e ${brl(w.rend.abs())} foi ${w.rend >= 0 ? 'rendimento' : 'perda'}' : ''}.',
                        style: TextStyle(fontSize: 14, color: S.ink2, height: 1.4),
                      ),
                    ]),
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Aviso amarelo com o texto inteiro e um botão de largura total embaixo.
class _Aviso extends StatelessWidget {
  final String texto, botao;
  final VoidCallback aoTocar;
  const _Aviso({required this.texto, required this.botao, required this.aoTocar});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 15),
        decoration: S.poco(raio: 20, cor: S.second.withValues(alpha: .11)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline_rounded, size: 20, color: S.second),
            const SizedBox(width: 10),
            Expanded(child: Text(texto, style: TextStyle(fontSize: 14.5, color: S.ink, height: 1.4))),
          ]),
          const SizedBox(height: 12),
          BotaoPilula(botao, primario: false, altura: 48, onTap: aoTocar),
        ]),
      );
}

/// Aplicações e resgates do Extrato que ainda não têm investimento. O que o nome
/// indica já vem marcado: com tudo marcado, o cartão fica fechado, só com o
/// resumo. O que falta escolher aparece direto, um de cada vez.
class _InvestSoltos extends StatefulWidget {
  final List<Investido> itens;
  final List<PosAtivo> ativos;
  final String data;
  final String? Function(String invId) escolha;
  final ({String id, String motivo})? Function(Investido) sugestao;
  final bool Function(Investido, String ativoId) vaiProDia;
  final void Function(Investido, PosAtivo) aoEscolher;
  const _InvestSoltos({
    required this.itens,
    required this.ativos,
    required this.data,
    required this.escolha,
    required this.sugestao,
    required this.vaiProDia,
    required this.aoEscolher,
  });
  @override
  State<_InvestSoltos> createState() => _InvestSoltosState();
}

class _InvestSoltosState extends State<_InvestSoltos> {
  /// A lista inteira está à vista?
  bool _lista = false;
  /// Linha com as opções abertas; nula = a primeira que falta escolher.
  String? _linha;
  int _max = 12;

  /// Frase curta dizendo o que vai acontecer com o valor.
  String _destino(Investido i) {
    final id = widget.escolha(i.id);
    if (id == null) return 'Toque no investimento ${i.resgate ? 'de onde veio' : 'para onde foi'} esse dinheiro.';
    final sug = widget.sugestao(i);
    final prefixo = sug != null && sug.id == id ? 'Marquei ${sug.motivo}. ' : '';
    if (widget.vaiProDia(i, id)) return '${prefixo}Entra no dia ${dataCurta(i.data)} e corrige aquela época.';
    final hoje = widget.data == hojeIso();
    return '${prefixo}Entra no lançamento ${hoje ? 'de hoje' : 'de ${dataCurta(widget.data)}'} como dinheiro que você ${i.resgate ? 'tirou' : 'colocou'}.';
  }

  Widget _item(Investido i, {required bool aberta}) {
    final id = widget.escolha(i.id);
    final nome = widget.ativos.where((p) => p.a.id == id).firstOrNull?.a.nome;
    return Column(key: ValueKey(i.id), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Padding(padding: EdgeInsets.symmetric(vertical: 13), child: Sulco()),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(i.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: S.ink, height: 1.3))),
        const SizedBox(width: 10),
        Text(brl(i.liquido, sinal: true), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: S.ink, height: 1.3)),
      ]),
      const SizedBox(height: 7),
      if (!aberta)
        Row(children: [
          Text('${dataCurta(i.data)} · ${i.resgate ? 'veio de' : 'foi para'}', style: TextStyle(fontSize: 14, color: S.muted)),
          const SizedBox(width: 9),
          Flexible(
            child: ChipVidro(
              key: Key('destino-${i.id}'),
              label: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(nome ?? 'Escolher', maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 4),
                Icon(Icons.expand_more_rounded, size: 18, color: S.muted),
              ]),
              onPressed: () => setState(() => _linha = i.id),
            ),
          ),
        ])
      else ...[
        Text('${dataCurta(i.data)} · ${i.resgate ? 'veio de qual?' : 'foi para qual?'}', style: TextStyle(fontSize: 14, color: S.muted)),
        const SizedBox(height: 11),
        Wrap(spacing: 8, runSpacing: 10, children: [
          for (final p in widget.ativos)
            ChipVidro(
              selected: id == p.a.id,
              avatar: id == p.a.id ? const Icon(Icons.check_rounded) : null,
              label: Text(p.a.nome),
              onPressed: () {
                widget.aoEscolher(i, p);
                // fecha esta; se ainda faltar alguma, a próxima se abre
                setState(() => _linha = null);
              },
            ),
        ]),
        const SizedBox(height: 11),
        Text(_destino(i), style: TextStyle(fontSize: 14, color: S.ink2, height: 1.4)),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final faltam = widget.itens.where((i) => widget.escolha(i.id) == null).toList();
    final n = widget.itens.length;
    final vista = _lista ? widget.itens.take(_max).toList() : faltam.take(_max).toList();
    final resto = (_lista ? n : faltam.length) - vista.length;
    final aberta = _linha ?? faltam.firstOrNull?.id;
    return CartaoSite(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => setState(() {
            _lista = !_lista;
            _linha = null;
          }),
          child: Row(children: [
            const IconePoco(null, iconData: Icons.swap_horiz_rounded, tam: 44),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n == 1 ? '1 valor do Extrato' : '$n valores do Extrato', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: S.ink, height: 1.3)),
                const SizedBox(height: 2),
                Text(
                  faltam.isEmpty
                      ? (_lista ? 'Para trocar, toque no investimento.' : (n == 1 ? 'Já marquei o investimento. Toque para conferir.' : 'Já marquei o investimento de cada um. Toque para conferir.'))
                      : (faltam.length == 1 ? 'Falta dizer o investimento de 1.' : 'Falta dizer o investimento de ${faltam.length}.'),
                  style: TextStyle(fontSize: 14, color: faltam.isEmpty ? S.muted : S.second, height: 1.38),
                ),
              ]),
            ),
            const SizedBox(width: 8),
            AnimatedRotation(turns: _lista ? .5 : 0, duration: const Duration(milliseconds: 200), child: Icon(Icons.expand_more_rounded, color: S.muted)),
          ]),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final i in vista) _item(i, aberta: i.id == aberta),
            if (resto > 0) ...[
              const Padding(padding: EdgeInsets.symmetric(vertical: 13), child: Sulco()),
              BotaoPilula('Mostrar mais $resto', primario: false, altura: 46, onTap: () => setState(() => _max += 20)),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Lançamentos já salvos com rendimento fora do normal.
class _Suspeitos extends StatelessWidget {
  final List<({Lancamento l, Ativo a, double rend, double pc})> itens;
  final ValueChanged<Lancamento> corrigir, estaCerto;
  const _Suspeitos({required this.itens, required this.corrigir, required this.estaCerto});
  @override
  Widget build(BuildContext context) => CartaoSite(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Rendimentos para conferir', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -.2, color: S.ink)),
          const SizedBox(height: 4),
          Text('Variações acima de 2% num lançamento costumam ser dinheiro que você colocou ou tirou e não informou.', style: TextStyle(fontSize: 14.5, color: S.ink2, height: 1.42)),
          for (final x in itens.take(8)) ...[
            const Padding(padding: EdgeInsets.symmetric(vertical: 15), child: Sulco()),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x.a.nome, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: S.ink)),
                  Text('Lançamento de ${dataBr(x.l.data)}', style: TextStyle(fontSize: 14, color: S.muted)),
                ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(brl(x.rend, sinal: true), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: x.rend >= 0 ? S.pos : S.neg)),
                Text(pct(x.pc, sinal: true), style: TextStyle(fontSize: 14, color: S.muted)),
              ]),
            ]),
            const SizedBox(height: 13),
            Row(children: [
              Expanded(child: BotaoPilula('Corrigir', primario: false, altura: 48, onTap: () => corrigir(x.l))),
              const SizedBox(width: 10),
              Expanded(child: BotaoPilula('Está certo', primario: false, altura: 48, onTap: () => estaCerto(x.l))),
            ]),
          ],
        ]),
      );
}

/// " na semana" / " em novembro" (vazio no modo dia).
String _noPeriodo(int periodo, String data) => switch (periodo) {
      1 => ' na semana',
      2 => ' em ${mesesLongos[int.parse(data.substring(5, 7)) - 1].toLowerCase()}',
      _ => '',
    };

/// Dia · Semana · Mês: de onde parte a conta do resultado.
class _SeletorPeriodo extends StatelessWidget {
  final int valor;
  final ValueChanged<int> aoMudar;
  const _SeletorPeriodo({required this.valor, required this.aoMudar});
  @override
  Widget build(BuildContext context) {
    const dicas = ['desde o último lançamento', 'desde segunda-feira', 'desde o dia 1º'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(children: [
          Expanded(child: Text('Resultado por', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: S.muted))),
          Text(dicas[valor], style: TextStyle(fontSize: 14, color: S.muted)),
        ]),
      ),
      const SizedBox(height: 10),
      SegmentoMinimal<int>(compacto: true, opcoes: const [(0, 'Dia'), (1, 'Semana'), (2, 'Mês')], valor: valor, onMudar: aoMudar),
    ]);
  }
}

/// Resumo de todos os investimentos do lançamento.
class _ResumoLanc extends StatelessWidget {
  final int n;
  final double rendeu, aportes, antes, depois, peso;
  final int periodo;
  final String data;
  const _ResumoLanc({required this.n, required this.rendeu, required this.aportes, required this.antes, required this.depois, this.peso = 0, required this.periodo, required this.data});
  @override
  Widget build(BuildContext context) {
    final cor = rendeu.abs() < .005 ? S.ink2 : (rendeu > 0 ? S.pos : S.neg);
    final pc = antes + peso > 0 ? rendeu / (antes + peso) : null;
    Widget lin(String r, String v, {Color? c, bool forte = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(r, style: TextStyle(fontSize: 15, color: S.ink2))),
            Text(v, style: TextStyle(fontSize: forte ? 17 : 15, fontWeight: FontWeight.w600, color: c ?? S.ink)),
          ]),
        );
    return CartaoSite(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${rendeu >= 0 ? 'Rendeu' : 'Perdeu'}${periodo == 0 ? ' neste lançamento' : _noPeriodo(periodo, data)}', style: TextStyle(fontSize: 16, color: S.muted)),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(brl(rendeu, sinal: true), style: TextStyle(fontSize: 36, fontWeight: FontWeight.w600, letterSpacing: -1, height: 1.2, color: cor)),
            ),
          ),
          if (pc != null) ...[const SizedBox(width: 10), Text(pct(pc, sinal: true), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: cor))],
        ]),
        Text('$n investimento${n == 1 ? '' : 's'} com saldo preenchido', style: TextStyle(fontSize: 14, color: S.muted)),
        const Padding(padding: EdgeInsets.symmetric(vertical: 13), child: Sulco()),
        lin('Antes', brl(antes)),
        if (aportes != 0) lin(aportes > 0 ? 'Você colocou' : 'Você tirou', brl(aportes, sinal: true), c: S.accent),
        lin(rendeu >= 0 ? 'Rendimento' : 'Perda', brl(rendeu, sinal: true), c: cor),
        lin('Depois', brl(depois), forte: true),
      ]),
    );
  }
}
