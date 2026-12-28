// Tela larga (computador/tablet deitado): menu lateral, conteúdo centralizado
// e telas que se abrem por cima ficam numa coluna confortável de ler.
import 'package:flutter/material.dart';

import '../dados/drive.dart';
import '../tema.dart';
import 'minimal.dart';
import 'segurar.dart';
import 'site.dart';
import 'vidro.dart';

const larguraMinimaLarga = 900.0;

bool telaLarga(BuildContext context) => MediaQuery.sizeOf(context).width >= larguraMinimaLarga;

/// Limita a largura do conteúdo e centraliza (só tem efeito em telas largas).
class Centralizar extends StatelessWidget {
  final double max;
  final Widget child;
  const Centralizar({super.key, this.max = 860, required this.child});
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: max), child: child),
      );
}

/// Para telas abertas por cima (Ajustes, Busca, Limites…): no computador elas
/// ficam numa coluna central, com o fundo do app dos lados.
class Estreito extends StatelessWidget {
  final Widget child;
  const Estreito({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    if (w < larguraMinimaLarga) return child;
    return ColoredBox(
      color: Colors.transparent,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: MediaQuery(data: MediaQuery.of(context).copyWith(size: Size(820, MediaQuery.sizeOf(context).height)), child: child),
        ),
      ),
    );
  }
}

/// Menu lateral do computador.
class MenuLateral extends StatelessWidget {
  final int aba;
  final ValueChanged<int> onAba;
  final VoidCallback onNovo, onAjustes;
  /// Segurou o Início (abre o bloco de notas).
  final ValueChanged<Offset> onSegurar;
  const MenuLateral({super.key, required this.aba, required this.onAba, required this.onNovo, required this.onAjustes, required this.onSegurar});

  @override
  Widget build(BuildContext context) {
    Widget item(int i, IconData ic, IconData icOn, String t, String atalho, {Widget Function(Widget)? envolver}) {
      final on = aba == i;
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: (envolver ?? (w) => w)(Vidro(
          tipo: on ? TipoVidro.poco : TipoVidro.botao,
          raio: 18,
          alfa: on ? 1 : 0,
          onTap: () => onAba(i),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Icon(on ? icOn : ic, size: 21, color: on ? S.accent : S.ink2),
            const SizedBox(width: 13),
            Expanded(child: Text(t, style: TextStyle(fontSize: 15, fontWeight: on ? FontWeight.w600 : FontWeight.w400, color: on ? S.ink : S.ink2))),
            Text(atalho, style: TextStyle(fontSize: 13, color: S.muted)),
          ]),
        )),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 4, 24),
      child: Vidro(
        largura: 244,
        esp: 5,
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const LogoApp(tam: 42),
            const SizedBox(width: 12),
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Diário da Carteira', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17, letterSpacing: -.3, color: S.ink)))),
          ]),
          const SizedBox(height: 24),
          BotaoPilula('Novo lançamento', icone: Ico.mais, altura: 52, onTap: onNovo),
          const SizedBox(height: 10),
          Center(child: Text('ou aperte N', style: TextStyle(color: S.muted, fontSize: 13))),
          const SizedBox(height: 20),
          item(0, Icons.home_outlined, Icons.home_rounded, 'Início', '1', envolver: (w) => SegurarPara(raio: 18, dica: 'abrir o bloco de notas', aoCompletar: onSegurar, child: w)),
          item(1, Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Extrato', '2'),
          item(2, Icons.event_note_outlined, Icons.event_note_rounded, 'Planejar', '3'),
          item(3, Icons.show_chart_rounded, Icons.show_chart_rounded, 'Investimentos', '4'),
          const Spacer(),
          const _StatusDrive(),
          const SizedBox(height: 8),
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onAjustes,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Icon(Icons.settings_outlined, size: 21, color: S.ink2),
                const SizedBox(width: 13),
                Text('Ajustes', style: TextStyle(fontSize: 15, color: S.ink2)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Situação da sincronização com o Drive, no pé do menu lateral.
class _StatusDrive extends StatelessWidget {
  const _StatusDrive();
  @override
  Widget build(BuildContext context) {
    final sd = syncDrive;
    if (sd == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: sd,
      builder: (context, _) {
        final (IconData ic, Color cor, String t, String sub) = switch (sd.estado) {
          EstadoDrive.desligado => (Icons.cloud_off_outlined, G.apagado, 'Drive desligado', 'ligar em Ajustes'),
          EstadoDrive.sincronizando => (Icons.cloud_sync_outlined, G.lavanda, 'Sincronizando…', ''),
          EstadoDrive.pendente => (Icons.cloud_upload_outlined, G.lavanda, 'Salvando no Drive…', ''),
          EstadoDrive.entrar => (Icons.cloud_off_outlined, G.alerta, 'Sincronizar', 'toque para entrar no Google'),
          EstadoDrive.erro => (Icons.cloud_off_outlined, G.neg, 'Drive com erro', 'toque para tentar de novo'),
          EstadoDrive.pronto => (Icons.cloud_done_outlined, G.pos, 'Drive em dia', sd.quando),
        };
        final clicavel = sd.estado == EstadoDrive.entrar || sd.estado == EstadoDrive.erro || sd.estado == EstadoDrive.pronto;
        return Vidro(
          tipo: TipoVidro.poco,
          raio: 18,
          cor: sd.estado == EstadoDrive.entrar ? G.alerta.withValues(alpha: .12) : null,
          onTap: clicavel ? () => sd.sincronizar(interativo: true) : null,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(children: [
            Icon(ic, size: 20, color: cor),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: G.apagado, fontSize: 13)),
              ]),
            ),
          ]),
        );
      },
    );
  }
}
