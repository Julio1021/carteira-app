// Marcos do patrimônio: R$ 10, 30, 50, 75 e 100 mil, e o mesmo desenho a cada
// faixa de 100 mil (110, 130, 150, 175, 200, 210…), sem fim.

import 'dart:math' as math;

import '../util/fmt.dart';
import 'patrimonio.dart';
import 'planejar.dart' show diasEntre;

/// Degraus de cada faixa de R$ 100 mil.
const _degraus = [10000.0, 30000.0, 50000.0, 75000.0, 100000.0];

/// Valor do marco de índice [i] (0 → R$ 10 mil, 4 → R$ 100 mil, 5 → R$ 110 mil…).
double valorMarco(int i) => (i ~/ 5) * 100000.0 + _degraus[i % 5];

/// Índice do primeiro marco acima de [v] (quantos marcos [v] já passou).
int marcosAte(double v) {
  if (v < _degraus.first) return 0;
  final faixa = (v / 100000).floor();
  var i = faixa * 5;
  while (valorMarco(i) <= v + .005) {
    i++;
  }
  return i;
}

/// Cena de cada marco: cinco na faixa ímpar, cinco na par; R$ 1 milhão é especial.
enum CenaMarco { cofrinho, semente, foguete, alpinista, trofeu, portal, arvore, orbita, bandeira, doisTrofeus, diamante }

class Marco {
  final int i;
  const Marco(this.i);
  double get valor => valorMarco(i);
  int get faixa => i ~/ 5; // 0 = até 100 mil
  int get degrau => i % 5;
  int get nivel => faixa + 1;
  bool get milhao => (valor - 1000000).abs() < 1;
  bool get grande => degrau == 4; // 100, 200, 300 mil…

  CenaMarco get cena {
    if (milhao) return CenaMarco.diamante;
    return CenaMarco.values[(faixa.isEven ? 0 : 5) + degrau];
  }

  /// "R$ 100 mil", "R$ 1 milhão", "R$ 1,25 milhão".
  String get nome => nomeValorMarco(valor);
  String get curto => valor >= 1000000 ? nome.replaceFirst('R\$ ', '') : '${(valor / 1000).round()} mil';

  String get titulo {
    if (milhao) return 'Milionário!';
    if (faixa == 0) return const ['Primeiro cofrinho', 'A semente brotou', 'Decolagem', 'Reta final', 'Seis dígitos!'][degrau];
    if (faixa == 1) return const ['Nova fase', 'A árvore dá frutos', 'Em órbita', 'Cume à vista', 'Dobrou!'][degrau];
    if (grande) return '${curto[0].toUpperCase()}${curto.substring(1)} redondos!';
    return faixa.isEven
        ? const ['Cofrinho cheio', 'Brotou de novo', 'Nova decolagem', 'Reta final'][degrau]
        : const ['Outra fase', 'Mais frutos', 'De volta à órbita', 'Outro cume'][degrau];
  }

  String get frase {
    if (milhao) return 'Um milhão de reais. Poucos chegam aqui — você chegou.';
    switch (i) {
      case 0:
        return 'O primeiro passo é o mais difícil, e ele já ficou para trás.';
      case 1:
        return 'O que você plantou começou a crescer sozinho.';
      case 2:
        return 'Metade do caminho até os 100 mil. Seu dinheiro decolou.';
      case 3:
        return 'Falta só um pedaço para o topo. Não para agora!';
      case 4:
        return 'Seis dígitos. Você entrou para um clube bem seleto.';
      case 5:
        return 'Começa uma nova fase: agora os rendimentos também trabalham pesado.';
      case 6:
        return 'A árvore cresceu e já dá frutos todo mês.';
      case 7:
        return 'Seu patrimônio entrou em órbita e não para de girar.';
      case 8:
        return 'O cume está logo ali. A bandeira já tem lugar.';
      case 9:
        return 'O dobro do primeiro grande marco. Que trajetória!';
    }
    switch (cena) {
      case CenaMarco.cofrinho:
        return 'Mais um cofrinho cheio. Cada real contou.';
      case CenaMarco.semente:
        return 'Brotou de novo: o crescimento virou hábito.';
      case CenaMarco.foguete:
        return 'Mais uma decolagem. Ninguém segura.';
      case CenaMarco.alpinista:
        return 'Reta final desta faixa. O próximo topo está perto.';
      case CenaMarco.portal:
        return 'Outra fase começa. Você está em outro patamar.';
      case CenaMarco.arvore:
        return 'Mais frutos na árvore. Ela só cresce.';
      case CenaMarco.orbita:
        return 'De volta à órbita, numa altura maior.';
      case CenaMarco.bandeira:
        return 'Mais um cume conquistado.';
      default:
        return 'Mais 100 mil na conta. Isso é constância.';
    }
  }
}

String nomeValorMarco(double v) {
  if (v < 1000000) return 'R\$ ${(v / 1000).round()} mil';
  final m = v / 1000000;
  final txt = (m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '')).replaceAll('.', ',');
  return 'R\$ $txt ${m >= 2 ? 'milhões' : 'milhão'}';
}

/// Tudo o que as telas de marcos precisam, calculado da carteira.
class SituacaoMarcos {
  final double total;
  /// Maior valor que a carteira já teve (marco alcançado não se perde).
  final double maximo;
  /// Quantos marcos já foram alcançados.
  final int alcancados;
  /// Data (aaaa-mm-dd) em que cada marco foi alcançado.
  final Map<int, String> datas;
  /// Quanto a carteira cresce por mês (média dos últimos 6 meses); nulo se não der para saber ou não cresceu.
  final double? porMes;

  SituacaoMarcos(this.total, this.maximo, this.alcancados, this.datas, this.porMes);

  Marco get proximo => Marco(alcancados);
  Marco? get ultimo => alcancados == 0 ? null : Marco(alcancados - 1);
  double get falta => math.max(0, proximo.valor - total);
  double get progresso => (total / proximo.valor).clamp(0.0, 1.0);

  /// Meses até o próximo marco no ritmo atual.
  double? get mesesAte => porMes == null || falta <= 0 ? null : falta / porMes!;

  factory SituacaoMarcos.de(Carteira c) {
    final total = c.total;
    var maximo = total;
    final datas = <int, String>{};
    var i = 0;
    for (final d in c.dias) {
      if (d.total > maximo) maximo = d.total;
      while (valorMarco(i) <= d.total + .005) {
        datas[i] = d.data;
        i++;
      }
    }
    final alcancados = marcosAte(maximo);
    // ritmo: do valor de ~6 meses atrás até hoje (precisa de pelo menos 45 dias)
    double? porMes;
    if (c.dias.length >= 2) {
      final fim = c.dias.last;
      final alvo = addDias(fim.data, -183);
      var ini = c.dias.first;
      for (final d in c.dias) {
        if (d.data.compareTo(alvo) <= 0) ini = d;
      }
      final dias = diasEntre(ini.data, fim.data) - 1;
      if (dias >= 45) {
        final m = (fim.total - ini.total) / (dias / 30.44);
        if (m > 1) porMes = m;
      }
    }
    return SituacaoMarcos(total, maximo, alcancados, datas, porMes);
  }
}

/// "~6 meses · jun/2027", "menos de 1 mês", "~3 anos".
String quandoChega(double meses) {
  if (meses < 1) return 'em menos de 1 mês';
  final n = meses.ceil();
  final h = hojeIso();
  var y = int.parse(h.substring(0, 4)), m = int.parse(h.substring(5, 7)) + n;
  y += (m - 1) ~/ 12;
  m = (m - 1) % 12 + 1;
  final mes = '${mesesAbr[m - 1]}/$y';
  if (n < 24) return 'em ~$n ${n == 1 ? 'mês' : 'meses'} · $mes';
  return 'em ~${(n / 12).round()} anos · $mes';
}
