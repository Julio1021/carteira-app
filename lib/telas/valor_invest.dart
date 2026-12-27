// O cartão com o valor dos investimentos, em dois visuais: o valor no fundo de
// um corte no vidro ou em cima da lâmina, só com os detalhes no corte. Ao
// trocar, o corte se recolhe ou se abre em volta do número.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/patrimonio.dart';
import '../dados/planejar.dart' show diasEntre;
import '../util/fmt.dart';
import '../widgets/minimal.dart';
import '../widgets/painel.dart';
import '../widgets/site.dart';
import '../widgets/vidro.dart';
import '../widgets/visuais.dart';
import 'lancar_valores.dart';

/// Visual do cartão de Investimentos.
final visualInvest = EscolhaVisual('estiloValor', const [
  Visual('noFundo', 'Valor no fundo', 'Tudo dentro do fundinho'),
  Visual('emCima', 'Valor em cima', 'Só os detalhes no fundinho'),
]);

class CartaoValor extends StatelessWidget {
  final Carteira c;
  const CartaoValor({super.key, required this.c});
  @override
  Widget build(BuildContext context) => CartaoDeVisuais(
        escolha: visualInvest,
        titulo: 'Como mostrar o valor',
        tamanho: const Size(328, 354),
        miniatura: (context, i) => _Corpo(c: c, t: i.toDouble(), mini: true),
        cartao: (context, esp, segurar) => ValueListenableBuilder<int>(
          valueListenable: visualInvest,
          builder: (context, v, _) => TweenAnimationBuilder<double>(
            tween: Tween<double>(end: v.toDouble()),
            duration: duracaoVisual(context),
            curve: curvaVisual,
            builder: (context, t, _) => _Corpo(c: c, t: t, esp: esp, toque: segurar),
          ),
        ),
      );
}

/// O cartão em si. [t]: 0 = valor no fundo do corte, 1 = valor em cima; entre um
/// e outro, a passagem (a beirada do corte desce por trás do número).
class _Corpo extends StatelessWidget {
  final Carteira c;
  final double t, esp;
  /// Envolve a parte de cima do cartão (sem o botão) com o gesto de segurar.
  final Widget Function(Widget filho)? toque;
  /// Miniatura: sem o aviso de lançamento parado, para as duas terem o mesmo jeito.
  final bool mini;
  const _Corpo({required this.c, required this.t, this.esp = 5.5, this.toque, this.mini = false});

  @override
  Widget build(BuildContext context) {
    final data = c.ultimo!.data, h = hojeIso();
    final quando = data == h ? 'hoje' : (data == addDias(h, -1) ? 'ontem' : 'em ${dataCurta(data)}');
    final dias = diasEntre(data, h) - 1;
    final subiu = c.rendeu >= 0;
    final cor = subiu ? S.pos : S.neg;
    final porcento = c.investido > 0 ? pct(c.rendeu / c.investido, sinal: true) : null;

    double entre(double a, double b) => ui.lerpDouble(a, b, t)!;
    // alturas fixas: é por elas que a beirada do corte sabe até onde descer
    final letra = MediaQuery.textScalerOf(context);
    final altRotulo = letra.scale(16.5) * 1.25, altNumero = letra.scale(50) * 1.1;
    final corteEmCima = 8 + altRotulo + 3 + altNumero + 15;
    final lado = EdgeInsets.symmetric(horizontal: entre(18, 8));
    final folga = entre(11, 10);

    final bloco = Stack(children: [
      Positioned(
        left: 0,
        right: 0,
        top: corteEmCima * t,
        bottom: 0,
        child: Vidro(tipo: TipoVidro.poco, raio: 20, fundo: 5),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: entre(20, 8)),
        Padding(
          padding: lado,
          child: SizedBox(
            height: altRotulo,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Seus investimentos $quando', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Outfit', fontSize: 16.5, color: S.muted, height: 1.25)),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Padding(
          padding: lado,
          child: SizedBox(
            height: altNumero,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                brl(c.total),
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 50,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -1.5,
                  height: 1.1,
                  color: S.ink,
                  // no escuro o número flutua; no claro, parece gravado no vidro
                  shadows: S.escuro ? const [Shadow(color: Color(0x80000000), offset: Offset(0, 5), blurRadius: 12)] : const [Shadow(color: Color(0xF2FFFFFF), offset: Offset(0, 1.2))],
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: entre(11, 21)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(children: [
            Opacity(opacity: 1 - t, child: const Sulco()),
            LinhaValor(subiu ? 'Rendeu' : 'Perdeu', subiu ? brl(c.rendeu, sinal: true) : brl(-c.rendeu), extra: porcento == null ? null : '($porcento)', abreExtra: 1 - t, cor: cor, folga: folga),
            if (porcento != null && t > 0)
              ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: t,
                  // a linha abre primeiro e o texto acende depois
                  child: Opacity(opacity: ((t - .72) / .28).clamp(0.0, 1.0).toDouble(), child: Column(children: [const Sulco(), LinhaValor('Rentabilidade', porcento, cor: cor, folga: folga)])),
                ),
              ),
            const Sulco(),
            LinhaValor('Você aplicou', brl(c.investido), folga: folga),
          ]),
        ),
        const SizedBox(height: 4),
      ]),
    ]);

    final cima = Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: bloco);
    return Vidro(
      esp: esp,
      bisel: 8,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        toque == null ? cima : toque!(cima),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 15, 12, 19),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            BotaoPilula('Lançar valores', icone: Ico.mais, onTap: () {
              HapticFeedback.selectionClick();
              abrirLancarValores(context);
            }),
            if (dias > 7 && !mini)
              Padding(
                padding: const EdgeInsets.only(top: 13),
                child: Text('Faz $dias dias que você não lança.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: S.second, fontWeight: FontWeight.w600)),
              ),
          ]),
        ),
      ]),
    );
  }
}
