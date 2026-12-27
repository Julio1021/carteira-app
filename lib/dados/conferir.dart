// "Para conferir": tudo que pede uma ação sua, num lugar só.
import '../util/fmt.dart';
import 'avisos.dart';
import 'invest_pat.dart';
import 'modelos.dart';
import 'patrimonio.dart';
import 'planejar.dart';
import 'repo.dart';

class Pendencia {
  /// Chave estável (para "ignorar").
  final String k;
  /// transf · receber · conta · semcat · rend · fixos · aviso
  final String tipo;
  final String titulo, sub;
  final double? valor;
  /// 3 urgente · 2 atenção · 1 informação · 0 boa notícia
  final int sev;
  final Object? obj;
  const Pendencia(this.k, this.tipo, this.titulo, this.sub, {this.valor, this.sev = 2, this.obj});
  bool get podeIgnorar => tipo != 'transf' && tipo != 'conta' && tipo != 'invsem';
}

const gruposConferir = <String, String>{
  'transf': 'Veio de outra conta sua',
  'receber': 'Ainda não apareceu',
  'conta': 'Contas atrasadas',
  'semcat': 'Gastos sem categoria',
  'invsem': 'Aplicações para ligar',
  'confap': 'Aportes que não batem',
  'rend': 'Rendimentos fora do normal',
  'fixos': 'Gastos fixos do mês passado',
  'aviso': 'Avisos do mês',
};

/// Tudo que está pendente, na ordem dos grupos acima.
List<Pendencia> pendencias(Repo repo, {String? hoje}) {
  final h = hoje ?? hojeIso();
  final ym = ymDe(h);
  final ocultos = repo.lista('conf.ocultos').toSet();
  final out = <Pendencia>[];

  for (final e in transfPendentes(repo)) {
    out.add(Pendencia('transf+${e.id}', 'transf', 'Chegou ${brl(e.valor)} de outra conta sua', 'Em ${dataCurta(e.data)}. Foi salário, vale, 13º ou só troca de conta?', sev: 3, obj: e));
  }

  for (final r in repo.rendas.where((r) => r.valor > 0)) {
    for (final m in [ymAdd(ym, -1), ym]) {
      final st = statusRenda(repo, r, m, hoje: h);
      if (st == null || st.rec != null || st.data.compareTo(h) > 0) continue;
      // do mês passado, só se foi há pouco (mais antigo que isso já virou passado)
      if (diasEntre(st.data, h).abs() > 20) continue;
      final k = 'rec+${r.id}+$m';
      if (ocultos.contains(k)) continue;
      final atraso = diasEntre(st.data, h) - 1;
      out.add(Pendencia(
        k,
        'receber',
        m == ym ? '${r.nome} ainda não apareceu' : '${r.nome} de ${mesLongo(m).split(' ').first.toLowerCase()} ainda não apareceu',
        atraso <= 0 ? 'Era para hoje (${dataCurta(st.data)}). Já entrou?' : 'Era para ${dataCurta(st.data)}, há $atraso dia${atraso == 1 ? '' : 's'}. Já entrou?',
        valor: valorEsperado(repo, r, hoje: h),
        sev: atraso > 3 ? 3 : 2,
        obj: (r: r, st: st),
      ));
    }
  }

  if (repo.doTipo('pagar').isNotEmpty) {
    for (final i in mesContas(repo, ym, hoje: h).abertas.where((i) => i.st == 'atrasada')) {
      final atraso = -i.dias;
      out.add(Pendencia('conta+${i.idPagto}', 'conta', i.b.nome, 'Venceu em ${dataCurta(i.venc)}${atraso > 0 ? ', há $atraso dia${atraso == 1 ? '' : 's'}' : ''}.', valor: i.valor, sev: 3, obj: i));
    }
  }

  final ini = '${ymAdd(ym, -1)}-01';
  for (final g in repo.gastos) {
    if (g.cat != 'outros' || g.d['okCat'] == true || g.data.compareTo(ini) < 0) continue;
    out.add(Pendencia('semcat+${g.id}', 'semcat', g.desc, '${dataCurta(g.data)} · está em Outros. Qual é a categoria?', valor: g.valor, sev: 1, obj: g));
  }

  final c = calcularCarteira(repo);
  if (c.ativos.isNotEmpty) {
    final sem = investidosSemAtivo(repo);
    if (sem.isNotEmpty) {
      final tot = sem.fold<double>(0, (t, i) => t + i.liquido);
      out.add(Pendencia('invsem', 'invsem', sem.length == 1 ? '1 aplicação sem investimento' : '${sem.length} aplicações sem investimento',
          'Saíram da conta para investir, mas não estão ligadas a nenhum investimento. Diga para qual foi cada uma.', valor: tot, sev: 2, obj: sem));
    }
    if (repo.investidos.isNotEmpty) {
      final dif = conferenciaMeses(repo, c, hoje: h).where((m) => !m.bate).toList();
      if (dif.isNotEmpty) {
        final k = 'confap+${dif.map((m) => '${m.ym}:${m.diferenca.round()}').join(',')}';
        out.add(Pendencia(k, 'confap', dif.length == 1 ? '1 mês com aporte diferente' : '${dif.length} meses com aporte diferente',
            'O que saiu da conta para investir não bate com o que foi lançado nos investimentos.', sev: 1, obj: dif));
      }
    }
  }
  for (final x in rendimentosSuspeitos(c).where((x) => diasEntre(x.l.data, h).abs() <= 120).take(6)) {
    out.add(Pendencia(
      'rend+${x.l.id}',
      'rend',
      '${x.a.nome}: ${x.rend >= 0 ? 'subiu' : 'caiu'} ${brl(x.rend.abs())} em ${dataCurta(x.l.data)}',
      'Variou ${pct(x.pc.abs())}, muito acima do normal. Você ${x.rend >= 0 ? 'colocou' : 'tirou'} dinheiro e não informou?',
      sev: 1,
      obj: x,
    ));
  }

  for (final a in avisosDoMes(repo, hoje: h)) {
    if (a.fixos) {
      out.add(Pendencia('aviso+${a.k}', 'fixos', 'Gastos fixos para lançar', a.texto, sev: 1, obj: a));
    } else if (a.sev >= 2) {
      out.add(Pendencia('aviso+${a.k}', 'aviso', a.sev >= 3 ? 'Passou do limite' : 'Atenção aos gastos', a.texto, sev: a.sev, obj: a));
    }
  }
  return [
    for (final g in gruposConferir.keys) ...out.where((p) => p.tipo == g && !ocultos.contains(p.k)),
  ];
}

/// Quantas pendências pedem ação (os avisos do mês não entram na conta).
int nPendencias(Repo repo) => pendencias(repo).where((p) => p.tipo != 'aviso').length;

/// Some com a pendência da lista (ex.: "não veio este mês", "está certo").
Future<void> ignorarPendencia(Repo repo, Pendencia p) async {
  switch (p.tipo) {
    case 'semcat':
      final g = p.obj as Gasto;
      await repo.salvar({...g.d, 'okCat': true});
    case 'rend':
      final l = (p.obj as ({Lancamento l, Ativo a, double rend, double pc})).l;
      await repo.salvar({...l.d, 'okRend': true});
    case 'fixos' || 'aviso':
      final a = p.obj as Aviso;
      await repo.guardarLista('av.ocultos', [...repo.lista('av.ocultos'), a.k].reversed.take(300).toList());
    default:
      await repo.guardarLista('conf.ocultos', [...repo.lista('conf.ocultos'), p.k].reversed.take(400).toList());
  }
}

/// As pendências numa linha por assunto ("15 valores chegaram de outra conta
/// sua"), para o cartão do Início não repetir a mesma frase várias vezes. Se não
/// couberem em [linhas], a última diz quantas faltaram.
List<String> resumoPendencias(List<Pendencia> ps, {int linhas = 4}) {
  final n = <String, List<Pendencia>>{};
  for (final p in ps) {
    (n[p.tipo] ??= []).add(p);
  }
  // um assunto a mais ocupa o mesmo espaço que "e mais 1": aparece inteiro
  final cabem = n.length == linhas + 1 ? n.length : linhas;
  final resto = n.values.skip(cabem).fold<int>(0, (t, l) => t + l.length);
  return [
    for (final e in n.entries.take(cabem))
      switch (e.key) {
        'transf' => e.value.length == 1 ? '1 valor chegou de outra conta sua' : '${e.value.length} valores chegaram de outra conta sua',
        'receber' => e.value.length == 1 ? e.value.first.titulo : '${e.value.length} recebimentos ainda não apareceram',
        'conta' => e.value.length == 1 ? '${e.value.first.titulo}: conta atrasada' : '${e.value.length} contas atrasadas',
        'semcat' => e.value.length == 1 ? '1 gasto sem categoria' : '${e.value.length} gastos sem categoria',
        'rend' => e.value.length == 1 ? '1 rendimento fora do normal' : '${e.value.length} rendimentos fora do normal',
        // estas juntam vários lançamentos numa pendência só
        'invsem' => 'Dizer para onde ${(e.value.first.obj as List).length == 1 ? 'foi 1 aplicação' : 'foram ${(e.value.first.obj as List).length} aplicações'}',
        'confap' => 'Aportes que não batem em ${(e.value.first.obj as List).length} ${(e.value.first.obj as List).length == 1 ? 'mês' : 'meses'}',
        _ => e.value.first.titulo,
      },
    if (resto > 0) 'e mais $resto',
  ];
}
