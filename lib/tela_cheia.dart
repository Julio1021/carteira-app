// Tela cheia no celular: esconder a barra de cima, as duas, ou deixá-las
// transparentes. A escolha fica em Ajustes.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tema.dart';

/// Ligada ou não.
final telaCheia = ValueNotifier<bool>(false);

/// 'topo' (esconde só a barra de cima), 'tudo' (esconde as duas) ou
/// 'transparente' (as barras ficam, mas o app passa por trás).
final telaCheiaTipo = ValueNotifier<String>('tudo');

Future<void> carregarTelaCheia() async {
  try {
    final sp = await SharedPreferences.getInstance();
    telaCheia.value = sp.getBool('telaCheia') ?? false;
    telaCheiaTipo.value = sp.getString('telaCheiaTipo') ?? 'tudo';
  } catch (_) {}
}

Future<void> definirTelaCheia({bool? ligada, String? tipo}) async {
  if (ligada != null) telaCheia.value = ligada;
  if (tipo != null) telaCheiaTipo.value = tipo;
  aplicarBarras();
  try {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('telaCheia', telaCheia.value);
    await sp.setString('telaCheiaTipo', telaCheiaTipo.value);
  } catch (_) {}
}

String get _modo => telaCheia.value ? telaCheiaTipo.value : 'nao';

/// Cor das faixas do relógio e dos gestos no tema de agora. Fica em volta do app inteiro:
/// uma tela com faixas próprias (o visualizador de documentos) devolve estas ao sair.
SystemUiOverlayStyle estiloBarras({Brightness? marca}) {
  final icones = G.claro ? Brightness.dark : Brightness.light;
  final transparente = _modo == 'transparente';
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icones,
    statusBarBrightness: marca, // só existe no iPhone: ver aplicarBarras
    systemNavigationBarColor: transparente ? Colors.transparent : G.fundo,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: icones,
    systemNavigationBarContrastEnforced: !transparente,
  );
}

bool _alterna = false;

/// Aplica as cores das barras do sistema e o modo de tela cheia escolhido. O Flutter não
/// reenvia um estilo igual ao último; quando o Android volta sozinho às cores dele (faixa
/// cinza em cima, preta embaixo), repetir o pedido tem de valer. Por isso a marca muda a
/// cada vez: no Android ela não tem efeito, só deixa o pedido diferente do anterior.
void aplicarBarras() {
  _alterna = !_alterna;
  SystemChrome.setSystemUIOverlayStyle(estiloBarras(marca: _alterna ? Brightness.light : Brightness.dark));
  if (kIsWeb) return;
  switch (_modo) {
    case 'topo':
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: const [SystemUiOverlay.bottom]);
    case 'tudo':
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    case 'transparente':
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    default:
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
  }
}
