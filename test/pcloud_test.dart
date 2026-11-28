import 'package:carteira/dados/pcloud.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lê um arquivo do pCloud', () {
    final d = DocNuvem.de({
      'fileid': 123,
      'name': 'RG frente e verso.PDF',
      'parentfolderid': 9,
      'size': 2048,
      'contenttype': 'application/pdf',
      'modified': 'Mon, 23 Nov 2026 10:00:00 +0000',
      'hash': 99,
    }, 'Pessoais');
    expect(d.titulo, 'RG frente e verso');
    expect(d.ext, 'pdf');
    expect(d.pdf, isTrue);
    expect(d.imagem, isFalse);
    expect(d.data, '23/11/2026');
    final j = DocNuvem.json(d.json);
    expect(j.nome, d.nome);
    expect(j.pastaNome, 'Pessoais');
  });

  test('foto é reconhecida pela extensão', () {
    final d = DocNuvem.de({'fileid': 1, 'name': 'CNH.jpeg', 'modified': 'Tue, 3 Feb 2026 08:00:00 +0000'}, '');
    expect(d.imagem, isTrue);
    expect(d.data, '03/02/2026');
  });
}
