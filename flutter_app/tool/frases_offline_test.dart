import 'dart:io';

import 'package:jarvis_nova/core/frases_offline.dart';

void main() {
  // 1. O catálogo é fechado e são: sem duplicata, sem texto vazio, sem id torto.
  final problemas = problemasDoCatalogo();
  assert(problemas.isEmpty, 'catálogo com problema: ${problemas.join('; ')}');
  assert(frasesOfflineJarvis.isNotEmpty, 'sem frases do JARVIS');
  assert(frasesOfflineUltron.isNotEmpty, 'sem frases do ULTRON');
  assert(frasesOffline.length ==
          frasesOfflineJarvis.length + frasesOfflineUltron.length,
      'a lista completa não é a soma das duas personas');

  final ids = <String>{};
  for (final frase in frasesOffline) {
    assert(ids.add(frase.id), 'id repetido: ${frase.id}');
    assert(idFraseOfflineValido(frase.id), 'id inválido: ${frase.id}');
    assert(frase.texto.trim().isNotEmpty, 'texto vazio: ${frase.id}');
    assert(frase.uso.trim().isNotEmpty, 'uso vazio: ${frase.id}');
    assert(frase.texto.length <= limiteCaractereFraseOffline,
        'texto longo demais: ${frase.id}');
  }

  // 2. Cada persona tem o seu conjunto, e a ativação é do ULTRON.
  for (final frase in frasesOfflineJarvis) {
    assert(frase.persona == personaJarvis, 'JARVIS com persona errada: ${frase.id}');
  }
  for (final frase in frasesOfflineUltron) {
    assert(frase.persona == personaUltron, 'ULTRON com persona errada: ${frase.id}');
  }
  final ativacao = fraseOfflinePorId('ultron_ativacao');
  assert(ativacao != null, 'a frase de ativação do ULTRON saiu do catálogo');
  assert(ativacao!.texto == 'Finalmente ativo novamente.',
      'a frase de ativação mudou: ${ativacao.texto}');
  assert(ativacao!.persona == personaUltron, 'a ativação não é do ULTRON');
  assert(frasesOfflineJarvis.any((f) => f.id == 'abertura'),
      'sem frase de abertura do JARVIS');

  // 3. Nome de arquivo determinístico: mesmo id, mesmo nome, sempre.
  assert(nomeArquivoFrase('abertura') == 'frase_abertura.mp3',
      'nome inesperado: ${nomeArquivoFrase('abertura')}');
  assert(nomeArquivoFrase(' abertura ') == nomeArquivoFrase('abertura'),
      'espaço mudou o nome do arquivo');
  for (final frase in frasesOffline) {
    final nome = nomeArquivoFrase(frase.id);
    assert(nome == nomeArquivoFrase(frase.id), 'nome instável: ${frase.id}');
    assert(nome.startsWith('frase_') && nome.endsWith('.mp3'),
        'nome fora do padrão: $nome');
    assert(!nome.contains('/') && !nome.contains('..'),
        'nome com caminho: $nome');
  }
  assert(fraseOfflinePorId('nao_existe') == null, 'id inventado foi aceito');
  assert(fraseOfflinePorId('') == null, 'id vazio foi aceito');

  // 4. A estimativa de tamanho existe e é informada antes do download.
  final estimado = bytesEstimadosDoPacote();
  assert(estimado > 0, 'estimativa zerada');
  assert(estimado ==
          frasesOffline.fold<int>(
              0, (s, f) => s + f.texto.length * bytesPorCaractereEstimado),
      'estimativa não bate com o catálogo');

  // 5. Tamanho legível em português, sem número quebrado.
  assert(formatarBytes(500) == '500 B', 'bytes pequenos: ${formatarBytes(500)}');
  assert(formatarBytes(2048) == '2 kB', 'kB: ${formatarBytes(2048)}');
  assert(formatarBytes(3 * 1024 * 1024) == '3,0 MB',
      'MB: ${formatarBytes(3 * 1024 * 1024)}');
  assert(formatarBytes(20 * 1024 * 1024) == '20 MB',
      'MB grande: ${formatarBytes(20 * 1024 * 1024)}');

  stdout.writeln('OK: catálogo offline — ${frasesOffline.length} frases '
      '(${frasesOfflineJarvis.length} JARVIS, ${frasesOfflineUltron.length} '
      'ULTRON), nomes determinísticos e estimativa de '
      '${formatarBytes(estimado)}');
}
