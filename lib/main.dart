import 'dart:async';

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'dados/demo.dart';
import 'dados/repo.dart';
import 'dados/analise.dart';
import 'widgets/graficos.dart';
import 'dados/drive.dart';
import 'dados/indices.dart';
import 'telas/inicio_site.dart';
import 'widgets/site.dart';
import 'widgets/minimal.dart';
import 'widgets/vidro_minimal.dart';
import 'dados/planejar.dart';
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
import 'telas/objetivos.dart';
import 'telas/retro.dart';
import 'telas/inicio_nuvem.dart';
import 'telas/mais.dart';
import 'telas/menu_site.dart';
import 'telas/documentos.dart';
import 'dados/pcloud.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final demo = kIsWeb && Uri.base.queryParameters['demo'] == '1';
  if (demo) {
    aparencia.value = Uri.base.queryParameters['tema'] ?? 'minimal';
    if (Uri.base.queryParameters['oculto'] == '1') {
      privacidade.value = true;
      valoresOcultos = true;
    }
    indicesAtuais.value = indicesExemplo(ymDe(hojeIso()));
  } else {
    await carregarAparencia();
    await carregarAbertura();
    await carregarPrivacidade();
    await carregarTelaCheia();
    await carregarNome();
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
  }

  @override
  void dispose() {
    aparencia.removeListener(_aplicar);
    privacidade.removeListener(_privacidade);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _aplicar();

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      aplicarBarras(); // o Android pode devolver as barras ao voltar para o app
      unawaited(syncDrive?.sincronizar());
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
        theme: temaGrafite().copyWith(pageTransitionsTheme: const PageTransitionsTheme(builders: {
          TargetPlatform.android: _TransicaoEstreita(),
          TargetPlatform.linux: _TransicaoEstreita(),
          TargetPlatform.windows: _TransicaoEstreita(),
          TargetPlatform.macOS: _TransicaoEstreita(),
          TargetPlatform.iOS: _TransicaoEstreita(),
          TargetPlatform.fuchsia: _TransicaoEstreita(),
        })),
        // Tela cheia (esconder a barra de cima): o app usa também a faixa onde ela ficava.
        builder: (context, child) => ListenableBuilder(
          listenable: Listenable.merge([telaCheia, telaCheiaTipo]),
          builder: (context, _) {
            final mq = MediaQuery.of(context);
            final semTopo = !kIsWeb && telaCheia.value && telaCheiaTipo.value != 'transparente';
            if (!semTopo) return child!;
            return MediaQuery(data: mq.copyWith(padding: mq.padding.copyWith(top: 0), viewPadding: mq.viewPadding.copyWith(top: 0)), child: child!);
          },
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

  static const _titulos = ['Início', 'Extrato', 'Planejar', 'Patrimônio'];

  @override
  void initState() {
    super.initState();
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
              if (mounted) abrirDocumento(context, PCloud.i.docs.first);
            });
          }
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
        : telas;
    final some = recolhido && !largo;
    final cabecalho = _Cabecalho(titulo: _titulos[aba], inicio: aba == 0, largo: largo, verCategoria: (c) => _irAba(1, filtro: 'saidas', cat: c));
    // no celular, como no site, não há barra de título: o cartão do mês fica no topo
    final corpo = Column(children: [
      if (largo)
        cabecalho
      else
        CabecalhoAba(titulo: _titulos[aba], acoes: [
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
                    MenuLateral(aba: aba, onAba: _irAba, onNovo: () => abrirMenuLancar(context), onAjustes: () => Navigator.of(context).pushNamed('/ajustes')),
                    Expanded(child: SafeArea(left: false, child: corpo)),
                  ]),
                )
              : Scaffold(
                  extendBody: true,
                  body: Stack(children: [
                    SafeArea(bottom: false, child: corpo),
                  ]),
                  // some deslizando para baixo; volta com um pequeno "pulo"
                  bottomNavigationBar: AnimatedSlide(
                    offset: some ? const Offset(0, 1.25) : Offset.zero,
                    duration: Duration(milliseconds: some ? 240 : 420),
                    curve: some ? Curves.easeInCubic : Curves.easeOutBack,
                    child: AnimatedOpacity(
                      opacity: some ? 0 : 1,
                      duration: Duration(milliseconds: some ? 200 : 260),
                      child: IgnorePointer(ignoring: some, child: _MenuBaixo(aba: aba, onAba: _irAba, onMais: () => abrirMenuSite(context, ym))),
                    ),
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

class _Cabecalho extends StatelessWidget {
  final String titulo;
  final bool largo, inicio;
  final void Function(String cat) verCategoria;
  const _Cabecalho({required this.titulo, required this.verCategoria, this.largo = false, this.inicio = false});
  @override
  Widget build(BuildContext context) {
    const nuvem = true;
    final estilo = nuvem
        ? IconButton.styleFrom(foregroundColor: G.texto2, shape: const CircleBorder(), fixedSize: const Size(42, 42), minimumSize: const Size(42, 42), padding: EdgeInsets.zero)
        : IconButton.styleFrom(
      backgroundColor: G.v(0x10),
      side: BorderSide(color: G.borda),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      fixedSize: const Size(38, 38),
      minimumSize: const Size(38, 38),
      padding: EdgeInsets.zero,
    );
    void buscar() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaBusca()));
    // olho: esconde/mostra todos os valores do app
    final olho = ValueListenableBuilder<bool>(
      valueListenable: privacidade,
      builder: (_, oculto, __) => IconButton(
        tooltip: oculto ? 'Mostrar valores' : 'Esconder valores',
        onPressed: () {
          HapticFeedback.selectionClick();
          definirPrivacidade(!oculto);
        },
        style: estilo,
        icon: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: c)),
          child: Icon(oculto ? Icons.visibility_off_outlined : Icons.visibility_outlined, key: ValueKey(oculto), size: 21),
        ),
      ),
    );
    final agora = DateTime.now();
    if (largo) {
      // computador: título à esquerda, campo de busca e avisos à direita
      return Padding(
        padding: const EdgeInsets.fromLTRB(28, 18, 24, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(inicio ? saudacao(agora) : titulo, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.5)),
              if (inicio) Text(dataPorExtenso(agora), style: TextStyle(color: G.apagado, fontSize: 12.5)),
            ]),
          ),
          SizedBox(
            width: 300,
            child: Material(
              color: G.v(0x0C),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: buscar,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: G.borda)),
                  child: Row(children: [
                    Icon(Icons.search_rounded, size: 19, color: G.apagado),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Buscar lançamentos', style: TextStyle(color: G.apagado, fontSize: 14))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), border: Border.all(color: G.borda)),
                      child: Text('/', style: TextStyle(color: G.apagado, fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          olho,
          const SizedBox(width: 6),
          BotaoAvisos(verCategoria: verCategoria),
        ]),
      );
    }
    if (nuvem) {
      // Leve: título simples à esquerda e ícones soltos (sem fundo) à direita
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 8, 2),
        child: Row(children: [
          Expanded(
            child: inicio
                ? ValueListenableBuilder<String>(
                    valueListenable: nomeUsuario,
                    builder: (_, nome, __) => Text(
                      nome.isEmpty ? saudacao(agora) : 'Olá, ${nome.split(' ').first}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -.3),
                    ),
                  )
                : Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.4)),
          ),
          olho,
          if (titulo == 'Lançamentos') IconButton(tooltip: 'Buscar', onPressed: buscar, style: estilo, icon: const Icon(Icons.search_rounded, size: 22)),
          BotaoAvisos(verCategoria: verCategoria),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.asset('assets/icone.png', width: 38, height: 38, errorBuilder: (_, __, ___) => const SizedBox(width: 38, height: 38))),
        Expanded(
          child: inicio
              ? Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(saudacao(agora), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -.3)),
                    Text(
                      '${diasSemana[agora.weekday - 1].toLowerCase()}, ${agora.day} de ${mesesAbr[agora.month - 1]}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: G.apagado, fontSize: 11),
                    ),
                  ]),
                )
              : Column(children: [
                  Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -.2)),
                ]),
        ),
        olho,
        const SizedBox(width: 6),
        IconButton(tooltip: 'Buscar', onPressed: buscar, style: estilo, icon: const Icon(Icons.search_rounded, size: 21)),
        const SizedBox(width: 6),
        BotaoAvisos(verCategoria: verCategoria),
        const SizedBox(width: 6),
        IconButton(
          tooltip: 'Ajustes',
          onPressed: () => Navigator.of(context).pushNamed('/ajustes'),
          style: estilo,
          icon: const Icon(Icons.settings_outlined, size: 21),
        ),
      ]),
    );
  }
}

/// Transição padrão das telas, que no computador também deixa a tela aberta
/// numa coluna central (a tela principal fica de fora).
class _TransicaoEstreita extends PageTransitionsBuilder {
  const _TransicaoEstreita();
  static const _base = FadeForwardsPageTransitionsBuilder();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    Widget c = route.isFirst ? child : Estreito(child: child);
    // cada tela leva o fundo do visual Minimal por trás (as telas são transparentes)
    c = FundoMinimal(child: c);
    return _base.buildTransitions(route, context, animation, secondaryAnimation, c);
  }
}

/// Menu de baixo do visual Minimal: uma pílula escura flutuante (no claro,
/// branca), com as quatro abas e o "Mais" no fim. A aba escolhida fica numa
/// bolha mais clara, com o ícone e o nome em destaque.
class _MenuBaixo extends StatelessWidget {
  final int aba;
  final ValueChanged<int> onAba;
  final VoidCallback onMais;
  const _MenuBaixo({required this.aba, required this.onAba, required this.onMais});

  @override
  Widget build(BuildContext context) {
    final esc = S.escuro;
    Widget item(String d, String t, bool on, VoidCallback onTap, {String? rotulo}) => Expanded(
          child: Semantics(
            selected: on,
            button: true,
            label: rotulo,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              child: AnimatedContainer(
                duration: semAnimacao(context) ? Duration.zero : const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  gradient: on
                      ? LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: esc ? const [Color(0x2EFFFFFF), Color(0x14FFFFFF)] : const [Color(0x14000000), Color(0x0A000000)],
                        )
                      : null,
                  border: Border.all(color: on ? (esc ? const Color(0x33FFFFFF) : const Color(0x14000000)) : Colors.transparent),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconeSite(d, tam: 23, cor: on ? S.ink : S.muted, traco: on ? 2.1 : 1.8),
                  const SizedBox(height: 4),
                  // o nome nunca é cortado ("Patrimônio" inteiro): encolhe um pouco se precisar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        t,
                        maxLines: 1,
                        style: TextStyle(fontFamily: 'Outfit', fontSize: 12.5, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? S.ink : S.muted),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, 10 + MediaQuery.paddingOf(context).bottom),
      child: DecoratedBox(
        // sombra fora do recorte: a pílula flutua sobre a lista
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: esc ? .5 : .10), blurRadius: 26, offset: const Offset(0, 12), spreadRadius: -8)],
        ),
        child: ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: BackdropFilter(
          // vidro de verdade: o que passa por baixo aparece desfocado
          filter: ui.ImageFilter.blur(sigmaX: 26, sigmaY: 26),
          child: CustomPaint(
            foregroundPainter: FioDeLuz(raio: 99, esc: esc),
            child: Container(
            height: 74,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: esc ? const [Color(0xB3282A2E), Color(0xC718191C)] : const [Color(0xD9FFFFFF), Color(0xC7F7F8F4)],
              ),
            ),
              child: Row(children: [
              item(Ico.casa, 'Início', aba == 0, () => onAba(0)),
              item(Ico.lista, 'Extrato', aba == 1, () => onAba(1)),
              item(Ico.calendario, 'Planejar', aba == 2, () => onAba(2)),
              item(Ico.patrimonio, 'Patrimônio', aba == 3, () => onAba(3)),
              item(IcoM.maisOpcoes, 'Mais', false, onMais, rotulo: 'Mais opções'),
            ]),
            ),
          ),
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
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 280), value: 1);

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
        return Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 12 * (1 - v)), child: child));
      },
    );
  }
}
