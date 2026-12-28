import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'dados/demo.dart';
import 'dados/repo.dart';
import 'dados/analise.dart';
import 'widgets/graficos.dart';
import 'dados/drive.dart';
import 'dados/drive_recusa.dart';
import 'dados/indices.dart';
import 'telas/inicio_site.dart';
import 'widgets/site.dart';
import 'widgets/minimal.dart';
import 'widgets/profundidade.dart';
import 'widgets/segurar.dart';
import 'widgets/vidro.dart';
import 'tema.dart';
import 'tema_site.dart';
import 'tela_cheia.dart';
import 'widgets/movimento.dart';
import 'telas/abertura.dart';
import 'telas/ajustes.dart';
import 'telas/extrato.dart';
import 'telas/lancar.dart';
import 'telas/limites.dart';
import 'telas/cartoes.dart';
import 'telas/emprestimos.dart';
import 'telas/planejar.dart';
import 'dados/patrimonio.dart';
import 'telas/patrimonio.dart';
import 'telas/lancar_valores.dart' show abrirLancarValores;
import 'telas/marcos.dart';
import 'dados/marcos.dart' show Marco;
import 'telas/avisos.dart';
import 'telas/busca.dart';
import 'telas/importar.dart';
import 'util/fmt.dart';
import 'widgets/comum.dart';
import 'widgets/largo.dart';
import 'widgets/formulario.dart';
import 'telas/descobertas.dart';
import 'telas/notas.dart';
import 'telas/objetivos.dart';
import 'telas/retro.dart';
import 'telas/valor_invest.dart';
import 'telas/conta_inicio.dart';
import 'telas/inicio_nuvem.dart';
import 'telas/mais.dart';
import 'telas/menu_site.dart';
import 'telas/documentos.dart';
import 'dados/notas.dart' show notasEmOrdem;
import 'dados/pcloud.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final demo = kIsWeb && Uri.base.queryParameters['demo'] == '1';
  await Vidros.carregar();
  if (demo) {
    aparencia.value = Uri.base.queryParameters['tema'] ?? 'minimal';
    if (Uri.base.queryParameters['oculto'] == '1') {
      privacidade.value = true;
      valoresOcultos = true;
    }
    indicesAtuais.value = indicesExemplo(ymDe(hojeIso()));
    visualInvest.value = Uri.base.queryParameters['valor'] == 'cima' ? 1 : 0;
    visualConta.value = switch (Uri.base.queryParameters['conta']) { 'fundo' => 1, 'cima' => 2, _ => 0 };
  } else {
    await carregarAparencia();
    await carregarAbertura();
    await carregarPrivacidade();
    await carregarTelaCheia();
    await carregarNome();
    await visualInvest.carregar();
    await visualConta.carregar();
    await LuzMovel.carregar();
    LuzMovel.ligar();
    valoresOcultos = privacidade.value;
  }
  // ?pc=0 mostra a tela de conectar ao pCloud nos prints
  PCloud.i.demo = demo && Uri.base.queryParameters['pc'] != '0';
  final repo = demo ? Repo.memoria(dadosDemo()) : Repo();
  if (!demo) {
    await repo.carregar();
    syncDrive = SyncDrive(repo);
    unawaited(syncDrive!.iniciar());
  }
  runApp(AppCarteira(repo: repo));
}

/// Liga/desliga o tema claro a partir da escolha em Ajustes e do tema do celular.
bool resolverClaro(String modo, Brightness celular) => temaSite(modo) != null ? !temaSite(modo)!.escuro : modo == 'claro' || modo == 'linho' || modo == 'ametista' || paletaNuvem(modo) != null || (modo == 'auto' && celular == Brightness.light);

void _barrasDoSistema() => aplicarBarras();

class AppCarteira extends StatefulWidget {
  final Repo repo;
  const AppCarteira({super.key, required this.repo});
  @override
  State<AppCarteira> createState() => _AppCarteiraState();
}

class _AppCarteiraState extends State<AppCarteira> with WidgetsBindingObserver {
  final _folhas = ObservaFolhas();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    aparencia.addListener(_aplicar);
    privacidade.addListener(_privacidade);
    G.claro = resolverClaro(aparencia.value, WidgetsBinding.instance.platformDispatcher.platformBrightness);
    G.linho = aparencia.value == 'linho';
    G.noite = aparencia.value == 'esmeralda';
    G.ametista = aparencia.value == 'ametista';
    G.nuvem = paletaNuvem(aparencia.value);
    G.site = temaSite(aparencia.value);
    _barrasDoSistema();
    // de novo com a primeira tela já no lugar: o Android pode repintar as faixas ao abrir
    WidgetsBinding.instance.addPostFrameCallback((_) => _barrasDeNovo());
  }

  Timer? _barras;
  void _barrasDeNovo() {
    aplicarBarras();
    _barras?.cancel();
    _barras = Timer(const Duration(milliseconds: 700), () {
      aplicarBarras();
      WidgetsBinding.instance.scheduleFrame(); // a tela aberta com cor própria repinta a dela
    });
  }

  @override
  void dispose() {
    aparencia.removeListener(_aplicar);
    privacidade.removeListener(_privacidade);
    WidgetsBinding.instance.removeObserver(this);
    _barras?.cancel();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _aplicar();

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _barrasDeNovo(); // o Android pode devolver as barras ao voltar para o app
      unawaited(syncDrive?.sincronizar());
      if (LuzMovel.carregou) LuzMovel.ligar();
    } else if (s == AppLifecycleState.paused || s == AppLifecycleState.hidden) {
      LuzMovel.desligar(); // o sensor não fica ligado com o app fechado
    }
  }

  void _aplicar() {
    final claro = resolverClaro(aparencia.value, WidgetsBinding.instance.platformDispatcher.platformBrightness);
    final linho = aparencia.value == 'linho', noite = aparencia.value == 'esmeralda', ametista = aparencia.value == 'ametista';
    final nuvem = paletaNuvem(aparencia.value);
    final site = temaSite(aparencia.value);
    if ((claro == G.claro && linho == G.linho && noite == G.noite && ametista == G.ametista && nuvem == G.nuvem && site == G.site) || !mounted) return;
    G.nuvem = nuvem;
    G.site = site;
    G.claro = claro;
    G.linho = linho;
    G.noite = noite;
    G.ametista = ametista;
    _barrasDoSistema();
    _refazerTudo();
  }

  /// Modo privacidade: os valores vêm de brl() (estático), então redesenha tudo.
  void _privacidade() {
    valoresOcultos = privacidade.value;
    if (mounted) _refazerTudo();
  }

  void _refazerTudo() {
    setState(() {});
    // As cores e os valores vêm de estáticos: pede para todas as telas abertas se redesenharem.
    void refazer(Element e) {
      e.markNeedsBuild();
      e.visitChildren(refazer);
    }
    (context as Element).visitChildren(refazer);
  }

  @override
  Widget build(BuildContext context) {
    return RepoScope(
      repo: widget.repo,
      child: MaterialApp(
        title: 'Diário da Carteira',
        debugShowCheckedModeBanner: false,
        navigatorObservers: [_folhas],
        theme: temaGrafite().copyWith(pageTransitionsTheme: PageTransitionsTheme(builders: {for (final p in TargetPlatform.values) p: const TransicaoProfunda()})),
        // Tela cheia (esconder a barra de cima): o app usa também a faixa onde ela ficava.
        // O fundo escuro aparece em volta da tela quando ela recua (folhas e janelas).
        builder: (context, child) => ColoredBox(
          color: const Color(0xFF060708),
          child: ListenableBuilder(
            listenable: Listenable.merge([telaCheia, telaCheiaTipo]),
            builder: (context, _) {
              final mq = MediaQuery.of(context);
              final semTopo = !kIsWeb && telaCheia.value && telaCheiaTipo.value != 'transparente';
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: estiloBarras(),
                child: MediaQuery(data: semTopo ? mq.copyWith(padding: mq.padding.copyWith(top: 0), viewPadding: mq.viewPadding.copyWith(top: 0)) : mq, child: child!),
              );
            },
          ),
        ),
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routes: {
          '/': (_) => const Casca(),
          '/ajustes': (_) => const TelaAjustes(),
        },
      ),
    );
  }
}

/// Estrutura do app: cabeçalho, abas e menu de baixo com o botão + no centro.
class Casca extends StatefulWidget {
  const Casca({super.key});
  @override
  State<Casca> createState() => _CascaState();
}

class _CascaState extends State<Casca> {
  int aba = 0;
  // cabeçalho e menu de baixo se recolhem ao rolar para baixo e voltam ao rolar para cima
  bool recolhido = false;
  double _acumulado = 0;
  String ym = ymDe(hojeIso());
  String filtroExtrato = 'tudo';
  String? catExtrato;
  int subPat = 0;
  bool analiseDemo = false;
  bool abrindo = false;
  double? congelarAbertura;
  bool _decidiuAbertura = false;

  static const _titulos = ['Início', 'Extrato', 'Planejar', 'Investimentos'];

  @override
  void initState() {
    super.initState();
    if (const bool.fromEnvironment('TESTE_DRIVE')) {
      // PROVISORIO: roda o login sozinho no celular simulado
      Future.delayed(const Duration(seconds: 10), () async {
        if (!mounted) return;
        Navigator.of(context).pushNamed('/ajustes');
        await Future.delayed(const Duration(seconds: 2));
        print('TESTE aparelho ${await Aparelho.dados()}');
        final r = await syncDrive!.conectar();
        print('TESTE resultado: $r / ${syncDrive!.recusa?.motivo} / ${syncDrive!.recusa?.resposta}');
      });
    }
    // Só para gerar prints na versão web de demonstração: ?demo=1&aba=1&tela=lancar
    if (kIsWeb && Uri.base.queryParameters['demo'] == '1') {
      final q = Uri.base.queryParameters;
      aba = (int.tryParse(q['aba'] ?? '') ?? 0).clamp(0, 3).toInt();
      subPat = (int.tryParse(q['sub'] ?? '') ?? 0).clamp(0, 4).toInt();
      analiseDemo = q['analise'] == '1';
      final ab = double.tryParse(q['abertura'] ?? '');
      if (ab != null) {
        abrindo = true;
        congelarAbertura = ab >= 1 ? null : ab;
      }
      _decidiuAbertura = true;
      final tela = q['tela'];
      if (tela != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (tela == 'lancar') abrirFormLanc(context);
          if (tela == 'docs') abrirDocumentos(context);
          if (tela == 'doc') {
            abrirDocumentos(context);
            PCloud.i.carregar().then((_) {
              final qual = int.tryParse(q['doc'] ?? '');
              if (mounted) abrirDocumento(context, PCloud.i.docs.firstWhere((x) => x.id == qual, orElse: () => PCloud.i.docs.first));
            });
          }
          if (tela == 'notas') abrirNotas(context);
          if (tela == 'nota') Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaNota(notasEmOrdem(RepoScope.ler(context)).first)));
          if (tela == 'entrada') abrirFormLanc(context, entrada: true);
          if (tela == 'menu') abrirMenuLancar(context);
          if (tela == 'menu-site') abrirMenuSite(context, ym);
          if (tela == 'invest') abrirFormLanc(context, investido: true);
          if (tela == 'grafico') {
            final h = historicoMeses(RepoScope.ler(context), ym, 12);
            abrirGraficoCheio(
              context,
              'Entrou × Saiu × Investiu',
              (alt) => GraficoBarras(
                rotulos: [for (final m in h) mesLongo(m.ym).substring(0, 3).toLowerCase()],
                valores: [for (final m in h) [m.entrou, m.saiu, m.investiu > 0 ? m.investiu : 0.0]],
                cores: [G.pos, G.saida, G.lavanda],
                nomes: const ['Entrou', 'Saiu', 'Investiu'],
                formatoY: curto,
                altura: alt,
              ),
            );
          }
          if (tela == 'ativo') {
            final c = calcularCarteira(RepoScope.ler(context));
            if (c.posicoes.isNotEmpty) Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaAtivo(id: c.posicoes.first.a.id)));
          }
          if (tela == 'retro') abrirRetro(context, mesDaRetro(RepoScope.ler(context), ym), inicial: int.tryParse(q['slide'] ?? '') ?? 0, parado: true);
          if (tela == 'rapido') abrirMenuLancar(context, rapidoInicial: 'superm 86,40 débito');
          if (tela == 'objetivo') abrirFolha(context, const FormObjetivo());
          if (tela == 'limites') _abrirLimites();
          if (tela == 'patrimonio') Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaPatrimonioPagina(sub: subPat)));
          if (tela == 'ajustes') Navigator.of(context).pushNamed('/ajustes');
          if (tela == 'busca') Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaBusca(inicial: 'mercado')));
          if (tela == 'importar') Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaImportarExtrato()));
          if (tela == 'avisos') abrirAvisos(context, (c) => _irAba(1, filtro: 'saidas', cat: c));
          if (tela == 'valores') abrirLancarValores(context);
          if (tela == 'marcos') abrirMarcos(context);
          if (tela == 'cenas') Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaVitrineCenas()));
          if (tela == 'marco-festa') comemorarMarco(Navigator.of(context), Marco(int.tryParse(q['marco'] ?? '') ?? 4), data: hojeIso());
          if (tela == 'cartoes') Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaCartoes()));
          if (tela == 'cartao') Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaCartao(id: 'cc_demo')));
          if (tela == 'emprestimos') Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaEmprestimos()));
        });
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decidiuAbertura) return;
    _decidiuAbertura = true;
    abrindo = aberturaLigada.value && !MediaQuery.of(context).disableAnimations;
  }

  void _irAba(int i, {String filtro = 'tudo', String? cat}) {
    HapticFeedback.selectionClick();
    setState(() {
      aba = i;
      recolhido = false;
      _acumulado = 0;
      filtroExtrato = filtro;
      catExtrato = cat;
    });
  }

  bool _rolou(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollUpdateNotification) {
      final d = n.scrollDelta ?? 0;
      // no topo da lista, sempre mostra
      if (n.metrics.pixels <= 8) {
        _acumulado = 0;
        if (recolhido) setState(() => recolhido = false);
        return false;
      }
      // soma o movimento no mesmo sentido; trocar de sentido zera a conta
      _acumulado = (d > 0) == (_acumulado > 0) ? _acumulado + d : d;
      if (!recolhido && _acumulado > 28 && n.metrics.pixels > 70) {
        setState(() => recolhido = true);
      } else if (recolhido && _acumulado < -14) {
        setState(() => recolhido = false);
      }
    }
    return false;
  }

  /// Atalhos do teclado (computador). Não atrapalham quem está digitando num campo.
  KeyEventResult _tecla(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = HardwareKeyboard.instance;
    if (k.isControlPressed && e.logicalKey == LogicalKeyboardKey.keyK) {
      _buscar();
      return KeyEventResult.handled;
    }
    if (k.isControlPressed || k.isAltPressed || k.isMetaPressed) return KeyEventResult.ignored;
    final c = FocusManager.instance.primaryFocus?.context;
    if (c != null && c.findAncestorWidgetOfExactType<EditableText>() != null) return KeyEventResult.ignored;
    final acao = switch (e.logicalKey) {
      LogicalKeyboardKey.keyN => () => abrirMenuLancar(context),
      LogicalKeyboardKey.slash => _buscar,
      LogicalKeyboardKey.digit1 => () => _irAba(0),
      LogicalKeyboardKey.digit2 => () => _irAba(1),
      LogicalKeyboardKey.digit3 => () => _irAba(2),
      LogicalKeyboardKey.digit4 => () => _irAba(3),
      _ => null,
    };
    if (acao == null) return KeyEventResult.ignored;
    acao();
    return KeyEventResult.handled;
  }

  void _buscar() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaBusca()));

  /// O bloco de notas fica escondido: abre ao segurar o Início.
  void _notas(Offset de) => abrirNotas(context, de: de);

  void _abrirLimites() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaLimites(ym: ym)));

  @override
  Widget build(BuildContext context) {
    final telas = <Widget>[
      InicioSite(
        ym: ym,
        onMes: (m) => setState(() => ym = m),
        irExtrato: () => _irAba(1),
        irLimites: _abrirLimites,
        irExtratoFiltro: (f) => _irAba(1, filtro: f),
        irPlanejar: () => _irAba(2),
        irCartao: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaCartoes())),
        irImportar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaImportarExtrato())),
        irBuscar: _buscar,
        verCategoria: (c) => _irAba(1, filtro: 'saidas', cat: c),
      ),
      TelaExtrato(ym: ym, onMes: (m) => setState(() => ym = m), filtroInicial: filtroExtrato, catInicial: catExtrato, analiseInicial: analiseDemo),
      TelaPlanejar(irLimites: _abrirLimites),
      TelaPatrimonio(key: ValueKey('pat$subPat'), subInicial: subPat),
    ];
    final largo = telaLarga(context);
    final telasVisiveis = largo
        ? [telas[0], Centralizar(max: 1180, child: telas[1]), Centralizar(child: telas[2]), telas[3]]
        : [for (final t in telas) ComNevoa(child: t)];
    final some = recolhido && !largo;
    final cabecalho = _Cabecalho(titulo: _titulos[aba], inicio: aba == 0, verCategoria: (c) => _irAba(1, filtro: 'saidas', cat: c));
    final corpo = Column(children: [
      if (largo)
        cabecalho
      else
        CabecalhoAba(titulo: _titulos[aba], acoes: aba == 3
            // nos investimentos, o menu dos detalhes entra no lugar do tema e dos ajustes
            ? [BotaoAvisos(verCategoria: (c) => _irAba(1, filtro: 'saidas', cat: c)), const MenuInvest()]
            : [
          BotaoRedondo(
            icone: S.escuro ? IcoM.sol : IcoM.lua,
            tooltip: S.escuro ? 'Usar o tema claro' : 'Usar o tema escuro',
            onTap: () => definirAparencia(S.escuro ? 'minimal-claro' : 'minimal'),
          ),
          BotaoAvisos(verCategoria: (c) => _irAba(1, filtro: 'saidas', cat: c)),
          BotaoRedondo(icone: IcoM.pessoa, tooltip: 'Ajustes', onTap: () => Navigator.of(context).pushNamed('/ajustes')),
        ]),
      Expanded(child: NotificationListener<ScrollNotification>(onNotification: largo ? null : _rolou, child: _Abas(aba: aba, children: telasVisiveis))),
    ]);
    return PopScope(
      canPop: aba == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _irAba(0);
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _tecla,
          child: largo
              ? Scaffold(
                  body: Row(children: [
                    MenuLateral(aba: aba, onAba: _irAba, onNovo: () => abrirMenuLancar(context), onAjustes: () => Navigator.of(context).pushNamed('/ajustes'), onSegurar: _notas),
                    Expanded(child: SafeArea(left: false, child: corpo)),
                  ]),
                )
              : Scaffold(
                  extendBody: true,
                  body: Stack(children: [
                    SafeArea(bottom: false, child: corpo),
                    // a lista some na névoa antes de passar por baixo do menu
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: some ? .0 : 1),
                        duration: const Duration(milliseconds: 260),
                        builder: (context, v, _) => Nevoa(deBaixo: true, altura: 98 + MediaQuery.paddingOf(context).bottom, forca: v),
                      ),
                    ),
                  ]),
                  // some deslizando para baixo; volta com um pequeno "pulo"
                  bottomNavigationBar: AnimatedSlide(
                    offset: some ? const Offset(0, 1.35) : Offset.zero,
                    duration: Duration(milliseconds: some ? 240 : 420),
                    curve: some ? Curves.easeInCubic : Curves.easeOutBack,
                    child: IgnorePointer(ignoring: some, child: _MenuBaixo(aba: aba, onAba: _irAba, onMais: () => abrirMenuSite(context, ym), onSegurar: _notas)),
                  ),
                ),
      ),
    ).envolverAbertura(
      abrindo,
      congelarAbertura,
      () => setState(() => abrindo = false),
    );
  }
}

/// Cabeçalho do computador: título à esquerda, busca e avisos à direita.
class _Cabecalho extends StatelessWidget {
  final String titulo;
  final bool inicio;
  final void Function(String cat) verCategoria;
  const _Cabecalho({required this.titulo, required this.verCategoria, this.inicio = false});
  @override
  Widget build(BuildContext context) {
    final agora = DateTime.now();
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 18, 24, 10),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(inicio ? saudacao(agora) : titulo, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.5)),
            if (inicio) Text(dataPorExtenso(agora), style: TextStyle(color: G.apagado, fontSize: 13)),
          ]),
        ),
        SizedBox(
          width: 300,
          child: Vidro(
            tipo: TipoVidro.poco,
            raio: 22,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaBusca())),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              Icon(Icons.search_rounded, size: 19, color: G.apagado),
              const SizedBox(width: 9),
              Expanded(child: Text('Buscar lançamentos', style: TextStyle(color: G.apagado, fontSize: 14))),
              Text('/', style: TextStyle(color: G.apagado, fontSize: 13, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
        const SizedBox(width: 12),
        // olho: esconde/mostra todos os valores do app
        ValueListenableBuilder<bool>(
          valueListenable: privacidade,
          builder: (_, oculto, __) => BotaoRedondo(icone: oculto ? Ico.olhoFechado : Ico.olho, tooltip: oculto ? 'Mostrar valores' : 'Esconder valores', onTap: () => definirPrivacidade(!oculto)),
        ),
        const SizedBox(width: 9),
        BotaoAvisos(verCategoria: verCategoria),
      ]),
    );
  }
}

/// Menu de baixo: uma lâmina de vidro flutuando sobre a lista, que aparece
/// desfocada por trás. A aba escolhida fica numa bolha que desliza até ela.
class _MenuBaixo extends StatelessWidget {
  final int aba;
  final ValueChanged<int> onAba;
  final VoidCallback onMais;
  /// Segurou o Início (abre o bloco de notas).
  final ValueChanged<Offset> onSegurar;
  const _MenuBaixo({required this.aba, required this.onAba, required this.onMais, required this.onSegurar});

  @override
  Widget build(BuildContext context) {
    final esc = S.escuro;
    Widget item(String d, String t, bool on, VoidCallback onTap, {String? rotulo, Widget Function(Widget)? envolver}) => Expanded(
          child: Semantics(
            selected: on,
            button: true,
            label: rotulo,
            child: (envolver ?? (w) => w)(Toque(
              escala: .92,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconeSite(d, tam: 23, cor: on ? S.accent : S.muted, traco: on ? 2.1 : 1.8),
                  const SizedBox(height: 4),
                  // todos do mesmo tamanho; com letra grande no celular, encolhem para caber
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(t, maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 11.5, letterSpacing: .1, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? S.ink : S.muted)),
                  ),
                ]),
              ),
            )),
          ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, 13 + MediaQuery.paddingOf(context).bottom),
      child: VidroFlutuante(
        raio: 36,
        alfa: esc ? .62 : .66,
        desfoque: 20,
        child: SizedBox(
          height: 72,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(5, 4, 5, 6),
            child: LayoutBuilder(builder: (context, c) {
              final w = c.maxWidth / 5;
              return Stack(children: [
                AnimatedPositioned(
                  duration: semAnimacao(context) ? Duration.zero : const Duration(milliseconds: 380),
                  curve: Curves.easeOutBack,
                  left: aba * w,
                  top: 0,
                  bottom: 0,
                  width: w,
                  child: DecoratedBox(decoration: botaoVidro(raio: 31, esp: 2.5, forca: .9, cor: esc ? const Color(0xCC4A4E56) : const Color(0xE6FFFFFF))),
                ),
                Row(children: [
                  item(Ico.casa, 'Início', aba == 0, () => onAba(0), envolver: (w) => SegurarPara(raio: 31, dica: 'abrir o bloco de notas', aoCompletar: onSegurar, child: w)),
                  item(Ico.lista, 'Extrato', aba == 1, () => onAba(1)),
                  item(Ico.calendario, 'Planejar', aba == 2, () => onAba(2)),
                  item(Ico.patrimonio, 'Investir', aba == 3, () => onAba(3)),
                  item(IcoM.maisOpcoes, 'Mais', false, onMais, rotulo: 'Mais opções'),
                ]),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}

extension _ComAbertura on Widget {
  Widget envolverAbertura(bool abrindo, double? congelar, VoidCallback onFim) {
    if (!abrindo) return this;
    return Stack(children: [
      this,
      Positioned.fill(child: Material(type: MaterialType.transparency, child: Abertura(onFim: onFim, congelar: congelar))),
    ]);
  }
}


/// Abas com troca suave (a aba nova aparece com fade + leve deslize), mantendo o estado de cada uma.
class _Abas extends StatelessWidget {
  final int aba;
  final List<Widget> children;
  const _Abas({required this.aba, required this.children});
  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      for (var i = 0; i < children.length; i++)
        Positioned.fill(
          child: Offstage(
            offstage: i != aba,
            child: TickerMode(enabled: i == aba, child: _Aparece(ativo: i == aba, child: children[i])),
          ),
        ),
    ]);
  }
}

class _Aparece extends StatefulWidget {
  final bool ativo;
  final Widget child;
  const _Aparece({required this.ativo, required this.child});
  @override
  State<_Aparece> createState() => _ApareceState();
}

class _ApareceState extends State<_Aparece> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 340), value: 1);

  @override
  void didUpdateWidget(covariant _Aparece old) {
    super.didUpdateWidget(old);
    if (widget.ativo && !old.ativo && !semAnimacao(context)) c.forward(from: 0);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      child: widget.child,
      builder: (_, child) {
        final v = Curves.easeOutCubic.transform(c.value);
        // a aba nova chega de um pouco mais longe, enquanto o fundo fica parado
        return Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: Transform.scale(scale: .955 + .045 * v, child: child)));
      },
    );
  }
}
