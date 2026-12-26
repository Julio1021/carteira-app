import 'package:carteira/dados/marcos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sequência dos marcos: 10, 30, 50, 75, 100 em cada faixa de 100 mil', () {
    expect([for (var i = 0; i < 12; i++) valorMarco(i) ~/ 1000], [10, 30, 50, 75, 100, 110, 130, 150, 175, 200, 210, 230]);
    expect(valorMarco(49), 1000000);
  });

  test('quantos marcos um valor já passou', () {
    expect(marcosAte(0), 0);
    expect(marcosAte(9999.99), 0);
    expect(marcosAte(10000), 1);
    expect(marcosAte(74999), 3);
    expect(marcosAte(100000), 5);
    expect(marcosAte(109000), 5);
    expect(marcosAte(176000), 9);
    expect(marcosAte(1000000), 50);
  });

  test('nomes e cenas', () {
    expect(const Marco(4).nome, 'R\$ 100 mil');
    expect(const Marco(49).nome, 'R\$ 1 milhão');
    expect(nomeValorMarco(1250000), 'R\$ 1,25 milhão');
    expect(nomeValorMarco(2000000), 'R\$ 2 milhões');
    expect(const Marco(49).cena, CenaMarco.diamante);
    expect(const Marco(0).cena, CenaMarco.cofrinho);
    expect(const Marco(9).cena, CenaMarco.doisTrofeus);
    expect(const Marco(10).cena, CenaMarco.cofrinho); // volta na faixa seguinte
    expect(const Marco(14).titulo, '300 mil redondos!');
  });
}
