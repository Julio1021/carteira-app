// Investimentos abertos como tela própria (atalhos do Início e da busca).

import 'package:flutter/material.dart';

import '../widgets/pecas.dart';
import '../widgets/vidro.dart';
import 'patrimonio.dart';

/// Investimentos como tela própria.
class TelaPatrimonioPagina extends StatelessWidget {
  final int sub;
  const TelaPatrimonioPagina({super.key, this.sub = 0});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const BarraTopo(titulo: 'Investimentos', acoes: [MenuInvest(tam: 44)]),
        body: ComNevoa(child: TelaPatrimonio(subInicial: sub)),
      );
}

