import 'dart:async';

import 'package:carteira/dados/demo.dart';
import 'package:carteira/dados/pcloud.dart';
import 'package:carteira/dados/repo.dart';
import 'package:carteira/main.dart';
import 'package:carteira/telas/documentos.dart';
import 'package:carteira/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('onde o PDF fica com as barras na tela', () {
    // área de 704, a barra de cima cobre 75 dela e a de baixo, 113
    (double, PontaPdf) r(double altura, double rolado) => recuoPdf(tela: 704, cima: 75, baixo: 113, altura: altura, rolado: rolado);
    test('página que cabe entre as barras: no centro das duas', () => expect(r(509, 0), (-19.0, PontaPdf.meio)));
    test('cabe na tela, mas não entre as barras: o topo encosta na de cima', () => expect(r(640, 0), (43.0, PontaPdf.meio)));
    test('no começo desce até a barra de cima', () => expect(r(2066, 0), (75.0, PontaPdf.comeco)));
    test('no meio da leitura não se mexe', () => expect(r(2066, 500), (0.0, PontaPdf.meio)));
    test('no fim sobe até a barra de baixo', () => expect(r(2066, 1362), (-113.0, PontaPdf.fim)));
  });

  Future<void> abre(WidgetTester t, int id) async {
    t.view.physicalSize = const Size(720, 1520);
    t.view.devicePixelRatio = 2;
    t.view.padding = const FakeViewPadding(top: 112, bottom: 32);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    PCloud.i.demo = true;
    addTearDown(() => PCloud.i.demo = false);
    await PCloud.i.carregar();
    await t.pumpWidget(MaterialApp(home: TelaVerDocumento(id: id)));
    await t.pumpAndSettle();
  }

  testWidgets('ao sair do visualizador, as faixas do celular voltam à cor do app', (t) async {
    SharedPreferences.setMockInitialValues({});
    PCloud.i.demo = true;
    addTearDown(() => PCloud.i.demo = false);
    await PCloud.i.carregar();
    await t.pumpWidget(AppCarteira(repo: Repo.memoria(dadosDemo())));
    await t.pumpAndSettle();
    expect(SystemChrome.latestStyle!.systemNavigationBarColor, G.fundo);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    unawaited(nav.push(MaterialPageRoute<void>(builder: (_) => const TelaVerDocumento(id: 12))));
    await t.pumpAndSettle();
    expect(SystemChrome.latestStyle!.systemNavigationBarColor, const Color(0xFF111214));
    nav.pop();
    await t.pumpAndSettle();
    expect(SystemChrome.latestStyle!.systemNavigationBarColor, G.fundo);
  });

  for (final (id, nome) in const [(12, 'PDF'), (11, 'foto')]) {
    testWidgets('$nome: um toque esconde as barras e outro traz de volta; deslizar esconde', (t) async {
      await abre(t, id);
      final voltar = find.byTooltip('Voltar').hitTestable(), opcoes = find.text('Opções').hitTestable();
      void naTela(bool v) {
        expect(voltar, v ? findsOneWidget : findsNothing);
        expect(opcoes, v ? findsOneWidget : findsNothing);
      }

      const meio = Offset(180, 380);
      naTela(true);
      await t.tapAt(meio);
      await t.pumpAndSettle();
      naTela(false);
      await t.tapAt(meio);
      await t.pumpAndSettle();
      naTela(true);

      // para cima ou para baixo
      for (final dy in const [-120.0, 120.0]) {
        await t.dragFrom(meio, Offset(0, dy));
        await t.pumpAndSettle();
        naTela(false);
        // deslizar de novo não traz as barras: só o toque
        await t.dragFrom(meio, Offset(0, -dy));
        await t.pumpAndSettle();
        naTela(false);
        await t.tapAt(meio);
        await t.pumpAndSettle();
        naTela(true);
      }

      // o dedo tremer um pouco ainda é um toque
      final dedo = await t.startGesture(meio);
      await dedo.moveBy(const Offset(4, -8));
      await dedo.up();
      await t.pumpAndSettle();
      naTela(false);
    });
  }
}
