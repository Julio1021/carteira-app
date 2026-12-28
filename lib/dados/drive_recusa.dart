// Quando o Google não deixa conectar: lê a resposta dele (em inglês e cheia de
// códigos) e diz, em português, o que aconteceu e o que fazer.
import 'package:flutter/services.dart';

/// Os dois códigos que o cadastro deste app no Google Cloud precisa ter. O
/// Android confirma os do app instalado (ver [Aparelho]); estes são a reserva.
const pacoteApp = 'br.julio1021.carteira';
const sha1App = '9B:AA:79:D2:B9:BF:44:1B:53:7F:C9:E2:C1:5C:E4:B6:D3:3B:EB:04';

const _projeto = 'diario-da-carteira';

enum MotivoRecusa {
  cadastro('O Google não reconheceu o app', 'O cadastro no Google Cloud precisa ter exatamente estes dois códigos. Depois de corrigir, espere uns minutos e tente de novo.',
      botao: 'Abrir o cadastro', link: 'https://console.cloud.google.com/auth/clients?project=$_projeto', codigos: true),
  conta('O Google não confirmou a conta', 'Veja se a conta escolhida está funcionando no celular. Se estiver, confira se o cadastro no Google Cloud tem estes dois códigos.',
      botao: 'Abrir o cadastro', link: 'https://console.cloud.google.com/auth/clients?project=$_projeto', codigos: true),
  fechada('A tela do Google fechou antes do fim', 'Se ela dizia “Acesso bloqueado”, a conta escolhida não está liberada: coloque o e-mail dela em Usuários de teste.',
      botao: 'Abrir os usuários de teste', link: 'https://console.cloud.google.com/auth/audience?project=$_projeto'),
  permissao('Faltou permitir o acesso ao Drive', 'Conecte de novo e, na tela do Google, deixe marcada a permissão do Google Drive. O app só enxerga a própria pasta.'),
  api('O acesso ao Drive está desligado no projeto', 'Ligue a Google Drive API no Google Cloud, espere uns minutos e tente de novo.',
      botao: 'Abrir a Google Drive API', link: 'https://console.cloud.google.com/apis/library/drive.googleapis.com?project=$_projeto'),
  internet('Sem conexão com o Google', 'Confira a internet do celular e tente de novo.'),
  servicos('O Google Play Services está desatualizado', 'É ele que faz o login no Android. Atualize na Play Store e tente de novo.',
      botao: 'Abrir na Play Store', link: 'https://play.google.com/store/apps/details?id=com.google.android.gms'),
  indisponivel('Os serviços do Google não responderam', 'O login depende do Google Play Services e da Play Store. Veja se os dois estão instalados e ativados neste celular e tente de novo.',
      botao: 'Abrir na Play Store', link: 'https://play.google.com/store/apps/details?id=com.google.android.gms'),
  outro('O Google recusou o login', 'A resposta dele está abaixo. Copie os detalhes para pedir ajuda.');

  final String titulo, oQueFazer, botao, link;

  /// Mostra o nome do pacote e o SHA-1, prontos para copiar.
  final bool codigos;
  const MotivoRecusa(this.titulo, this.oQueFazer, {this.botao = '', this.link = '', this.codigos = false});
}

/// O que o Google respondeu em uma etapa do login.
class RespostaGoogle {
  final String etapa, codigo, texto;
  const RespostaGoogle(this.etapa, this.codigo, [this.texto = '']);

  /// Sem os prefixos do plugin, que não dizem nada a quem lê.
  String get limpa => texto.replaceFirst(RegExp(r'^(Authorization failed|SDK reported an exception|No credential available):\s*'), '').trim();

  /// "8: Unknown error [status=…]" → 8; "[16] Account reauth failed." → 16.
  int? get numero => int.tryParse(RegExp(r'^\[?(\d{1,5})(?:\]|:)').firstMatch(limpa)?.group(1) ?? '');

  /// Só o número, sem explicação: a tela fechou sem o Google dizer por quê.
  bool get vazia => limpa.isEmpty || RegExp(r'^\d{1,5}:?\s*$').hasMatch(limpa);

  @override
  String toString() => '$etapa: $codigo${texto.trim().isEmpty ? '' : ' · ${texto.trim()}'}';
}

/// A pessoa desistiu na lista de contas (não é recusa do Google).
bool foiDesistencia(RespostaGoogle r) => r.limpa.toLowerCase().contains('cancelled by user') || r.limpa.toLowerCase().contains('canceled by user');

MotivoRecusa? _motivo(RespostaGoogle r) {
  final t = r.limpa.toLowerCase(), n = r.numero;
  bool tem(List<String> ps) => ps.any(t.contains);
  // o Play Services antigo também responde "10", mas com este texto (visto num Android 12 de fábrica)
  if (tem(const ['not whitelisted', 'service_version_update']) || n == 2) return MotivoRecusa.servicos;
  // o app não achou o Play Services ou a Play Store (visto no Duoqin: SERVICE_INVALID com tudo em dia)
  if (tem(const ['no provider dependencies', 'not available on this device', 'statuscode=service_', 'credential manager not supported']) || (n != null && const {1, 3, 9, 17, 19, 20}.contains(n))) {
    return MotivoRecusa.indisponivel;
  }
  if (tem(const ['unregistered_on_api_console', 'developer console', 'developer_error', 'not registered to use oauth']) || n == 10 || n == 28444) return MotivoRecusa.cadastro;
  if (tem(const ['accessnotconfigured', 'service_disabled', 'has not been used in project'])) return MotivoRecusa.api;
  if (tem(const ['insufficientpermissions', 'insufficient permission', 'insufficient authentication', 'scope_insufficient'])) return MotivoRecusa.permissao;
  if (tem(const ['network', 'timeout', 'timed out', 'unable to resolve host']) || n == 7 || n == 15) return MotivoRecusa.internet;
  if (t.contains('reauth')) return MotivoRecusa.conta;
  if (tem(const ['access_denied', 'access denied'])) return MotivoRecusa.fechada;
  return null;
}

/// Escolhe o motivo pela última etapa, que é a que decide; as de antes só ajudam
/// quando ela não explica. [fora]: tempo com a tela do Google por cima do app
/// (curto demais = ninguém fechou nada).
MotivoRecusa lerRecusa(List<RespostaGoogle> rs, {Duration fora = Duration.zero}) {
  if (rs.isEmpty) return MotivoRecusa.outro;
  final antes = [for (final r in rs.reversed.skip(1)) _motivo(r)].nonNulls;
  final m = _motivo(rs.last) ?? antes.where((m) => m != MotivoRecusa.indisponivel).firstOrNull;
  if (m != null) return m;
  final u = rs.last;
  if ((u.vazia || u.codigo == 'canceled' || u.numero == 16) && fora >= const Duration(milliseconds: 1500)) return MotivoRecusa.fechada;
  return antes.firstOrNull ?? MotivoRecusa.outro;
}

/// Uma tentativa que não deu certo, pronta para mostrar em Ajustes.
class RecusaDrive {
  final MotivoRecusa motivo;
  final List<RespostaGoogle> respostas;
  final Duration fora;
  final Map<String, String> aparelho;
  final DateTime quando;
  RecusaDrive(this.respostas, {this.fora = Duration.zero, this.aparelho = const {}, DateTime? quando, MotivoRecusa? motivo})
      : motivo = motivo ?? lerRecusa(respostas, fora: fora),
        quando = quando ?? DateTime.now();

  String get pacote => aparelho['pacote'] ?? pacoteApp;
  String get sha1 => aparelho['sha1'] ?? sha1App;

  /// A resposta que levou ao motivo, do jeito que o Google mandou.
  String get resposta {
    final r = respostas.where((r) => _motivo(r) == motivo).lastOrNull ?? respostas.lastOrNull;
    if (r == null) return 'Não respondeu.';
    return r.vazia ? 'Nenhuma explicação (${r.numero == null ? r.codigo : 'código ${r.numero}'}).' : r.limpa;
  }

  /// Versão do Play Services instalada, quando o problema é ela.
  String? get versaoServicos => motivo == MotivoRecusa.servicos ? aparelho['servicos']?.split(' ').first : null;

  /// Texto completo para copiar e mandar a quem for ajudar.
  String get detalhes {
    String d2(int n) => '$n'.padLeft(2, '0');
    final a = aparelho;
    return [
      'Diário da Carteira ${a['versao'] ?? ''}'.trim(),
      'Google Drive não conectou em ${d2(quando.day)}/${d2(quando.month)}/${quando.year}, ${d2(quando.hour)}:${d2(quando.minute)}',
      for (final r in respostas) '- $r',
      'Tela do Google aberta por ${(fora.inMilliseconds / 1000).toStringAsFixed(1).replaceAll('.', ',')} s',
      'Pacote: $pacote',
      'SHA-1: $sha1',
      if (a['android'] != null) 'Android ${a['android']} · ${a['aparelho'] ?? ''}',
      if (a['android'] != null) 'Google Play Services ${a['servicos'] ?? 'não encontrado'}',
      if (a['android'] != null) 'Play Store ${a['loja'] ?? 'não encontrada'}',
      if (a['webview'] != null) 'WebView ${a['webview']}',
    ].join('\n');
  }
}

/// O que o Android conta do app instalado e do celular (assinatura, versões).
class Aparelho {
  static const _canal = MethodChannel('carteira/aparelho');
  static Future<Map<String, String>> dados() async {
    try {
      final r = await _canal.invokeMapMethod<String, String>('dados').timeout(const Duration(seconds: 3));
      return r ?? const {};
    } catch (_) {
      return const {}; // navegador ou versão sem essa parte: ficam os códigos de reserva
    }
  }
}
