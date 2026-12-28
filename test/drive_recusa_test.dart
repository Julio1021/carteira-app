import 'dart:convert';

import 'package:carteira/dados/drive.dart';
import 'package:carteira/dados/drive_recusa.dart';
import 'package:carteira/dados/repo.dart';
import 'package:carteira/telas/ajustes.dart';
import 'package:carteira/widgets/comum.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

GoogleSignInException _erro(String texto, [GoogleSignInExceptionCode c = GoogleSignInExceptionCode.unknownError]) => GoogleSignInException(code: c, description: texto);

/// Faz o papel do Google: [conta] e [acesso] são os erros de cada etapa.
class _Google extends GoogleSignInPlatform {
  _Google({this.conta, this.acesso, this.silencio});
  final GoogleSignInException? conta, acesso, silencio;
  final pedidos = <String>[];
  int chave = 0;
  bool liberado = false;

  @override
  Future<void> init(InitParameters params) async {}
  @override
  Future<AuthenticationResults?>? attemptLightweightAuthentication(AttemptLightweightAuthenticationParameters params) => null;
  @override
  bool supportsAuthenticate() => true;
  @override
  bool authorizationRequiresUserInteraction() => false;
  @override
  Future<AuthenticationResults> authenticate(AuthenticateParameters params) async {
    pedidos.add('conta');
    if (conta != null) throw conta!;
    return const AuthenticationResults(user: GoogleSignInUserData(email: 'eu@exemplo.com', id: '1'), authenticationTokens: AuthenticationTokenData(idToken: 'x'));
  }

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(ClientAuthorizationTokensForScopesParameters params) async {
    if (!params.request.promptIfUnauthorized) {
      if (silencio != null) throw silencio!;
      return liberado ? ClientAuthorizationTokenData(accessToken: 'chave${++chave}') : null;
    }
    pedidos.add('acesso ${params.request.email}');
    if (acesso != null) throw acesso!;
    liberado = true;
    return ClientAuthorizationTokenData(accessToken: 'chave${++chave}');
  }

  @override
  Future<ServerAuthorizationTokenData?> serverAuthorizationTokensForScopes(ServerAuthorizationTokensForScopesParameters params) async => null;
  @override
  Future<void> clearAuthorizationToken(ClearAuthorizationTokenParams params) async {}
  @override
  Future<void> signOut(SignOutParams params) async {}
  @override
  Future<void> disconnect(DisconnectParams params) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  MotivoRecusa ler(String texto, {String codigo = 'unknownError', int fora = 0}) =>
      lerRecusa([RespostaGoogle('Acesso ao Drive', codigo, texto)], fora: Duration(milliseconds: fora));

  test('entende as respostas do Google', () {
    expect(ler('Authorization failed: 8: Unknown error [status=UNREGISTERED_ON_API_CONSOLE]'), MotivoRecusa.cadastro);
    expect(ler('SDK reported an exception: 10: '), MotivoRecusa.cadastro);
    expect(ler('[28444] Developer console is not set up correctly.'), MotivoRecusa.cadastro);
    expect(ler('[16] Account reauth failed.', codigo: 'canceled'), MotivoRecusa.conta);
    expect(ler('Authorization failed: 7: NETWORK_ERROR'), MotivoRecusa.internet);
    expect(ler('Authorization failed: 17: API: Auth.Api.Identity.Authorization.API is not available on this device. Connection failed with: aa{statusCode=SERVICE_INVALID, resolution=null, message=null, clientMethodKey=null}'), MotivoRecusa.indisponivel);
    expect(ler('Authorization failed: 17: API: Auth.Api.Identity.Authorization.API is not available on this device. Connection failed with: aa{statusCode=SERVICE_VERSION_UPDATE_REQUIRED, resolution=null}'), MotivoRecusa.servicos);
    expect(ler('Authorization failed: 10: Caller not whitelisted to call this API.'), MotivoRecusa.servicos);
    expect(ler('getCredentialAsync no provider dependencies found - please ensure the desired provider dependencies are added', codigo: 'providerConfigurationError'), MotivoRecusa.indisponivel);
    expect(ler('Authorization failed: 13: Something else'), MotivoRecusa.outro);
  });

  test('tela fechada só quando ela ficou mesmo aberta', () {
    expect(ler('SDK reported an exception: 8: ', fora: 9000), MotivoRecusa.fechada);
    expect(ler('SDK reported an exception: 8: ', fora: 300), MotivoRecusa.outro);
    expect(
        lerRecusa(const [
          RespostaGoogle('Conta', 'providerConfigurationError', 'getCredentialAsync no provider dependencies found'),
          RespostaGoogle('Acesso ao Drive', 'unknownError', 'SDK reported an exception: 16: [16] Cancelled by user.'),
        ], fora: const Duration(seconds: 9)),
        MotivoRecusa.fechada);
    expect(RecusaDrive(const [RespostaGoogle('Acesso ao Drive', 'unknownError', 'SDK reported an exception: 8: ')]).resposta, 'Nenhuma explicação (código 8).');
  });

  test('vale a etapa que explica melhor', () {
    final r = RecusaDrive(const [
      RespostaGoogle('Conta', 'canceled', '[16] Account reauth failed.'),
      RespostaGoogle('Acesso ao Drive', 'unknownError', 'Authorization failed: 8: Unknown error [status=UNREGISTERED_ON_API_CONSOLE]'),
    ], aparelho: const {'versao': '0.1.0 (290)', 'android': '12', 'aparelho': 'Duoqin Qin 3 Ultra'}, quando: DateTime(2026, 12, 28, 14, 16));
    expect(r.motivo, MotivoRecusa.cadastro);
    expect(r.resposta, '8: Unknown error [status=UNREGISTERED_ON_API_CONSOLE]');
    expect(r.detalhes, contains('em 28/12/2026, 14:16'));
    expect(r.detalhes, contains('- Conta: canceled · [16] Account reauth failed.'));
    expect(r.detalhes, contains('SHA-1: $sha1App'));
    expect(r.detalhes, contains('Android 12 · Duoqin Qin 3 Ultra'));
    expect(r.detalhes, contains('Play Store não encontrada'));
  });

  test('Play Services antigo: mostra a versão e a resposta do Google', () {
    final r = RecusaDrive(const [
      RespostaGoogle('Conta', 'providerConfigurationError', 'getCredentialAsync no provider dependencies found - please ensure the desired provider dependencies are added'),
      RespostaGoogle('Acesso ao Drive', 'unknownError', 'Authorization failed: 10: Caller not whitelisted to call this API.'),
    ], aparelho: const {'servicos': '21.24.23 (190800-396046673)'});
    expect(r.motivo, MotivoRecusa.servicos);
    expect(r.versaoServicos, '21.24.23');
    expect(r.resposta, '10: Caller not whitelisted to call this API.');
  });

  group('conectar', () {
    Future<(SyncDrive, String?, _Google)> tenta(_Google g, {Future<http.Response> Function(http.Request)? drive}) async {
      GoogleSignInPlatform.instance = g;
      final sd = SyncDrive(Repo.memoria([
        {'kind': 'gasto', 'id': 'g', 'desc': 'Mercado', 'valor': 10.0, 'data': '2026-12-27', '_u': 5},
      ]));
      final m = await http.runWithClient(sd.conectar, () => MockClient(drive ?? (_) async => http.Response('', 500)));
      return (sd, m, g);
    }

    test('guarda o motivo quando o app não está cadastrado', () async {
      final (sd, m, g) = await tenta(_Google(
        conta: _erro('[16] Account reauth failed.', GoogleSignInExceptionCode.canceled),
        acesso: _erro('Authorization failed: 8: Unknown error [status=UNREGISTERED_ON_API_CONSOLE]'),
      ));
      expect(m, 'O Google não reconheceu o app');
      expect(sd.recusa?.motivo, MotivoRecusa.cadastro);
      expect(sd.recusa?.respostas, hasLength(2));
      expect((sd.ligado, sd.conectando, sd.estado), (false, false, EstadoDrive.desligado));
      expect(g.pedidos, ['conta', 'acesso null']);
    });

    test('quem desiste na lista de contas não vê erro nem outra tela', () async {
      final (sd, m, g) = await tenta(_Google(conta: _erro('[16] Cancelled by user.', GoogleSignInExceptionCode.canceled)));
      expect(m, 'Login cancelado.');
      expect(sd.recusa, isNull);
      expect(g.pedidos, ['conta']);
    });

    test('conecta, manda os dados e limpa o aviso anterior', () async {
      String? enviado;
      final (sd, m, g) = await tenta(_Google(), drive: (r) async {
        expect(r.headers['Authorization'], startsWith('Bearer chave'));
        if (r.method == 'GET') return http.Response('{"files":[]}', 200);
        enviado = r.body;
        return http.Response('{"id":"1"}', 200);
      });
      expect(m, isNull);
      expect((sd.ligado, sd.estado, sd.email, sd.recusa), (true, EstadoDrive.pronto, 'eu@exemplo.com', null));
      expect(g.pedidos, ['conta', 'acesso eu@exemplo.com']);
      expect(enviado, contains('Mercado'));
    });

    test('acesso vencido: renova em silêncio e segue', () async {
      var recusou = false;
      final (sd, m, g) = await tenta(_Google(), drive: (r) async {
        if (!recusou) {
          recusou = true;
          return http.Response('', 401);
        }
        expect(r.headers['Authorization'], 'Bearer chave2');
        return http.Response(r.method == 'GET' ? '{"files":[]}' : '{"id":"1"}', 200);
      });
      expect(m, isNull);
      expect(sd.estado, EstadoDrive.pronto);
      expect(g.pedidos, ['conta', 'acesso eu@exemplo.com']); // não abriu a tela do Google de novo
    });

    test('Drive desligado no projeto: diz o que ligar', () async {
      final (sd, m, _) = await tenta(_Google(), drive: (_) async => http.Response(
            jsonEncode({
              'error': {
                'code': 403,
                'message': 'Google Drive API has not been used in project 1 before or it is disabled.',
                'errors': [
                  {'reason': 'accessNotConfigured'}
                ]
              }
            }),
            403,
          ));
      expect(m, 'O acesso ao Drive está desligado no projeto');
      expect(sd.recusa?.motivo, MotivoRecusa.api);
      expect((sd.ligado, sd.estado), (false, EstadoDrive.erro));
    });
  });

  testWidgets('Ajustes mostra o motivo e copia os códigos', (t) async {
    t.view.physicalSize = const Size(720, 1520);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    String? copiado;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copiado = (c.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final repo = Repo.memoria([]);
    syncDrive = SyncDrive(repo)
      ..recusa = RecusaDrive(const [RespostaGoogle('Acesso ao Drive', 'unknownError', 'Authorization failed: 8: Unknown error [status=UNREGISTERED_ON_API_CONSOLE]')]);
    addTearDown(() => syncDrive = null);
    await t.pumpWidget(RepoScope(repo: repo, child: const MaterialApp(home: TelaAjustes())));
    await t.pump(const Duration(milliseconds: 400));
    await t.scrollUntilVisible(find.text('Copiar detalhes'), 250, scrollable: find.byType(Scrollable).first);
    Future<void> toca(String texto) async {
      await t.ensureVisible(find.text(texto));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text(texto));
      await t.pump(const Duration(milliseconds: 300));
    }

    expect(find.text('O Google não reconheceu o app'), findsOneWidget);
    expect(find.text('Não conectou'), findsOneWidget);
    expect(find.text('Tentar de novo'), findsOneWidget);
    await toca('SHA-1');
    expect(copiado, sha1App);
    await toca('Nome do pacote');
    expect(copiado, 'br.julio1021.carteira');
    await toca('Copiar detalhes');
    expect(copiado, contains('UNREGISTERED_ON_API_CONSOLE'));
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 5));
  });
}
