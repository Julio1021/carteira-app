// Menu "Mais" (último botão do menu de baixo): atalhos, preferências e o tema.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tema.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/site.dart';
import '../widgets/minimal.dart';
import '../dados/conferir.dart';
import 'conferir.dart';
import 'documentos.dart';
import 'busca.dart';
import 'cartoes.dart';
import 'emprestimos.dart';
import 'importar.dart';
import 'limites.dart';
import 'retro.dart';

Future<void> abrirMenuSite(BuildContext context, String ym) => mostrarFolha(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      envolver: false,
      fundo: S.bg,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .82,
        maxChildSize: .95,
        builder: (c, sc) => _Menu(ym: ym, sc: sc),
      ),
    );

class _Menu extends StatefulWidget {
  final String ym;
  final ScrollController sc;
  const _Menu({required this.ym, required this.sc});
  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  String get ym => widget.ym;
  ScrollController get sc => widget.sc;

  @override
  Widget build(BuildContext context) {
    void ir(Widget t) {
      Navigator.pop(context);
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
    }

    // um cartão com várias linhas e divisórias (como o "Seus bônus")
    Widget grupo(List<Widget> linhas) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: S.caixa(raio: 26),
            child: Material(
              type: MaterialType.transparency,
              child: Column(children: [
                for (var i = 0; i < linhas.length; i++) ...[
                  if (i > 0) Padding(padding: const EdgeInsets.only(left: 78, right: 16), child: Divider(height: 1, color: S.line)),
                  linhas[i],
                ],
              ]),
            ),
          ),
        );
    Widget icone(String d) => Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: S.escuro ? const Color(0xFF17181A) : S.tile, borderRadius: BorderRadius.circular(14), border: Border.all(color: S.bordaTile)),
          alignment: Alignment.center,
          child: IconeSite(d, tam: 21, cor: S.accent, traco: 2),
        );
    Widget link(String d, String t, String sub, VoidCallback onTap) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
            child: Row(children: [
              icone(d),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: S.ink, height: 1.3)),
                  const SizedBox(height: 2),
                  Text(sub, style: TextStyle(fontSize: 14.5, color: S.muted, height: 1.35)),
                ]),
              ),
              const SizedBox(width: 8),
              IconeSite(Ico.dir, tam: 18, cor: S.muted),
            ]),
          ),
        );
    return ListView(
      controller: sc,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 34),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          child: Text('Mais', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -.5, color: S.ink)),
        ),
        grupo([
          ValueListenableBuilder<bool>(
            valueListenable: privacidade,
            builder: (_, o, __) => InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                definirPrivacidade(!o);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
                child: Row(children: [
                  icone(o ? Ico.olhoFechado : Ico.olho),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Esconder valores', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: S.ink, height: 1.3)),
                      const SizedBox(height: 2),
                      Text(o ? 'Os valores aparecem como •••' : 'Para usar o app em público', style: TextStyle(fontSize: 14.5, color: S.muted, height: 1.35)),
                    ]),
                  ),
                  Switch(value: o, onChanged: (v) {
                    HapticFeedback.selectionClick();
                    definirPrivacidade(v);
                  }),
                ]),
              ),
            ),
          ),
        ]),
        grupo([
          Builder(builder: (context) {
            final n = nPendencias(RepoScope.of(context));
            return link(Ico.lampada, 'Para conferir', n == 0 ? 'Nada pendente agora' : '$n coisa${n == 1 ? '' : 's'} pedindo sua atenção', () {
              Navigator.pop(context);
              abrirConferir(context);
            });
          }),
          link(icoDocumentos, 'Documentos', 'CNH, RG e outros, no seu pCloud', () => ir(const TelaDocumentos())),
          link(Ico.importar, 'Importar extrato do banco', 'Arquivo OFX ou CSV', () => ir(const TelaImportarExtrato())),
          link(Ico.cartao, 'Cartões de crédito', 'Faturas, limites e parcelas', () => ir(const TelaCartoes())),
          link(Ico.buscar, 'Buscar lançamentos', 'Em todos os meses', () => ir(const TelaBusca())),
        ]),
        const RotuloSecao('Mais opções'),
        grupo([
          link(Ico.ajustes, 'Limites de gastos', 'Limite geral e por categoria', () => ir(TelaLimites(ym: ym))),
          link('<path d="M7 12l3 3 7-7"/><circle cx="12" cy="12" r="9"/>', 'Empréstimos', 'Dinheiro que você emprestou', () => ir(const TelaEmprestimos())),
          link('<path d="M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z"/>', 'Retrospectiva', 'Como foi o mês passado', () {
            Navigator.pop(context);
            abrirRetro(context, mesDaRetro(RepoScope.ler(context), ym));
          }),
          link('<path d="M17.5 19H9a7 7 0 1 1 6.7-9h1.8a4.5 4.5 0 1 1 0 9z"/>', 'Ajustes e Google Drive', 'Nome, tela cheia, backup', () {
            Navigator.pop(context);
            Navigator.of(context).pushNamed('/ajustes');
          }),
        ]),
        const RotuloSecao('Aparência'),
        ValueListenableBuilder<String>(
          valueListenable: aparencia,
          builder: (_, atual, __) => SegmentoMinimal<String>(
            opcoes: const [('minimal', 'Escuro'), ('minimal-claro', 'Claro')],
            valor: atual == 'minimal-claro' ? 'minimal-claro' : 'minimal',
            onMudar: (v) => definirAparencia(v),
          ),
        ),
      ],
    );
  }
}
