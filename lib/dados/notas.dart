// Bloco de notas (dentro de Documentos). Cada anotação é um registro do app como os
// outros: fica no celular e vai junto no backup e na sincronização com o Google Drive.
import '../util/fmt.dart';
import 'modelos.dart';
import 'repo.dart';

class Nota {
  final Doc d;
  const Nota(this.d);
  String get id => str(d['id']);
  String get texto => str(d['texto']);
  /// Última vez em que foi escrita ou mudada (ms): é o que dá a ordem da lista.
  int get quando => numI(d['quando']) ?? 0;
}

/// As anotações, com a escrita por último em cima (ou embaixo, com [antigasPrimeiro]).
List<Nota> notasEmOrdem(Repo r, {bool antigasPrimeiro = false}) {
  final l = r.doTipo('nota').map(Nota.new).toList()
    ..sort((a, b) {
      final c = b.quando.compareTo(a.quando);
      return c != 0 ? c : b.id.compareTo(a.id);
    });
  return antigasPrimeiro ? l.reversed.toList() : l;
}

Doc novaNota(String texto, {int? agora}) {
  final t = agora ?? DateTime.now().millisecondsSinceEpoch;
  return {'kind': 'nota', 'id': novoId('nt'), 'texto': texto, 'criado': t, 'quando': t};
}

/// A mesma anotação com o texto mudado: conta como escrita agora e vai para o topo.
Doc notaCom(Nota n, String texto, {int? agora}) => {...n.d, 'texto': texto, 'quando': agora ?? DateTime.now().millisecondsSinceEpoch};

/// Primeira linha curta, seguida de mais texto, serve de título no cartão.
(String?, String) partesNota(String texto) {
  final i = texto.indexOf('\n');
  if (i <= 0 || i > 60) return (null, texto);
  final resto = texto.substring(i + 1).replaceFirst(RegExp(r'^\s*\n'), '');
  return resto.trim().isEmpty ? (null, texto) : (texto.substring(0, i).trim(), resto);
}

/// "hoje, 21:05" · "ontem, 08:10" · "21/12, 18:00" · "21/12/2025, 18:00".
String quandoNota(int ms, {DateTime? agora}) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms), h = agora ?? DateTime.now();
  final dia = isoDe(d), hoje = isoDe(h);
  final quando = dia == hoje
      ? 'hoje'
      : dia == addDias(hoje, -1)
          ? 'ontem'
          : '${doisDig(d.day)}/${doisDig(d.month)}${d.year == h.year ? '' : '/${d.year}'}';
  return '$quando, ${doisDig(d.hour)}:${doisDig(d.minute)}';
}
