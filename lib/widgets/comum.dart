import 'package:flutter/material.dart';

import 'site.dart';

import '../dados/categorias.dart';
import '../dados/repo.dart';
import '../dados/resumo.dart';
import '../tema.dart';
import '../util/fmt.dart';
import 'movimento.dart';

/// Dá acesso ao repositório em qualquer tela e redesenha quando os dados mudam.
class RepoScope extends InheritedNotifier<Repo> {
  const RepoScope({super.key, required Repo repo, required super.child}) : super(notifier: repo);
  static Repo of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<RepoScope>()!.notifier!;
  static Repo ler(BuildContext c) => (c.getElementForInheritedWidgetOfExactType<RepoScope>()!.widget as RepoScope).notifier!;
}

/// Seção do "diário aberto": sem caixa, o conteúdo fica direto no fundo e
/// quem organiza é o cabeçalho e o respiro. Só continua sendo caixa quando
/// tem [gradiente] (destaque/alerta).
class Cartao extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient? gradiente;
  final double raio;
  final VoidCallback? onTap;
  const Cartao({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.gradiente, this.raio = 20, this.onTap});

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(raio == 20 ? 18 : raio);
    if (gradiente == null) {
      // seção aberta: mantém o respiro vertical pedido, mas encosta nas
      // margens da tela (sem o recuo que a caixa pedia)
      final p = padding.resolve(Directionality.of(context));
      final secao = Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(padding: EdgeInsets.fromLTRB(4, p.top, 4, p.bottom), child: _DentroDeCartao(child: child)),
        ),
      );
      return onTap == null ? secao : Toque(escala: .99, child: secao);
    }
    final caixa = DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradiente,
        borderRadius: r,
        border: Border.all(color: S.bordaCartao),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: r, onTap: onTap, child: Padding(padding: padding, child: _DentroDeCartao(child: child))),
      ),
    );
    return onTap == null ? caixa : Toque(escala: .99, child: caixa);
  }
}

/// Cabeçalho editorial de seção: uma barrinha curta na cor de destaque,
/// título maior, subtítulo e ação à direita. É a hierarquia que substitui
/// a caixa do cartão.
class CabecalhoCartao extends StatelessWidget {
  final String titulo;
  final String? sub;
  final String? acao;
  final VoidCallback? onAcao;
  const CabecalhoCartao(this.titulo, {super.key, this.sub, this.acao, this.onAcao});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 22, height: 3, decoration: BoxDecoration(color: S.accent, borderRadius: BorderRadius.circular(99))),
            const SizedBox(height: 7),
            Text(titulo, style: TextStyle(fontFamily: S.fonteNum, fontSize: 17.5, fontWeight: FontWeight.w700, letterSpacing: -.1, color: S.ink, height: 1.25)),
            if (sub != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(sub!, style: TextStyle(color: S.muted, fontSize: 12.5, height: 1.4))),
          ]),
        ),
        if (acao != null)
          TextButton(
            onPressed: onAcao,
            style: TextButton.styleFrom(foregroundColor: G.lavanda, minimumSize: const Size(10, 30), padding: const EdgeInsets.symmetric(horizontal: 6), visualDensity: VisualDensity.compact),
            child: Text(acao!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
      ]),
    );
  }
}

/// Quadrado colorido com o ícone da categoria.
class IconeCategoria extends StatelessWidget {
  final Categoria cat;
  final double tam;
  /// Bloco cheio em degradê (para destaques). O padrão, usado nas listas, é
  /// suave: fundo claro na cor da categoria e o ícone colorido.
  final bool forte;
  const IconeCategoria(this.cat, {super.key, this.tam = 36, this.forte = false});
  @override
  Widget build(BuildContext context) {
    final c = cat.cor;
    // nas listas, o ícone do site (traço fino num quadrado claro da cor da categoria)
    if (!forte) return IconeCatSite(cat, tam: tam);
    return Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(tam * .36),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(c, Colors.white, .18)!, Color.lerp(c, Colors.black, .10)!]),
        boxShadow: [BoxShadow(color: c.withValues(alpha: .28), blurRadius: 10, offset: const Offset(0, 4), spreadRadius: -4)],
      ),
      child: Icon(cat.icone, color: Colors.white, size: tam * .5),
    );
  }
}

/// Uma linha de lançamento (gasto, entrada ou investido).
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
        padding: EdgeInsets.symmetric(horizontal: _DentroDeCartao.dentro(context) ? 2 : 4, vertical: 11),
        child: Row(children: [
          IconeCategoria(cat),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 2),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: G.apagado, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(width: 10),
          Text(
            inv != null ? '${inv.resgate ? '←' : '→'} ${brl(l.valor)}' : (l.ehEntrada ? brl(l.valor, sinal: true) : brl(-l.valor)),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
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

/// Lista aberta: linhas direto no fundo, separadas por um fio fino que
/// começa depois do ícone.
class CaixaLista extends StatelessWidget {
  final List<Widget> filhos;
  const CaixaLista(this.filhos, {super.key});
  @override
  Widget build(BuildContext context) {
    final dentro = _DentroDeCartao.dentro(context);
    return Column(children: [
      for (var i = 0; i < filhos.length; i++) ...[
        if (i > 0) Divider(indent: dentro ? 51 : 54, endIndent: 4, height: 1, color: S.line.withValues(alpha: .75)),
        filhos[i],
      ],
    ]);
  }
}

/// Seletor de mês: ‹ Novembro 2026 ›
class SeletorMes extends StatelessWidget {
  final String ym;
  final ValueChanged<String> onMudar;
  final bool escuro;
  const SeletorMes({super.key, required this.ym, required this.onMudar, this.escuro = false});
  @override
  Widget build(BuildContext context) {
    Widget seta(IconData i, int n, String rotulo) => IconButton(
          tooltip: rotulo,
          onPressed: () => onMudar(ymAdd(ym, n)),
          style: IconButton.styleFrom(backgroundColor: escuro ? const Color(0x14FFFFFF) : G.v(0x14), side: BorderSide(color: escuro ? GE.borda : G.borda)),
          icon: Icon(i, size: 20),
        );
    return Row(children: [
      seta(Icons.chevron_left_rounded, -1, 'Mês anterior'),
      Expanded(
        child: GestureDetector(
          onTap: ym == ymDe(hojeIso()) ? null : () => onMudar(ymDe(hojeIso())),
          child: Column(children: [
            Text(mesLongo(ym), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            if (ym != ymDe(hojeIso())) Text('toque para voltar ao mês atual', style: TextStyle(fontSize: 11, color: escuro ? GE.apagado : G.apagado)),
          ]),
        ),
      ),
      seta(Icons.chevron_right_rounded, 1, 'Próximo mês'),
    ]);
  }
}

/// Barra de progresso fininha.
class Barra extends StatelessWidget {
  final double valor; // 0..1 (pode passar de 1)
  final Color? _cor;
  final Color? _trilho;
  final double altura;
  const Barra(this.valor, {super.key, Color? cor, Color? trilho, this.altura = 7})
      : _cor = cor,
        _trilho = trilho;
  Color get cor => _cor ?? G.branco;
  Color get trilho => _trilho ?? G.v(0x1F);
  @override
  Widget build(BuildContext context) {
    final f = valor.isNaN ? 0.0 : valor.clamp(0, 1).toDouble();
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth.isFinite ? c.maxWidth : 200.0;
      return Container(
        height: altura,
        width: w,
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(color: trilho, borderRadius: BorderRadius.circular(altura)),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: f),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: w * v,
            height: altura,
            decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(altura)),
          ),
        ),
      );
    });
  }
}

void avisar(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}


/// Força o visual escuro (grafite) num trecho da tela, como o cartão principal.
class Escuro extends StatelessWidget {
  final Widget child;
  const Escuro({super.key, required this.child});
  static ThemeData? _t;
  @override
  Widget build(BuildContext context) {
    final t = _t ??= temaDe(false);
    return Theme(
      data: t,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: GE.texto),
        child: IconTheme.merge(data: const IconThemeData(color: GE.texto), child: child),
      ),
    );
  }
}


/// true quando o widget está dentro de um [Cartao].
bool dentroDeCartao(BuildContext c) => _DentroDeCartao.dentro(c);

/// Marca o conteúdo de um [Cartao] (listas lá dentro ficam sem caixa própria).
class _DentroDeCartao extends InheritedWidget {
  const _DentroDeCartao({required super.child});
  static bool dentro(BuildContext c) => c.dependOnInheritedWidgetOfExactType<_DentroDeCartao>() != null;
  @override
  bool updateShouldNotify(covariant InheritedWidget old) => false;
}
