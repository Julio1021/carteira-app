// Bloco de notas: anotações soltas. Não aparece em nenhum menu: abre ao segurar o botão
// Início por 1,15 segundo. Escreve-se na caixa do alto e cada texto guardado vira um cartão; o último escrito fica em cima.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dados/drive.dart';
import '../dados/notas.dart';
import '../dados/rapido.dart' show semAcento;
import '../dados/repo.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/largo.dart';
import '../widgets/minimal.dart';
import '../widgets/movimento.dart';
import '../widgets/painel.dart';
import '../widgets/pecas.dart';
import '../widgets/segurar.dart';
import '../widgets/site.dart';
import '../widgets/vidro.dart';

/// [de]: centro do botão que foi segurado; a tela cresce de dentro dele.
Future<void> abrirNotas(BuildContext context, {Offset? de}) =>
    Navigator.of(context).push<void>(de == null ? MaterialPageRoute(builder: (_) => const TelaNotas()) : RotaDoBotao(de: de, tela: (_) => const TelaNotas()));

/// A partir de quantas anotações aparece a lupa.
const _buscarCom = 7;

/// Ordem escolhida na lista (fica guardada no aparelho).
bool _antigasPrimeiro(Repo r) => r.lista('notasOrdem').contains('antigas');

class TelaNotas extends StatefulWidget {
  const TelaNotas({super.key});
  @override
  State<TelaNotas> createState() => _TelaNotasState();
}

class _TelaNotasState extends State<TelaNotas> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const _kRascunho = 'carteira.notas.rascunho';

  final caixa = TextEditingController();
  final foco = FocusNode();
  final busca = TextEditingController();
  /// Clareia a lista ao inverter a ordem.
  late final AnimationController lista;
  bool temTexto = false, buscando = false;
  /// A que acabou de ser guardada: entra na lista com uma animação.
  String? nova;
  Timer? espera;

  @override
  void initState() {
    super.initState();
    lista = AnimationController(vsync: this, value: 1, duration: const Duration(milliseconds: 280));
    WidgetsBinding.instance.addObserver(this);
    caixa.addListener(_mexeu);
    _lerRascunho();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    espera?.cancel();
    caixa.dispose();
    foco.dispose();
    busca.dispose();
    lista.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused || s == AppLifecycleState.hidden) _guardarRascunho();
  }

  // O que está na caixa fica guardado enquanto se escreve: se o app fechar no meio, o texto volta.

  void _mexeu() {
    final t = caixa.text.trim().isNotEmpty;
    if (t != temTexto) setState(() => temTexto = t);
    espera?.cancel();
    espera = Timer(const Duration(milliseconds: 600), _guardarRascunho);
  }

  Future<void> _lerRascunho() async {
    final t = (await SharedPreferences.getInstance()).getString(_kRascunho);
    if (mounted && t != null && caixa.text.isEmpty) caixa.text = t;
  }

  void _guardarRascunho() {
    espera?.cancel();
    final t = caixa.text;
    SharedPreferences.getInstance().then((sp) => t.trim().isEmpty ? sp.remove(_kRascunho) : sp.setString(_kRascunho, t));
  }

  void _guardar() {
    final t = caixa.text.trim();
    if (t.isEmpty) return;
    final repo = RepoScope.ler(context);
    final n = novaNota(t);
    HapticFeedback.mediumImpact();
    foco.unfocus();
    nova = '${n['id']}';
    caixa.clear();
    _guardarRascunho();
    unawaited(repo.salvar(n));
    if (_antigasPrimeiro(repo) && repo.doTipo('nota').length > 2) avisar(context, 'Guardada no fim da lista.');
  }

  /// Saiu sem tocar em Guardar: guarda do mesmo jeito.
  void _saiu() {
    final t = caixa.text.trim();
    if (t.isEmpty) return;
    caixa.removeListener(_mexeu);
    caixa.clear();
    _guardarRascunho();
    unawaited(RepoScope.ler(context).salvar(novaNota(t)));
    avisar(context, 'Anotação guardada.');
  }

  void _inverter(Repo repo) {
    HapticFeedback.selectionClick();
    unawaited(repo.guardarLista('notasOrdem', _antigasPrimeiro(repo) ? const [] : const ['antigas']));
    if (!semAnimacao(context)) lista.forward(from: 0);
  }

  void _buscar(bool v) => setState(() {
        buscando = v;
        busca.clear();
      });

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final antigas = _antigasPrimeiro(repo);
    final todas = notasEmOrdem(repo, antigasPrimeiro: antigas);
    final q = semAcento(busca.text.trim());
    final notas = buscando && q.isNotEmpty ? todas.where((n) => semAcento(n.texto).contains(q)).toList() : todas;

    final corpo = CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (!buscando) SliverPadding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), sliver: SliverToBoxAdapter(child: _caixa())),
        if (todas.length > 1)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
            sliver: SliverToBoxAdapter(
              child: Row(children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6, right: 8),
                    child: Text(notas.length == 1 ? '1 anotação' : '${notas.length} anotações',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Outfit', fontSize: 16, fontWeight: FontWeight.w500, color: S.muted)),
                  ),
                ),
                _Ordem(antigas: antigas, onTap: () => _inverter(repo)),
              ]),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          sliver: SliverFadeTransition(
            opacity: lista.drive(CurveTween(curve: Curves.easeOut)),
            sliver: SliverList.builder(
              itemCount: notas.length,
              itemBuilder: (_, i) {
                final n = notas[i];
                final cartao = _CartaoNota(n);
                return KeyedSubtree(key: ValueKey(n.id), child: n.id == nova ? Surge(child: cartao) : cartao);
              },
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: todas.isEmpty
              ? const Vazio(icone: Icons.sticky_note_2_outlined, titulo: 'Nada anotado ainda', texto: 'Escreva na caixa acima e toque em Guardar. A última anotação fica sempre em cima.')
              : notas.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(24, 30, 24, 10),
                      child: Text('Nenhuma anotação com “${busca.text.trim()}”.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: S.muted, height: 1.45)),
                    )
                  : const _OndeFica(),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 40)),
      ],
    );

    return PopScope(
      canPop: !buscando, // com a busca aberta, voltar fecha só a busca
      onPopInvokedWithResult: (saiu, _) {
        if (saiu) {
          _saiu();
        } else {
          _buscar(false);
        }
      },
      child: Scaffold(
        backgroundColor: S.fundoTela,
        appBar: buscando
            ? BarraTopo(
                meio: TextField(
                  controller: busca,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                    hintText: 'Buscar anotação',
                    prefixIcon: Padding(padding: const EdgeInsets.fromLTRB(15, 12, 11, 12), child: IconeSite(Ico.buscar, tam: 18, cor: S.muted)),
                    prefixIconConstraints: const BoxConstraints(),
                    suffixIcon: IconButton(tooltip: 'Fechar a busca', icon: Icon(Icons.close_rounded, size: 20, color: S.muted), onPressed: () => _buscar(false)),
                  ),
                ),
              )
            : BarraTopo(
                titulo: 'Bloco de notas',
                acoes: [if (todas.length >= _buscarCom) BotaoRedondo(icone: Ico.buscar, tam: 44, tooltip: 'Buscar', onTap: () => _buscar(true))],
              ),
        body: ComNevoa(child: telaLarga(context) ? Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: corpo)) : corpo),
      ),
    );
  }

  /// A caixa de texto do alto. O botão só aparece quando há o que guardar.
  Widget _caixa() => CartaoVidro(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: caixa,
            focusNode: foco,
            minLines: 3,
            maxLines: 9,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(fontSize: 16.5, height: 1.45, color: S.ink),
            decoration: const InputDecoration(hintText: 'Escreva aqui…'),
          ),
          AnimatedSize(
            duration: Duration(milliseconds: semAnimacao(context) ? 0 : 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: temTexto
                ? Padding(padding: const EdgeInsets.fromLTRB(0, 12, 0, 5), child: BotaoPilula('Guardar', icone: Ico.certo, altura: 50, onTap: _guardar))
                : const SizedBox(width: double.infinity),
          ),
        ]),
      );
}

/// Botão pequeno que diz a ordem da lista e, no toque, inverte.
class _Ordem extends StatelessWidget {
  final bool antigas;
  final VoidCallback onTap;
  const _Ordem({required this.antigas, required this.onTap});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'Inverter a ordem',
        child: Vidro(
          tipo: TipoVidro.botao,
          raio: 99,
          esp: 2.5,
          forca: .7,
          cor: S.vidroBotao,
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(12, 9, 15, 10),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            AnimatedRotation(
              turns: antigas ? .5 : 0,
              duration: Duration(milliseconds: semAnimacao(context) ? 0 : 280),
              curve: Curves.easeOutCubic,
              child: Icon(Icons.swap_vert_rounded, size: 19, color: S.ink2),
            ),
            const SizedBox(width: 6),
            Text(antigas ? 'Antigas em cima' : 'Recentes em cima', maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 14, height: 1.2, fontWeight: FontWeight.w600, color: S.ink)),
          ]),
        ),
      );
}

/// Uma anotação na lista: o texto (até oito linhas), quando foi escrita e as opções.
class _CartaoNota extends StatelessWidget {
  final Nota n;
  const _CartaoNota(this.n);
  @override
  Widget build(BuildContext context) {
    final (titulo, resto) = partesNota(n.texto);
    final quando = quandoNota(n.quando);
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Vidro(
        raio: 24,
        onTap: () => _abrir(context, n),
        onLongPress: () {
          HapticFeedback.mediumImpact();
          _opcoes(context, n);
        },
        padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text.rich(
              TextSpan(children: [
                if (titulo != null) TextSpan(text: '$titulo\n', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: S.ink)),
                TextSpan(text: resto),
              ]),
              maxLines: 8,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Outfit', fontSize: 16, height: 1.45, color: titulo == null ? S.ink : S.ink2),
            ),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text(quando[0].toUpperCase() + quando.substring(1), style: TextStyle(fontFamily: 'Outfit', fontSize: 14, color: S.muted, height: 1.3))),
            BotaoRedondo(iconData: Icons.more_horiz_rounded, tam: 38, tooltip: 'Opções', onTap: () => _opcoes(context, n)),
          ]),
        ]),
      ),
    );
  }
}

/// Onde as anotações ficam guardadas (uma linha, no fim da lista).
class _OndeFica extends StatelessWidget {
  const _OndeFica();
  @override
  Widget build(BuildContext context) {
    Widget linha(EstadoDrive e) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
          child: Text(
            switch (e) {
              EstadoDrive.desligado => 'Ficam só neste aparelho. Para ter uma cópia, ligue o Google Drive em Ajustes.',
              EstadoDrive.entrar || EstadoDrive.erro => 'Estão neste aparelho. A cópia no Google Drive está parada: veja em Ajustes.',
              _ => 'Ficam neste aparelho e no seu Google Drive, com os outros dados do app.',
            },
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Outfit', fontSize: 13, color: S.muted, height: 1.45),
          ),
        );
    final sd = syncDrive;
    return sd == null ? linha(EstadoDrive.desligado) : ListenableBuilder(listenable: sd, builder: (_, __) => linha(sd.estado));
  }
}

Future<void> _abrir(BuildContext context, Nota n) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaNota(n)));

/// Folha de opções. [naTela]: a anotação já está aberta (não oferece "Editar").
/// Devolve true se foi excluída.
Future<bool> _opcoes(BuildContext context, Nota n, {bool naTela = false}) async {
  final v = await mostrarFolha<String>(
    context: context,
    useSafeArea: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 12), child: TituloFolha('Anotação')),
          if (!naTela) OpcaoFolha(iconData: Icons.edit_outlined, titulo: 'Editar', onTap: () => Navigator.pop(c, 'editar')),
          OpcaoFolha(iconData: Icons.copy_rounded, titulo: 'Copiar o texto', onTap: () => Navigator.pop(c, 'copiar')),
          OpcaoFolha(iconData: Icons.share_outlined, titulo: 'Compartilhar', onTap: () => Navigator.pop(c, 'comp')),
          OpcaoFolha(icone: Ico.lixo, titulo: 'Excluir', cor: S.neg, onTap: () => Navigator.pop(c, 'excluir')),
        ]),
      ),
    ),
  );
  if (v == null || !context.mounted) return false;
  switch (v) {
    case 'editar':
      await _abrir(context, n);
    case 'copiar':
      await Clipboard.setData(ClipboardData(text: n.texto));
      if (context.mounted) avisar(context, 'Texto copiado.');
    case 'comp':
      try {
        await SharePlus.instance.share(ShareParams(text: n.texto));
      } catch (_) {
        if (context.mounted) avisar(context, 'Não consegui compartilhar agora.');
      }
    case 'excluir':
      return _excluir(context, n);
  }
  return false;
}

Future<bool> _excluir(BuildContext context, Nota n) async {
  final repo = RepoScope.ler(context);
  if (!await confirmar(context, 'Excluir esta anotação?', 'Depois de excluída, não dá para recuperar.')) return false;
  await repo.apagar(n.id);
  return true;
}

// ─────────────────────────── Uma anotação ───────────────────────────

/// A anotação aberta para ler e mudar. Salva sozinha.
class TelaNota extends StatefulWidget {
  final Nota nota;
  const TelaNota(this.nota, {super.key});
  @override
  State<TelaNota> createState() => _TelaNotaState();
}

class _TelaNotaState extends State<TelaNota> with WidgetsBindingObserver {
  late Nota n = widget.nota;
  late final texto = TextEditingController(text: n.texto);
  bool vazia = false, excluida = false;
  Timer? espera;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    texto.addListener(_mexeu);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    espera?.cancel();
    texto.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused || s == AppLifecycleState.hidden) _salvar();
  }

  void _mexeu() {
    final v = texto.text.trim().isEmpty;
    if (v != vazia) setState(() => vazia = v);
    espera?.cancel();
    espera = Timer(const Duration(seconds: 2), _salvar);
  }

  /// Só grava se o texto mudou de verdade: abrir para ler não tira a anotação do lugar.
  void _salvar() {
    espera?.cancel();
    final t = texto.text.trim();
    if (!mounted || excluida || t.isEmpty || t == n.texto) return;
    final novo = notaCom(n, t);
    setState(() => n = Nota(novo));
    unawaited(RepoScope.ler(context).salvar(novo));
  }

  void _fechar() {
    excluida = true;
    Navigator.of(context).pop();
  }

  /// Apagou o texto todo e quis sair: pergunta se é para excluir; senão, o texto volta.
  Future<void> _sairVazia() async {
    if (await _excluir(context, n)) {
      if (mounted) _fechar();
    } else if (mounted) {
      texto.text = n.texto;
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !vazia || excluida,
        onPopInvokedWithResult: (saiu, _) {
          if (saiu) {
            _salvar();
          } else {
            _sairVazia();
          }
        },
        child: Scaffold(
          backgroundColor: S.fundoTela,
          appBar: BarraTopo(titulo: 'Anotação', acoes: [
            BotaoRedondo(
              iconData: Icons.more_vert_rounded,
              tam: 44,
              tooltip: 'Opções',
              onTap: () async {
                _salvar();
                if (await _opcoes(context, n, naTela: true) && mounted) _fechar();
              },
            ),
          ]),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: telaLarga(context) ? 720 : double.infinity),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                  child: Vidro(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                        child: TextField(
                          controller: texto,
                          expands: true,
                          minLines: null,
                          maxLines: null,
                          textAlignVertical: TextAlignVertical.top,
                          keyboardType: TextInputType.multiline,
                          textCapitalization: TextCapitalization.sentences,
                          style: TextStyle(fontSize: 17, height: 1.5, color: S.ink),
                          decoration: const InputDecoration(
                            hintText: 'Escreva aqui…',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.fromLTRB(16, 20, 16, 12), // o campo soma 4 de cada lado
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 17),
                        child: Text('Escrita ${quandoNota(n.quando)}', style: TextStyle(fontFamily: 'Outfit', fontSize: 14, color: S.muted, height: 1.3)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
