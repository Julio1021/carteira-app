import 'package:carteira/dados/repo.dart';
import 'package:carteira/dados/resumo.dart';
import 'package:carteira/telas/conta_inicio.dart';
import 'package:carteira/telas/inicio_site.dart';
import 'package:carteira/util/fmt.dart';
import 'package:carteira/widgets/comum.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('cartão do Início: começa no clássico e troca entre os três visuais', (t) async {
    SharedPreferences.setMockInitialValues({});
    visualConta.value = 0;
    t.view.physicalSize = const Size(720, 1520);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final hoje = hojeIso(), ym = ymDe(hoje);
    final repo = Repo.memoria([
      {'kind': 'conta', 'id': 'ct', 'nome': 'Conta', 'saldo': 1000, 'data': hoje},
      {'kind': 'gasto', 'id': 'g', 'desc': 'Mercado', 'valor': 50, 'data': hoje, 'cat': 'mercado'},
    ]);
    var foi = '';
    await t.pumpWidget(MaterialApp(
      home: RepoScope(
        repo: repo,
        child: Scaffold(
          body: ListView(padding: const EdgeInsets.all(16), children: [
            HeroSite(r: ResumoMes.de(repo, ym), ym: ym, onMes: (_) {}, prev: previsaoMes(repo, ym), irEntradas: () => foi = 'entradas', irSaidas: () => foi = 'saidas'),
          ]),
        ),
      ),
    ));
    await t.pumpAndSettle();
    final emConta = find.text('Em conta');
    expect(emConta, findsOneWidget);
    expect(find.text('Fim do mês'), findsNothing, reason: 'no clássico é uma frase, não uma linha');
    await t.tap(find.text('Entrou'));
    expect(foi, 'entradas');

    Future<void> escolher(String nome) async {
      final dedo = await t.startGesture(t.getCenter(emConta));
      await t.pump(const Duration(milliseconds: 1250));
      await dedo.up();
      await t.pump(const Duration(milliseconds: 200));
      await t.pumpAndSettle();
      expect(find.text('Clássico'), findsOneWidget);
      await t.tap(find.text(nome));
      for (var i = 0; i < 3; i++) {
        await t.pump(const Duration(milliseconds: 300));
        await t.pumpAndSettle();
      }
      expect(find.text('Clássico'), findsNothing);
    }

    await escolher('Valor no fundo');
    expect(visualConta.value, 1);
    expect((await SharedPreferences.getInstance()).getString('estiloConta'), 'noFundo');
    expect(find.text('Fim do mês'), findsOneWidget);
    await t.tap(find.text('Saiu'));
    expect(foi, 'saidas');

    await escolher('Valor em cima');
    expect(visualConta.value, 2);
    await escolher('Clássico');
    expect(visualConta.value, 0);
    expect(find.text('Fim do mês'), findsNothing);
    await t.tap(find.text('Entrou'));
    expect(foi, 'entradas');
  });
}
