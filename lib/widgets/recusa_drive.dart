import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/drive_recusa.dart';
import '../tema.dart';
import 'comum.dart';
import 'minimal.dart';
import 'site.dart';

const _icoAbrir = '<path d="M14 4h6v6M20 4l-9 9"/><path d="M18 14v4a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4"/>';

/// O Google não deixou conectar: o que houve, o que fazer e a resposta dele.
class PainelRecusa extends StatelessWidget {
  final RecusaDrive recusa;
  const PainelRecusa(this.recusa, {super.key});

  Future<void> _copiar(BuildContext context, String texto, String aviso) async {
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: texto));
    if (context.mounted) avisar(context, aviso);
  }

  Future<void> _abrir(BuildContext context, String link) async {
    final ok = await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) avisar(context, 'Não consegui abrir o navegador.');
  }

  @override
  Widget build(BuildContext context) {
    final m = recusa.motivo;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 6),
      decoration: S.poco(raio: 24, cor: G.alerta.withValues(alpha: .09)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(m.titulo, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, height: 1.35)),
        const SizedBox(height: 4),
        Text([m.oQueFazer, if (recusa.versaoServicos != null) 'Versão neste celular: ${recusa.versaoServicos}.'].join(' '), style: TextStyle(color: G.texto2, fontSize: 14.5, height: 1.45)),
        if (m.codigos) ...[
          const SizedBox(height: 8),
          _Codigo('Nome do pacote', recusa.pacote, onCopiar: () => _copiar(context, recusa.pacote, 'Nome do pacote copiado.')),
          Divider(height: 1, thickness: 1, color: G.texto.withValues(alpha: .08)),
          _Codigo('SHA-1', recusa.sha1, onCopiar: () => _copiar(context, recusa.sha1, 'SHA-1 copiado.')),
        ],
        if (m.link.isNotEmpty) ...[
          SizedBox(height: m.codigos ? 8 : 16),
          BotaoPilula(m.botao, primario: false, altura: 50, icone: _icoAbrir, onTap: () => _abrir(context, m.link)),
        ],
        const SizedBox(height: 16),
        Text('Resposta do Google', style: TextStyle(color: G.apagado, fontSize: 13.5, height: 1.35)),
        const SizedBox(height: 1),
        Text(_quebravel(recusa.resposta), style: TextStyle(color: G.texto2, fontSize: 14, height: 1.4)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12), minimumSize: const Size(0, 48)),
            onPressed: () => _copiar(context, recusa.detalhes, 'Detalhes copiados.'),
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copiar detalhes'),
          ),
        ),
      ]),
    );
  }
}

/// Deixa a linha quebrar depois dos sinais, em vez de no meio de uma palavra
/// (só na tela; o que é copiado vai sem mexer).
String _quebravel(String t) => t.replaceAllMapped(RegExp('[:=_.]'), (m) => '${m[0]}\u200B');

/// Um código para levar ao Google Cloud: tocar em qualquer ponto copia.
class _Codigo extends StatelessWidget {
  final String nome, valor;
  final VoidCallback onCopiar;
  const _Codigo(this.nome, this.valor, {required this.onCopiar});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Copiar $nome: $valor',
        excludeSemantics: true,
        child: InkWell(
          onTap: onCopiar,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(nome, style: TextStyle(color: G.apagado, fontSize: 13.5, height: 1.35))),
                Icon(Icons.copy_rounded, size: 19, color: G.lavanda),
              ]),
              const SizedBox(height: 2),
              Text(_quebravel(valor), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, height: 1.45, fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
        ),
      );
}
