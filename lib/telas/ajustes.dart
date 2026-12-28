import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/drive.dart';
import '../tema.dart';
import '../tela_cheia.dart';
import 'abertura.dart';
import '../widgets/comum.dart';
import '../widgets/site.dart';
import '../widgets/minimal.dart';
import '../widgets/formulario.dart';
import 'importar.dart';
import 'inicio_nuvem.dart';
import '../widgets/pecas.dart';
import '../widgets/recusa_drive.dart';
import '../widgets/vidro.dart';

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
        builder: (c) => JanelaVidro(
          title: const Text('Backup importado'),
          content: Text(
            '${res.novos} registro(s) novo(s), ${res.atualizados} atualizado(s) e ${res.iguais} que já estavam iguais.'
            '${res.ignorados > 0 ? '\n${res.ignorados} item(ns) não reconhecido(s) foram ignorados.' : ''}',
          ),
          actions: [FilledButton(clipBehavior: Clip.none, onPressed: () => Navigator.pop(c), child: const Text('Ok'))],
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
      builder: (c) => JanelaVidro(
        title: const Text('Apagar todos os dados?'),
        content: const Text('Tudo o que está neste aparelho será apagado. Exporte um backup antes, se quiser guardar.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(clipBehavior: Clip.none, style: botaoCor(G.neg), onPressed: () => Navigator.pop(c, true), child: const Text('Apagar tudo')),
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
    Widget item(IconData i, String t, String s, VoidCallback? f, {Color? cor}) => InkWell(
          onTap: ocupado ? null : f,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
            child: Row(children: [
              IconePoco(null, iconData: i, cor: cor),
              const SizedBox(width: 15),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: cor ?? S.ink, height: 1.3)),
                  const SizedBox(height: 1),
                  Text(s, style: TextStyle(color: S.muted, fontSize: 14, height: 1.35)),
                ]),
              ),
              const SizedBox(width: 8),
              IconeSite(Ico.dir, tam: 17, cor: S.muted),
            ]),
          ),
        );
    return Scaffold(
      appBar: const BarraTopo(titulo: 'Ajustes'),
      body: ComNevoa(child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 44), children: [
        if (ocupado) const Padding(padding: EdgeInsets.only(bottom: 10), child: LinearProgressIndicator(minHeight: 3)),
        const RotuloSecao('Você'),
        const _Nome(),
        const SizedBox(height: 24),
        const RotuloSecao('Aparência'),
        const _Aparencia(),
        const SizedBox(height: 16),
        const _AberturaAjuste(),
        if (!kIsWeb) ...[const SizedBox(height: 16), const _TelaCheiaAjuste()],
        const SizedBox(height: 24),
        const RotuloSecao('Sincronização'),
        const _CartaoDrive(),
        const SizedBox(height: 24),
        const RotuloSecao('Seus dados'),
        CaixaLista([
          item(Icons.file_upload_outlined, 'Importar backup', 'Traga o arquivo .json exportado do app antigo ou deste app', _importar),
          item(Icons.file_download_outlined, 'Exportar backup', 'Cópia de tudo (${repo.totalRegistros} registros)', _exportar),
        ]),
        const SizedBox(height: 24),
        const RotuloSecao('Importar do banco'),
        CaixaLista([
          item(Icons.account_balance_outlined, 'Extrato da conta (OFX)', 'Gastos e entradas do Inter, Nubank, Mercado Pago…', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaImportarExtrato()))),
          item(Icons.picture_as_pdf_outlined, 'Investimentos do Inter (PDF)', 'Extrato de movimentações: aplicações e resgates', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaImportarInter()))),
        ]),
        const SizedBox(height: 24),
        CaixaLista([
          item(Icons.delete_forever_outlined, 'Apagar dados deste aparelho', 'Não mexe no Drive nem em backups salvos', _apagarTudo, cor: G.neg),
        ]),
        const SizedBox(height: 24),
        Center(child: Text('Diário da Carteira · versão 0.1', style: TextStyle(color: G.apagado, fontSize: 13.5))),
      ])),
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
            child: Text(claro ? 'Vidro branco sobre fundo clarinho.' : 'Vidro escuro com a borda verde.', style: TextStyle(color: G.apagado, fontSize: 15)),
          ),
        ]);
      },
    );
  }
}

/// Placa com várias chaves, uma embaixo da outra.
Widget _placaChaves(List<Widget> linhas) => Vidro(
      raio: 26,
      recortar: true,
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(children: [
        for (final (k, l) in linhas.indexed) ...[if (k > 0) const Sulco(antes: 16, depois: 16), l],
      ]),
    );

class _AberturaAjuste extends StatelessWidget {
  const _AberturaAjuste();
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([aberturaLigada, aberturaValor, luzAcompanha]),
      builder: (context, _) => _placaChaves([
        if (!kIsWeb)
          LinhaChave(
            value: luzAcompanha.value,
            onChanged: LuzMovel.definir,
            title: const Text('Luz acompanha o celular'),
            subtitle: const Text('O brilho e a sombra do vidro se mexem quando você inclina o aparelho.'),
          ),
        LinhaChave(
          value: aberturaLigada.value,
          onChanged: (v) => definirAbertura(ligada: v),
          title: const Text('Animação de abertura'),
          subtitle: const Text('A carteira, as moedas e o gráfico dos seus investimentos ao abrir o app. Toque na tela para pular.'),
        ),
        if (aberturaLigada.value)
          LinhaChave(
            value: aberturaValor.value,
            onChanged: (v) => definirAbertura(valor: v),
            title: const Text('Mostrar quanto você tem'),
            subtitle: const Text('Desligado, ninguém vê seu saldo quando você abre o app em público.'),
          ),
      ]),
    );
  }
}


const _icoSync = '<path d="M20 11a8 8 0 0 0-14.3-4.3L3 9"/><path d="M3 4v5h5"/><path d="M4 13a8 8 0 0 0 14.3 4.3L21 15"/><path d="M21 20v-5h-5"/>';

class _CartaoDrive extends StatelessWidget {
  const _CartaoDrive();
  @override
  Widget build(BuildContext context) {
    final sd = syncDrive;
    if (sd == null) {
      return Cartao(child: Text('A sincronização com o Google Drive fica disponível no app instalado.', style: TextStyle(fontSize: 15, color: G.apagado, height: 1.4)));
    }
    return ListenableBuilder(
      listenable: sd,
      builder: (context, _) {
        final esc = sd.escolha;
        final rec = sd.recusa;
        final (cor, icone, status) = switch (sd.estado) {
          _ when sd.conectando => (G.lavanda, Icons.login_rounded, 'Esperando o Google…'),
          EstadoDrive.desligado when rec != null => (G.alerta, Icons.cloud_off_rounded, 'Não conectou'),
          EstadoDrive.desligado => (G.apagado, Icons.cloud_off_rounded, 'Desligada'),
          EstadoDrive.sincronizando => (G.lavanda, Icons.sync_rounded, 'Sincronizando…'),
          EstadoDrive.pendente => (G.lavanda, Icons.cloud_upload_outlined, 'Salvando no Drive…'),
          EstadoDrive.entrar => (G.alerta, Icons.login_rounded, 'Precisa entrar de novo com o Google'),
          EstadoDrive.erro => (G.neg, Icons.cloud_off_rounded, sd.erro.isEmpty || rec != null ? 'Não sincronizou' : sd.erro),
          EstadoDrive.pronto => (G.pos, Icons.cloud_done_rounded, 'Sincronizado ${sd.quando}'),
        };
        Future<void> rodar(Future<String?> Function() f) async {
          final m = await f();
          // quando o Google recusa, a explicação fica no próprio cartão
          if (context.mounted && m != null && sd.recusa == null) avisar(context, m);
          if (context.mounted && m == null && sd.escolha == null && sd.ligado) avisar(context, 'Pronto: sincronizado com o seu Drive.');
        }

        return Cartao(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              PastilhaVidro(
                cor: cor,
                tam: 48,
                child: sd.estado == EstadoDrive.sincronizando || sd.conectando
                    ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: PastilhaVidro.tinta(cor)))
                    : Icon(icone, color: PastilhaVidro.tinta(cor)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Google Drive', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18, height: 1.3)),
                  Text(status, style: TextStyle(color: cor, fontSize: 14.5, fontWeight: FontWeight.w500, height: 1.35)),
                  if (sd.email != null && sd.ligado) Text(sd.email!, style: TextStyle(color: G.apagado, fontSize: 14, height: 1.35)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            if (rec == null) ...[
              Text(
                'Guarda tudo numa pasta oculta do seu próprio Drive e mantém celular, computador e site iguais. Ninguém além de você tem acesso.',
                style: TextStyle(color: G.texto2, fontSize: 14.5, height: 1.45),
              ),
              const SizedBox(height: 18),
            ],
            if (esc != null) ...[
              Container(
                padding: const EdgeInsets.fromLTRB(16, 15, 16, 18),
                decoration: S.poco(raio: 24, cor: G.lavanda.withValues(alpha: .08)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('O Drive já tem ${esc.noDrive} registros e ${kIsWeb ? 'este navegador' : 'este celular'} tem ${esc.noCelular}. O que fazer?', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.4)),
                  const SizedBox(height: 14),
                  FilledButton(clipBehavior: Clip.none, onPressed: () => rodar(() => sd.sincronizar(primeira: true, modo: 'juntar')), child: const Text('Juntar os dois (recomendado)')),
                  const SizedBox(height: 11),
                  OutlinedButton(clipBehavior: Clip.none, onPressed: () => rodar(() => sd.sincronizar(primeira: true, modo: 'drive')), child: const Text('Usar só o que está no Drive')),
                  const SizedBox(height: 11),
                  OutlinedButton(clipBehavior: Clip.none, onPressed: () => rodar(() => sd.sincronizar(primeira: true, modo: 'aparelho')), child: Text(kIsWeb ? 'Usar só o deste navegador' : 'Usar só o deste celular')),
                ]),
              ),
            ] else ...[
              if (rec != null) ...[PainelRecusa(rec), const SizedBox(height: 16)],
              if (!sd.ligado)
                FilledButton.icon(
                  clipBehavior: Clip.none,
                  onPressed: () => rodar(sd.conectar),
                  icon: const Icon(Icons.cloud_sync_rounded),
                  label: Text(rec == null ? 'Conectar ao Google Drive' : 'Tentar de novo'),
                )
              else
                Row(children: [
                  Expanded(flex: 3, child: BotaoPilula('Sincronizar', icone: _icoSync, altura: 52, onTap: sd.estado == EstadoDrive.sincronizando ? null : () => rodar(() => sd.sincronizar(interativo: true)))),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: BotaoPilula('Desligar', primario: false, altura: 52, onTap: () async {
                      if (await confirmar(context, 'Desligar a sincronização?', 'Os dados continuam aqui e no Drive; só param de se atualizar.', sim: 'Desligar', perigo: false)) {
                        await sd.desconectar();
                      }
                    }),
                  ),
                ]),
            ],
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
      builder: (context, _) => Vidro(
        raio: 26,
        recortar: true,
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(children: [
          LinhaChave(
            value: telaCheia.value,
            onChanged: (v) => definirTelaCheia(ligada: v),
            title: const Text('Tela cheia'),
            subtitle: const Text('O app ocupa mais da tela do celular. Escolha abaixo como.'),
          ),
          if (telaCheia.value) ...[
            const Sulco(antes: 16, depois: 16),
            const SizedBox(height: 4),
            for (final (id, icone, nome, sub) in opcoes)
              InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  definirTelaCheia(tipo: id);
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 11, 18, 11),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icone, size: 22, color: telaCheiaTipo.value == id ? G.lavanda : G.texto2)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(nome, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, height: 1.3, color: telaCheiaTipo.value == id ? G.lavanda : G.texto)),
                        const SizedBox(height: 1),
                        Text(sub, style: TextStyle(color: G.apagado, fontSize: 13.5, height: 1.35)),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    Icon(telaCheiaTipo.value == id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 21, color: telaCheiaTipo.value == id ? G.lavanda : G.apagado),
                  ]),
                ),
              ),
          ],
        ]),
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
