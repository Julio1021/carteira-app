// Objetivos: cartões com anel de progresso, previsão de chegada e formulário.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/modelos.dart';
import '../dados/objetivos.dart';
import '../dados/patrimonio.dart';
import '../tema.dart';
import '../util/fmt.dart';
import '../widgets/anel.dart';
import '../widgets/comum.dart';
import '../widgets/formulario.dart';
import '../widgets/movimento.dart';
import '../widgets/painel.dart';
import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import '../widgets/site.dart';

const iconesObjetivo = <IconData>[
  Icons.flag_rounded,
  Icons.shield_rounded,
  Icons.flight_takeoff_rounded,
  Icons.directions_car_rounded,
  Icons.home_rounded,
  Icons.school_rounded,
  Icons.beach_access_rounded,
  Icons.favorite_rounded,
];

IconData iconeObjetivo(int i) => iconesObjetivo[i.clamp(0, iconesObjetivo.length - 1).toInt()];

String _mesAno(String ym) => '${mesesLongos[int.parse(ym.substring(5, 7)) - 1].toLowerCase()} de ${ym.substring(0, 4)}';

/// Anel de progresso: um trilho cavado que se enche de gel ao aparecer.
class Anel extends StatelessWidget {
  final double frac; // 0..1
  final double tam, espessura;
  final Color cor;
  final Widget? centro;
  /// Nulo = o do tema (a retrospectiva é sempre uma cena escura).
  final bool? escuro;
  const Anel({super.key, required this.frac, required this.cor, this.tam = 68, this.espessura = 11, this.centro, this.escuro});
  @override
  Widget build(BuildContext context) {
    final px = 1 / MediaQuery.devicePixelRatioOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: frac.clamp(0.0, 1.0)),
      duration: semAnimacao(context) ? Duration.zero : const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => CustomPaint(
        painter: _AnelPainter(v, cor, espessura, px, escuro ?? S.escuro),
        child: SizedBox.square(dimension: tam, child: Center(child: centro)),
      ),
    );
  }
}

class _AnelPainter extends CustomPainter {
  final double v, esp, px;
  final Color cor;
  final bool escuro;
  _AnelPainter(this.v, this.cor, this.esp, this.px, this.escuro);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = (size.shortestSide - esp) / 2;
    pintarArco(canvas, centro: c, raio: r, largura: esp, inicio: 0, varre: 2 * math.pi, px: px, escuro: escuro);
    if (v <= 0) return;
    final gel = esp - 4;
    final inteiro = v > .995;
    pintarArco(
      canvas,
      centro: c,
      raio: r,
      largura: gel,
      inicio: -math.pi / 2,
      varre: inteiro ? 2 * math.pi : math.max(gel / r, 2 * math.pi * v),
      px: px,
      cores: [cor],
      brilho: .5,
      escuro: escuro,
    );
  }

  @override
  bool shouldRepaint(_AnelPainter o) => o.v != v || o.cor != cor || o.esp != esp || o.escuro != escuro || o.px != px;
}

/// Seção "Objetivos" da Visão geral do Patrimônio.
class CartaoObjetivos extends StatelessWidget {
  final Carteira c;
  const CartaoObjetivos({super.key, required this.c});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final lista = objetivosDe(repo);
    final hoje = hojeIso();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TituloSecao(
        'Objetivos',
        direita: BotaoSm('Novo', seta: false, onTap: () => abrirFolha(context, const FormObjetivo())),
      ),
      if (lista.isEmpty)
        Cartao(
          onTap: () => abrirFolha(context, const FormObjetivo()),
          child: Row(children: [
            Anel(frac: .68, cor: G.lavanda, tam: 60, espessura: 10, centro: Icon(Icons.flag_rounded, size: 22, color: G.lavanda)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Crie seu primeiro objetivo', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.5, height: 1.3)),
                const SizedBox(height: 2),
                Text('Reserva, viagem, carro… veja quanto falta e quando chega lá.', style: TextStyle(color: G.apagado, fontSize: 14, height: 1.4)),
              ]),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, color: G.apagado),
          ]),
        )
      else
        for (var i = 0; i < lista.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          _LinhaObjetivo(p: progressoDe(lista[i], c, hoje: hoje), hoje: hoje),
        ],
      const SizedBox(height: 14),
    ]);
  }
}

class _LinhaObjetivo extends StatelessWidget {
  final Progresso p;
  final String hoje;
  const _LinhaObjetivo({required this.p, required this.hoje});
  @override
  Widget build(BuildContext context) {
    final o = p.o;
    const ouro = Color(0xFFD9A21E);
    final cor = p.concluido ? ouro : G.lavanda;
    final prev = p.previsao(hoje);
    final porMes = p.porMesParaPrazo(hoje);
    final atrasado = p.atrasado(hoje);
    String linha;
    if (p.concluido) {
      linha = 'Objetivo alcançado!';
    } else if (o.prazo != null && porMes != null) {
      linha = atrasado ? 'Para ${_mesAno(o.prazo!)}, guarde ${brl(porMes)} por mês' : 'No ritmo para ${_mesAno(o.prazo!)}';
    } else if (prev != null) {
      linha = 'No ritmo atual, chega em ${_mesAno(prev)}';
    } else {
      linha = 'Faltam ${brl(p.falta)}';
    }
    return Cartao(
      onTap: () => abrirFolha(context, FormObjetivo(doc: o.d)),
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      child: Row(children: [
        // o anel leva o desenho do objetivo num selo de vidro
        Stack(clipBehavior: Clip.none, children: [
          Anel(
            frac: p.frac,
            cor: cor,
            centro: p.concluido
                ? const Icon(Icons.check_rounded, color: ouro, size: 26)
                : Text('${(p.frac * 100).floor()}%', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: G.texto)),
          ),
          Positioned(
            right: -6,
            bottom: -5,
            child: SizedBox.square(
              dimension: 30,
              child: DecoratedBox(
                decoration: botaoVidro(esp: 2),
                child: Center(child: Icon(iconeObjetivo(o.icone), size: 16, color: cor)),
              ),
            ),
          ),
        ]),
        const SizedBox(width: 20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o.nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16.5, height: 1.3)),
            const SizedBox(height: 3),
            // se não couber numa linha, quebra antes do "de"
            Wrap(spacing: 5, children: [
              Text(brl(p.atual), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, height: 1.35, color: G.texto)),
              Text('de ${brl(o.alvo)}', style: TextStyle(fontSize: 14.5, height: 1.35, color: G.apagado)),
            ]),
            const SizedBox(height: 3),
            Row(children: [
              if (atrasado) ...[Icon(Icons.schedule_rounded, size: 13, color: G.alerta), const SizedBox(width: 4)],
              Expanded(child: Text(linha, style: TextStyle(fontSize: 14, height: 1.35, color: p.concluido ? ouro : (atrasado ? G.alerta : G.apagado), fontWeight: p.concluido ? FontWeight.w700 : FontWeight.w500))),
            ]),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: G.apagado),
      ]),
    );
  }
}

/// Criar ou editar um objetivo.
class FormObjetivo extends StatefulWidget {
  final Doc? doc;
  const FormObjetivo({super.key, this.doc});
  @override
  State<FormObjetivo> createState() => _FormObjetivoState();
}

class _FormObjetivoState extends State<FormObjetivo> {
  late final nomeC = TextEditingController(text: widget.doc == null ? '' : Objetivo(widget.doc!).nome);
  late final valorC = TextEditingController(text: widget.doc == null ? '' : valorCampo(Objetivo(widget.doc!).alvo));
  late final guardC = TextEditingController(text: widget.doc == null || Objetivo(widget.doc!).guardado == 0 ? '' : valorCampo(Objetivo(widget.doc!).guardado));
  late String fonte = widget.doc == null ? 'total' : Objetivo(widget.doc!).fonte;
  late String? ativo = widget.doc == null ? null : Objetivo(widget.doc!).ativo;
  late String? prazo = widget.doc == null ? null : Objetivo(widget.doc!).prazo;
  late int icone = widget.doc == null ? 0 : Objetivo(widget.doc!).icone;
  String? erro;

  @override
  void dispose() {
    nomeC.dispose();
    valorC.dispose();
    guardC.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final v = lerValor(valorC.text);
    if (nomeC.text.trim().isEmpty) {
      setState(() => erro = 'Dê um nome ao objetivo.');
      return;
    }
    if (v == null || v <= 0) {
      setState(() => erro = 'Informe o valor que você quer alcançar.');
      return;
    }
    if (fonte == 'ativo' && ativo == null) {
      setState(() => erro = 'Escolha o ativo que acompanha este objetivo.');
      return;
    }
    final repo = RepoScope.ler(context);
    final antigo = widget.doc;
    final novo = docObjetivo(
      id: antigo == null ? null : str(antigo['id']),
      nome: nomeC.text.trim(),
      valor: v,
      fonte: fonte,
      ativo: fonte == 'ativo' ? ativo : null,
      guardado: lerValor(guardC.text) ?? 0,
      prazo: prazo,
      icone: icone,
      criado: antigo == null ? null : numI(antigo['criado']),
    );
    await repo.salvar(novo);
    HapticFeedback.lightImpact();
    if (!mounted) return;
    Navigator.pop(context);
    avisar(context, antigo == null ? 'Objetivo criado.' : 'Objetivo atualizado.');
  }

  Future<void> _excluir() async {
    final nav = Navigator.of(context);
    final repo = RepoScope.ler(context);
    if (!await confirmar(context, 'Excluir objetivo?', '“${nomeC.text}” será apagado. Seus investimentos não mudam.')) return;
    await repo.apagar(str(widget.doc!['id']));
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = calcularCarteira(RepoScope.of(context));
    final h = ymDe(hojeIso());
    return CorpoFolha([
      TituloFolha(widget.doc == null ? 'Novo objetivo' : 'Editar objetivo', onExcluir: widget.doc == null ? null : _excluir),
      const SizedBox(height: 10),
      TextField(
        controller: nomeC,
        autofocus: widget.doc == null,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Nome', hintText: 'Ex.: Reserva de emergência'),
      ),
      const SizedBox(height: 12),
      CampoValor(valorC, rotulo: 'Quanto você quer juntar'),
      const Rotulo('Ícone'),
      Wrap(spacing: 9, runSpacing: 11, children: [
        for (var i = 0; i < iconesObjetivo.length; i++)
          Vidro(
            tipo: i == icone ? TipoVidro.gema : TipoVidro.botao,
            raio: 15,
            esp: 2.5,
            forca: .7,
            cor: i == icone ? S.cta : S.vidroBotao,
            largura: 46,
            altura: 46,
            onTap: () => setState(() => icone = i),
            child: Icon(iconesObjetivo[i], size: 21, color: i == icone ? S.ctaInk : G.texto2),
          ),
      ]),
      const Rotulo('Acompanhar por'),
      Opcoes<String>(
        itens: const [('total', 'Tudo o que está investido'), ('ativo', 'Um ativo'), ('manual', 'Eu informo o valor')],
        valor: fonte,
        onMudar: (v) => setState(() => fonte = v),
      ),
      if (fonte == 'ativo') ...[
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: c.posicoes.any((p) => p.a.id == ativo) ? ativo : null,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Ativo'),
          dropdownColor: G.fundo2,
          items: [for (final p in c.posicoes) DropdownMenuItem(value: p.a.id, child: Text('${p.a.nome} · ${brl(p.valor)}', overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => ativo = v),
        ),
      ],
      if (fonte == 'manual') ...[
        const SizedBox(height: 12),
        CampoValor(guardC, rotulo: 'Quanto já tem guardado'),
      ],
      const SizedBox(height: 6),
      LinhaChave(
        contentPadding: EdgeInsets.zero,
        value: prazo != null,
        onChanged: (v) => setState(() => prazo = v ? ymAdd(h, 12) : null),
        title: const Text('Tenho um prazo'),
        subtitle: const Text('Mostra quanto precisa por mês para chegar a tempo'),
      ),
      if (prazo != null) CampoMes(ym: prazo!, rotulo: 'Até', onMudar: (v) => setState(() => prazo = v)),
      if (erro != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(erro!, style: TextStyle(color: G.neg))),
      const SizedBox(height: 18),
      FilledButton(clipBehavior: Clip.none, onPressed: _salvar, child: Text(widget.doc == null ? 'Criar objetivo' : 'Salvar')),
    ]);
  }
}
