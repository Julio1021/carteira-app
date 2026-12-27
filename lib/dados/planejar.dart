// Regras da aba Planejar, iguais às do site: contas a pagar, recebimentos
// fixos, cartões de crédito e dinheiro emprestado.

import '../util/fmt.dart';
import 'modelos.dart';
import 'repo.dart';

int diasEntre(String a, String b) => dataDe(b).difference(dataDe(a)).inHours ~/ 24 + 1;

int ymDiff(String a, String b) {
  final y1 = int.parse(a.substring(0, 4)), m1 = int.parse(a.substring(5, 7));
  final y2 = int.parse(b.substring(0, 4)), m2 = int.parse(b.substring(5, 7));
  return (y2 - y1) * 12 + (m2 - m1);
}

String ymd(String ym, int dia) => '$ym-${doisDig(dia.clamp(1, diasNoMes(ym)).toInt())}';

const _acentos = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'ñ': 'n',
};

/// Mesma normalização do site: sem acentos e em maiúsculas.
String norm(String? s) {
  final b = StringBuffer();
  for (final r in (s ?? '').toLowerCase().runes) {
    final c = String.fromCharCode(r);
    b.write(_acentos[c] ?? c);
  }
  return b.toString().toUpperCase();
}

// =====================================================================
// Contas a pagar
// =====================================================================

class ContaPagar {
  final Doc d;
  ContaPagar(this.d);
  String get id => str(d['id']);
  String get nome => str(d['nome'], 'Conta');
  double get valor => numD(d['valor']);
  String get rep => str(d['rep'], 'mensal'); // mensal | parcelas | unica
  int get dia => numI(d['dia']) ?? 1;
  String get ini => str(d['ini'], '0000-00');
  String? get fim => d['fim'] is String && (d['fim'] as String).isNotEmpty ? d['fim'] as String : null;
  String? get data => d['data'] is String ? d['data'] as String : null;
  int get parc => numI(d['parc']) ?? 1;
  int get cada => numI(d['cada']) ?? 1;
  String get cat => str(d['cat'], 'contas');
  String get pag => str(d['pag'], 'Boleto');
  String get chave => str(d['chave']);
  bool get variavel => d['variavel'] == true;
  int get criado => numI(d['criado']) ?? 0;

  String get criadoYm {
    if (criado <= 0) return '0000-00';
    final t = DateTime.fromMillisecondsSinceEpoch(criado, isUtc: true);
    return '${t.year}-${doisDig(t.month)}';
  }

  String venc(String ym) => rep == 'unica' && data != null ? data! : ymd(ym, dia);

  bool ativa(String ym) {
    if (rep == 'unica') return (data ?? '').startsWith(ym);
    if (ym.compareTo(ini) < 0) return false;
    if (rep == 'parcelas') return ymDiff(ini, ym) < parc;
    if (cada > 1 && ymDiff(ini, ym) % cada != 0) return false;
    return fim == null || ym.compareTo(fim!) <= 0;
  }

  /// Próximo mês de vencimento, para contas "a cada X meses".
  String proxYm(String ym) {
    if (cada <= 1) return ym;
    if (ym.compareTo(ini) <= 0) return ini;
    final r = ymDiff(ini, ym) % cada;
    return r == 0 ? ym : ymAdd(ym, cada - r);
  }

  String get repTexto {
    if (rep == 'parcelas') return 'Em $parc parcelas';
    if (rep == 'unica') return 'Uma vez';
    if (cada <= 1) return 'Todo mês';
    return const {2: 'A cada 2 meses', 3: 'A cada 3 meses', 6: 'A cada 6 meses', 12: 'Uma vez por ano'}[cada] ?? 'A cada $cada meses';
  }
}

/// Uma conta num mês: vencimento, situação e, se paga, como.
class InstConta {
  final ContaPagar b;
  final String ym, venc;
  Doc? p; // registro de pagamento (kind pagto)
  int? n; // número da parcela
  bool antes = false; // mês anterior ao cadastro da conta
  String st = 'futura'; // atrasada | hoje | breve | futura | pago
  double valor = 0;
  String? pagoEm;
  String? fonte; // manual | vinculo | extrato
  Gasto? gasto;
  int dias = 0;
  Gasto? sug;
  InstConta(this.b, this.ym, this.venc);
  String get key => '${b.id}|$ym';
  String get idPagto => 'pp_${b.id}_$ym';

  String get statusTexto {
    if (st == 'pago') return fonte == 'extrato' ? 'Paga em ${dataCurta(pagoEm!)} · encontrada nos gastos' : 'Paga em ${dataCurta(pagoEm!)}';
    if (st == 'atrasada') return -dias == 1 ? 'Venceu ontem' : 'Atrasada há ${-dias} dias';
    if (st == 'hoje') return 'Vence hoje';
    if (dias == 1) return 'Vence amanhã';
    return 'Vence em $dias dias';
  }
}

/// O quanto um gasto combina com uma conta, do mais para o menos parecido.
enum Parentesco { nome, categoria, semCategoria, outro }

const _palavrasVazias = {'CONTA', 'CONTAS', 'PAGAMENTO', 'PAGTO', 'PARCELA', 'BOLETO', 'FATURA', 'MENSAL', 'MENSALIDADE', 'COM', 'DAS', 'DOS', 'PARA', 'PIX'};

Set<String> _palavras(String s) => norm(s).split(RegExp('[^A-Z0-9]+')).where((p) => p.length >= 3 && !_palavrasVazias.contains(p)).toSet();

/// Uma palavra do nome em comum ("Luz" e "Conta de luz EDP"), a mesma categoria,
/// um gasto ainda sem categoria ou nada a ver.
Parentesco parentesco(ContaPagar b, Gasto g) {
  if (_palavras(b.nome).intersection(_palavras(g.desc)).isNotEmpty) return Parentesco.nome;
  if (g.cat == 'outros') return Parentesco.semCategoria;
  return g.cat == b.cat ? Parentesco.categoria : Parentesco.outro;
}

bool _mesmoValor(double dif, double valor) => dif <= (valor * .02 > .05 ? valor * .02 : .05);

List<ContaPagar> contasPagar(Repo r) => r.doTipo('pagar').map(ContaPagar.new).toList();
Map<String, Doc> pagtos(Repo r) => {for (final d in r.doTipo('pagto')) str(d['id']): d};

List<InstConta> calcularContas(Repo repo, String de, String ate, {String? hoje}) {
  final h = hoje ?? hojeIso();
  final bills = contasPagar(repo);
  final pg = pagtos(repo);
  final insts = <InstConta>[];
  for (var m = de; m.compareTo(ate) <= 0; m = ymAdd(m, 1)) {
    for (final b in bills) {
      if (b.ativa(m)) insts.add(InstConta(b, m, b.venc(m)));
    }
  }
  insts.sort((x, y) => x.venc.compareTo(y.venc));
  final usados = <String>{
    for (final p in pg.values)
      if (p['pago'] == true && p['gasto'] is String) p['gasto'] as String
  };
  final gastos = repo.gastos;
  final ultimoValor = <String, double>{};
  for (final it in insts) {
    final b = it.b;
    final p = pg['pp_${b.id}_${it.ym}'];
    final rej = <String>{if (p != null && p['rej'] is List) ...(p['rej'] as List).whereType<String>()};
    it.p = p;
    it.n = b.rep == 'parcelas' ? ymDiff(b.ini, it.ym) + 1 : null;
    it.antes = it.ym.compareTo(b.criadoYm) < 0 && !(p != null && p['pago'] == true);
    final est = b.variavel && ultimoValor[b.id] != null ? ultimoValor[b.id]! : b.valor;
    if (p != null && p['pago'] == true) {
      it.st = 'pago';
      it.valor = numD(p['valor']);
      it.pagoEm = str(p['data'], it.venc);
      it.fonte = p['gasto'] is String ? 'vinculo' : 'manual';
      final gid = p['gasto'];
      if (gid is String) {
        final gd = repo.porId(gid);
        it.gasto = gd == null ? null : Gasto(gd);
      }
    } else if (b.chave.isNotEmpty) {
      final ch = norm(b.chave), ini = addDias(it.venc, -25), fim = addDias(it.venc, 20);
      final cands = gastos
          .where((g) =>
              !usados.contains(g.id) &&
              !rej.contains(g.id) &&
              g.data.compareTo(ini) >= 0 &&
              g.data.compareTo(fim) <= 0 &&
              norm(g.desc).contains(ch) &&
              (b.variavel || (g.valor - b.valor).abs() <= (b.valor * .2 > 3 ? b.valor * .2 : 3)))
          .toList()
        ..sort((x, y) => (diasEntre(x.data, it.venc)).abs().compareTo((diasEntre(y.data, it.venc)).abs()));
      if (cands.isNotEmpty) {
        final c = cands.first;
        usados.add(c.id);
        it.st = 'pago';
        it.valor = c.valor;
        it.pagoEm = c.data;
        it.fonte = 'extrato';
        it.gasto = c;
      }
    }
    if (it.st == 'pago') {
      ultimoValor[b.id] = it.valor;
      continue;
    }
    it.valor = est;
    final dd = diasEntre(h, it.venc) - 1;
    it.dias = dd;
    it.st = dd < 0 ? 'atrasada' : (dd == 0 ? 'hoje' : (dd <= 7 ? 'breve' : 'futura'));
    if (!it.antes) {
      final ini = addDias(it.venc, -12), fim = addDias(it.venc, 12), fimNome = addDias(it.venc, 20);
      final tol = it.valor * (b.variavel ? .25 : .02);
      final s = <(Gasto, Parentesco)>[];
      for (final g in gastos) {
        if (usados.contains(g.id) || rej.contains(g.id) || g.d['pg'] != null) continue;
        if (g.data.compareTo(ini) < 0 || g.data.compareTo(fimNome) > 0) continue;
        final dif = (g.valor - it.valor).abs();
        if (dif > (tol > .05 ? tol : .05)) continue;
        final par = parentesco(b, g);
        // valor só parecido não basta: o gasto tem de ser do mesmo assunto
        if (par.index > Parentesco.categoria.index && !_mesmoValor(dif, it.valor)) continue;
        // pago com bastante atraso: só se o nome confere
        if (par != Parentesco.nome && g.data.compareTo(fim) > 0) continue;
        s.add((g, par));
      }
      s.sort((x, y) {
        var c = x.$2.index.compareTo(y.$2.index);
        if (c == 0) c = (x.$1.valor - it.valor).abs().compareTo((y.$1.valor - it.valor).abs());
        return c != 0 ? c : diasEntre(x.$1.data, it.venc).abs().compareTo(diasEntre(y.$1.data, it.venc).abs());
      });
      it.sug = s.isEmpty ? null : s.first.$1;
    }
  }
  return insts;
}

class MesContas {
  final List<InstConta> doMes, atrasoAnt;
  final double total, pago, falta;
  MesContas(this.doMes, this.atrasoAnt, this.total, this.pago, this.falta);
  List<InstConta> get abertas {
    const ordem = {'atrasada': 0, 'hoje': 1, 'breve': 2, 'futura': 3, 'pago': 4};
    final l = [...atrasoAnt, ...doMes.where((i) => i.st != 'pago')];
    l.sort((a, b) {
      final c = ordem[a.st]!.compareTo(ordem[b.st]!);
      return c != 0 ? c : a.venc.compareTo(b.venc);
    });
    return l;
  }

  List<InstConta> get pagas => doMes.where((i) => i.st == 'pago').toList()..sort((a, b) => a.venc.compareTo(b.venc));
  int get nAtrasadas => abertas.where((i) => i.st == 'atrasada').length;
}

MesContas mesContas(Repo repo, String ym, {String? hoje}) {
  final h = hoje ?? hojeIso();
  final mAtual = ymDe(h);
  final de = ymAdd(ym.compareTo(mAtual) < 0 ? ym : mAtual, -6);
  final all = calcularContas(repo, de, ym.compareTo(mAtual) > 0 ? ym : mAtual, hoje: h);
  final doMes = all.where((i) => i.ym == ym && !i.antes).toList();
  final atr = ym == mAtual ? all.where((i) => i.ym.compareTo(ym) < 0 && !i.antes && i.st == 'atrasada').toList() : <InstConta>[];
  final total = doMes.fold<double>(0, (a, i) => a + i.valor);
  final pago = doMes.where((i) => i.st == 'pago').fold<double>(0, (a, i) => a + i.valor);
  final falta = [...doMes, ...atr].where((i) => i.st != 'pago').fold<double>(0, (a, i) => a + i.valor);
  return MesContas(doMes, atr, total, pago, falta);
}

/// Registros para marcar uma conta como paga (e, se pedido, lançar o gasto).
List<Doc> docsPagamento(InstConta it, double valor, String data, {required bool lancarGasto}) {
  final b = it.b;
  final p = <String, dynamic>{...?it.p, 'kind': 'pagto', 'id': it.idPagto, 'conta': b.id, 'mes': it.ym, 'pago': true, 'valor': valor, 'data': data};
  p.remove('gasto');
  p.remove('criouGasto');
  final out = <Doc>[];
  if (lancarGasto) {
    final g = <String, dynamic>{
      'kind': 'gasto',
      'id': novoId('g'),
      'desc': b.nome + (b.rep == 'parcelas' ? ' (${it.n}/${b.parc})' : ''),
      'valor': valor,
      'data': data,
      'cat': b.cat,
      'pag': b.pag,
      'fixo': false,
      'criado': DateTime.now().millisecondsSinceEpoch,
      'pg': b.id,
    };
    out.add(g);
    p['gasto'] = g['id'];
    p['criouGasto'] = true;
  }
  out.add(p);
  if (b.variavel && (b.valor - valor).abs() > .009) out.add({...b.d, 'valor': valor});
  return out;
}

List<Doc> docsVincular(InstConta it, Gasto g) {
  final b = it.b;
  final p = <String, dynamic>{...?it.p, 'kind': 'pagto', 'id': it.idPagto, 'conta': b.id, 'mes': it.ym, 'pago': true, 'valor': g.valor, 'data': g.data, 'gasto': g.id};
  p.remove('criouGasto');
  final out = <Doc>[p];
  if (b.chave.isEmpty && g.doExtrato) out.add({...b.d, 'chave': g.desc});
  return out;
}

Doc docRejeitar(InstConta it, String gastoId) {
  final rej = <String>{if (it.p != null && it.p!['rej'] is List) ...(it.p!['rej'] as List).whereType<String>(), gastoId};
  return {...?it.p, 'kind': 'pagto', 'id': it.idPagto, 'conta': it.b.id, 'mes': it.ym, 'pago': false, 'rej': rej.toList()};
}

/// Gastos perto do vencimento com valor parecido (para vincular em vez de lançar).
List<Gasto> gastosParecidos(Repo repo, InstConta it) {
  final usados = <String>{
    for (final p in repo.doTipo('pagto'))
      if (p['pago'] == true && p['gasto'] is String) p['gasto'] as String
  };
  final ini = addDias(it.venc, -15), fim = addDias(it.venc, 25);
  final tol = it.valor * .3 > 5 ? it.valor * .3 : 5;
  double dif(Gasto g) => (g.valor - it.valor).abs();
  final l = repo.gastos
      .where((g) => !usados.contains(g.id) && g.d['pg'] == null && g.data.compareTo(ini) >= 0 && g.data.compareTo(fim) <= 0 && dif(g) <= tol)
      .where((g) => parentesco(it.b, g) != Parentesco.outro || _mesmoValor(dif(g), it.valor))
      .toList()
    ..sort((x, y) {
      final c = parentesco(it.b, x).index.compareTo(parentesco(it.b, y).index);
      return c != 0 ? c : dif(x).compareTo(dif(y));
    });
  return l.take(3).toList();
}

// =====================================================================
// Recebimentos (salário, vale e os que a pessoa criar)
// =====================================================================

class TipoRenda {
  final String id, nome, cat, regra;
  final int dia;
  const TipoRenda(this.id, this.nome, this.cat, this.regra, this.dia);
}

/// Os dois que o site conhece (registros "renda" com estes ids).
const tiposRenda = [
  TipoRenda('rd_salario', 'Salário', 'salario', 'util', 30),
  TipoRenda('rd_va', 'Vale alimentação', 'beneficios', 'dia', 20),
];

/// Data em que o recebimento cai no mês [ym], ou null se não cai nesse mês
/// (anual em outro mês, ou o de data única em outra data).
String? dataRenda(Renda r, String ym) {
  switch (r.freq) {
    case 'unica':
      return r.dataUnica.length == 10 && r.dataUnica.startsWith(ym) ? r.dataUnica : null;
    case 'anual':
      if (int.parse(ym.substring(5, 7)) != r.mes) return null;
  }
  return r.regra == 'util' ? ultimoDiaUtil(ym) : ymd(ym, r.dia);
}

class StatusRenda {
  final String data;
  final Entrada? rec;
  final int dias;
  StatusRenda(this.data, this.rec, this.dias);
}

/// Se o recebimento do mês [ym] já entrou: procura uma entrada perto da data,
/// marcada com ele, da mesma categoria ou de valor parecido. Null se não cai no mês.
StatusRenda? statusRenda(Repo repo, Renda r, String ym, {String? hoje}) {
  final data = dataRenda(r, ym);
  if (data == null) return null;
  final ini = addDias(data, -10), fim = addDias(data, 10);
  final esperado = r.valor;
  final tol = r.variavel ? .35 : .15;
  // categorias "genéricas" não bastam para reconhecer um recebimento criado no app
  final catVale = !r.livre || !const {'outros_e', 'pix', 'proprias', 'reembolso'}.contains(r.cat);
  final cand = repo.entradas.where((e) {
    if (e.data.compareTo(ini) < 0 || e.data.compareTo(fim) > 0 || e.cat == 'proprias') return false;
    if (e.rd != null) return e.rd == r.id;
    // pedaço de um depósito dividido sem recebimento ligado: não é de ninguém
    if (e.d['div'] != null) return false;
    if (r.id == 'rd_va' && e.cat == 'salario') return false;
    if (r.id == 'rd_salario' && e.cat == 'beneficios') return false;
    if (r.livre && (e.cat == 'salario' || e.cat == 'beneficios') && e.cat != r.cat) return false;
    final perto = esperado > 0 && (e.valor - esperado).abs() <= esperado * tol;
    // um 13º ou bônus na categoria Salário só casa com valor parecido (senão pegaria o salário do mês)
    if (r.livre && (r.cat == 'salario' || r.cat == 'beneficios')) return e.cat == r.cat && perto;
    return (catVale && e.cat == r.cat) || perto;
  }).toList()
    ..sort((a, b) {
      final ra = a.rd == r.id ? 1 : 0, rb = b.rd == r.id ? 1 : 0;
      if (ra != rb) return rb - ra;
      return diasEntre(a.data, data).abs().compareTo(diasEntre(b.data, data).abs());
    });
  return StatusRenda(data, cand.isEmpty ? null : cand.first, diasEntre(hoje ?? hojeIso(), data) - 1);
}

/// Um mês no histórico de um recebimento.
class MesRenda {
  final String ym, data;
  final Entrada? rec;
  MesRenda(this.ym, this.data, this.rec);
}

/// Ocorrências passadas (até [meses] meses para trás, do mais novo ao mais velho).
List<MesRenda> historicoRenda(Repo repo, Renda r, {String? hoje, int meses = 12, int max = 6}) {
  final h = hoje ?? hojeIso();
  final out = <MesRenda>[];
  for (var k = 0; k <= meses && out.length < max; k++) {
    final ym = ymAdd(ymDe(h), -k);
    final st = statusRenda(repo, r, ym, hoje: h);
    if (st == null) continue;
    if (st.rec == null && st.data.compareTo(h) > 0) continue; // ainda vai cair
    out.add(MesRenda(ym, st.data, st.rec));
  }
  return out;
}

/// Valor esperado: o informado ou, se varia, a média das últimas 3 vezes que entrou.
double valorEsperado(Repo repo, Renda r, {String? hoje}) {
  if (!r.variavel) return r.valor;
  final rec = historicoRenda(repo, r, hoje: hoje).where((m) => m.rec != null).take(3).toList();
  if (rec.isEmpty) return r.valor;
  return (rec.fold<double>(0, (a, m) => a + m.rec!.valor) / rec.length * 100).round() / 100;
}

/// Entrada criada ao confirmar um recebimento.
Doc docRecebido(Renda r, double valor, String data) => {
      'kind': 'entrada',
      'id': novoId('e'),
      'desc': r.nome,
      'valor': (valor * 100).round() / 100,
      'data': data,
      'cat': r.cat,
      'rd': r.id,
      'criado': DateTime.now().millisecondsSinceEpoch,
    };

/// Item da linha do tempo "Próximos recebimentos".
class ItemAgenda {
  final String id, data, nome;
  final double valor;
  final bool recebido, atrasado;
  /// Recebimento (null nas parcelas de empréstimo).
  final Renda? renda;
  ItemAgenda(this.id, this.data, this.nome, this.valor, this.recebido, this.atrasado, {this.renda});
}

List<ItemAgenda> agendaRecebimentos(Repo repo, {String? hoje}) {
  final h = hoje ?? hojeIso(), mA = ymDe(h);
  final it = <ItemAgenda>[];
  for (final r in repo.rendas.where((r) => r.valor > 0)) {
    final esp = valorEsperado(repo, r, hoje: h);
    // mensais: este mês e o próximo; anuais e de data única: até 2 meses à frente
    final meses = r.freq == 'mensal' ? [mA, ymAdd(mA, 1)] : [mA, ymAdd(mA, 1), ymAdd(mA, 2)];
    for (final ym in meses) {
      final st = statusRenda(repo, r, ym, hoje: h);
      if (st == null) continue;
      final d = st.rec?.data ?? st.data;
      if (st.rec != null && ymDe(d) != mA) continue;
      if (st.rec == null && ym != mA && it.any((x) => x.id == r.id && !x.recebido)) continue;
      it.add(ItemAgenda(r.id, d, r.nome, st.rec?.valor ?? esp, st.rec != null, st.rec == null && d.compareTo(h) < 0, renda: r));
    }
  }
  for (final e in emprestimos(repo)) {
    final D = dadosEmprestimo(repo, e, hoje: h);
    if (D.quitado || D.prox == null) continue;
    final v = D.prox!.valor - D.prox!.coberto;
    it.add(ItemAgenda(e.id, D.prox!.venc, 'Parcela · ${e.pessoa}', v < 0 ? 0 : v, false, D.prox!.venc.compareTo(h) < 0));
  }
  it.sort((a, b) => a.data.compareTo(b.data));
  final rec = it.where((x) => x.recebido).toList();
  final fut = it.where((x) => !x.recebido).toList();
  return [if (rec.isNotEmpty) rec.last, ...fut].take(4).toList();
}

// =====================================================================
// Cartões de crédito
// =====================================================================

class CartaoCredito {
  final Doc d;
  CartaoCredito(this.d);
  String get id => str(d['id']);
  String get nome => str(d['nome'], 'Cartão');
  String get banco => str(d['banco']);
  double get limite => numD(d['limite']);
  int get fecha => numI(d['fecha']) ?? 1;
  int get vence => numI(d['vence']) ?? 10;
  String get cor => str(d['cor'], '#820ad1');
  int get criado => numI(d['criado']) ?? 0;

  /// Datas de fechamento e vencimento da fatura que vence no mês [ym].
  ({String fech, String venc}) dias(String ym) {
    final fy = fecha < vence ? ym : ymAdd(ym, -1);
    return (fech: ymd(fy, fecha), venc: ymd(ym, vence));
  }

  /// Fatura (mês do vencimento) em que cai uma compra feita na data [d].
  String faturaDe(String data) {
    final b = ymDe(data);
    for (var k = -1; k <= 3; k++) {
      final ym = ymAdd(b, k);
      if (data.compareTo(dias(ym).fech) < 0) return ym;
    }
    return ymAdd(b, 1);
  }
}

List<CartaoCredito> cartoes(Repo r) => r.doTipo('cartao').map(CartaoCredito.new).toList()..sort((a, b) => a.criado.compareTo(b.criado));

/// Compra no cartão (lançada ou parcela prevista).
class ItemFatura {
  final Gasto? g;
  final String desc, cat, fat;
  final double valor;
  final int? parcI, parcN;
  final bool prevista;
  ItemFatura({this.g, required this.desc, required this.cat, required this.fat, required this.valor, this.parcI, this.parcN, this.prevista = false});
}

String _baseDesc(String d) => d
    .replaceAll(RegExp(r'\s*[-–·]?\s*\(?\s*parcela\s*\d{1,2}\s*(\/|de)\s*\d{1,2}\s*\)?\s*$', caseSensitive: false), '')
    .replaceAll(RegExp(r'\s*\(?\d{1,2}\/\d{1,2}\)?\s*$'), '')
    .trim();

Map? _parc(Gasto g) => g.d['parc'] is Map ? g.d['parc'] as Map : null;

String _chaveGrupo(Gasto g) {
  final p = _parc(g);
  if (p != null && p['g'] is String) return p['g'] as String;
  return '${_baseDesc(g.desc).toLowerCase()}|${p != null ? numI(p['n']) : 1}|${g.valor.toStringAsFixed(2)}';
}

class Fatura {
  final String ym, fech, venc, st; // st: futura | aberta | fechada | vencida | paga
  final List<ItemFatura> itens;
  final double total, pago;
  Fatura(this.ym, this.fech, this.venc, this.st, this.itens, this.total, this.pago);
  double get falta => total - pago > 0 ? ((total - pago) * 100).round() / 100 : 0;
  String get stTexto => const {'futura': 'Próxima', 'aberta': 'Aberta', 'fechada': 'Fechada', 'vencida': 'Vencida', 'paga': 'Paga'}[st]!;
}

class ResumoCartao {
  final CartaoCredito c;
  final String atual;
  final List<Fatura> faturas;
  final double usado;
  ResumoCartao(this.c, this.atual, this.faturas, this.usado);
  double? get disponivel => c.limite > 0 ? c.limite - usado : null;
  Fatura get faturaAtual => faturas.firstWhere((f) => f.ym == atual);
}

ResumoCartao resumoCartao(Repo repo, CartaoCredito c, {String? hoje}) {
  final h = hoje ?? hojeIso();
  final gs = repo.gastos.where((g) => g.d['cartao'] == c.id).toList();
  // parcelas futuras ainda não lançadas
  final grupos = <String, List<Gasto>>{};
  for (final g in gs) {
    final p = _parc(g);
    if (p != null && (numI(p['n']) ?? 1) > 1 && g.d['fat'] is String) (grupos[_chaveGrupo(g)] ??= []).add(g);
  }
  final proj = <ItemFatura>[];
  for (final l in grupos.values) {
    final top = l.reduce((a, b) => (numI(_parc(b)!['i']) ?? 1) > (numI(_parc(a)!['i']) ?? 1) ? b : a);
    final tem = {for (final g in l) numI(_parc(g)!['i'])};
    final ti = numI(_parc(top)!['i']) ?? 1, tn = numI(_parc(top)!['n']) ?? 1;
    for (var i = ti + 1; i <= tn; i++) {
      if (tem.contains(i)) continue;
      proj.add(ItemFatura(desc: _baseDesc(top.desc), cat: top.cat, fat: ymAdd(top.d['fat'] as String, i - ti), valor: top.valor, parcI: i, parcN: tn, prevista: true));
    }
  }
  final atual = c.faturaDe(h);
  final yms = <String>{atual, for (final g in gs) if (g.d['fat'] is String) g.d['fat'] as String, for (final p in proj) p.fat}.toList()..sort();
  final cpags = repo.doTipo('cpag').where((p) => p['cartao'] == c.id).toList();
  final faturas = <Fatura>[];
  for (final ym in yms) {
    final itens = <ItemFatura>[
      for (final g in gs.where((g) => g.d['fat'] == ym))
        ItemFatura(g: g, desc: g.desc, cat: g.cat, fat: ym, valor: g.valor, parcI: numI(_parc(g)?['i']), parcN: numI(_parc(g)?['n'])),
      ...proj.where((p) => p.fat == ym),
    ]..sort((a, b) => (b.g?.data ?? '').compareTo(a.g?.data ?? ''));
    final total = (itens.fold<double>(0, (t, i) => t + i.valor) * 100).round() / 100;
    final pago = cpags.where((p) => p['fat'] == ym).fold<double>(0, (t, p) => t + numD(p['valor']));
    final dd = c.dias(ym), fechAnt = c.dias(ymAdd(ym, -1)).fech;
    final st = h.compareTo(fechAnt) < 0
        ? 'futura'
        : h.compareTo(dd.fech) < 0
            ? 'aberta'
            : (total <= .009 || pago >= total - .009)
                ? 'paga'
                : h.compareTo(dd.venc) > 0
                    ? 'vencida'
                    : 'fechada';
    faturas.add(Fatura(ym, dd.fech, dd.venc, st, itens, total, pago));
  }
  final usado = faturas.where((f) => f.st != 'paga').fold<double>(0, (t, f) => t + f.falta);
  return ResumoCartao(c, atual, faturas, usado);
}

/// Registros de uma compra no cartão, dividida em parcelas.
List<Doc> docsCompra(CartaoCredito c, {required String desc, required double valor, required int parcelas, required String data, required String cat}) {
  final n = parcelas < 1 ? 1 : parcelas;
  final f0 = c.faturaDe(data), grupo = novoId('cp'), agora = DateTime.now().millisecondsSinceEpoch;
  final cent = (valor * 100).round(), parte = cent ~/ n, resto = cent - parte * n;
  return List.generate(n, (i) {
    final ym = ymAdd(ymDe(data), i);
    return <String, dynamic>{
      'kind': 'gasto',
      'id': '${novoId('g')}$i',
      'desc': n > 1 ? '$desc (${i + 1}/$n)' : desc,
      'valor': (parte + (i < resto ? 1 : 0)) / 100,
      'data': ymd(ym, int.parse(data.substring(8, 10))),
      'cat': cat,
      'pag': 'Crédito',
      'fixo': false,
      'criado': agora + i,
      'cartao': c.id,
      'fat': ymAdd(f0, i),
      if (n > 1) 'parc': {'i': i + 1, 'n': n, 'g': grupo},
    };
  });
}

/// Ids de todas as parcelas da mesma compra.
List<String> idsDaCompra(Repo repo, Gasto g) {
  if (_parc(g) == null) return [g.id];
  final k = _chaveGrupo(g);
  return repo.gastos.where((x) => x.d['cartao'] == g.d['cartao'] && _parc(x) != null && _chaveGrupo(x) == k).map((x) => x.id).toList();
}

// =====================================================================
// Dinheiro emprestado
// =====================================================================

class Emprestimo {
  final Doc d;
  Emprestimo(this.d);
  String get id => str(d['id']);
  String get pessoa => str(d['pessoa'], 'Alguém');
  String get primeiroNome => pessoa.trim().split(RegExp(r'\s+')).first;
  double get valor => numD(d['valor']);
  String get data => str(d['data'], hojeIso());
  String get ini => str(d['ini']);
  int get parc => numI(d['parc']) ?? 0;
  double get vparc => numD(d['vparc']);
  int get dia => numI(d['dia']) ?? 10;
  String get obs => str(d['obs']);
  int get criado => numI(d['criado']) ?? 0;
}

class ParcelaEmp {
  final int k;
  final String ym, venc, st; // pago | parcial | atrasada | mes | futura
  final double valor, coberto;
  ParcelaEmp(this.k, this.ym, this.venc, this.st, this.valor, this.coberto);
}

class DadosEmp {
  final List<Doc> recebimentos;
  final double recebido, falta, valorParcela;
  final List<ParcelaEmp> agenda;
  DadosEmp(this.recebimentos, this.recebido, this.falta, this.valorParcela, this.agenda);
  ParcelaEmp? get prox => agenda.where((a) => a.st != 'pago').firstOrNull;
  List<ParcelaEmp> get atrasadas => agenda.where((a) => a.st == 'atrasada').toList();
  bool get quitado => falta <= .005;
}

List<Emprestimo> emprestimos(Repo r) => r.doTipo('emprestimo').map(Emprestimo.new).toList()..sort((a, b) => b.criado.compareTo(a.criado));

DadosEmp dadosEmprestimo(Repo repo, Emprestimo e, {String? hoje}) {
  final rs = repo.doTipo('receb').where((r) => r['emp'] == e.id).toList()..sort((a, b) => str(a['data']).compareTo(str(b['data'])));
  final recebido = (rs.fold<double>(0, (t, r) => t + numD(r['valor'])) * 100).round() / 100;
  final falta = e.valor - recebido > 0 ? ((e.valor - recebido) * 100).round() / 100 : 0.0;
  final h = hoje ?? hojeIso(), mAtual = ymDe(h);
  final parc = e.parc > 0 ? e.parc : 0;
  final vp = parc > 0 ? (e.valor / parc * 100).round() / 100 : e.vparc;
  final agenda = <ParcelaEmp>[];
  if (e.ini.isNotEmpty && (parc > 0 || vp > 0)) {
    final n = parc > 0 ? parc : (e.valor / (vp > .01 ? vp : .01)).ceil();
    var pago = recebido;
    for (var k = 0; k < n && k < 120; k++) {
      final ym = ymAdd(e.ini, k);
      final val = k == n - 1 ? ((e.valor - vp * (n - 1)) * 100).round() / 100 : vp;
      final cob = pago <= 0 ? 0.0 : (pago < val ? pago : val);
      pago -= val;
      final venc = ymd(ym, e.dia);
      final st = cob >= val - .005 ? 'pago' : (cob > 0 ? 'parcial' : (venc.compareTo(h) < 0 ? 'atrasada' : (ym == mAtual ? 'mes' : 'futura')));
      agenda.add(ParcelaEmp(k + 1, ym, venc, st, val, cob));
    }
  }
  return DadosEmp(rs, recebido, falta, vp, agenda);
}

/// Registros de um pagamento recebido de um empréstimo.
List<Doc> docsRecebimento(Repo repo, Emprestimo e, double valor, String data, {required bool lancarEntrada}) {
  final agora = DateTime.now().millisecondsSinceEpoch;
  final r = <String, dynamic>{'kind': 'receb', 'id': novoId('rc'), 'emp': e.id, 'valor': valor, 'data': data, 'criado': agora};
  final out = <Doc>[];
  if (lancarEntrada) {
    final en = <String, dynamic>{'kind': 'entrada', 'id': novoId('e'), 'desc': 'Pagamento de ${e.primeiroNome} (empréstimo)', 'valor': valor, 'data': data, 'cat': 'emprestimo', 'criado': agora, 'emp': e.id};
    final cs = repo.contas..sort((a, b) => b.saldo.compareTo(a.saldo));
    if (cs.isNotEmpty) en['conta'] = cs.first.id;
    out.add(en);
    r['entrada'] = en['id'];
    r['criouEntrada'] = true;
  }
  out.add(r);
  return out;
}

// ---------- o que foi um depósito (dividir em partes) ----------

/// Depósitos já lançados que podem conter o recebimento [r]: entradas perto
/// da data, maiores que a parte dele e que não são dele mesmo.
List<Entrada> depositosPara(Repo repo, Renda r, String data, double parte) {
  final ini = addDias(data, -12), fim = addDias(data, 12);
  return repo.entradas.where((e) {
    if (e.rd == r.id || linhaSomada(e)) return false;
    if (e.data.compareTo(ini) < 0 || e.data.compareTo(fim) > 0) return false;
    return e.valor > parte + .009;
  }).toList()
    ..sort((a, b) {
      final d = diasEntre(a.data, data).abs().compareTo(diasEntre(b.data, data).abs());
      return d != 0 ? d : b.valor.compareTo(a.valor);
    });
}

/// Linha antiga que a importação montava somando as transferências entre as
/// suas contas no mês (não existe mais nas importações novas).
bool linhaSomada(Entrada e) => e.d['ext'] is String && (e.d['ext'] as String).startsWith('proprias|') && !(e.d['ext'] as String).contains('#');

/// Transferência de outra conta sua que você ainda não conferiu.
bool transfPendente(Entrada e) => e.d['pend'] == true && e.valor > 0;
List<Entrada> transfPendentes(Repo repo) => repo.entradas.where(transfPendente).toList()..sort((a, b) => b.data.compareTo(a.data));

/// O que uma parte do dinheiro foi: nome, categoria e, se for de um
/// recebimento cadastrado, o id dele.
class Natureza {
  final String rotulo, desc, cat;
  final String? rd;
  /// Valor esperado (dos recebimentos cadastrados), para já preencher.
  final double? valor;
  const Natureza(this.rotulo, this.desc, this.cat, [this.rd, this.valor]);
  String get chave => '$desc|$cat|${rd ?? ''}';
}

/// Opções para "o que foi esse dinheiro?": primeiro os recebimentos
/// cadastrados que caem perto dessa data e ainda não foram confirmados pelo
/// extrato; depois nomes comuns.
List<Natureza> naturezas(Repo repo, String data) {
  final out = <Natureza>[];
  final vistos = <String>{};
  void add(Natureza n) {
    if (vistos.add(n.desc.toLowerCase())) out.add(n);
  }

  final ym = ymDe(data);
  for (final o in repo.rendas.where((o) => o.valor > 0)) {
    for (final m in [ym, ymAdd(ym, 1), ymAdd(ym, -1)]) {
      final st = statusRenda(repo, o, m);
      if (st == null || diasEntre(st.data, data).abs() > 25) continue;
      // já veio do extrato: não oferece de novo (marcado à mão ainda pode)
      if (st.rec != null && (st.rec!.doExtrato || st.rec!.d['div'] != null)) continue;
      add(Natureza(o.nome, o.nome, o.cat, o.id, valorEsperado(repo, o)));
      break;
    }
  }
  final mes = int.parse(ym.substring(5, 7));
  if ((mes == 11 || mes == 12) && !out.any((n) => n.desc.contains('13'))) add(const Natureza('13º salário', '13º salário', 'salario'));
  add(const Natureza('Salário', 'Salário', 'salario'));
  add(const Natureza('Vale alimentação', 'Vale alimentação', 'beneficios'));
  add(const Natureza('Outra entrada', 'Outra entrada', 'outros_e'));
  return out;
}

double _c2(double v) => (v * 100).round() / 100;

/// Divide o depósito [e] nas [partes] (o que foi cada pedaço). O que sobrar
/// continua no lançamento original (numa transferência entre suas contas,
/// continua sem contar como entrada). O total no extrato não muda.
List<Doc> docsPartes(Entrada e, List<(Natureza, double)> partes) {
  final agora = DateTime.now().millisecondsSinceEpoch;
  final grp = e.d['div'] is String ? e.d['div'] as String : novoId('dv');
  final tot = e.d['divT'] != null ? numD(e.d['divT']) : e.valor;
  final base = Map<String, dynamic>.from(e.d)
    ..remove('_u')
    ..remove('pend');
  final primeira = e.d['div'] == null && e.d['divO'] == null;
  final orig = {'desc': e.desc, 'cat': e.cat, if (e.rd != null) 'rd': e.rd};
  final soma = partes.fold<double>(0, (a, p) => a + p.$2);
  final sobra = _c2(e.valor - soma);
  final ext = e.d['ext'];
  final out = <Doc>[];
  Doc parte(Natureza n, double v, {String? id}) {
    final d = <String, dynamic>{...base, 'valor': _c2(v), 'desc': n.desc, 'cat': n.cat, 'div': grp, 'divT': tot}
      ..remove('rd')
      ..remove('divO');
    if (n.rd != null) d['rd'] = n.rd;
    if (id != null) {
      d['id'] = id;
      d['criado'] = agora + out.length;
      d.remove('ext');
      if (ext is String && ext.isNotEmpty) d['ext'] = '$ext#$id';
    }
    return d;
  }

  if (sobra > .009) {
    // o lançamento original fica com a sobra
    out.add({...base, 'valor': sobra, 'div': grp, 'divT': tot, if (primeira) 'divO': orig});
    for (final (n, v) in partes) {
      out.add(parte(n, v, id: '${novoId('e')}${out.length}'));
    }
  } else {
    // a primeira parte fica no lançamento original (mantém o vínculo com o extrato)
    for (var k = 0; k < partes.length; k++) {
      final (n, v) = partes[k];
      final d = k == 0 ? parte(n, v) : parte(n, v, id: '${novoId('e')}$k');
      if (k == 0 && primeira) d['divO'] = orig;
      if (k == 0 && e.d['divO'] != null) d['divO'] = e.d['divO'];
      out.add(d);
    }
  }
  return out;
}

/// Recebimentos marcados à mão que este depósito confirma: somem, porque
/// agora o dinheiro está no depósito (senão contaria duas vezes).
List<String> manuaisSubstituidos(Repo repo, Entrada e, List<(Natureza, double)> partes) {
  final rds = {for (final (n, _) in partes) if (n.rd != null) n.rd!};
  return [
    for (final x in repo.entradas)
      if (x.id != e.id && x.rd != null && rds.contains(x.rd) && !x.doExtrato && x.d['div'] == null && diasEntre(x.data, e.data).abs() <= 15) x.id,
  ];
}

/// Partes de um depósito dividido.
List<Entrada> partesDivisao(Repo repo, String grp) => repo.entradas.where((e) => e.d['div'] == grp).toList();

/// Junta de novo um depósito dividido. Devolve o que salvar e o que apagar.
({List<Doc> salvar, List<String> apagar}) desfazerDivisao(Repo repo, String grp) {
  final ps = partesDivisao(repo, grp);
  final base = ps.where((e) => e.d['divO'] is Map).firstOrNull;
  if (base == null) return (salvar: const [], apagar: [for (final e in ps) e.id]);
  final o = Map<String, dynamic>.from(base.d['divO'] as Map);
  final doc = Map<String, dynamic>.from(base.d)
    ..remove('_u')
    ..remove('div')
    ..remove('divT')
    ..remove('divO')
    ..remove('rd');
  doc['valor'] = _c2(numD(base.d['divT']));
  doc['desc'] = o['desc'] ?? base.desc;
  doc['cat'] = o['cat'] ?? base.cat;
  if (o['rd'] is String) doc['rd'] = o['rd'];
  final ext = base.d['ext'];
  if (ext is String && ext.contains('#')) doc['ext'] = ext.split('#').first;
  // transferência entre suas contas volta para "a conferir"
  if (doc['cat'] == 'proprias' && numD(doc['valor']) > 0) doc['pend'] = true;
  return (salvar: [doc], apagar: [for (final e in ps) if (e.id != base.id) e.id]);
}

// ---------- o app lembra como você classificou as transferências ----------

/// Grava como uma transferência entre suas contas foi classificada (ou que
/// foi só troca de conta), para sugerir igual da próxima vez.
Doc docAprendeTransf(Entrada e, List<(Natureza, double)>? partes) => {
      'kind': 'aprTransf',
      'id': 'apr_${(e.valor * 100).round()}',
      'valor': e.valor,
      'dia': int.parse(e.data.substring(8, 10)),
      'data': e.data,
      'so': partes == null,
      'partes': [
        for (final (n, v) in partes ?? const <(Natureza, double)>[]) {'desc': n.desc, 'cat': n.cat, if (n.rd != null) 'rd': n.rd, 'valor': v},
      ],
    };

/// O que foi feito da última vez com uma transferência parecida: mesmo valor
/// (até 1% de diferença) ou mesma época do mês com valor parecido (até 20%).
({String data, bool so, List<(Natureza, double)> partes})? sugestaoTransf(Repo repo, Entrada e) {
  final dia = int.parse(e.data.substring(8, 10));
  Doc? melhor;
  var nota = 99.0;
  for (final d in repo.doTipo('aprTransf')) {
    final v = numD(d['valor']);
    if (v <= 0 || str(d['data']) == e.data && v == e.valor) continue;
    final dv = (v - e.valor).abs() / e.valor;
    final dd = ((d['dia'] is num ? (d['dia'] as num).toInt() : 0) - dia).abs();
    double n;
    if (dv <= .01) {
      n = dv;
    } else if (dv <= .2 && dd <= 4) {
      n = 1 + dv + dd / 10;
    } else {
      continue;
    }
    if (n < nota) {
      nota = n;
      melhor = d;
    }
  }
  if (melhor == null) return null;
  final ps = <(Natureza, double)>[];
  for (final x in (melhor['partes'] as List? ?? const []).whereType<Map>()) {
    final desc = str(x['desc']);
    ps.add((Natureza(desc, desc, str(x['cat'], 'outros_e'), x['rd'] is String ? x['rd'] as String : null), numD(x['valor'])));
  }
  // valor diferente: a diferença vai para a maior parte
  if (ps.isNotEmpty) {
    final soma = ps.fold<double>(0, (a, p) => a + p.$2);
    final dif = e.valor - soma;
    if (dif.abs() > .009) {
      var k = 0;
      for (var i = 1; i < ps.length; i++) {
        if (ps[i].$2 > ps[k].$2) k = i;
      }
      final nv = ps[k].$2 + dif;
      if (nv > 0) ps[k] = (ps[k].$1, (nv * 100).round() / 100);
    }
  }
  return (data: str(melhor['data']), so: melhor['so'] == true, partes: ps);
}
