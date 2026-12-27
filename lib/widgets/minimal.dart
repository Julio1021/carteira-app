// Peças do visual Minimal: fundo, cabeçalho das abas, botões redondos,
// seletor em pílula, troca de mês, blocos de valor e atalhos.
//
// Regras do visual (para manter tudo igual):
// - tudo é feito do mesmo vidro (widgets/vidro.dart), em três alturas: cartões
//   são placas que flutuam, números de apoio e campos são rebaixos, botões e
//   ícones coloridos sobem do vidro e afundam no toque;
// - a luz vem de cima; a borda de baixo do vidro é verde;
// - botões principais são pílulas brancas com texto escuro (no claro, pretas);
// - o verde-limão aparece só em detalhes (logo, ícones, chaves ligadas).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../util/fmt.dart';
import 'movimento.dart' show semAnimacao;
import 'site.dart';
import 'vidro.dart';

/// Ícones extras do visual Minimal.
class IcoM {
  static const sol = '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>';
  static const lua = '<path d="M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z"/>';
  static const sino = '<path d="M6 9a6 6 0 0 1 12 0c0 6 2.5 7.5 2.5 7.5h-17S6 15 6 9z"/><path d="M10 20a2.2 2.2 0 0 0 4 0"/>';
  static const pessoa = '<circle cx="12" cy="8" r="4"/><path d="M4.5 21a7.5 7.5 0 0 1 15 0"/>';
  static const fechar = '<path d="M6 6l12 12M18 6L6 18"/>';
  static const maisOpcoes = '<circle cx="6" cy="6" r="2"/><circle cx="18" cy="6" r="2"/><circle cx="12" cy="12" r="2"/><circle cx="6" cy="18" r="2"/><circle cx="18" cy="18" r="2"/>';
  static const carteira = '<path d="M4 7.5A2.5 2.5 0 0 1 6.5 5H18v4"/><path d="M4 7.5V17a2 2 0 0 0 2 2h13a1 1 0 0 0 1-1v-8a1 1 0 0 0-1-1H6.5A2.5 2.5 0 0 1 4 7.5z"/><path d="M16 14h.01"/>';
}

/// Fundo das telas: grafite com luzes verdes suaves (claro: cinza bem clarinho).
class FundoMinimal extends StatelessWidget {
  final Widget child;
  const FundoMinimal({super.key, required this.child});
  @override
  Widget build(BuildContext context) => FundoVivo(child: child);
}

/// Botão redondo de vidro (cabeçalho, troca de mês, ações). Afunda no toque.
class BotaoRedondo extends StatelessWidget {
  final String? icone;
  final IconData? iconData;
  final VoidCallback? onTap;
  final String? tooltip;
  final double tam;
  /// Número no canto (avisos). Acima de 9 mostra "9+".
  final int badge;
  /// Cheio (branco): para a ação principal, como o "+".
  final bool cheio;
  final Color? corIcone;
  const BotaoRedondo({super.key, this.icone, this.iconData, this.onTap, this.tooltip, this.tam = 46, this.badge = 0, this.cheio = false, this.corIcone});
  @override
  Widget build(BuildContext context) {
    final cor = corIcone ?? (cheio ? S.ctaInk : S.ink);
    final circulo = Vidro(
      tipo: cheio ? TipoVidro.gema : TipoVidro.botao,
      raio: tam / 2,
      esp: 2.5,
      forca: cheio ? 1 : .75,
      cor: cheio ? S.cta : S.vidroBotao,
      largura: tam,
      altura: tam,
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      alinhar: Alignment.center,
      child: icone != null ? IconeSite(icone!, tam: tam * .44, cor: cor, traco: 1.9) : Icon(iconData, size: tam * .48, color: cor),
    );
    final b = badge <= 0
        ? circulo
        : Stack(clipBehavior: Clip.none, children: [
            circulo,
            Positioned(
              right: -5,
              top: -6,
              child: IgnorePointer(
                child: Container(
                  constraints: const BoxConstraints(minWidth: 23, minHeight: 21),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: gemaVidro(const Color(0xFFEF4A50), esp: 2),
                  alignment: Alignment.center,
                  child: Text(badge > 9 ? '9+' : '$badge', style: const TextStyle(fontFamily: 'Outfit', fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white, height: 1.1)),
                ),
              ),
            ),
          ]);
    return Semantics(button: true, label: tooltip, child: tooltip == null ? b : Tooltip(message: tooltip!, child: b));
  }
}

/// Seletor em pílula (Mês | Semana): a opção escolhida fica numa pílula branca.
class SegmentoMinimal<T> extends StatelessWidget {
  final List<(T, String)> opcoes;
  final T valor;
  final ValueChanged<T> onMudar;
  /// Mais baixo, para usar dentro de cartões e folhas.
  final bool compacto;
  /// Tocar no que já está escolhido também avisa (ex.: "Outro dia" abre o calendário).
  final bool repete;
  const SegmentoMinimal({super.key, required this.opcoes, required this.valor, required this.onMudar, this.compacto = false, this.repete = false});
  @override
  Widget build(BuildContext context) {
    final i = math.max(0, opcoes.indexWhere((o) => o.$1 == valor));
    final h = compacto ? 46.0 : 56.0;
    return Container(
      height: h + 9,
      // embaixo sobra um pouco mais: é a grossura da pílula branca
      padding: const EdgeInsets.fromLTRB(5, 4, 5, 6),
      decoration: S.poco(raio: 99),
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / opcoes.length;
        return Stack(children: [
          AnimatedPositioned(
            duration: semAnimacao(context) ? Duration.zero : const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            left: i * w,
            top: 0,
            bottom: 0,
            width: w,
            child: DecoratedBox(decoration: gemaVidro(S.c('tab-on'), esp: 2.5, forca: .6)),
          ),
          Row(children: [
            for (final o in opcoes)
              Expanded(
                child: Semantics(
                  selected: o.$1 == valor,
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (o.$1 == valor && !repete) return;
                      HapticFeedback.selectionClick();
                      onMudar(o.$1);
                    },
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: compacto ? 15 : 17,
                          fontWeight: o.$1 == valor ? FontWeight.w600 : FontWeight.w500,
                          color: o.$1 == valor ? S.c('tab-on-ink') : S.ink2,
                        ),
                        // o nome nunca é cortado: se não couber, encolhe um pouco
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(o.$2, maxLines: 1)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ]);
      }),
    );
  }
}

/// "‹  Dezembro 2026  ›": troca de mês com botões redondos.
/// Tocar no nome volta para o mês atual.
class TrocaMesMinimal extends StatelessWidget {
  final String ym;
  final ValueChanged<String> onMes;
  final bool compacto;
  const TrocaMesMinimal({super.key, required this.ym, required this.onMes, this.compacto = false});
  @override
  Widget build(BuildContext context) {
    final atual = ymDe(hojeIso());
    return Row(children: [
      BotaoRedondo(icone: Ico.esq, tooltip: 'Mês anterior', tam: compacto ? 44 : 52, onTap: () => onMes(ymAdd(ym, -1))),
      Expanded(
        child: GestureDetector(
          onTap: ym == atual ? null : () => onMes(atual),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(mesLongo(ym), style: TextStyle(fontFamily: 'Outfit', fontSize: compacto ? 22 : 28, fontWeight: FontWeight.w600, letterSpacing: -.4, color: S.ink)),
            ),
            if (ym != atual) Text('toque para voltar a ${mesLongo(atual).split(' ').first.toLowerCase()}', style: TextStyle(fontFamily: 'Outfit', fontSize: 12.5, color: S.muted)),
          ]),
        ),
      ),
      BotaoRedondo(icone: Ico.dir, tooltip: 'Próximo mês', tam: compacto ? 44 : 52, onTap: () => onMes(ymAdd(ym, 1))),
    ]);
  }
}

/// Bloquinho com rótulo e valor ("Entrou  R$ 5.850"): um rebaixo no cartão.
class BlocoValor extends StatelessWidget {
  final String rotulo;
  final Widget valor;
  final VoidCallback? onTap;
  /// Pontinho colorido antes do rótulo.
  final Color? ponto;
  const BlocoValor({super.key, required this.rotulo, required this.valor, this.onTap, this.ponto});
  @override
  Widget build(BuildContext context) => Vidro(
        tipo: TipoVidro.poco,
        raio: 20,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 15),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (ponto != null) ...[PontoLuz(ponto!), const SizedBox(width: 7)],
            Flexible(child: Text(rotulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Outfit', fontSize: 15, color: S.muted))),
          ]),
          const SizedBox(height: 4),
          DefaultTextStyle.merge(
            style: TextStyle(fontFamily: 'Outfit', fontSize: 21, fontWeight: FontWeight.w600, color: S.ink, letterSpacing: -.2, fontFeatures: const [FontFeature.tabularFigures()]),
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: valor),
          ),
        ]),
      );
}

/// Pontinho colorido, como um led aceso.
class PontoLuz extends StatelessWidget {
  final Color cor;
  final double tam;
  const PontoLuz(this.cor, {super.key, this.tam = 9});
  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: tam,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(center: const Alignment(-.35, -.45), radius: 1, colors: [Color.lerp(cor, Colors.white, .5)!, cor, Color.lerp(cor, Colors.black, .22)!], stops: const [0, .45, 1]),
          ),
        ),
      );
}

/// Logo do app no cabeçalho: quadradinho escuro com um anel verde-limão e a carteira.
class LogoApp extends StatelessWidget {
  final double tam;
  const LogoApp({super.key, this.tam = 50});
  @override
  Widget build(BuildContext context) => Container(
        width: tam,
        height: tam,
        decoration: botaoVidro(raio: tam * .3, cor: S.escuro ? const Color(0xB3141619) : const Color(0xFF1B1D21)),
        alignment: Alignment.center,
        child: CustomPaint(
          size: Size.square(tam * .62),
          painter: const _Anel(),
          child: SizedBox.square(dimension: tam * .62, child: Center(child: IconeSite(IcoM.carteira, tam: tam * .3, cor: const Color(0xFFC2F23C), traco: 2.4))),
        ),
      );
}

class _Anel extends CustomPainter {
  const _Anel();
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(2, 2, size.width - 4, size.height - 4);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..color = const Color(0x33C2F23C));
    canvas.drawArc(r, -math.pi / 2, math.pi * 1.55, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFC2F23C));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Cabeçalho das abas principais: logo, título grande e botões redondos. Não tem
/// fundo nem linha: a lista some na névoa quando passa por baixo (ver ComNevoa).
class CabecalhoAba extends StatelessWidget {
  final String titulo;
  final List<Widget> acoes;
  const CabecalhoAba({super.key, required this.titulo, this.acoes = const []});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: Row(children: [
          const LogoApp(tam: 46),
          const SizedBox(width: 12),
          // o título nunca é cortado: se não couber inteiro, encolhe um pouco
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                titulo,
                maxLines: 1,
                style: TextStyle(fontFamily: 'Outfit', fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -.6, color: S.ink, height: 1.1),
              ),
            ),
          ),
          const SizedBox(width: 8),
          for (var i = 0; i < acoes.length; i++) ...[if (i > 0) const SizedBox(width: 9), acoes[i]],
        ]),
      );
}

/// Atalho em bloco: ícone numa gema colorida, título e uma linha de apoio.
class TileAtalho extends StatelessWidget {
  final String icone;
  final Color cor;
  final String titulo, sub;
  final VoidCallback onTap;
  /// Cor do ícone (por padrão, escuro sobre cores claras e branco sobre as escuras).
  final Color? corIcone;
  const TileAtalho({super.key, required this.icone, required this.cor, required this.titulo, required this.sub, required this.onTap, this.corIcone});
  @override
  Widget build(BuildContext context) {
    final claraACor = cor.computeLuminance() > .45;
    return Vidro(
      raio: 24,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Gema(cor: cor, child: IconeSite(icone, tam: 22, cor: corIcone ?? (claraACor ? const Color(0xFF131416) : Colors.white), traco: 2.1)),
          const Spacer(),
          Icon(Icons.arrow_outward_rounded, size: 18, color: S.muted.withValues(alpha: .8)),
        ]),
        const SizedBox(height: 16),
        // título e apoio inteiros (sem reticências): o título encolhe um
        // pouco se não couber e o apoio pode ir para a segunda linha
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(titulo, maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 17.5, fontWeight: FontWeight.w600, color: S.ink, height: 1.2)),
        ),
        const SizedBox(height: 3),
        Text(sub, style: TextStyle(fontFamily: 'Outfit', fontSize: 13.5, color: S.muted, height: 1.3)),
      ]),
    );
  }
}

/// Pílula de filtro: vidro; a escolhida fica branca, mais alta que as outras.
class ChipMinimal extends StatelessWidget {
  final String texto;
  final bool on;
  final VoidCallback onTap;
  final Color? ponto;
  /// Ocupa a largura que receber, com o texto no centro (filtros lado a lado).
  final bool largo;
  const ChipMinimal({super.key, required this.texto, required this.on, required this.onTap, this.ponto, this.largo = false});
  @override
  Widget build(BuildContext context) {
    final estilo = TextStyle(fontFamily: 'Outfit', fontSize: largo ? 15 : 15.5, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? S.ctaInk : S.ink);
    return Vidro(
      tipo: on ? TipoVidro.gema : TipoVidro.botao,
      raio: 99,
      esp: on ? 3 : 2,
      forca: on ? .7 : .6,
      cor: on ? S.cta : S.vidroBotao,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      padding: EdgeInsets.symmetric(horizontal: largo ? 6 : 18, vertical: 11),
      child: Row(mainAxisSize: largo ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (ponto != null) ...[PontoLuz(ponto!), const SizedBox(width: 8)],
        if (largo) Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(texto, maxLines: 1, style: estilo))) else Text(texto, style: estilo),
      ]),
    );
  }
}

/// Rótulo de seção fora dos cartões ("Bônus", "Sobre você").
class RotuloSecao extends StatelessWidget {
  final String texto;
  final Widget? acao;
  const RotuloSecao(this.texto, {super.key, this.acao});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 4, 10),
        child: Row(children: [
          Expanded(child: Text(texto, style: TextStyle(fontFamily: 'Outfit', fontSize: 16, fontWeight: FontWeight.w500, color: S.muted))),
          if (acao != null) acao!,
        ]),
      );
}

/// Botão largo em pílula (principal: branco com relevo; secundário: vidro).
class BotaoPilula extends StatelessWidget {
  final String texto;
  final String? icone;
  final VoidCallback? onTap;
  final bool primario, carregando;
  final double altura;
  const BotaoPilula(this.texto, {super.key, this.icone, this.onTap, this.primario = true, this.carregando = false, this.altura = 56});
  @override
  Widget build(BuildContext context) {
    final desligado = onTap == null && !carregando;
    final tinta = primario && !desligado ? S.ctaInk : S.ink;
    return Opacity(
      opacity: desligado ? .55 : 1,
      child: Vidro(
        tipo: desligado ? TipoVidro.poco : (primario ? TipoVidro.gema : TipoVidro.botao),
        raio: 99,
        esp: primario ? 3.5 : 3,
        forca: primario ? .8 : .7,
        cor: desligado ? null : (primario ? S.cta : S.vidroBotao),
        altura: altura,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (carregando)
            SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: tinta))
          else if (icone != null)
            IconeSite(icone!, tam: 19, cor: tinta),
          if (carregando || icone != null) const SizedBox(width: 10),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(texto, maxLines: 1, style: TextStyle(fontFamily: 'Outfit', fontSize: 17, fontWeight: FontWeight.w600, color: tinta)))),
        ]),
      ),
    );
  }
}
