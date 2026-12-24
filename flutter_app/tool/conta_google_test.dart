// Teste puro da conta Google (Fase 4).
// Rodar: dart --enable-asserts tool/conta_google_test.dart
import '../lib/core/conta_google.dart';

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // SHA-256 puro: vetor conhecido "abc".
  check(
      _hex(sha256Bytes('abc'.codeUnits)) ==
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      'SHA-256("abc") confere');
  check(
      _hex(sha256Bytes(''.codeUnits)) ==
          'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      'SHA-256 vazio confere');

  // PKCE.
  final verifier = 'a' * 43;
  check(ContaGoogleRegras.verifierValido(verifier), 'verificador de 43 vale');
  check(!ContaGoogleRegras.verifierValido('curto'), 'verificador curto recusado');
  final desafio = ContaGoogleRegras.desafioS256('abc');
  check(!desafio.contains('='), 'desafio sem preenchimento');
  check(desafio == 'ungWv48Bz-pBQUDeXa4iI7ADYaOWF3qctBD_YfIAFa0',
      'desafio S256("abc") confere');

  // State e código.
  check(ContaGoogleRegras.stateConfere('abc', 'abc'), 'state igual confere');
  check(!ContaGoogleRegras.stateConfere('abc', 'abd'), 'state diferente recusa');
  check(!ContaGoogleRegras.stateConfere('', ''), 'state vazio recusa');
  check(ContaGoogleRegras.codigoValido('4/0AX4XfWh12345'), 'código plausível');
  check(!ContaGoogleRegras.codigoValido('abc'), 'código curto recusa');

  // URL de autorização.
  final url = ContaGoogleRegras.urlAutorizacao(
    clientId: '123.apps.googleusercontent.com',
    codeChallenge: desafio,
    state: 'estado',
  );
  check(url.startsWith(ContaGoogleRegras.autorizacao), 'URL base oficial');
  check(url.contains('code_challenge_method=S256'), 'S256 na URL');
  check(url.contains('access_type=offline'), 'acesso offline');
  check(url.contains('prompt=consent'), 'prompt consent');
  check(url.contains('include_granted_scopes=true'), 'escopos incrementais');
  check(url.contains(Uri.encodeComponent(ContaGoogleRegras.redirectUri)) ||
      url.contains('redirect_uri=com.jarvis.nova'), 'redirect do app');
  check(!url.contains('client_secret') && !url.contains('secret='),
      'URL não leva segredo de cliente');

  // Escopos.
  check(ContaGoogleRegras.escoposBase.contains(EscopoGoogle.gmailLeitura.id),
      'leitura do Gmail no base');
  check(ContaGoogleRegras.escoposBase.contains(EscopoGoogle.agendaLeitura.id),
      'agenda no base');
  check(ContaGoogleRegras.escoposBase.contains(EscopoGoogle.tarefasLeitura.id),
      'tarefas no base');
  check(!ContaGoogleRegras.escoposBase.contains(EscopoGoogle.gmailEnviar.id),
      'envio é incremental');

  final contaSemEnviar = ContaGoogleInfo(
    conectada: true,
    email: 'teste@exemplo.com',
    escopos: ContaGoogleRegras.escoposBase,
    expiraEmMs: 1000000,
  );
  check(
      ContaGoogleRegras.escoposFaltando(contaSemEnviar, 'enviar')
          .contains(EscopoGoogle.gmailEnviar),
      'envio pede escopo incremental');
  check(ContaGoogleRegras.escoposFaltando(contaSemEnviar, 'listar').isEmpty,
      'listar não pede escopo extra');

  // Renovação e conexão.
  check(ContaGoogleRegras.precisaRenovar(0, agoraMs: 1000), 'sem expiração renova');
  check(ContaGoogleRegras.precisaRenovar(1000 + 60000, agoraMs: 1000),
      'menos de 5 min renova');
  check(!ContaGoogleRegras.precisaRenovar(1000 + 10 * 60000, agoraMs: 1000),
      'mais de 5 min não renova');
  check(
      ContaGoogleRegras.estaConectada(contaSemEnviar, agoraMs: 500000),
      'conta válida conectada');
  check(!ContaGoogleRegras.estaConectada(contaSemEnviar, agoraMs: 1000001),
      'token vencido não conecta');

  // JSON ida e volta.
  final info = ContaGoogleInfo(
    conectada: true,
    email: 'a@b.com',
    escopos: [EscopoGoogle.gmailLeitura.id],
    expiraEmMs: 42,
    ultimoErro: 'nada',
    atualizadaEmMs: 7,
  );
  final relido = ContaGoogleInfo.deJson(info.paraJson());
  check(relido.conectada && relido.email == 'a@b.com', 'JSON ida e volta');
  check(relido.temEscopo(EscopoGoogle.gmailLeitura), 'escopo preservado');
  check(ContaGoogleRegras.avisoSemCliente.contains('google_oauth_client_id'),
      'aviso cita o recurso do cliente');
  check(ContaGoogleRegras.textoDesconectar.contains('revoga'),
      'texto de desconectar fala em revogar');

  if (erros == 0) {
    print('OK: conta_google — PKCE, escopos incrementais, renovação e estado (Fase 4).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
