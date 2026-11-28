// Documentos: uma pasta pessoal (CNH, RG, comprovantes...) guardada no pCloud
// do usuário, com cópia no celular para abrir sem internet.

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/pcloud.dart';
import '../tema.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/largo.dart';
import '../widgets/site.dart';

/// Ícone de documento (carteirinha), usado no Início e no menu.
const icoDocumentos = '<rect x="3" y="5" width="18" height="14" rx="2.5"/><circle cx="8.5" cy="11" r="2"/><path d="M5.5 16c.7-1.3 1.7-2 3-2s2.3.7 3 2M14 10h4M14 13.5h3"/>';
const _icoPasta = '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>';
const _icoFoto = '<rect x="3" y="4" width="18" height="16" rx="2.5"/><circle cx="9" cy="10" r="2"/><path d="M21 16l-5-5-9 9"/>';
const _icoCamera = '<path d="M4 8h3l2-3h6l2 3h3a1 1 0 0 1 1 1v9a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V9a1 1 0 0 1 1-1z"/><circle cx="12" cy="13" r="3.5"/>';
const _icoArquivo = '<path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><path d="M14 3v5h5M9 13h6M9 17h4"/>';
const _icoCompart = '<circle cx="18" cy="5" r="2.5"/><circle cx="6" cy="12" r="2.5"/><circle cx="18" cy="19" r="2.5"/><path d="M8.2 10.8l7.6-4.4M8.2 13.2l7.6 4.4"/>';
const _icoAtualizar = '<path d="M20 11a8 8 0 1 0-2.3 5.7"/><path d="M20 4v7h-7"/>';

Future<void> abrirDocumentos(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaDocumentos()));

class TelaDocumentos extends StatefulWidget {
  const TelaDocumentos({super.key});
  @override
  State<TelaDocumentos> createState() => _TelaDocumentosState();
}

class _TelaDocumentosState extends State<TelaDocumentos> {
  final pc = PCloud.i;
  final busca = TextEditingController();
  /// Pasta escolhida nos chips (null = todas).
  int? pasta;

  @override
  void initState() {
    super.initState();
    pc.carregar().then((_) {
      if (pc.conectado) pc.atualizar();
    });
    busca.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    busca.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: pc,
        builder: (context, _) {
          final corpo = !pc.carregado
              ? const SizedBox()
              : pc.conectado
                  ? _lista(context)
                  : _Conectar(onConectou: () => setState(() {}));
          return Scaffold(
            backgroundColor: S.bg,
            appBar: AppBar(
              backgroundColor: S.bg,
              surfaceTintColor: Colors.transparent,
              title: const Text('Documentos'),
              actions: [
                if (pc.conectado) ...[
                  if (pc.precisaEntrar)
                    const SizedBox()
                  else if (pc.atualizando)
                    const Padding(padding: EdgeInsets.all(16), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                  else
                    IconButton(tooltip: 'Atualizar', onPressed: pc.atualizar, icon: IconeSite(_icoAtualizar, tam: 20, cor: S.ink)),
                  PopupMenuButton<String>(
                    tooltip: 'Mais opções',
                    icon: Icon(Icons.more_vert_rounded, color: S.ink),
                    onSelected: (v) async {
                      if (v == 'pasta') {
                        final p = await _pedirNomePasta(context);
                        if (p != null) setState(() => pasta = p.id);
                      }
                      if (v == 'sair' && context.mounted) {
                        final ok = await confirmar(context, 'Desconectar do pCloud?',
                            'Os documentos continuam no seu pCloud. Só saem deste celular. Para ver de novo aqui, é só entrar outra vez.',
                            sim: 'Desconectar');
                        if (ok) await pc.sair();
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'pasta', child: Text('Nova pasta')),
                      PopupMenuItem(value: 'sair', child: Text(pc.demo ? 'Desconectar (exemplo)' : 'Desconectar ${pc.email ?? ''}'.trim(), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                ],
              ],
            ),
            body: telaLarga(context) ? Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: corpo)) : corpo,
          );
        },
      );

  Widget _lista(BuildContext context) {
    final q = _sem(busca.text.trim());
    if (pasta != null && !pc.pastas.any((p) => p.id == pasta)) pasta = null;
    var docs = pc.docs.where((d) => pasta == null || _daPasta(d, pasta!)).toList();
    if (q.isNotEmpty) docs = pc.docs.where((d) => _sem('${d.titulo} ${d.pastaNome}').contains(q)).toList();
    final agrupar = pasta == null && q.isEmpty;

    final grupos = <(String, List<DocNuvem>)>[];
    if (agrupar) {
      for (final p in pc.pastas) {
        final l = docs.where((d) => d.pastaNome == p.nome).toList();
        if (l.isNotEmpty) grupos.add((p.nome, l));
      }
      final soltos = docs.where((d) => d.pastaNome.isEmpty || !pc.pastas.any((p) => p.nome == d.pastaNome)).toList();
      if (soltos.isNotEmpty) grupos.add((grupos.isEmpty ? '' : 'Sem pasta', soltos));
    } else if (docs.isNotEmpty) {
      grupos.add(('', docs));
    }

    return RefreshIndicator(
      onRefresh: pc.atualizar,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          if (pc.docs.length > 3) ...[
            _CampoBusca(c: busca),
            const SizedBox(height: 12),
          ],
          if (pc.pastas.isNotEmpty && q.isEmpty) ...[
            _Pastas(
              pastas: pc.pastas,
              sel: pasta,
              contar: (id) => pc.docs.where((d) => _daPasta(d, id)).length,
              total: pc.docs.length,
              onSel: (id) => setState(() => pasta = id),
            ),
            const SizedBox(height: 14),
          ],
          if (pc.precisaEntrar) ...[
            _Aviso('Sua conexão com o pCloud expirou. Os documentos guardados no celular continuam abrindo; para adicionar ou atualizar, entre de novo.',
                acao: 'Entrar de novo', onAcao: () => abrirFolha<bool>(context, const _FolhaEntrar())),
            const SizedBox(height: 14),
          ],
          _BotaoGrande(texto: 'Adicionar documento', icone: Ico.mais, onTap: () => pc.precisaEntrar ? abrirFolha<bool>(context, const _FolhaEntrar()) : _adicionar(context, pasta)),
          if (pc.erro != null && !pc.precisaEntrar) ...[
            const SizedBox(height: 14),
            _Aviso(pc.erro!),
          ],
          const SizedBox(height: 18),
          if (pc.docs.isEmpty && pc.atualizando)
            const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
          else if (grupos.isEmpty)
            _Vazio(
              texto: q.isNotEmpty
                  ? 'Nenhum documento com “${busca.text.trim()}”.'
                  : pasta != null
                      ? 'Esta pasta ainda está vazia.'
                      : 'Nenhum documento ainda. Toque em “Adicionar documento” e tire uma foto da sua CNH, do RG ou escolha um PDF.',
            )
          else
            for (final g in grupos) ...[
              if (g.$1.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Text(g.$1, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: S.muted)),
                ),
              CartaoSite(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (var k = 0; k < g.$2.length; k++) ...[
                    if (k > 0) Divider(height: 1, indent: 68, color: S.line),
                    _LinhaDoc(d: g.$2[k], mostrarPasta: !agrupar && pasta == null),
                  ],
                ]),
              ),
              const SizedBox(height: 18),
            ],
          if (pc.docs.isNotEmpty) _Rodape(pc: pc),
        ],
      ),
    );
  }

  bool _daPasta(DocNuvem d, int id) {
    final p = pc.pastas.where((x) => x.id == id).firstOrNull;
    return d.pasta == id || (p != null && d.pastaNome == p.nome);
  }
}

/// Sem acentos e em minúsculas, para a busca.
String _sem(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = de.indexOf(ch);
    b.write(i < 0 ? ch : para[i]);
  }
  return b.toString();
}

// ─────────────────────────── Conectar ───────────────────────────

class _Conectar extends StatelessWidget {
  final VoidCallback onConectou;
  const _Conectar({required this.onConectou});
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 30, 24, 40),
        children: [
          Center(
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(color: S.accentSoft, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: IconeSite(icoDocumentos, tam: 34, cor: S.accent, traco: 1.8),
            ),
          ),
          const SizedBox(height: 22),
          Text('Seus documentos\nsempre à mão',
              textAlign: TextAlign.center, style: TextStyle(fontFamily: S.fonteNum, fontSize: 23, fontWeight: FontWeight.w700, letterSpacing: -.3, color: S.ink, height: 1.25)),
          const SizedBox(height: 10),
          Text('CNH, RG, CPF, comprovantes, contratos. Guarde fotos ou PDFs no seu pCloud e abra aqui no app, até sem internet.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: S.muted, height: 1.5)),
          const SizedBox(height: 26),
          _BotaoGrande(
            texto: 'Conectar ao pCloud',
            onTap: () async {
              final ok = await abrirFolha<bool>(context, const _FolhaEntrar());
              if (ok == true) onConectou();
            },
          ),
          const SizedBox(height: 16),
          Text('Ainda não tem conta? Crie uma grátis em pcloud.com e volte aqui.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: S.muted, height: 1.5)),
        ],
      );
}

class _FolhaEntrar extends StatefulWidget {
  const _FolhaEntrar();
  @override
  State<_FolhaEntrar> createState() => _FolhaEntrarState();
}

/// Login oficial do pCloud: abre a página dele, a pessoa toca em "Permitir"
/// e cola aqui o código que ele mostra. A senha fica só no site do pCloud.
class _FolhaEntrarState extends State<_FolhaEntrar> with WidgetsBindingObserver {
  final codigo = TextEditingController();
  bool indo = false, abriu = false;
  String? erro;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // voltou do navegador: se o código já foi copiado, cola sozinho
    if (s == AppLifecycleState.resumed && abriu && codigo.text.trim().isEmpty) _colar(silencioso: true);
  }

  bool _pareceCodigo(String t) => t.length >= 6 && t.length <= 200 && !t.contains(' ') && !t.contains('\n') && !t.contains('@');

  Future<void> _colar({bool silencioso = false}) async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    final t = (d?.text ?? '').trim();
    if (!mounted) return;
    if (_pareceCodigo(t)) {
      setState(() {
        codigo.text = t;
        erro = null;
      });
    } else if (!silencioso) {
      setState(() => erro = 'Não achei um código copiado. No pCloud, copie o código que aparece depois de tocar em Permitir.');
    }
  }

  Future<void> _abrir() async {
    if (!PCloud.appCadastrado) {
      setState(() => erro = 'O app ainda não foi cadastrado no pCloud. Falta configurar o Client ID.');
      return;
    }
    abriu = true;
    final ok = await launchUrl(PCloud.urlAutorizar, mode: LaunchMode.externalApplication);
    if (!ok && mounted) setState(() => erro = 'Não consegui abrir o navegador.');
  }

  Future<void> _conectar() async {
    final c = codigo.text.trim();
    if (c.isEmpty) {
      setState(() => erro = 'Cole o código que o pCloud mostrou.');
      return;
    }
    setState(() {
      indo = true;
      erro = null;
    });
    try {
      await PCloud.i.conectar(c);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        indo = false;
        erro = e is PCloudErro ? e.msg : 'Não consegui falar com o pCloud. Confira sua internet e tente de novo.';
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    codigo.dispose();
    super.dispose();
  }

  Widget _passo(String n, String t) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(color: S.accentSoft, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text(n, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: S.accent)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Padding(padding: const EdgeInsets.only(top: 3), child: Text(t, style: TextStyle(fontSize: 14.5, color: G.texto, height: 1.4)))),
      ]);

  @override
  Widget build(BuildContext context) => CorpoFolha([
        const SizedBox(height: 18),
        const TituloFolha('Conectar ao pCloud'),
        const SizedBox(height: 16),
        _passo('1', 'Abra o pCloud, entre na sua conta (se pedir) e toque em Permitir.'),
        const SizedBox(height: 12),
        Material(
          color: S.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: S.line)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _abrir,
            child: SizedBox(
              height: 50,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('Abrir o pCloud', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: S.ink)),
                const SizedBox(width: 8),
                Icon(Icons.open_in_new_rounded, size: 18, color: S.ink),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _passo('2', 'O pCloud mostra um código. Copie e volte para cá: ele aparece aqui sozinho.'),
        const SizedBox(height: 12),
        TextField(
          controller: codigo,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _conectar(),
          decoration: InputDecoration(
            labelText: 'Código do pCloud',
            suffixIcon: TextButton(onPressed: _colar, child: const Text('Colar')),
          ),
        ),
        if (erro != null) ...[
          const SizedBox(height: 12),
          Text(erro!, style: TextStyle(color: G.neg, fontWeight: FontWeight.w600, fontSize: 13.5, height: 1.4)),
        ],
        const SizedBox(height: 20),
        _BotaoGrande(texto: indo ? 'Conectando…' : 'Conectar', carregando: indo, onTap: indo ? null : _conectar),
        const SizedBox(height: 14),
        Text('Sua senha fica só no site do pCloud. O app recebe uma chave de acesso que fica só neste celular.',
            style: TextStyle(fontSize: 12.5, color: G.apagado, height: 1.45)),
      ]);
}

// ─────────────────────────── Lista ───────────────────────────

class _CampoBusca extends StatelessWidget {
  final TextEditingController c;
  const _CampoBusca({required this.c});
  @override
  Widget build(BuildContext context) => TextField(
        controller: c,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Buscar documento',
          prefixIcon: Padding(padding: const EdgeInsets.all(13), child: IconeSite(Ico.buscar, tam: 18, cor: S.muted)),
          suffixIcon: c.text.isEmpty ? null : IconButton(tooltip: 'Limpar', onPressed: c.clear, icon: Icon(Icons.close_rounded, color: S.muted, size: 20)),
          fillColor: S.surface,
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: S.line)),
        ),
      );
}

class _Pastas extends StatelessWidget {
  final List<PastaNuvem> pastas;
  final int? sel;
  final int total;
  final int Function(int id) contar;
  final ValueChanged<int?> onSel;
  const _Pastas({required this.pastas, required this.sel, required this.contar, required this.total, required this.onSel});
  @override
  Widget build(BuildContext context) {
    Widget chip(String t, int n, bool on, VoidCallback f) => _Visivel(
        ligado: on,
        child: Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Material(
            color: on ? S.ink : S.surface,
            shape: StadiumBorder(side: BorderSide(color: on ? S.ink : S.line)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () {
                HapticFeedback.selectionClick();
                f();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: t, style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: '  $n', style: TextStyle(fontWeight: FontWeight.w600, color: (on ? S.bg : S.muted))),
                  ]),
                  style: TextStyle(fontSize: 13.5, color: on ? S.bg : S.ink),
                ),
              ),
            ),
          ),
        ));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        chip('Todos', total, sel == null, () => onSel(null)),
        for (final p in pastas) chip(p.nome, contar(p.id), sel == p.id, () => onSel(p.id)),
      ]),
    );
  }
}

/// Rola a fileira de pastas para mostrar a escolhida inteira (só na horizontal).
class _Visivel extends StatefulWidget {
  final bool ligado;
  final Widget child;
  const _Visivel({required this.ligado, required this.child});
  @override
  State<_Visivel> createState() => _VisivelState();
}

class _VisivelState extends State<_Visivel> {
  @override
  void didUpdateWidget(_Visivel old) {
    super.didUpdateWidget(old);
    if (widget.ligado && !old.ligado) WidgetsBinding.instance.addPostFrameCallback((_) => _mostrar());
  }

  void _mostrar() {
    if (!mounted) return;
    final ro = context.findRenderObject();
    final sc = Scrollable.maybeOf(context);
    if (ro == null || sc == null) return;
    final vp = RenderAbstractViewport.maybeOf(ro);
    if (vp == null) return;
    final pos = sc.position;
    final alvo = vp.getOffsetToReveal(ro, .5).offset.clamp(pos.minScrollExtent, pos.maxScrollExtent);
    pos.animateTo(alvo, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _LinhaDoc extends StatelessWidget {
  final DocNuvem d;
  final bool mostrarPasta;
  const _LinhaDoc({required this.d, this.mostrarPasta = false});
  @override
  Widget build(BuildContext context) {
    final tipo = d.pdf ? 'PDF' : (d.imagem ? 'Foto' : d.ext.toUpperCase());
    final sub = [tipo, if (mostrarPasta && d.pastaNome.isNotEmpty) d.pastaNome, if (d.data.isNotEmpty) d.data].join(' · ');
    return InkWell(
      onTap: () => abrirDocumento(context, d),
      onLongPress: () {
        HapticFeedback.mediumImpact();
        _opcoesDoc(context, d);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(children: [
          _Miniatura(d: d),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: S.ink, height: 1.3)),
              const SizedBox(height: 2),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: S.muted, height: 1.4)),
            ]),
          ),
          IconButton(
            tooltip: 'Opções',
            onPressed: () => _opcoesDoc(context, d),
            icon: Icon(Icons.more_horiz_rounded, color: S.muted),
          ),
        ]),
      ),
    );
  }
}

/// Quadradinho à esquerda: a própria foto (se já estiver no celular) ou o tipo do arquivo.
class _Miniatura extends StatelessWidget {
  final DocNuvem d;
  const _Miniatura({required this.d});
  @override
  Widget build(BuildContext context) {
    Widget caixa(Widget filho, {Color? cor}) => Container(
          width: 42,
          height: 42,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: cor ?? S.accentSoft, borderRadius: BorderRadius.circular(11)),
          alignment: Alignment.center,
          child: filho,
        );
    if (d.pdf) {
      return caixa(Text('PDF', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: .3, color: S.neg)), cor: S.negSoft);
    }
    final icone = caixa(IconeSite(d.imagem ? _icoFoto : _icoArquivo, tam: 20, cor: S.accent));
    if (!d.imagem) return icone;
    return FutureBuilder<Uint8List?>(
      future: PCloud.i.local(d),
      builder: (_, s) => s.data == null ? icone : caixa(Image.memory(s.data!, width: 42, height: 42, fit: BoxFit.cover, cacheWidth: 120, gaplessPlayback: true)),
    );
  }
}

class _Rodape extends StatelessWidget {
  final PCloud pc;
  const _Rodape({required this.pc});
  @override
  Widget build(BuildContext context) {
    final n = pc.docs.where((d) => pc.offline.contains(d.id)).length;
    final t = kIsWeb && !pc.demo
        ? 'Guardados no seu pCloud, na pasta “${PCloud.pastaBase.substring(1)}”.'
        : n == pc.docs.length
            ? 'Guardados no seu pCloud e também neste celular: abrem mesmo sem internet.'
            : 'Guardados no seu pCloud. $n de ${pc.docs.length} já estão neste celular para abrir sem internet.';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Text(t, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: S.muted, height: 1.5)),
    );
  }
}

class _Vazio extends StatelessWidget {
  final String texto;
  const _Vazio({required this.texto});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        child: Column(children: [
          IconeSite(_icoPasta, tam: 34, cor: S.muted, traco: 1.7),
          const SizedBox(height: 12),
          Text(texto, textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, color: S.muted, height: 1.5)),
        ]),
      );
}

class _Aviso extends StatelessWidget {
  final String t;
  final String? acao;
  final VoidCallback? onAcao;
  const _Aviso(this.t, {this.acao, this.onAcao});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: S.surface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: S.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: TextStyle(fontSize: 13, color: S.ink2, height: 1.45)),
          if (acao != null) ...[
            const SizedBox(height: 10),
            BotaoSm(acao!, onTap: onAcao, primario: true, seta: false),
          ],
        ]),
      );
}

/// Botão largo de ação principal (feito à mão para não esticar nem encolher).
class _BotaoGrande extends StatelessWidget {
  final String texto;
  final String? icone;
  final VoidCallback? onTap;
  final bool carregando;
  const _BotaoGrande({required this.texto, this.icone, this.onTap, this.carregando = false});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: Material(
          color: onTap == null && !carregando ? S.line : S.cta,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (carregando)
                SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: S.ctaInk))
              else if (icone != null)
                IconeSite(icone!, tam: 19, cor: S.ctaInk),
              if (carregando || icone != null) const SizedBox(width: 10),
              Text(texto, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: S.ctaInk)),
            ]),
          ),
        ),
      );
}

// ─────────────────────────── Adicionar ───────────────────────────

Future<void> _adicionar(BuildContext context, int? pastaAtual) async {
  if (PCloud.i.demo) {
    avisar(context, 'Na versão de exemplo não dá para enviar arquivos.');
    return;
  }
  final como = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    backgroundColor: S.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!kIsWeb) _Opcao(ico: _icoCamera, t: 'Tirar foto', sub: 'Do documento em cima da mesa', onTap: () => Navigator.pop(c, 'camera')),
          _Opcao(ico: _icoFoto, t: 'Foto da galeria', sub: 'Uma imagem que já está no celular', onTap: () => Navigator.pop(c, 'galeria')),
          _Opcao(ico: _icoArquivo, t: 'Arquivo PDF', sub: 'Ou outro arquivo salvo no celular', onTap: () => Navigator.pop(c, 'arquivo')),
        ]),
      ),
    ),
  );
  if (como == null) return;
  Uint8List? bytes;
  String ext = 'jpg', sugestao = '';
  try {
    if (como == 'arquivo') {
      final f = await FilePicker.pickFile(type: FileType.any);
      if (f == null) return;
      bytes = await f.readAsBytes();
      final n = f.name;
      final i = n.lastIndexOf('.');
      ext = i < 0 ? 'pdf' : n.substring(i + 1).toLowerCase();
      sugestao = i <= 0 ? n : n.substring(0, i);
    } else {
      final x = await ImagePicker().pickImage(
        source: como == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 2400,
        maxHeight: 2400,
        imageQuality: 85,
      );
      if (x == null) return;
      bytes = await x.readAsBytes();
      final i = x.name.lastIndexOf('.');
      ext = i < 0 ? 'jpg' : x.name.substring(i + 1).toLowerCase();
    }
  } catch (_) {
    if (context.mounted) avisar(context, 'Não consegui abrir esse arquivo.');
    return;
  }
  if (!context.mounted) return;
  // nomes de câmera/galeria ("IMG_2026...", "scaled_...") não servem de sugestão
  if (RegExp(r'^(img|dsc|pxl|scaled|image|screenshot|whatsapp)', caseSensitive: false).hasMatch(sugestao)) sugestao = '';
  final pasta = PCloud.i.pastas.where((p) => p.id == pastaAtual).firstOrNull ?? PCloud.i.pastas.firstOrNull;
  await abrirFolha(context, _FolhaSalvar(bytes: bytes, ext: ext, sugestao: sugestao, pasta: pasta));
}

class _Opcao extends StatelessWidget {
  final String ico, t, sub;
  final VoidCallback onTap;
  const _Opcao({required this.ico, required this.t, required this.sub, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: S.accentSoft, borderRadius: BorderRadius.circular(12)),
              alignment: Alignment.center,
              child: IconeSite(ico, tam: 21, cor: S.accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: S.ink)),
                Text(sub, style: TextStyle(fontSize: 13, color: S.muted)),
              ]),
            ),
          ]),
        ),
      );
}

class _FolhaSalvar extends StatefulWidget {
  final Uint8List bytes;
  final String ext, sugestao;
  final PastaNuvem? pasta;
  const _FolhaSalvar({required this.bytes, required this.ext, required this.sugestao, this.pasta});
  @override
  State<_FolhaSalvar> createState() => _FolhaSalvarState();
}

class _FolhaSalvarState extends State<_FolhaSalvar> {
  late final nome = TextEditingController(text: widget.sugestao);
  late PastaNuvem? pasta = widget.pasta;
  bool indo = false;
  String? erro;

  bool get imagem => const ['jpg', 'jpeg', 'png', 'webp', 'gif', 'heic', 'heif'].contains(widget.ext);

  Future<void> _salvar() async {
    final n = nome.text.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
    if (n.isEmpty) {
      setState(() => erro = 'Dê um nome, por exemplo “CNH” ou “RG frente e verso”.');
      return;
    }
    setState(() {
      indo = true;
      erro = null;
    });
    try {
      await PCloud.i.enviar(widget.bytes, '$n.${widget.ext}', pasta);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.pop(context);
      avisar(context, '“$n” guardado${pasta != null ? ' em ${pasta!.nome}' : ''}.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        indo = false;
        erro = e is PCloudErro ? e.msg : 'Não consegui enviar. Confira sua internet e tente de novo.';
      });
    }
  }

  @override
  void dispose() {
    nome.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pastas = PCloud.i.pastas;
    return CorpoFolha([
      const SizedBox(height: 18),
      const TituloFolha('Guardar documento'),
      const SizedBox(height: 14),
      if (imagem)
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 170,
            color: S.surface2,
            child: Image.memory(widget.bytes, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()),
          ),
        )
      else
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: S.surface2, borderRadius: BorderRadius.circular(14), border: Border.all(color: S.line)),
          child: Row(children: [
            Text(widget.ext.toUpperCase(), style: TextStyle(fontWeight: FontWeight.w800, color: S.neg)),
            const SizedBox(width: 12),
            Expanded(child: Text('${(widget.bytes.length / 1024).round()} KB', style: TextStyle(color: S.muted))),
          ]),
        ),
      const SizedBox(height: 16),
      TextField(
        controller: nome,
        autofocus: widget.sugestao.isEmpty,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(labelText: 'Nome', hintText: 'Ex.: CNH, RG frente e verso'),
      ),
      const Rotulo('Pasta'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in pastas)
          ChoiceChip(
            label: Text(p.nome),
            selected: pasta?.id == p.id,
            onSelected: (_) => setState(() => pasta = p),
          ),
        ActionChip(
          avatar: Icon(Icons.add_rounded, size: 18, color: G.texto2),
          label: const Text('Nova pasta'),
          onPressed: () async {
            final p = await _pedirNomePasta(context);
            if (p != null) setState(() => pasta = p);
          },
        ),
      ]),
      if (erro != null) ...[
        const SizedBox(height: 12),
        Text(erro!, style: TextStyle(color: G.neg, fontWeight: FontWeight.w600, fontSize: 13.5, height: 1.4)),
      ],
      const SizedBox(height: 22),
      _BotaoGrande(texto: indo ? 'Enviando…' : 'Guardar', carregando: indo, onTap: indo ? null : _salvar),
    ]);
  }
}

Future<PastaNuvem?> _pedirNomePasta(BuildContext context) async {
  final c = TextEditingController();
  final nome = await showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Nova pasta'),
      content: TextField(
        controller: c,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Ex.: Veículo, Casa, Saúde'),
        onSubmitted: (v) => Navigator.pop(d, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Criar')),
      ],
    ),
  );
  final n = (nome ?? '').trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
  if (n.isEmpty || !context.mounted) return null;
  if (PCloud.i.demo) {
    avisar(context, 'Na versão de exemplo não dá para criar pastas.');
    return null;
  }
  try {
    return await PCloud.i.criarPasta(n);
  } catch (e) {
    if (context.mounted) avisar(context, e is PCloudErro ? e.msg : 'Não consegui criar a pasta agora.');
    return null;
  }
}

// ─────────────────────────── Opções ───────────────────────────

Future<void> _opcoesDoc(BuildContext context, DocNuvem d, {bool fecharAoExcluir = false}) async {
  final v = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    backgroundColor: S.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 10),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Text(d.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: S.fonteNum, fontSize: 18, fontWeight: FontWeight.w700, color: S.ink)),
          ),
          if (!kIsWeb) ListTile(leading: IconeSite(_icoCompart, tam: 20, cor: S.ink), title: const Text('Compartilhar'), onTap: () => Navigator.pop(c, 'comp')),
          ListTile(leading: Icon(Icons.edit_outlined, color: S.ink), title: const Text('Renomear'), onTap: () => Navigator.pop(c, 'ren')),
          ListTile(leading: IconeSite(_icoPasta, tam: 20, cor: S.ink), title: const Text('Mudar de pasta'), onTap: () => Navigator.pop(c, 'mov')),
          ListTile(leading: Icon(Icons.delete_outline_rounded, color: S.neg), title: Text('Excluir', style: TextStyle(color: S.neg)), onTap: () => Navigator.pop(c, 'exc')),
        ]),
      ),
    ),
  );
  if (v == null || !context.mounted) return;
  if (PCloud.i.demo && v != 'comp') {
    avisar(context, 'Na versão de exemplo os documentos não mudam.');
    return;
  }
  try {
    switch (v) {
      case 'comp':
        await compartilharDoc(context, d);
      case 'ren':
        final ctl = TextEditingController(text: d.titulo);
        final novo = await showDialog<String>(
          context: context,
          builder: (x) => AlertDialog(
            title: const Text('Renomear'),
            content: TextField(controller: ctl, autofocus: true, textCapitalization: TextCapitalization.sentences, onSubmitted: (s) => Navigator.pop(x, s)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(x), child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(x, ctl.text), child: const Text('Salvar')),
            ],
          ),
        );
        final t = (novo ?? '').trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
        if (t.isNotEmpty && t != d.titulo) await PCloud.i.renomear(d, t);
      case 'mov':
        if (!context.mounted) return;
        final p = await showModalBottomSheet<PastaNuvem>(
          context: context,
          useSafeArea: true,
          backgroundColor: S.surface,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
          builder: (c) => SafeArea(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 16, 8, 10), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: Text('Mudar “${d.titulo}” para', style: TextStyle(fontFamily: S.fonteNum, fontSize: 18, fontWeight: FontWeight.w700, color: S.ink)),
              ),
              for (final x in PCloud.i.pastas)
                ListTile(
                  leading: IconeSite(_icoPasta, tam: 20, cor: S.accent),
                  title: Text(x.nome),
                  trailing: x.nome == d.pastaNome ? IconeSite(Ico.certo, tam: 18, cor: S.accent) : null,
                  onTap: () => Navigator.pop(c, x),
                ),
              ListTile(
                leading: Icon(Icons.add_rounded, color: S.ink),
                title: const Text('Nova pasta'),
                onTap: () async {
                  final nova = await _pedirNomePasta(c);
                  if (nova != null && c.mounted) Navigator.pop(c, nova);
                },
              ),
            ]),
          ),
        );
        if (p != null && p.nome != d.pastaNome) {
          await PCloud.i.mover(d, p);
          if (context.mounted) avisar(context, 'Movido para ${p.nome}.');
        }
      case 'exc':
        if (!context.mounted) return;
        final ok = await confirmar(context, 'Excluir “${d.titulo}”?', 'O arquivo vai para a lixeira do seu pCloud (dá para recuperar por lá) e sai deste celular.');
        if (!ok) return;
        await PCloud.i.apagar(d);
        if (fecharAoExcluir && context.mounted) Navigator.of(context).pop();
    }
  } catch (e) {
    if (context.mounted) avisar(context, e is PCloudErro ? e.msg : 'Não deu certo agora. Confira sua internet e tente de novo.');
  }
}

Future<void> compartilharDoc(BuildContext context, DocNuvem d) async {
  if (kIsWeb || PCloud.i.demo) {
    avisar(context, 'Compartilhar funciona no app do celular.');
    return;
  }
  try {
    final p = await PCloud.i.caminhoLocal(d);
    if (p == null) return;
    await SharePlus.instance.share(ShareParams(files: [XFile(p, name: d.nome)], subject: d.titulo));
  } catch (e) {
    if (context.mounted) avisar(context, e is PCloudErro ? e.msg : 'Não consegui preparar o arquivo para compartilhar.');
  }
}

// ─────────────────────────── Ver ───────────────────────────

Future<void> abrirDocumento(BuildContext context, DocNuvem d) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaVerDocumento(id: d.id)));

class TelaVerDocumento extends StatefulWidget {
  final int id;
  const TelaVerDocumento({super.key, required this.id});
  @override
  State<TelaVerDocumento> createState() => _TelaVerDocumentoState();
}

class _TelaVerDocumentoState extends State<TelaVerDocumento> {
  Future<Uint8List>? conteudo;
  int? carregado;

  void _carregar(DocNuvem d) {
    if (carregado == d.id && conteudo != null) return;
    carregado = d.id;
    conteudo = PCloud.i.demo ? null : PCloud.i.bytes(d);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: PCloud.i,
        builder: (context, _) {
          final d = PCloud.i.docs.where((x) => x.id == widget.id).firstOrNull;
          if (d == null) return Scaffold(backgroundColor: S.bg, appBar: AppBar(backgroundColor: S.bg));
          _carregar(d);
          return Scaffold(
            backgroundColor: S.bg,
            appBar: AppBar(
              backgroundColor: S.bg,
              surfaceTintColor: Colors.transparent,
              title: Text(d.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
              actions: [
                if (!kIsWeb) IconButton(tooltip: 'Compartilhar', onPressed: () => compartilharDoc(context, d), icon: IconeSite(_icoCompart, tam: 20, cor: S.ink)),
                IconButton(tooltip: 'Mais opções', onPressed: () => _opcoesDoc(context, d, fecharAoExcluir: true), icon: Icon(Icons.more_vert_rounded, color: S.ink)),
              ],
            ),
            body: PCloud.i.demo
                ? _Exemplo(d: d)
                : FutureBuilder<Uint8List>(
                    future: conteudo,
                    builder: (context, s) {
                      if (s.hasError) {
                        return _Falha(
                          msg: s.error is PCloudErro ? (s.error as PCloudErro).msg : 'Não consegui abrir. Este documento ainda não está no celular e parece que você está sem internet.',
                          onTentar: () => setState(() {
                            carregado = null;
                            conteudo = null;
                          }),
                        );
                      }
                      if (!s.hasData) return const Center(child: CircularProgressIndicator());
                      final b = s.data!;
                      if (d.pdf) return SfPdfViewer.memory(b, canShowScrollHead: false, pageSpacing: 8);
                      if (d.imagem) {
                        return InteractiveViewer(
                          minScale: 1,
                          maxScale: 6,
                          child: Center(child: Image.memory(b, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const _Falha(msg: 'Este formato de imagem não abre aqui. Use Compartilhar para abrir em outro app.'))),
                        );
                      }
                      return const _Falha(msg: 'Este tipo de arquivo não abre dentro do app. Use Compartilhar para abrir em outro app.');
                    },
                  ),
          );
        },
      );
}

class _Falha extends StatelessWidget {
  final String msg;
  final VoidCallback? onTentar;
  const _Falha({required this.msg, this.onTentar});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(msg, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: S.muted, height: 1.5)),
            if (onTentar != null) ...[
              const SizedBox(height: 16),
              BotaoSm('Tentar de novo', onTap: onTentar, seta: false),
            ],
          ]),
        ),
      );
}

/// Na versão de exemplo: um "documento" desenhado, sem arquivo de verdade.
class _Exemplo extends StatelessWidget {
  final DocNuvem d;
  const _Exemplo({required this.d});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AspectRatio(
            aspectRatio: d.pdf ? .72 : 1.55,
            child: Container(
              decoration: BoxDecoration(
                color: d.pdf ? Colors.white : const Color(0xFFDCE8DC),
                borderRadius: BorderRadius.circular(d.pdf ? 4 : 16),
                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -8)],
              ),
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.titulo.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF2B3A2B), letterSpacing: .6)),
                const SizedBox(height: 14),
                for (final w in [.8, .55, .7, .4, .65, .5])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FractionallySizedBox(widthFactor: w, child: Container(height: 8, decoration: BoxDecoration(color: const Color(0x22000000), borderRadius: BorderRadius.circular(4)))),
                  ),
                const Spacer(),
                const Text('Exemplo', style: TextStyle(fontSize: 12, color: Color(0x88000000))),
              ]),
            ),
          ),
        ),
      );
}
