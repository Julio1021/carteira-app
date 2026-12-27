// Controles do app feitos no mesmo vidro: pílula de escolha, chave liga/desliga,
// barra do alto das telas. Use estes no lugar dos do Material (ChoiceChip,
// Switch, AppBar).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'minimal.dart';
import 'movimento.dart' show semAnimacao;
import 'site.dart';
import 'vidro.dart';

/// Pílula de escolha ou de ação. A escolhida ([selected]) fica branca e mais
/// alta que as outras.
class ChipVidro extends StatelessWidget {
  final Widget label;
  final Widget? avatar;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final VoidCallback? onPressed;
  /// Quantidade, num rebaixo no fim da pílula.
  final int? numero;
  const ChipVidro({super.key, required this.label, this.avatar, this.selected = false, this.onSelected, this.onPressed, this.numero});
  @override
  Widget build(BuildContext context) {
    final cor = selected ? S.ctaInk : S.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Vidro(
        tipo: selected ? TipoVidro.gema : TipoVidro.botao,
        raio: 99,
        esp: selected ? 2.5 : 2,
        forca: .6,
        cor: selected ? S.cta : S.vidroBotao,
        onTap: onSelected == null && onPressed == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onPressed?.call();
                onSelected?.call(!selected);
              },
        padding: EdgeInsets.fromLTRB(avatar == null ? 15 : 12, numero == null ? 9.5 : 7.5, numero == null ? 15 : 9, numero == null ? 9.5 : 7.5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (avatar != null) ...[
            IconTheme.merge(data: IconThemeData(size: 17, color: selected ? S.ctaInk : S.accent), child: avatar!),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: DefaultTextStyle.merge(
              style: TextStyle(fontFamily: 'Outfit', fontSize: 14.5, height: 1.25, fontWeight: selected ? FontWeight.w600 : FontWeight.w500, color: cor),
              child: label,
            ),
          ),
          if (numero != null) ...[
            const SizedBox(width: 9),
            Container(
              constraints: const BoxConstraints(minWidth: 26),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: selected ? BoxDecoration(color: S.ctaInk.withValues(alpha: .13), borderRadius: BorderRadius.circular(99)) : S.poco(raio: 99),
              child: Text('$numero', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Outfit', fontSize: 13, height: 1.2, fontWeight: FontWeight.w600, color: selected ? S.ctaInk : S.ink2)),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Fila que rola para o lado dentro de um cartão: vai até a beirada dele e é
/// cortada ali (as sombras das pílulas continuam aparecendo).
class FilaLado extends StatelessWidget {
  final List<Widget> filhos;
  final double vao;
  /// Respiro do cartão: até onde a fila pode ir além do conteúdo.
  final double sangria;
  const FilaLado(this.filhos, {super.key, this.vao = 8, this.sangria = 17});
  @override
  Widget build(BuildContext context) => ClipRect(
        clipper: _CorteFila(sangria),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(children: [
            for (var i = 0; i < filhos.length; i++) Padding(padding: EdgeInsets.only(right: i < filhos.length - 1 ? vao : 0, bottom: 3), child: filhos[i]),
          ]),
        ),
      );
}

class _CorteFila extends CustomClipper<Rect> {
  final double s;
  const _CorteFila(this.s);
  @override
  Rect getClip(Size t) => Rect.fromLTRB(-s, -12, t.width + s, t.height + 30);
  @override
  bool shouldReclip(_CorteFila o) => o.s != s;
}

/// Chave liga/desliga: uma bolinha de vidro que corre num trilho cavado. Ligada,
/// o trilho enche de gel verde.
class Chave extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  const Chave({super.key, required this.value, this.onChanged});
  @override
  Widget build(BuildContext context) => Semantics(
        toggled: value,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onChanged == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onChanged!(!value);
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: value ? 1 : 0),
              duration: semAnimacao(context) ? Duration.zero : const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => CustomPaint(size: const Size(56, 33), painter: _Chave(v, S.escuro, 1 / MediaQuery.devicePixelRatioOf(context))),
            ),
          ),
        ),
      );
}

class _Chave extends CustomPainter {
  final double v, px;
  final bool escuro;
  _Chave(this.v, this.escuro, this.px);
  @override
  void paint(Canvas canvas, Size s) {
    pintarVidro(canvas, s, ReceitaVidro(tipo: TipoVidro.poco, escuro: escuro, raio: s.height / 2, esp: 0), px: px);
    if (v > 0.01) {
      canvas.save();
      canvas.translate(2, 2);
      final h = s.height - 4;
      // o gel acompanha a bolinha
      final w = h + (s.width - 4 - h) * v;
      pintarVidro(
        canvas,
        Size(w, h),
        ReceitaVidro(tipo: TipoVidro.gema, escuro: escuro, raio: h / 2, esp: 0, bisel: 7, forca: .5, alfa: v, cor: escuro ? const Color(0xFF3FBF63) : const Color(0xFF2FAE58)),
        px: px,
      );
      canvas.restore();
    }
    final d = s.height - 8;
    canvas.save();
    canvas.translate(4 + (s.width - d - 8) * v, 3);
    pintarVidro(
      canvas,
      Size(d, d),
      ReceitaVidro(tipo: TipoVidro.gema, escuro: escuro, raio: d / 2, esp: 2, bisel: 6, forca: .5, cor: Color.lerp(escuro ? const Color(0xFF9A9CA4) : const Color(0xFFFFFFFF), const Color(0xFFFFFFFF), v)),
      px: px,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Chave o) => o.v != v || o.escuro != escuro || o.px != px;
}

/// Linha com título, apoio e a chave. Toda a linha liga e desliga.
class LinhaChave extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget title;
  final Widget? subtitle;
  final EdgeInsetsGeometry contentPadding;
  const LinhaChave({super.key, required this.value, required this.onChanged, required this.title, this.subtitle, this.contentPadding = const EdgeInsets.symmetric(horizontal: 16)});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
        },
        child: Padding(
          padding: contentPadding.add(const EdgeInsets.symmetric(vertical: 10)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                DefaultTextStyle.merge(style: TextStyle(fontFamily: 'Outfit', fontSize: 16, fontWeight: FontWeight.w600, color: S.ink, height: 1.3), child: title),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  DefaultTextStyle.merge(style: TextStyle(fontFamily: 'Outfit', fontSize: 13.5, color: S.muted, height: 1.35), child: subtitle!),
                ],
              ]),
            ),
            const SizedBox(width: 14),
            Chave(value: value, onChanged: onChanged),
          ]),
        ),
      );
}

/// Barra do alto das telas que abrem por cima: botão redondo de voltar, título e
/// ações. Sem fundo nem linha: a lista some na névoa ao passar por baixo.
class BarraTopo extends StatelessWidget implements PreferredSizeWidget {
  final String? titulo;
  /// No lugar do título (campo de busca, por exemplo).
  final Widget? meio;
  final List<Widget> acoes;
  const BarraTopo({super.key, this.titulo, this.meio, this.acoes = const []});

  @override
  Size get preferredSize => const Size.fromHeight(66);

  @override
  Widget build(BuildContext context) {
    final rota = ModalRoute.of(context);
    final fecha = rota is PageRoute && rota.fullscreenDialog;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
        child: Row(children: [
          if (rota?.impliesAppBarDismissal ?? false) ...[
            BotaoRedondo(icone: fecha ? IcoM.fechar : Ico.esq, tam: 44, tooltip: fecha ? 'Fechar' : 'Voltar', onTap: () => Navigator.maybePop(context)),
            const SizedBox(width: 13),
          ],
          Expanded(
            child: meio ??
                Align(
                  alignment: Alignment.centerLeft,
                  // o título nunca é cortado: se não couber inteiro, encolhe um pouco
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(titulo ?? '', maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 23, fontWeight: FontWeight.w700, letterSpacing: -.4, color: S.ink, height: 1.15)),
                  ),
                ),
          ),
          for (final a in acoes) ...[const SizedBox(width: 9), a],
        ]),
      ),
    );
  }
}

/// Fundo das folhas que sobem de baixo: uma lâmina grossa de vidro, com a alça
/// e o conteúdo sumindo na névoa ao rolar.
class FolhaVidro extends StatelessWidget {
  final Widget child;
  const FolhaVidro({super.key, required this.child});

  /// Cor da lâmina perto do alto (é nela que o conteúdo some).
  static Color get cor => S.escuro ? const Color(0xFF24272B) : const Color(0xFFFCFDFD);

  @override
  Widget build(BuildContext context) => VidroFlutuante(
        folha: true,
        raio: 34,
        alfa: S.escuro ? .88 : .90,
        desfoque: 22,
        child: Material(
          type: MaterialType.transparency,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 11, bottom: 13),
                width: 44,
                height: 6,
                decoration: S.poco(raio: 3),
              ),
            ),
            Flexible(child: ComNevoa(cor: cor, altura: 26, child: child)),
          ]),
        ),
      );
}

/// Janela de aviso ou pergunta, com os botões lado a lado.
class JanelaVidro extends StatelessWidget {
  final Widget title;
  final Widget content;
  final List<Widget> actions;
  const JanelaVidro({super.key, required this.title, required this.content, required this.actions});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).dialogTheme;
    return Dialog(
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      insetPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: VidroFlutuante(
          raio: 30,
          esp: 5,
          alfa: S.escuro ? .86 : .92,
          desfoque: 22,
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                DefaultTextStyle(style: t.titleTextStyle ?? TextStyle(fontFamily: 'Outfit', fontSize: 21, fontWeight: FontWeight.w600, color: S.ink), child: title),
                const SizedBox(height: 10),
                Flexible(child: SingleChildScrollView(child: DefaultTextStyle(style: t.contentTextStyle ?? TextStyle(fontFamily: 'Outfit', fontSize: 15.5, height: 1.45, color: S.ink2), child: content))),
                const SizedBox(height: 22),
                if (actions.length == 2)
                  Row(children: [Expanded(child: actions[0]), const SizedBox(width: 10), Expanded(child: actions[1])])
                else if (actions.length == 3) ...[
                  // a terceira opção (ex.: Remover) fica sozinha embaixo
                  Row(children: [Expanded(child: actions[1]), const SizedBox(width: 10), Expanded(child: actions[2])]),
                  const SizedBox(height: 10),
                  actions[0],
                ] else
                  OverflowBar(alignment: MainAxisAlignment.end, overflowAlignment: OverflowBarAlignment.end, spacing: 8, overflowSpacing: 8, children: actions),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uma opção numa folha: ícone num rebaixo, título, uma linha de apoio.
/// [destaque] põe a opção numa placa de vidro verde (a recomendada).
class OpcaoFolha extends StatelessWidget {
  final String? icone;
  final IconData? iconData;
  final Widget? frente;
  final String titulo;
  final String? sub, selo;
  final VoidCallback? onTap;
  final bool destaque;
  final Color? cor;
  final Widget? fim;
  const OpcaoFolha({super.key, this.icone, this.iconData, this.frente, required this.titulo, this.sub, this.selo, this.onTap, this.destaque = false, this.cor, this.fim});
  @override
  Widget build(BuildContext context) {
    final linha = Row(children: [
      frente ?? IconePoco(icone, iconData: iconData, cor: cor),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Flexible(child: Text(titulo, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: cor ?? S.ink, height: 1.3))),
            if (selo != null) ...[
              const SizedBox(width: 9),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: gemaVidro(S.accent, esp: 1.5, forca: .6),
                child: Text(selo!, style: TextStyle(fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w700, color: S.c('accent-ink'))),
              ),
            ],
          ]),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(sub!, style: TextStyle(fontSize: 14, color: S.muted, height: 1.35)),
          ],
        ]),
      ),
      if (fim != null) ...[const SizedBox(width: 10), fim!],
    ]);
    if (destaque) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Vidro(raio: 24, cor: S.accent.withValues(alpha: S.escuro ? .13 : .16), onTap: onTap, viva: false, padding: const EdgeInsets.all(13), child: linha),
      );
    }
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9), child: linha),
      ),
    );
  }
}

/// Selo pequeno de vidro: variação (↑ 12%), "novo", contagem.
class SeloVidro extends StatelessWidget {
  final String texto;
  final IconData? icone;
  final Color? cor;
  const SeloVidro(this.texto, {super.key, this.icone, this.cor});
  @override
  Widget build(BuildContext context) {
    final c = cor;
    final tinta = c == null ? S.ink2 : (S.escuro ? Color.lerp(c, Colors.white, .30)! : Color.lerp(c, Colors.black, .18)!);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: botaoVidro(esp: 1.5, forca: .5, cor: c == null ? S.vidroBotao : c.withValues(alpha: S.escuro ? .24 : .20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icone != null) ...[Icon(icone, size: 14, color: tinta), const SizedBox(width: 3)],
        Text(texto, style: TextStyle(fontFamily: 'Outfit', fontSize: 13, height: 1.2, fontWeight: FontWeight.w600, color: tinta, fontFeatures: const [FontFeature.tabularFigures()])),
      ]),
    );
  }
}
