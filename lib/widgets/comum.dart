import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'site.dart';
import 'vidro.dart';

import '../dados/categorias.dart';
import '../dados/repo.dart';
import '../dados/resumo.dart';
import '../tema.dart';
import '../util/fmt.dart';

/// Dá acesso ao repositório em qualquer tela e redesenha quando os dados mudam.
class RepoScope extends InheritedNotifier<Repo> {
  const RepoScope({super.key, required Repo repo, required super.child}) : super(notifier: repo);
  static Repo of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<RepoScope>()!.notifier!;
  static Repo ler(BuildContext c) => (c.getElementForInheritedWidgetOfExactType<RepoScope>()!.widget as RepoScope).notifier!;
}

/// Cartão padrão das telas: uma placa de vidro. Tocável, afunda no toque.
class Cartao extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  /// Cartão de resumo da tela: um pouco mais alto que os outros.
  final bool destaque;
  final double raio;
  final VoidCallback? onTap;
  const Cartao({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.destaque = false, this.raio = 20, this.onTap});

  @override
  Widget build(BuildContext context) => Vidro(
        // raio 20 é o padrão antigo: vira o canto do visual Minimal
        raio: raio == 20 ? S.raio : raio,
        esp: destaque ? 5 : 4,
        padding: padding,
        onTap: onTap,
        child: _DentroDeCartao(child: child),
      );
}

/// Cabeçalho de seção dentro de um cartão: título, subtítulo e ação à direita.
class CabecalhoCartao extends StatelessWidget {
  final String titulo;
  final String? sub;
  final String? acao;
  final VoidCallback? onAcao;
  const CabecalhoCartao(this.titulo, {super.key, this.sub, this.acao, this.onAcao});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titulo, style: TextStyle(fontFamily: S.fonteNum, fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -.2, color: S.ink)),
            if (sub != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(sub!, style: TextStyle(color: S.muted, fontSize: 14, height: 1.4))),
          ]),
        ),
        if (acao != null) ...[const SizedBox(width: 10), BotaoSm(acao!, onTap: onAcao, seta: false)],
      ]),
    );
  }
}

/// Quadrado colorido com o ícone da categoria.
class IconeCategoria extends StatelessWidget {
  final Categoria cat;
  final double tam;
  const IconeCategoria(this.cat, {super.key, this.tam = 42});
  @override
  Widget build(BuildContext context) => IconeCatSite(cat, tam: tam);
}

class LinhaLanc extends StatelessWidget {
  final Lanc l;
  final VoidCallback? onTap;
  final bool selecionado;
  const LinhaLanc(this.l, {super.key, this.onTap, this.selecionado = false});
  @override
  Widget build(BuildContext context) {
    final inv = l.i;
    final cat = inv != null ? (inv.resgate ? catResgate : catInvestido) : (l.ehEntrada ? catEntrada(l.e!.cat) : catGasto(l.g!.cat));
    final sub = inv != null
        ? (inv.resgate ? 'Resgate · voltou para a conta' : 'Investido · não conta como gasto')
        : (l.ehEntrada ? cat.nome : '${cat.nome} · ${l.g!.pag}');
    final entreContas = l.ehEntrada && l.e!.entreContas;
    return Material(
      color: selecionado ? G.lavandaFundo : Colors.transparent,
      child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: _DentroDeCartao.dentro(context) ? 2 : 12, vertical: 9),
        child: Row(children: [
          IconeCategoria(cat),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
              const SizedBox(height: 2),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: G.apagado, fontSize: 13.5)),
            ]),
          ),
          const SizedBox(width: 10),
          Text(
            inv != null ? '${inv.resgate ? '←' : '→'} ${brl(l.valor)}' : (l.ehEntrada ? brl(l.valor, sinal: true) : brl(-l.valor)),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: inv != null ? G.lavanda : (entreContas ? G.apagado : (l.ehEntrada ? G.pos : G.texto)),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ]),
      ),
    ),
    );
  }
}

/// Lista de lançamentos dentro de uma caixa com divisórias.
class CaixaLista extends StatelessWidget {
  final List<Widget> filhos;
  const CaixaLista(this.filhos, {super.key});
  @override
  Widget build(BuildContext context) {
    // Dentro de um cartão vira lista simples (sem caixa dentro de caixa).
    final plana = _DentroDeCartao.dentro(context);
    final col = Column(children: [
      for (var i = 0; i < filhos.length; i++) ...[
        if (i > 0) Sulco(antes: plana ? 0 : 14, depois: plana ? 0 : 14),
        filhos[i],
      ],
    ]);
    if (plana) return col;
    return Vidro(raio: 24, recortar: true, child: col);
  }
}

/// Barra de progresso: um tubo de vidro com gel colorido.
class Barra extends StatelessWidget {
  final double valor; // 0..1 (pode passar de 1)
  final Color? cor, resto;
  final double altura;
  const Barra(this.valor, {super.key, this.cor, this.resto, this.altura = 9});
  @override
  Widget build(BuildContext context) => SizedBox(width: double.infinity, child: TuboVidro(valor, cor: cor ?? S.accent, resto: resto, altura: math.max(8, altura), duracao: const Duration(milliseconds: 700)));
}

void avisar(BuildContext context, String msg) => avisarEm(ScaffoldMessenger.of(context), msg);

/// Aviso rápido: uma pílula branca com relevo, acima do menu.
void avisarEm(ScaffoldMessengerState ms, String msg) => ms
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: Colors.transparent,
    elevation: 0,
    clipBehavior: Clip.none,
    padding: EdgeInsets.zero,
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    content: Vidro(
      tipo: TipoVidro.gema,
      raio: 24,
      esp: 3.5,
      cor: S.cta,
      padding: const EdgeInsets.fromLTRB(20, 15, 20, 15),
      child: Text(msg, style: TextStyle(fontFamily: 'Outfit', fontSize: 15.5, height: 1.35, fontWeight: FontWeight.w500, color: S.ctaInk)),
    ),
  ));

/// true quando o widget está dentro de um [Cartao].
bool dentroDeCartao(BuildContext c) => _DentroDeCartao.dentro(c);

/// Marca o conteúdo de um [Cartao] (listas lá dentro ficam sem caixa própria).
class _DentroDeCartao extends InheritedWidget {
  const _DentroDeCartao({required super.child});
  static bool dentro(BuildContext c) => c.dependOnInheritedWidgetOfExactType<_DentroDeCartao>() != null;
  @override
  bool updateShouldNotify(covariant InheritedWidget old) => false;
}
