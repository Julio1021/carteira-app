import 'package:carteira/dados/repo.dart';
import 'package:carteira/telas/lancar_valores.dart';
import 'package:carteira/widgets/comum.dart';
import 'package:carteira/widgets/pecas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Carteira parecida com a do Júlio: BANCO INTER é um grupo com dois CDBs,
/// NU BANK e MERCADO PAGO são simples. Movimentações do Extrato antes e
/// depois do último lançamento do Inter.
List<Map<String, dynamic>> _dados() {
  Map<String, dynamic> lanc(String a, String d, double s, [double ap = 0]) => {'kind': 'lanc', 'id': 'l_${a}_$d', 'ativo': a, 'data': d, 'saldo': s, 'aporte': ap};
  Map<String, dynamic> inv(String id, String d, double v, {bool resgate = false}) =>
      {'kind': 'invest', 'id': id, 'desc': 'Cdb Pos Di Liq. Banco Inter S A', 'valor': v, 'data': d, 'mov': resgate ? 'resgate' : 'aplic', 'criado': 1};
  return [
    {'kind': 'ativo', 'id': 'inter', 'nome': 'BANCO INTER', 'classe': 'Renda fixa', 'ordem': 0},
    {'kind': 'ativo', 'id': 'inter_a', 'nome': 'CDB Pos', 'classe': 'Renda fixa', 'pai': 'inter', 'ordem': 1},
    {'kind': 'ativo', 'id': 'inter_b', 'nome': 'CDB Porquinho', 'classe': 'Renda fixa', 'pai': 'inter', 'ordem': 2},
    {'kind': 'ativo', 'id': 'nu', 'nome': 'NU BANK', 'classe': 'Renda fixa', 'ordem': 3},
    {'kind': 'ativo', 'id': 'mp', 'nome': 'MERCADO PAGO', 'classe': 'Renda fixa', 'ordem': 4},
    lanc('inter_a', '2026-12-01', 10000),
    lanc('inter_b', '2026-12-01', 500),
    lanc('inter_a', '2026-12-18', 12600),
    lanc('inter_b', '2026-12-18', 505),
    lanc('nu', '2026-12-01', 3000),
    lanc('nu', '2026-12-19', 3010),
    lanc('mp', '2026-11-01', 800),
    inv('i21r', '2026-12-21', 1380.18, resgate: true),
    inv('i21a', '2026-12-21', 1400),
    inv('i16', '2026-12-16', 1800),
    inv('i10', '2026-12-10', 700),
  ];
}

Future<void> _abrir(WidgetTester t, Repo repo) async {
  await t.pumpWidget(MaterialApp(home: RepoScope(repo: repo, child: TelaLancarValores(key: UniqueKey(), dataInicial: '2026-12-25'))));
  await t.pumpAndSettle();
}

String _soltos(Repo repo) => [for (final i in repo.investidos) if (i.d['pat'] == null) '${i.id}(${i.data})'].join(', ');

void main() {
  testWidgets('movimentações ligadas ao salvar não voltam a aparecer', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final repo = Repo.memoria(_dados());

    // 1ª vez: tudo vem sugerido para o BANCO INTER, com a lista fechada
    await _abrir(t, repo);
    final doExtrato = find.text('4 valores do Extrato');
    expect(doExtrato, findsOneWidget);
    expect(find.byKey(const Key('destino-i21a')), findsNothing);
    await t.tap(doExtrato);
    await t.pumpAndSettle();
    for (final id in ['i21r', 'i21a', 'i16', 'i10']) {
      expect(find.descendant(of: find.byKey(Key('destino-$id')), matching: find.text('BANCO INTER')), findsOneWidget, reason: '$id deveria vir marcado');
    }
    // tocar no investimento abre as opções; escolher o que já estava marcado não desmarca
    await t.tap(find.byKey(const Key('destino-i21a')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('destino-i21a')), findsNothing);
    await t.tap(find.byIcon(Icons.check_rounded).first);
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('destino-i21a')), matching: find.text('BANCO INTER')), findsOneWidget);
    // a seta pergunta antes de sair; "Salvar" na pergunta salva
    t.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await t.pumpAndSettle();
    expect(find.text('Sair sem salvar?'), findsOneWidget);
    await t.tap(find.descendant(of: find.byType(JanelaVidro), matching: find.text('Salvar')));
    await t.pumpAndSettle();
    expect(_soltos(repo), '', reason: 'depois de salvar a 1ª vez ainda ficaram soltas');
    for (final id in ['i21r', 'i21a']) {
      expect(repo.porId(id)!['pat'], startsWith('l_inter_'), reason: '$id deveria estar no lançamento de hoje do Inter');
    }
    for (final id in ['i16', 'i10']) {
      expect(repo.porId(id)!['pat'], isNotNull, reason: '$id deveria ir para o dia dele');
    }

    // 2ª vez: não aparece de novo, e sair sem mexer em nada não pergunta
    await _abrir(t, repo);
    expect(find.textContaining(RegExp(r'valor(es)? do Extrato')), findsNothing, reason: 'voltou a aparecer: ${_soltos(repo)}');
    t.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await t.pumpAndSettle();
    expect(find.text('Sair sem salvar?'), findsNothing);

    // salvar de novo (outro lançamento) também não pode soltar nada
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(_soltos(repo), '', reason: 'salvar de novo soltou movimentações');
    await _abrir(t, repo);
    expect(find.textContaining(RegExp(r'valor(es)? do Extrato')), findsNothing, reason: 'voltou depois do 2º salvar: ${_soltos(repo)}');
  });
}
