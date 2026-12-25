import 'package:carteira/dados/demo.dart';
import 'package:carteira/dados/repo.dart';
import 'package:carteira/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('abre o Início, troca de aba e abre o formulário de gasto', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    await t.pumpWidget(AppCarteira(repo: Repo.memoria(dadosDemo())));
    await t.pumpAndSettle();

    expect(find.text('Início'), findsWidgets);
    expect(find.text('Entrou'), findsOneWidget);
    await t.dragUntilVisible(find.text('Previsão do mês'), find.byType(ListView).first, const Offset(0, -300));
    expect(find.text('Previsão do mês'), findsOneWidget);

    // ao rolar para baixo o menu se recolhe; rolar um pouco para cima traz de volta
    await t.drag(find.byType(ListView).first, const Offset(0, 160));
    await t.pumpAndSettle();
    await t.tap(find.text('Extrato').last);
    await t.pumpAndSettle();
    expect(find.text('Buscar no mês'), findsOneWidget);
    await t.tap(find.text('Início').last);
    await t.pumpAndSettle();
    for (var k = 0; k < 6 && find.text('Gasto').evaluate().isEmpty; k++) {
      await t.drag(find.byType(ListView).first, const Offset(0, 400), warnIfMissed: false);
      await t.pumpAndSettle();
    }
    // o atalho pode estar meio escondido no alto da lista (ela guarda a rolagem)
    await t.ensureVisible(find.text('Gasto').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Gasto').first);
    await t.pumpAndSettle();
    expect(find.text('Novo gasto'), findsOneWidget);
  });

  testWidgets('animação de abertura aparece e some sozinha', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(AppCarteira(repo: Repo.memoria(dadosDemo())));
    await t.pump(const Duration(milliseconds: 1300));
    expect(find.text('Diário da Carteira'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('Diário da Carteira'), findsNothing);
    expect(find.text('Entrou'), findsOneWidget);
  });
}
