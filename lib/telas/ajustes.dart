import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/drive.dart';
import '../tema.dart';
import '../tela_cheia.dart';
import 'abertura.dart';
import '../widgets/movimento.dart';
import '../widgets/comum.dart';
import '../widgets/site.dart';
import '../widgets/minimal.dart';
import '../widgets/formulario.dart';
import 'importar.dart';
import 'inicio_nuvem.dart';

class TelaAjustes extends StatefulWidget {
  const TelaAjustes({super.key});
  @override
  State<TelaAjustes> createState() => _TelaAjustesState();
}

class _TelaAjustesState extends State<TelaAjustes> {
  bool ocupado = false;

  Future<void> _importar() async {
    final repo = RepoScope.ler(context);
    setState(() => ocupado = true);
    try {
      final f = await FilePicker.pickFile(type: FileType.any);
      if (f == null) return;
      final bytes = await f.readAsBytes();
      final res = await repo.importar(utf8.decode(bytes, allowMalformed: true));
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Backup importado'),
          content: Text(
            '${res.novos} registro(s) novo(s), ${res.atualizados} atualizado(s) e ${res.iguais} que já estavam iguais.'
            '${res.ignorados > 0 ? '\n${res.ignorados} item(ns) não reconhecido(s) foram ignorados.' : ''}',
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Ok'))],
        ),
      );
    } on FormatException catch (e) {
      if (mounted) avisar(context, e.message);
    } catch (e) {
      if (mounted) avisar(context, 'Não consegui ler esse arquivo.');
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> _exportar() async {
    final repo = RepoScope.ler(context);
    final bytes = Uint8List.fromList(utf8.encode(repo.exportar()));
    try {
      final caminho = await FilePicker.saveFile(
        dialogTitle: 'Salvar backup',
        fileName: repo.nomeBackup(),
        type: FileType.custom,
        allowedExtensions: const ['json'],
        bytes: bytes,
      );
      if (!mounted) return;
      if (caminho != null || kIsWeb) avisar(context, 'Backup salvo: ${repo.totalRegistros} registros.');
    } catch (_) {
      if (mounted) avisar(context, 'Não consegui salvar o backup neste aparelho.');
    }
  }

  Future<void> _apagarTudo() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Apagar todos os dados?'),
        content: const Text('Tudo o que está neste aparelho será apagado. Exporte um backup antes, se quiser guardar.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: G.neg, foregroundColor: Colors.white), onPressed: () => Navigator.pop(c, true), child: const Text('Apagar tudo')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await RepoScope.ler(context).limparTudo();
    if (mounted) avisar(context, 'Dados apagados.');
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    Widget item(IconData i, String t, String s, VoidCallback? f, {Color? cor}) => ListTile(
          onTap: ocupado ? null : f,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: G.v(0x14), borderRadius: BorderRadius.circular(13)),
            child: Icon(i, color: cor ?? G.texto),
          ),
          title: Text(t, style: TextStyle(fontWeight: FontWeight.w600, color: cor)),
          subtitle: Text(s, style: TextStyle(color: G.apagado, fontSize: 12.5)),
          trailing: Icon(Icons.chevron_right_rounded, color: G.apagado),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 40), children: [
        if (ocupado) const LinearProgressIndicator(minHeight: 2),
        Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 8), child: Text('Aparência', style: TextStyle(color: G.apagado, fontWeight: FontWeight.w600))),
        const _Nome(),
        const SizedBox(height: 14),
        const _Aparencia(),
        const SizedBox(height: 12),
        const _AberturaAjuste(),
        if (!kIsWeb) ...[const SizedBox(height: 12), const _TelaCheiaAjuste()],
        const SizedBox(height: 18),
        Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text('Sincronização', style: TextStyle(color: G.apagado, fontWeight: FontWeight.w600))),
        const _CartaoDrive(),
        const SizedBox(height: 18),
        Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text('Seus dados', style: TextStyle(color: G.apagado, fontWeight: FontWeight.w600))),
        CaixaLista([
          item(Icons.file_upload_outlined, 'Importar backup', 'Traga o arquivo .json exportado do app antigo ou deste app', _importar),
          item(Icons.file_download_outlined, 'Exportar backup', 'Salva uma cópia de tudo (${repo.totalRegistros} registros)', _exportar),
        ]),
        const SizedBox(height: 18),
        Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text('Importar do banco', style: TextStyle(color: G.apagado, fontWeight: FontWeight.w600))),
        CaixaLista([
          item(Icons.account_balance_outlined, 'Extrato da conta (OFX)', 'Gastos e entradas do Inter, Nubank, Mercado Pago…', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaImportarExtrato()))),
          item(Icons.picture_as_pdf_outlined, 'Investimentos do Inter (PDF)', 'Extrato de movimentações: aplicações e resgates', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaImportarInter()))),
        ]),
        const SizedBox(height: 18),
        Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text('Em breve', style: TextStyle(color: G.apagado, fontWeight: FontWeight.w600))),
        CaixaLista([
          item(Icons.cloud_sync_outlined, 'Sincronizar com o Google Drive', 'O mesmo arquivo do site, para celular e PC ficarem iguais', null),
        ]),
        const SizedBox(height: 18),
        CaixaLista([
          item(Icons.delete_forever_outlined, 'Apagar dados deste aparelho', 'Não mexe no Drive nem em backups salvos', _apagarTudo, cor: G.neg),
        ]),
        const SizedBox(height: 24),
        Center(child: Text('Diário da Carteira · versão 0.1', style: TextStyle(color: G.apagado, fontSize: 12.5))),
      ]),
    );
  }
}


class _Aparencia extends StatelessWidget {
  const _Aparencia();
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: aparencia,
      builder: (context, modo, _) {
        final claro = modo == 'minimal-claro';
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SegmentoMinimal<String>(
            opcoes: const [('minimal', 'Escuro'), ('minimal-claro', 'Claro')],
            valor: claro ? 'minimal-claro' : 'minimal',
            onMudar: (v) => definirAparencia(v),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
            child: Text(claro ? 'Claro: fundo cinza bem clarinho e cartões brancos.' : 'Escuro: quase preto, cartões grafite e detalhes em verde-limão.', style: TextStyle(color: G.apagado, fontSize: 14)),
          ),
        ]);
      },
    );
  }
}

class _Diagonal extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width, 0)
    ..lineTo(0, s.height)
    ..close();
  @override
  bool shouldReclip(_Diagonal o) => false;
}

class _AberturaAjuste extends StatelessWidget {
  const _AberturaAjuste();
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([aberturaLigada, aberturaValor]),
      builder: (context, _) => Container(
        decoration: BoxDecoration(color: S.c('card'), borderRadius: BorderRadius.circular(18), border: Border.all(color: S.bordaCartao), boxShadow: S.escuro ? null : S.sombraCartao),
        clipBehavior: Clip.antiAlias,
        child: Material(type: MaterialType.transparency, child: Column(children: [
          SwitchListTile(
            value: aberturaLigada.value,
            onChanged: (v) => definirAbertura(ligada: v),
            title: const Text('Animação de abertura', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('A carteira, as moedas e o gráfico do seu patrimônio ao abrir o app. Toque na tela para pular.', style: TextStyle(color: G.apagado, fontSize: 12.5)),
          ),
          if (aberturaLigada.value)
            SwitchListTile(
              value: aberturaValor.value,
              onChanged: (v) => definirAbertura(valor: v),
              title: const Text('Mostrar o valor do patrimônio', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('Desligado, ninguém vê seu saldo quando você abre o app em público.', style: TextStyle(color: G.apagado, fontSize: 12.5)),
            ),
        ])),
      ),
    );
  }
}


class _CartaoDrive extends StatelessWidget {
  const _CartaoDrive();
  @override
  Widget build(BuildContext context) {
    final sd = syncDrive;
    if (sd == null) {
      return Cartao(child: Text('A sincronização com o Google Drive fica disponível no app instalado.', style: TextStyle(color: G.apagado)));
    }
    return ListenableBuilder(
      listenable: sd,
      builder: (context, _) {
        final esc = sd.escolha;
        final (cor, icone, status) = switch (sd.estado) {
          EstadoDrive.desligado => (G.apagado, Icons.cloud_off_rounded, 'Desligada'),
          EstadoDrive.sincronizando => (G.lavanda, Icons.sync_rounded, 'Sincronizando…'),
          EstadoDrive.pendente => (G.lavanda, Icons.cloud_upload_outlined, 'Salvando no Drive…'),
          EstadoDrive.entrar => (G.alerta, Icons.login_rounded, 'Precisa entrar de novo com o Google'),
          EstadoDrive.erro => (G.neg, Icons.cloud_off_rounded, sd.erro.isEmpty ? 'Erro ao sincronizar' : sd.erro),
          EstadoDrive.pronto => (G.pos, Icons.cloud_done_rounded, 'Sincronizado ${sd.quando}'),
        };
        Future<void> rodar(Future<String?> Function() f) async {
          final m = await f();
          if (context.mounted && m != null) avisar(context, m);
          if (context.mounted && m == null && sd.escolha == null && sd.ligado) avisar(context, 'Pronto: sincronizado com o seu Drive.');
        }

        return Cartao(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: cor.withValues(alpha: .14), borderRadius: BorderRadius.circular(13)),
                child: sd.estado == EstadoDrive.sincronizando
                    ? Padding(padding: const EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2.4, color: cor))
                    : Icon(icone, color: cor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Google Drive', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                  Text(status, style: TextStyle(color: cor, fontSize: 12.5, fontWeight: FontWeight.w600)),
                  if (sd.email != null && sd.ligado) Text(sd.email!, style: TextStyle(color: G.apagado, fontSize: 12.5)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            Text(
              'Guarda tudo numa pasta oculta do seu próprio Drive e mantém celular, computador e site iguais. Ninguém além de você tem acesso.',
              style: TextStyle(color: G.texto2, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            if (esc != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: G.lavandaFundo, borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('O Drive já tem ${esc.noDrive} registros e ${kIsWeb ? 'este navegador' : 'este celular'} tem ${esc.noCelular}. O que fazer?', style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  FilledButton(onPressed: () => rodar(() => sd.sincronizar(primeira: true, modo: 'juntar')), child: const Text('Juntar os dois (recomendado)')),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: () => rodar(() => sd.sincronizar(primeira: true, modo: 'drive')), child: const Text('Usar só o que está no Drive')),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: () => rodar(() => sd.sincronizar(primeira: true, modo: 'aparelho')), child: Text(kIsWeb ? 'Usar só o deste navegador' : 'Usar só o deste celular')),
                ]),
              ),
            ] else if (!sd.ligado)
              FilledButton.icon(onPressed: () => rodar(sd.conectar), icon: const Icon(Icons.cloud_sync_rounded), label: const Text('Conectar ao Google Drive'))
            else
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: sd.estado == EstadoDrive.sincronizando ? null : () => rodar(() => sd.sincronizar(interativo: true)),
                    icon: const Icon(Icons.sync_rounded),
                    label: const Text('Sincronizar agora'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () async {
                    if (await confirmar(context, 'Desligar a sincronização?', 'Os dados continuam aqui e no Drive; só param de se atualizar.', sim: 'Desligar', perigo: false)) {
                      await sd.desconectar();
                    }
                  },
                  child: const Text('Desligar'),
                ),
              ]),
          ]),
        );
      },
    );
  }
}

/// Tela cheia: liga/desliga e escolhe como as barras do Android se comportam.
class _TelaCheiaAjuste extends StatelessWidget {
  const _TelaCheiaAjuste();
  @override
  Widget build(BuildContext context) {
    const opcoes = <(String, IconData, String, String)>[
      ('tudo', Icons.fullscreen_rounded, 'Esconder tudo', 'Some a barra de cima e os botões de baixo. Deslize da borda para vê-los por alguns segundos.'),
      ('topo', Icons.vertical_align_top_rounded, 'Esconder só a barra de cima', 'Somem a hora, a bateria e as notificações; os botões de baixo continuam.'),
      ('transparente', Icons.layers_outlined, 'Barras transparentes', 'A hora e a bateria continuam visíveis, mas o app passa por trás, sem faixa preta.'),
    ];
    return AnimatedBuilder(
      animation: Listenable.merge([telaCheia, telaCheiaTipo]),
      builder: (context, _) => Container(
        decoration: BoxDecoration(color: S.c('card'), borderRadius: BorderRadius.circular(18), border: Border.all(color: S.bordaCartao), boxShadow: S.escuro ? null : S.sombraCartao),
        clipBehavior: Clip.antiAlias,
        child: Material(type: MaterialType.transparency, child: Column(children: [
          SwitchListTile(
            value: telaCheia.value,
            onChanged: (v) => definirTelaCheia(ligada: v),
            title: const Text('Tela cheia', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('O app ocupa mais da tela do celular. Escolha abaixo como.', style: TextStyle(color: G.apagado, fontSize: 12.5)),
          ),
          if (telaCheia.value)
            for (final (id, icone, nome, sub) in opcoes)
              InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  definirTelaCheia(tipo: id);
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 14, 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icone, size: 20, color: telaCheiaTipo.value == id ? G.lavanda : G.texto2)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(nome, style: TextStyle(fontWeight: FontWeight.w600, color: telaCheiaTipo.value == id ? G.lavanda : G.texto)),
                        Text(sub, style: TextStyle(color: G.apagado, fontSize: 12.5, height: 1.3)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Icon(telaCheiaTipo.value == id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 20, color: telaCheiaTipo.value == id ? G.lavanda : G.apagado),
                  ]),
                ),
              ),
        ])),
      ),
    );
  }
}

/// Nome para a saudação do Início.
class _Nome extends StatefulWidget {
  const _Nome();
  @override
  State<_Nome> createState() => _NomeState();
}

class _NomeState extends State<_Nome> {
  late final c = TextEditingController(text: nomeUsuario.value);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: c,
        textCapitalization: TextCapitalization.words,
        onChanged: definirNome,
        decoration: const InputDecoration(labelText: 'Seu nome', hintText: 'Para a saudação do Início', prefixIcon: Icon(Icons.person_outline_rounded)),
      );
}
