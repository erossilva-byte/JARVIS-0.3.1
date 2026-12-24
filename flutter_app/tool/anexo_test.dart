import 'dart:io';
import 'dart:typed_data';

import 'package:jarvis_nova/core/anexo.dart';

/// Teste puro das regras de anexo (Fase 6): `dart run tool/anexo_test.dart`.
void main() {
  _mimes();
  _validacao();
  _miniatura();
  _nomeSeguro();
  _idLocal();
  _textoAlternativo();
  _avisos();
  stdout.writeln('OK: anexo — mimes, validação, miniatura, nome seguro, id e textos');
}

void _mimes() {
  assert(mimeDeAnexoPermitido('image/jpeg'));
  assert(mimeDeAnexoPermitido('IMAGE/PNG'));
  assert(mimeDeAnexoPermitido('image/webp'));
  assert(!mimeDeAnexoPermitido('image/gif'));
  assert(!mimeDeAnexoPermitido('application/pdf'));
  assert(mimesDeAnexo.length == 3);
  assert(mimePorNomeDeArquivo('foto.JPG') == 'image/jpeg');
  assert(mimePorNomeDeArquivo('foto.jpeg') == 'image/jpeg');
  assert(mimePorNomeDeArquivo('tela.png') == 'image/png');
  assert(mimePorNomeDeArquivo('a.webp') == 'image/webp');
  assert(mimePorNomeDeArquivo('doc.pdf') == 'application/octet-stream');
}

void _validacao() {
  final bytes = Uint8List.fromList([1, 2, 3, 4]);
  assert(validarAnexoBytes(bytes, 'image/jpeg') == null);
  assert(validarAnexoBytes(Uint8List(0), 'image/jpeg') != null);
  final recusa = validarAnexoBytes(bytes, 'image/gif');
  assert(recusa != null && recusa.contains('JPEG, PNG ou WebP'), recusa);
  final grande = validarAnexoBytes(bytes, 'image/png', maxBytes: 2);
  assert(grande != null && grande.contains('limite'), grande);
  assert(anexoTamanhoMaximo == 6 * 1024 * 1024);
  assert(anexosPorMensagem == 3);
  assert(anexoLadoMiniatura == 512);
}

void _miniatura() {
  final larga = calcularMiniatura(2000, 1000);
  assert(larga.largura == 512 && larga.altura == 256, '$larga');
  final alta = calcularMiniatura(600, 1200);
  assert(alta.largura == 256 && alta.altura == 512, '$alta');
  final pequena = calcularMiniatura(100, 80);
  assert(pequena.largura == 100 && pequena.altura == 80);
  final invalida = calcularMiniatura(0, -1);
  assert(invalida.largura == 512 && invalida.altura == 512);
  final quadrada = calcularMiniatura(1024, 1024, ladoMax: 256);
  assert(quadrada.largura == 256 && quadrada.altura == 256);
}

void _nomeSeguro() {
  assert(nomeArquivoSeguro('img-abc_1', 'image/jpeg') == 'img-abc_1.jpg');
  assert(nomeArquivoSeguro('img', 'image/png') == 'img.png');
  assert(nomeArquivoSeguro('img', 'image/webp') == 'img.webp');
  final sujo = nomeArquivoSeguro('../../etc/passwd', 'image/jpeg');
  assert(!sujo.contains('/') && !sujo.contains('..'), sujo);
  assert(sujo.endsWith('.jpg'));
  assert(nomeArquivoSeguro('', 'image/jpeg') == 'anexo.jpg');
}

void _idLocal() {
  final bytes = Uint8List.fromList(List.generate(64, (i) => i));
  final agora = DateTime.utc(2026, 12, 24, 10);
  final a = idLocalDeAnexo(bytes, agora);
  final b = idLocalDeAnexo(bytes, agora);
  assert(a == b, 'determinístico: $a != $b');
  assert(a.startsWith('img-'), a);
  final outro = idLocalDeAnexo(Uint8List.fromList([9, 9]), agora);
  assert(outro != a);
  final depois = idLocalDeAnexo(bytes, agora.add(const Duration(seconds: 1)));
  assert(depois != a, 'tempo entra no id');
}

void _textoAlternativo() {
  assert(textoAlternativoDeImagem(legenda: 'Painel do motor').contains('Painel do motor'));
  assert(textoAlternativoDeImagem(origem: 'camera').contains('câmera'));
  assert(textoAlternativoDeImagem(origem: 'galeria').contains('galeria'));
  assert(textoAlternativoDeImagem(origem: 'palco').contains('palco'));
  assert(textoAlternativoDeImagem(origem: 'gerada').contains('gerada'));
  final longo = textoAlternativoDeImagem(legenda: 'a' * 200);
  assert(longo.endsWith('…'), longo);
  assert(longo.length <= 140, '${longo.length}');
  final comTag = textoAlternativoDeImagem(legenda: '<b>Foto</b>  da   placa');
  assert(!comTag.contains('<') && !comTag.contains('  '), comTag);
}

void _avisos() {
  assert(avisoSemConsentimento.contains('sem envio'));
  assert(avisoSemConsentimento.contains('modo visão'));
  final explicacao = explicacaoSemAnalise('sem chave');
  assert(explicacao.contains('sem chave'));
  final base64 = imagemEmBase64(Uint8List.fromList([104, 105]));
  assert(base64 == 'aGk=', base64);
}
