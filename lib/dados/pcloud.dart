// Documentos pessoais guardados no pCloud do usuário (CNH, RG, comprovantes...).
//
// Entrar: e-mail e senha uma vez (por "digest", a senha não vai em texto
// e não fica guardada); o pCloud devolve um token que fica só neste
// aparelho. Os arquivos ficam numa pasta da conta dele e uma cópia fica no
// celular, para abrir sem internet.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PCloudErro implements Exception {
  final int codigo;
  final String msg;
  PCloudErro(this.codigo, this.msg);
  @override
  String toString() => msg;
}

/// Um documento (arquivo) no pCloud.
class DocNuvem {
  final int id, pasta, tamanho;
  final String nome, pastaNome, tipo, modificado, hash;
  const DocNuvem({required this.id, required this.nome, required this.pasta, required this.pastaNome, required this.tamanho, required this.tipo, required this.modificado, required this.hash});

  factory DocNuvem.de(Map m, String pastaNome) => DocNuvem(
        id: (m['fileid'] as num).toInt(),
        nome: '${m['name']}',
        pasta: (m['parentfolderid'] as num? ?? 0).toInt(),
        pastaNome: pastaNome,
        tamanho: (m['size'] as num? ?? 0).toInt(),
        tipo: '${m['contenttype'] ?? ''}',
        modificado: '${m['modified'] ?? ''}',
        hash: '${m['hash'] ?? m['modified'] ?? ''}',
      );
  factory DocNuvem.json(Map m) => DocNuvem(
        id: (m['id'] as num).toInt(),
        nome: '${m['nome']}',
        pasta: (m['pasta'] as num).toInt(),
        pastaNome: '${m['pastaNome']}',
        tamanho: (m['tamanho'] as num).toInt(),
        tipo: '${m['tipo']}',
        modificado: '${m['modificado']}',
        hash: '${m['hash']}',
      );
  Map<String, dynamic> get json => {'id': id, 'nome': nome, 'pasta': pasta, 'pastaNome': pastaNome, 'tamanho': tamanho, 'tipo': tipo, 'modificado': modificado, 'hash': hash};

  String get ext {
    final i = nome.lastIndexOf('.');
    return i < 0 ? '' : nome.substring(i + 1).toLowerCase();
  }

  bool get pdf => ext == 'pdf' || tipo.contains('pdf');
  bool get imagem => tipo.startsWith('image/') || const ['jpg', 'jpeg', 'png', 'webp', 'gif', 'heic', 'heif'].contains(ext);
  /// Nome sem a extensão, para mostrar.
  String get titulo {
    final i = nome.lastIndexOf('.');
    return i <= 0 ? nome : nome.substring(0, i);
  }

  /// Data no formato dd/mm/aaaa (o pCloud manda no formato de e-mail).
  String get data {
    // "Mon, 23 Nov 2026 10:00:00 +0000"
    const meses = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
    final p = modificado.split(' ');
    if (p.length < 4) return '';
    final m = meses.indexOf(p[2].toLowerCase()) + 1;
    if (m == 0) return '';
    return '${p[1].padLeft(2, '0')}/${m.toString().padLeft(2, '0')}/${p[3]}';
  }
}

/// Uma pasta dentro da pasta de documentos.
class PastaNuvem {
  final int id;
  final String nome;
  const PastaNuvem(this.id, this.nome);
}

class PCloud extends ChangeNotifier {
  PCloud._();
  static final PCloud i = PCloud._();

  /// Pasta da conta onde ficam os documentos.
  static const pastaBase = '/Documentos (Carteira)';

  String? host, auth, email;
  int? raiz;
  bool carregado = false;
  /// Versão de demonstração (web): dados de exemplo, sem internet.
  bool demo = false;

  List<DocNuvem> docs = [];
  List<PastaNuvem> pastas = [];
  /// Ids já guardados no celular (abrem sem internet).
  final Set<int> offline = {};
  bool atualizando = false;
  String? erro;

  /// Mostra a lista: entrou, ou já tem documentos guardados no celular
  /// (mesmo que a conexão com o pCloud tenha expirado).
  bool get conectado => demo || auth != null || docs.isNotEmpty;
  /// A chave de acesso expirou: os guardados abrem, mas para atualizar precisa entrar de novo.
  bool get precisaEntrar => !demo && auth == null;

  Future<void> carregar() async {
    if (carregado) return;
    final sp = await SharedPreferences.getInstance();
    host = sp.getString('pc.host');
    auth = sp.getString('pc.auth');
    email = sp.getString('pc.email');
    raiz = sp.getInt('pc.raiz');
    try {
      final idx = sp.getString('pc.indice');
      if (idx != null) {
        final m = jsonDecode(idx) as Map;
        docs = [for (final d in (m['docs'] as List)) DocNuvem.json(d as Map)];
        pastas = [for (final p in (m['pastas'] as List)) PastaNuvem((p['id'] as num).toInt(), '${p['nome']}')];
      }
    } catch (_) {}
    if (!kIsWeb) {
      for (final d in docs) {
        if (await _arquivo(d).then((f) => f.exists())) offline.add(d.id);
      }
    }
    if (demo) _exemplos();
    carregado = true;
    notifyListeners();
  }

  Future<void> _salvarIndice() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('pc.indice', jsonEncode({'docs': [for (final d in docs) d.json], 'pastas': [for (final p in pastas) {'id': p.id, 'nome': p.nome}]}));
  }

  /// Uma conexão só, reaproveitada (mais rápido e sempre pelo mesmo caminho).
  final _web = http.Client();

  Future<Map<String, dynamic>> _chamar(String metodo, Map<String, String> p, {String? noHost, bool post = false}) async {
    if (noHost == null && auth == null) throw PCloudErro(1000, _traduzir(1000, ''));
    if (post) {
      final rp = await _web.post(Uri.https(noHost ?? host ?? 'api.pcloud.com', '/$metodo'), body: p).timeout(const Duration(seconds: 40));
      final mp = jsonDecode(utf8.decode(rp.bodyBytes)) as Map<String, dynamic>;
      final cp = (mp['result'] as num? ?? 0).toInt();
      if (cp != 0) throw PCloudErro(cp, _traduzir(cp, '${mp['error'] ?? 'Erro do pCloud'}'));
      return mp;
    }
    final h = noHost ?? host ?? 'api.pcloud.com';
    final uri = Uri.https(h, '/$metodo', {...p, if (auth != null && noHost == null) 'access_token': auth!});
    final r = await _web.get(uri).timeout(const Duration(seconds: 40));
    final m = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final res = (m['result'] as num? ?? 0).toInt();
    if (res != 0) {
      if (_expirou(res) || (res == 2000 && noHost == null)) {
        // token não vale mais: precisa entrar de novo
        await sair(manterIndice: true);
      }
      throw PCloudErro(res, _traduzir(res, '${m['error'] ?? 'Erro do pCloud'}'));
    }
    return m;
  }

  /// Chave de acesso que não vale mais (expirou ou foi revogada).
  static bool _expirou(int c) => c == 1000 || c == 2094 || c == 2095;

  static String _traduzir(int c, String original) => switch (c) {
        2094 || 2095 => 'A conexão com o pCloud foi desfeita. Conecte de novo.',
        2012 => 'Código inválido ou já usado. Abra o pCloud de novo, toque em Permitir e cole o código novo.',
        2000 => 'O pCloud não aceitou o acesso. Conecte de novo.',
        1000 => 'Sua conexão com o pCloud expirou. Entre de novo.',
        2297 || 2064 => 'Sua conta usa verificação em duas etapas. Por enquanto o app não consegue entrar nela.',
        2008 => 'Sua conta do pCloud está sem espaço.',
        2005 || 2009 => 'Esse arquivo ou pasta não existe mais no pCloud.',
        4000 => 'Muitas tentativas de entrar. Espere alguns minutos e tente de novo.',
        _ => '$original (código $c)',
      };

  /// Entra com e-mail e senha. Descobre sozinho se a conta é dos EUA ou da Europa.
  /// App cadastrado no pCloud (docs.pcloud.com > My Apps). O login é o
  /// oficial (OAuth): o pCloud mostra um código que a pessoa cola no app.
  /// Vêm dos segredos do GitHub (PCLOUD_ID / PCLOUD_SECRET) na compilação.
  static const _idEnv = String.fromEnvironment('PCLOUD_ID');
  static const _segredoEnv = String.fromEnvironment('PCLOUD_SECRET');
  static String get clientId => _idEnv.isNotEmpty ? _idEnv : _idApp;
  static String get clientSecret => _segredoEnv.isNotEmpty ? _segredoEnv : _segredoApp;
  static const _idApp = '';
  static const _segredoApp = '';
  static bool get appCadastrado => clientId.isNotEmpty && clientSecret.isNotEmpty;

  /// Página do pCloud onde a pessoa entra e toca em "Permitir".
  static Uri get urlAutorizar => Uri.https('my.pcloud.com', '/oauth2/authorize', {'client_id': clientId, 'response_type': 'code'});

  /// Troca o código mostrado pelo pCloud por uma chave de acesso.
  /// Descobre sozinho se a conta é dos EUA ou da Europa.
  Future<void> conectar(String codigoColado) async {
    final cod = codigoColado.trim();
    PCloudErro? erroUtil;
    String? token, h;
    for (final x in const ['api.pcloud.com', 'eapi.pcloud.com']) {
      try {
        final r = await _chamar('oauth2_token', {'client_id': clientId, 'client_secret': clientSecret, 'code': cod}, noHost: x, post: true);
        final t = r['access_token'];
        if (t == null || '$t'.isEmpty) continue;
        token = '$t';
        final hn = r['hostname'];
        final loc = r['locationid'];
        h = hn is String && hn.contains('pcloud.com') ? hn : (loc == 2 ? 'eapi.pcloud.com' : x);
        break;
      } on PCloudErro catch (y) {
        erroUtil ??= y;
        if (y.codigo == 2012) erroUtil = y;
      }
    }
    if (token == null || h == null) throw erroUtil ?? PCloudErro(2012, _traduzir(2012, ''));
    // confere em qual servidor a chave vale (a conta pode estar no outro)
    String? valido;
    String? mail;
    for (final x in [h, if (h == 'api.pcloud.com') 'eapi.pcloud.com' else 'api.pcloud.com']) {
      try {
        final r = await _chamar('userinfo', {'access_token': token}, noHost: x, post: true);
        valido = x;
        mail = r['email'] as String?;
        break;
      } catch (_) {}
    }
    host = valido ?? h;
    auth = token;
    email = mail;
    final sp = await SharedPreferences.getInstance();
    await sp.setString('pc.host', host!);
    await sp.setString('pc.auth', token);
    if (mail != null) await sp.setString('pc.email', mail);
    raiz = null;
    await sp.remove('pc.raiz');
    // já entrou: se a pasta falhar agora, a lista mostra o aviso e tenta de novo depois
    try {
      await _garantirRaiz();
    } catch (_) {}
    await atualizar();
  }

  Future<void> sair({bool manterIndice = false}) async {
    final sp = await SharedPreferences.getInstance();
    for (final k in ['pc.host', 'pc.auth', 'pc.email', 'pc.raiz']) {
      await sp.remove(k);
    }
    host = auth = email = null;
    raiz = null;
    if (!manterIndice) {
      await sp.remove('pc.indice');
      docs = [];
      pastas = [];
      offline.clear();
      if (!kIsWeb) {
        try {
          final d = await _pastaLocal();
          if (await d.exists()) await d.delete(recursive: true);
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  Future<int> _garantirRaiz() async {
    if (raiz != null) return raiz!;
    Map<String, dynamic> r;
    try {
      r = await _chamar('createfolderifnotexists', {'path': pastaBase});
    } on PCloudErro catch (e) {
      // app com acesso só à própria pasta: a pasta do app já é a de documentos
      if (e.codigo != 2003) rethrow;
      raiz = 0;
      return 0;
    }
    raiz = ((r['metadata'] as Map)['folderid'] as num).toInt();
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('pc.raiz', raiz!);
    // uma pasta para começar
    if (((r['created'] ?? false) == true)) {
      await _chamar('createfolderifnotexists', {'folderid': '$raiz', 'name': 'Pessoais'});
    }
    return raiz!;
  }

  /// Busca a lista no pCloud e guarda uma cópia de tudo no celular.
  Future<void> atualizar() async {
    if (demo || auth == null) return;
    atualizando = true;
    erro = null;
    notifyListeners();
    try {
      final id = await _garantirRaiz();
      final r = await _chamar('listfolder', {'folderid': '$id', 'recursive': '1'});
      final novos = <DocNuvem>[];
      final ps = <PastaNuvem>[];
      void varrer(Map pasta, String nome) {
        for (final x in (pasta['contents'] as List? ?? const [])) {
          final m = x as Map;
          if (m['isfolder'] == true) {
            // só o primeiro nível vira "pasta"; o que estiver mais fundo conta como da pasta de cima
            final n = nome.isEmpty ? '${m['name']}' : nome;
            if (nome.isEmpty) ps.add(PastaNuvem((m['folderid'] as num).toInt(), n));
            varrer(m, n);
          } else {
            novos.add(DocNuvem.de(m, nome));
          }
        }
      }

      varrer(r['metadata'] as Map, '');
      novos.sort((a, b) => a.titulo.toLowerCase().compareTo(b.titulo.toLowerCase()));
      ps.sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
      docs = novos;
      pastas = ps;
      await _salvarIndice();
      notifyListeners();
      _baixarTodos();
    } on PCloudErro catch (e) {
      erro = e.msg;
    } catch (_) {
      erro = 'Sem conexão com o pCloud agora. Os documentos já guardados no celular continuam abrindo.';
    } finally {
      atualizando = false;
      notifyListeners();
    }
  }

  /// Guarda no celular os que ainda não estão (para abrir sem internet).
  Future<void> _baixarTodos() async {
    if (kIsWeb) return;
    for (final d in [...docs]) {
      if (offline.contains(d.id) || d.tamanho > 25 * 1024 * 1024) continue;
      try {
        await bytes(d);
      } catch (_) {
        return; // sem internet: tenta na próxima vez
      }
    }
  }

  Future<Directory> _pastaLocal() async => Directory('${(await getApplicationSupportDirectory()).path}/documentos');

  Future<File> _arquivo(DocNuvem d) async {
    final dir = await _pastaLocal();
    final h = d.hash.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    return File('${dir.path}/${d.id}_${h.length > 16 ? h.substring(0, 16) : h}.${d.ext.isEmpty ? 'bin' : d.ext}');
  }

  final _memoria = <int, Uint8List>{};

  /// Conteúdo do documento: do celular, se já estiver guardado; senão baixa.
  Future<Uint8List> bytes(DocNuvem d) async {
    final m = _memoria[d.id];
    if (m != null) return m;
    if (!kIsWeb) {
      final f = await _arquivo(d);
      if (await f.exists()) {
        final b = await f.readAsBytes();
        _memoria[d.id] = b;
        return b;
      }
    }
    final r = await _chamar('getfilelink', {'fileid': '${d.id}'});
    final hosts = (r['hosts'] as List).cast<String>();
    final resp = await http.get(Uri.parse('https://${hosts.first}${r['path']}')).timeout(const Duration(minutes: 3));
    if (resp.statusCode != 200) throw PCloudErro(-2, 'Não consegui baixar o documento.');
    final b = resp.bodyBytes;
    _memoria[d.id] = b;
    if (!kIsWeb) {
      final f = await _arquivo(d);
      await f.parent.create(recursive: true);
      await f.writeAsBytes(b, flush: true);
      offline.add(d.id);
      notifyListeners();
    }
    return b;
  }

  /// Só o que já está no celular (sem internet): para miniaturas.
  Future<Uint8List?> local(DocNuvem d) async {
    final m = _memoria[d.id];
    if (m != null || kIsWeb || demo) return m;
    try {
      final f = await _arquivo(d);
      if (!await f.exists()) return null;
      final b = await f.readAsBytes();
      _memoria[d.id] = b;
      return b;
    } catch (_) {
      return null;
    }
  }

  /// Caminho do arquivo no celular (para compartilhar).
  Future<String?> caminhoLocal(DocNuvem d) async {
    if (kIsWeb) return null;
    await bytes(d);
    return (await _arquivo(d)).path;
  }

  Future<PastaNuvem> criarPasta(String nome) async {
    final id = await _garantirRaiz();
    final r = await _chamar('createfolderifnotexists', {'folderid': '$id', 'name': nome.trim()});
    final p = PastaNuvem(((r['metadata'] as Map)['folderid'] as num).toInt(), '${(r['metadata'] as Map)['name']}');
    if (!pastas.any((x) => x.id == p.id)) pastas = [...pastas, p]..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
    await _salvarIndice();
    notifyListeners();
    return p;
  }

  /// Envia um documento para a pasta escolhida (ou para a pasta principal).
  Future<DocNuvem> enviar(Uint8List conteudo, String nomeArquivo, PastaNuvem? pasta) async {
    if (auth == null || host == null) throw PCloudErro(1000, _traduzir(1000, ''));
    final destino = pasta?.id ?? await _garantirRaiz();
    final uri = Uri.https(host!, '/uploadfile', {'access_token': auth!, 'folderid': '$destino', 'nopartial': '1', 'renameifexists': '1'});
    final req = http.MultipartRequest('POST', uri)..files.add(http.MultipartFile.fromBytes('file', conteudo, filename: nomeArquivo));
    final resp = await http.Response.fromStream(await req.send().timeout(const Duration(minutes: 5)));
    final m = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final res = (m['result'] as num? ?? -1).toInt();
    if (res != 0) {
      if (_expirou(res)) await sair(manterIndice: true);
      throw PCloudErro(res, _traduzir(res, '${m['error'] ?? 'Não consegui enviar.'}'));
    }
    final d = DocNuvem.de((m['metadata'] as List).first as Map, pasta?.nome ?? '');
    _memoria[d.id] = conteudo;
    if (!kIsWeb) {
      final f = await _arquivo(d);
      await f.parent.create(recursive: true);
      await f.writeAsBytes(conteudo, flush: true);
      offline.add(d.id);
    }
    docs = [...docs, d]..sort((a, b) => a.titulo.toLowerCase().compareTo(b.titulo.toLowerCase()));
    await _salvarIndice();
    notifyListeners();
    return d;
  }

  Future<void> renomear(DocNuvem d, String novoTitulo) async {
    final nome = d.ext.isEmpty ? novoTitulo.trim() : '${novoTitulo.trim()}.${d.ext}';
    await _chamar('renamefile', {'fileid': '${d.id}', 'toname': nome});
    await _trocar(d, nome: nome);
  }

  Future<void> mover(DocNuvem d, PastaNuvem? pasta) async {
    final destino = pasta?.id ?? await _garantirRaiz();
    await _chamar('renamefile', {'fileid': '${d.id}', 'tofolderid': '$destino'});
    await _trocar(d, pasta: destino, pastaNome: pasta?.nome ?? '');
  }

  Future<void> _trocar(DocNuvem d, {String? nome, int? pasta, String? pastaNome}) async {
    docs = [
      for (final x in docs)
        if (x.id == d.id)
          DocNuvem(id: d.id, nome: nome ?? d.nome, pasta: pasta ?? d.pasta, pastaNome: pastaNome ?? d.pastaNome, tamanho: d.tamanho, tipo: d.tipo, modificado: d.modificado, hash: d.hash)
        else
          x,
    ]..sort((a, b) => a.titulo.toLowerCase().compareTo(b.titulo.toLowerCase()));
    await _salvarIndice();
    notifyListeners();
  }

  Future<void> apagar(DocNuvem d) async {
    await _chamar('deletefile', {'fileid': '${d.id}'});
    docs = docs.where((x) => x.id != d.id).toList();
    _memoria.remove(d.id);
    offline.remove(d.id);
    if (!kIsWeb) {
      try {
        final f = await _arquivo(d);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    await _salvarIndice();
    notifyListeners();
  }

  void _exemplos() {
    pastas = const [PastaNuvem(1, 'Pessoais'), PastaNuvem(2, 'Veículo'), PastaNuvem(3, 'Casa')];
    const mod = 'Mon, 23 Nov 2026 10:00:00 +0000';
    docs = const [
      DocNuvem(id: 11, nome: 'CNH.jpg', pasta: 1, pastaNome: 'Pessoais', tamanho: 420000, tipo: 'image/jpeg', modificado: mod, hash: 'a'),
      DocNuvem(id: 12, nome: 'RG frente e verso.pdf', pasta: 1, pastaNome: 'Pessoais', tamanho: 820000, tipo: 'application/pdf', modificado: mod, hash: 'b'),
      DocNuvem(id: 13, nome: 'CPF.jpg', pasta: 1, pastaNome: 'Pessoais', tamanho: 210000, tipo: 'image/jpeg', modificado: mod, hash: 'c'),
      DocNuvem(id: 14, nome: 'Título de eleitor.pdf', pasta: 1, pastaNome: 'Pessoais', tamanho: 160000, tipo: 'application/pdf', modificado: mod, hash: 'd'),
      DocNuvem(id: 21, nome: 'CRLV 2026.pdf', pasta: 2, pastaNome: 'Veículo', tamanho: 300000, tipo: 'application/pdf', modificado: mod, hash: 'e'),
      DocNuvem(id: 22, nome: 'Seguro do carro.pdf', pasta: 2, pastaNome: 'Veículo', tamanho: 900000, tipo: 'application/pdf', modificado: mod, hash: 'f'),
      DocNuvem(id: 31, nome: 'Contrato de aluguel.pdf', pasta: 3, pastaNome: 'Casa', tamanho: 1200000, tipo: 'application/pdf', modificado: mod, hash: 'g'),
    ];
    offline.addAll(docs.map((d) => d.id));
  }
}
