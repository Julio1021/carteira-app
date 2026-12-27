import 'package:carteira/dados/patrimonio.dart';
import 'package:carteira/dados/repo.dart';
import 'package:carteira/telas/valor_invest.dart';
import 'package:carteira/widgets/comum.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('segurar o cartão por 1,2 s abre a escolha e troca o visual', (t) async {
    SharedPreferences.setMockInitialValues({});
    estiloValor.value = EstiloValor.noFundo;
    t.view.physicalSize = const Size(720, 1520);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final repo = Repo.memoria([
      {'kind': 'ativo', 'id': 'a', 'nome': 'CDB', 'classe': 'Renda Fixa', 'ordem': 1},
      {'kind': 'lanc', 'id': 'l1', 'ativo': 'a', 'data': '2026-10-07', 'saldo': 1000, 'aporte': 0},
      {'kind': 'lanc', 'id': 'l2', 'ativo': 'a', 'data': '2026-12-25', 'saldo': 1050, 'aporte': 0},
    ]);
    await t.pumpWidget(MaterialApp(
      home: RepoScope(
        repo: repo,
        child: Scaffold(body: ListView(padding: const EdgeInsets.all(16), children: [CartaoValor(c: calcularCarteira(repo))])),
      ),
    ));
    await t.pumpAndSettle();
    final cartao = find.textContaining('Seus investimentos');
    expect(find.text('Rentabilidade'), findsNothing);
    expect(find.textContaining('5,00%'), findsOneWidget);

    // soltar antes da hora não abre nada
    var dedo = await t.startGesture(t.getCenter(cartao));
    await t.pump(const Duration(milliseconds: 1000));
    await dedo.up();
    await t.pumpAndSettle();
    expect(find.text('Como mostrar o valor'), findsNothing);

    // sair rolando também não
    dedo = await t.startGesture(t.getCenter(cartao));
    await t.pump(const Duration(milliseconds: 300));
    await dedo.moveBy(const Offset(0, -40));
    await t.pump(const Duration(milliseconds: 1200));
    await dedo.up();
    await t.pumpAndSettle();
    expect(find.text('Como mostrar o valor'), findsNothing);

    // segurando até o fim, abre
    dedo = await t.startGesture(t.getCenter(cartao));
    await t.pump(const Duration(milliseconds: 1250));
    await dedo.up();
    await t.pumpAndSettle();
    expect(find.text('Como mostrar o valor'), findsOneWidget);

    await t.tap(find.text('Valor em cima'));
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
    }
    expect(find.text('Como mostrar o valor'), findsNothing);
    expect(estiloValor.value, EstiloValor.emCima);
    expect(find.text('Rentabilidade'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('estiloValor'), 'emCima');
  });
}
