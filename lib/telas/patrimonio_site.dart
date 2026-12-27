// Cartões do Patrimônio usados em Desempenho e Relatório: evolução por ativo e a
// grade de rentabilidade de cada mês.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../dados/patrimonio.dart';
import '../util/fmt.dart';
import '../widgets/graficos.dart';
import '../widgets/minimal.dart';
import '../widgets/site.dart';
import '../widgets/vidro.dart';

/// Valor de um ativo do topo (grupo = soma dos filhos) num dia.
double _valorNoDia(PosAtivo p, LinhaDia d) {
  if (p.filhos == null || p.filhos!.isEmpty) return d.porAtivo[p.a.id] ?? 0;
  return p.filhos!.fold<double>(0, (t, f) => t + (d.porAtivo[f.a.id] ?? 0));
}

class EvolucaoAtivoSite extends StatefulWidget {
  final List<LinhaDia> amostra;
  final List<PosAtivo> posicoes;
  const EvolucaoAtivoSite({super.key, required this.amostra, required this.posicoes});
  @override
  State<EvolucaoAtivoSite> createState() => _EvolucaoAtivoSiteState();
}

class _EvolucaoAtivoSiteState extends State<EvolucaoAtivoSite> {
  bool rent = false;
  @override
  Widget build(BuildContext context) {
    final am = widget.amostra;
    final ps = widget.posicoes;
    final series = <List<double>>[];
    for (final p in ps) {
      final vals = [for (final d in am) _valorNoDia(p, d)];
      if (!rent) {
        series.add(vals);
      } else {
        final base = vals.firstWhere((v) => v > 0, orElse: () => 0);
        series.add([for (final v in vals) base > 0 && v > 0 ? (v / base - 1) * 100 : 0]);
      }
    }
    return CartaoSite(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CabecalhoSite('Evolução por ativo', sub: rent ? 'Quanto cada ativo cresceu desde o começo do período' : 'Saldo de cada ativo no período'),
        const SizedBox(height: 4),
        SegmentoMinimal<bool>(compacto: true, opcoes: const [(false, 'Saldo'), (true, 'Rentabilidade')], valor: rent, onMudar: (v) => setState(() => rent = v)),
        const SizedBox(height: 18),
        GraficoLinha(
          key: ValueKey(rent),
          titulo: 'Evolução por ativo',
          series: series,
          cores: [for (final p in ps) p.cor],
          nomes: [for (final p in ps) p.a.nome],
          preencherPrimeira: false,
          formatoY: rent ? (v) => '${v.toStringAsFixed(1).replaceAll('.', ',')}%' : curto,
          rotulosX: [dataCurta(am.first.data), dataCurta(am[am.length ~/ 2].data), dataCurta(am.last.data)],
          rotuloToque: (i) => dataBr(am[i.clamp(0, am.length - 1).toInt()].data),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 16, runSpacing: 7, children: [for (final p in ps) Legenda(p.cor, p.a.nome)]),
      ]),
    );
  }
}

/// Reduz a lista de dias para no máximo [max] pontos (gráficos leves).
List<LinhaDia> amostrarDias(List<LinhaDia> d, int max) {
  if (d.length <= max) return d;
  return [for (var i = 0; i < max; i++) d[(i * (d.length - 1) / (max - 1)).round()]];
}

/// Rentabilidade de cada mês do ano numa grade colorida (verde ganho, vermelho perda).
class GradeRentMeses extends StatelessWidget {
  final List<MesPat> meses; // do ano, em ordem
  final String titulo, sub;
  const GradeRentMeses({super.key, required this.meses, this.titulo = 'Rentabilidade de cada mês', this.sub = 'Descontando aportes e resgates'});
  @override
  Widget build(BuildContext context) {
    final maxA = meses.fold<double>(0, (a, m) => math.max(a, m.rent.isFinite ? m.rent.abs() : 0));
    return CartaoSite(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CabecalhoSite(titulo, sub: sub),
        LayoutBuilder(builder: (context, cons) {
          const gap = 8.0;
          final col = cons.maxWidth >= 520 ? 6 : 4;
          final w = (cons.maxWidth - gap * (col - 1)) / col;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final m in meses)
              Builder(builder: (_) {
                final r = m.rent.isFinite ? m.rent : 0.0;
                final base = r >= 0 ? S.pos : S.neg;
                // quanto maior, mais forte a cor do vidro
                final forca = maxA <= 0 ? .3 : (.16 + .62 * (r.abs() / maxA));
                final forte = forca >= .45;
                return Container(
                  width: w,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: botaoVidro(raio: 15, esp: 2, forca: .5, cor: base.withValues(alpha: forca)),
                  child: Column(children: [
                    Text(mesesAbr[int.parse(m.ym.substring(5)) - 1], style: TextStyle(fontSize: 13.5, color: forte ? Colors.white.withValues(alpha: .9) : S.ink2)),
                    const SizedBox(height: 1),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(pct(r, sinal: true), maxLines: 1, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: forte ? Colors.white : S.ink))),
                  ]),
                );
              }),
          ]);
        }),
      ]),
    );
  }
}
