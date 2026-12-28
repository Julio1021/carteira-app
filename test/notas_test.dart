import 'package:carteira/dados/demo.dart';
import 'package:carteira/dados/modelos.dart';
import 'package:carteira/dados/notas.dart';
import 'package:carteira/dados/repo.dart';
import 'package:carteira/main.dart';
import 'package:carteira/telas/notas.dart';
import 'package:carteira/widgets/comum.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Doc _nota(String id, String texto, DateTime quando) => {'kind': 'nota', 'id': id, 'texto': texto, 'quando': quando.millisecondsSinceEpoch};

void main() {
  final agora = DateTime(2026, 12, 27, 21, 5);

  group('ordem e textos', () {
    final repo = Repo.memoria([
      _nota('a', 'velha', agora.subtract(const Duration(days: 9))),
      _nota('b', 'do meio', agora.subtract(const Duration(days: 1))),
      _nota('c', 'nova', agora),
      {'kind': 'gasto', 'id': 'g', 'desc': 'Mercado', 'valor': 10.0, 'data': '2026-12-27'},
    ]);

    test('a escrita por último fica em cima, e dá para inverter', () {
      expect(notasEmOrdem(repo).map((n) => n.texto), ['nova', 'do meio', 'velha']);
      expect(notasEmOrdem(repo, antigasPrimeiro: true).map((n) => n.texto), ['velha', 'do meio', 'nova']);
    });

    test('mudar uma antiga leva para o topo', () async {
      final r = Repo.memoria(repo.todos);
      final velha = notasEmOrdem(r).last;
      await r.salvar(notaCom(velha, 'velha, com mais coisa', agora: agora.add(const Duration(minutes: 1)).millisecondsSinceEpoch));
      expect(notasEmOrdem(r).map((n) => n.texto), ['velha, com mais coisa', 'nova', 'do meio']);
    });

    test('quando foi escrita', () {
      String q(DateTime d) => quandoNota(d.millisecondsSinceEpoch, agora: agora);
      expect(q(agora), 'hoje, 21:05');
      expect(q(DateTime(2026, 12, 26, 8, 10)), 'ontem, 08:10');
      expect(q(DateTime(2026, 12, 21, 18)), '21/12, 18:00');
      expect(q(DateTime(2025, 12, 21, 18)), '21/12/2025, 18:00');
    });

    test('a primeira linha curta vira título', () {
      expect(partesNota('Mercado\ncafé e arroz'), ('Mercado', 'café e arroz'));
      expect(partesNota('Mercado\n\ncafé'), ('Mercado', 'café'));
      expect(partesNota('uma linha só'), (null, 'uma linha só'));
      expect(partesNota('${'x' * 70}\nresto').$1, null);
    });
  });

  /// [abrir]: a tela é aberta por cima de outra, para dar para voltar.
  Future<Repo> abre(WidgetTester t, List<Doc> docs, {bool abrir = false}) async {
    t.view.physicalSize = const Size(720, 1520);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final repo = Repo.memoria(docs);
    await t.pumpWidget(RepoScope(
      repo: repo,
      child: MaterialApp(home: abrir ? Builder(builder: (c) => TextButton(onPressed: () => abrirNotas(c), child: const Text('abrir'))) : const TelaNotas()),
    ));
    if (abrir) await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    return repo;
  }

  double altura(WidgetTester t, String texto) => t.getTopLeft(find.textContaining(texto)).dy;

  testWidgets('segurar o Início por 1,15 segundo abre; tocar ou soltar antes, não', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(720, 1520);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(AppCarteira(repo: Repo.memoria(dadosDemo())));
    await t.pumpAndSettle();
    final inicio = t.getCenter(find.text('Início').last), extrato = t.getCenter(find.text('Extrato').last);
    final bloco = find.text('Bloco de notas');

    // de outra aba: soltar antes da hora é um toque comum
    await t.tapAt(extrato);
    await t.pumpAndSettle();
    var dedo = await t.startGesture(inicio);
    await t.pump(const Duration(milliseconds: 1100));
    await dedo.up();
    await t.pumpAndSettle();
    expect(bloco, findsNothing);
    expect(find.text('Entrou'), findsOneWidget); // foi para o Início

    // segurar até o fim abre por cima da aba em que se está
    await t.tapAt(extrato);
    await t.pumpAndSettle();
    dedo = await t.startGesture(inicio);
    await t.pump(const Duration(milliseconds: 1160));
    await t.pumpAndSettle();
    expect(bloco, findsOneWidget);
    await dedo.up();
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Voltar').last);
    await t.pumpAndSettle();
    expect(bloco, findsNothing);
    expect(find.text('Buscar no mês'), findsOneWidget); // continua no Extrato
  });

  testWidgets('escreve, guarda em cima e inverte', (t) async {
    SharedPreferences.setMockInitialValues({});
    final repo = await abre(t, [_nota('a', 'Anotação antiga', DateTime.now().subtract(const Duration(days: 3)))], abrir: true);

    expect(find.text('Guardar'), findsNothing); // só aparece quando há texto
    await t.enterText(find.byType(TextField), 'Comprar lâmpada\npara a cozinha');
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(notasEmOrdem(repo).first.texto, 'Comprar lâmpada\npara a cozinha');
    expect(find.text('2 anotações'), findsOneWidget);
    expect(altura(t, 'Comprar lâmpada'), lessThan(altura(t, 'Anotação antiga')));

    await t.tap(find.text('Recentes em cima'));
    await t.pumpAndSettle();
    expect(find.text('Antigas em cima'), findsOneWidget);
    expect(altura(t, 'Comprar lâmpada'), greaterThan(altura(t, 'Anotação antiga')));

    // sair com texto na caixa guarda do mesmo jeito
    await t.enterText(find.byType(TextField), 'escrita e não guardada');
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Voltar').last);
    await t.pumpAndSettle();
    expect(notasEmOrdem(repo).first.texto, 'escrita e não guardada');
  });

  testWidgets('se o app fechar no meio, o texto volta para a caixa', (t) async {
    SharedPreferences.setMockInitialValues({});
    await abre(t, const []);
    expect(find.text('Nada anotado ainda'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'pela metade');
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(const SizedBox());
    await abre(t, const []);
    expect(find.text('pela metade'), findsOneWidget);
  });

  testWidgets('abrir: muda e salva sozinha; vazia pergunta; excluir pede confirmação', (t) async {
    SharedPreferences.setMockInitialValues({});
    final h = DateTime.now();
    final repo = await abre(t, [_nota('a', 'primeira', h.subtract(const Duration(days: 3))), _nota('b', 'segunda', h.subtract(const Duration(days: 1)))]);

    // só abrir e voltar não muda a ordem
    await t.tap(find.text('primeira'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Voltar').last);
    await t.pumpAndSettle();
    expect(notasEmOrdem(repo).first.texto, 'segunda');

    await t.tap(find.text('primeira'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'primeira, corrigida');
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Voltar').last);
    await t.pumpAndSettle();
    expect(notasEmOrdem(repo).map((n) => n.texto), ['primeira, corrigida', 'segunda']);

    // apagou o texto todo: pergunta; em "Cancelar" o texto volta
    await t.tap(find.text('segunda'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, '');
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Voltar').last);
    await t.pumpAndSettle();
    expect(find.text('Excluir esta anotação?'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(notasEmOrdem(repo).length, 2);
    await t.tap(find.byTooltip('Voltar').last);
    await t.pumpAndSettle();
    expect(find.text('Bloco de notas'), findsOneWidget);
    expect(find.text('segunda'), findsOneWidget);

    await t.longPress(find.text('segunda'));
    await t.pumpAndSettle();
    await t.tap(find.text('Excluir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Excluir').last);
    await t.pumpAndSettle();
    expect(notasEmOrdem(repo).map((n) => n.texto), ['primeira, corrigida']);
    expect(repo.tomb.keys, contains('b'));
  });
}
