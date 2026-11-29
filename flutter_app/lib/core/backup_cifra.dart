/// Cifra do arquivo de backup — AES-256-GCM com chave derivada da senha.
///
/// Por que cifrar o arquivo inteiro: ele carrega as chaves de IA do cofre e as
/// fichas de pessoas. Um JSON em claro no cartão de memória seria um vazamento
/// esperando acontecer. Aqui o conteúdo vai cifrado e autenticado (GCM): senha
/// errada ou arquivo alterado não decifram — os dois casos são recusados antes
/// de qualquer escrita no aparelho.
///
/// Dart puro (sem Flutter): o pacote `cryptography` roda no aparelho e nos
/// testes. Nada de senha em log, nada de senha gravada: ela só existe na
/// chamada.
library;

import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// Algoritmos gravados no arquivo. A restauração recusa o que não for este par.
const algoritmoDeBackup = 'aes-256-gcm';
const kdfDeBackup = 'pbkdf2-sha256';

/// Custo do PBKDF2 no arquivo novo. Alto o bastante para encarecer a tentativa
/// de adivinhar a senha, baixo o bastante para o celular terminar em segundos.
const iteracoesDeBackup = 120000;

/// Limites aceitos na leitura. Abaixo do mínimo, o arquivo está enfraquecido de
/// propósito; acima do máximo, ele só serviria para travar o aparelho.
const iteracoesMinimas = 10000;
const iteracoesMaximas = 400000;

/// Falha de proteção do backup, já escrita para a tela.
class BackupProtegidoException implements Exception {
  const BackupProtegidoException(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

/// Envelope com o conteúdo cifrado do backup.
class EnvelopeCifrado {
  const EnvelopeCifrado({
    required this.iteracoes,
    required this.sal,
    required this.nonce,
    required this.dados,
    required this.mac,
  });

  final int iteracoes;
  final String sal;
  final String nonce;
  final String dados;
  final String mac;

  /// Mapa pronto para entrar no arquivo em claro.
  Map<String, Object?> paraMapa() => <String, Object?>{
        'algoritmo': algoritmoDeBackup,
        'kdf': kdfDeBackup,
        'iteracoes': iteracoes,
        'sal': sal,
        'nonce': nonce,
        'dados': dados,
        'mac': mac,
      };

  /// Lê o mapa do arquivo; `null` quando falta peça ou o algoritmo é outro.
  static EnvelopeCifrado? doMapa(Object? bruto) {
    if (bruto is! Map) return null;
    if (bruto['algoritmo'] != algoritmoDeBackup) return null;
    if (bruto['kdf'] != kdfDeBackup) return null;
    final iteracoes = bruto['iteracoes'];
    final sal = bruto['sal'];
    final nonce = bruto['nonce'];
    final dados = bruto['dados'];
    final mac = bruto['mac'];
    if (iteracoes is! int || sal is! String || nonce is! String) return null;
    if (dados is! String || mac is! String) return null;
    return EnvelopeCifrado(
      iteracoes: iteracoes,
      sal: sal,
      nonce: nonce,
      dados: dados,
      mac: mac,
    );
  }
}

/// Cifra e decifra a carga do backup com a senha digitada pela pessoa.
class CofreDeBackup {
  CofreDeBackup({this.iteracoes = iteracoesDeBackup, Random? sorteio})
      : _sorteio = sorteio ?? Random.secure();

  final int iteracoes;
  final Random _sorteio;

  /// Senha mínima. Curta demais não protege nada e a tela avisa antes.
  static const tamanhoMinimoDaSenha = 8;

  /// Texto claro → envelope cifrado.
  Future<EnvelopeCifrado> cifrar(String texto, String senha) async {
    exigirSenha(senha);
    final sal = _aleatorio(16);
    final nonce = _aleatorio(12);
    final chave = await _derivar(senha, sal, iteracoes);
    final caixa = await AesGcm.with256bits().encrypt(
      utf8.encode(texto),
      secretKey: chave,
      nonce: nonce,
    );
    return EnvelopeCifrado(
      iteracoes: iteracoes,
      sal: base64Encode(sal),
      nonce: base64Encode(nonce),
      dados: base64Encode(caixa.cipherText),
      mac: base64Encode(caixa.mac.bytes),
    );
  }

  /// Envelope → texto claro. Senha errada e arquivo adulterado caem no mesmo
  /// recado de propósito: o GCM não distingue os dois casos.
  Future<String> decifrar(EnvelopeCifrado envelope, String senha) async {
    if (senha.isEmpty) {
      throw const BackupProtegidoException(
          'Digite a senha usada quando o backup foi criado.');
    }
    if (envelope.iteracoes < iteracoesMinimas ||
        envelope.iteracoes > iteracoesMaximas) {
      throw BackupProtegidoException(
          'O backup pede ${envelope.iteracoes} repetições de senha, fora do '
          'aceito ($iteracoesMinimas a $iteracoesMaximas). Ele foi feito por '
          'outra versão do app.');
    }
    final sal = _bytes(envelope.sal, 'sal');
    final nonce = _bytes(envelope.nonce, 'nonce');
    final dados = _bytes(envelope.dados, 'conteúdo');
    final mac = _bytes(envelope.mac, 'assinatura');
    if (nonce.length != 12) {
      throw const BackupProtegidoException(
          'O backup está corrompido (nonce fora do tamanho).');
    }
    final chave = await _derivar(senha, sal, envelope.iteracoes);
    try {
      final claro = await AesGcm.with256bits().decrypt(
        SecretBox(dados, nonce: nonce, mac: Mac(mac)),
        secretKey: chave,
      );
      return utf8.decode(claro);
    } on SecretBoxAuthenticationError {
      throw const BackupProtegidoException(
          'Senha incorreta ou arquivo alterado: não foi possível abrir o '
          'backup. Confira a senha e tente de novo.');
    } on FormatException {
      throw const BackupProtegidoException(
          'O backup abriu, mas o texto interno não é legível.');
    }
  }

  /// Senha curta demais é recusada na criação, com o motivo na tela.
  static void exigirSenha(String senha) {
    if (senha.trim().length < tamanhoMinimoDaSenha) {
      throw const BackupProtegidoException(
          'Use uma senha de pelo menos 8 caracteres: ela é a única coisa que '
          'protege as chaves e as fichas dentro do backup.');
    }
  }

  Future<SecretKey> _derivar(String senha, List<int> sal, int custo) =>
      Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: custo, bits: 256)
          .deriveKeyFromPassword(password: senha, nonce: sal);

  List<int> _aleatorio(int quantos) =>
      List<int>.generate(quantos, (_) => _sorteio.nextInt(256));

  List<int> _bytes(String base64Texto, String qual) {
    try {
      return base64Decode(base64Texto);
    } on FormatException {
      throw BackupProtegidoException(
          'O backup está corrompido: $qual não está em base64.');
    }
  }
}
