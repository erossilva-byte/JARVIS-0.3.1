import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/paleta.dart';
import '../core/persona.dart';
import 'hotword_store.dart';

/// Guarda a persona ativa e se a explicação da troca já foi mostrada.
///
/// É preferência local simples, não segredo: o ID de voz continua no seu
/// próprio campo e a chave do serviço continua no cofre.
class PersonaStore {
  PersonaStore(this._prefs);

  static const chave = 'jarvis.persona.ativa';
  static const chaveConfirmacao = 'jarvis.persona.confirmacao.vista';

  final SharedPreferences _prefs;

  static Future<PersonaStore> abrir() async =>
      PersonaStore(await SharedPreferences.getInstance());

  Persona carregar() => personaDe(_prefs.getString(chave));

  /// Relê o que está gravado no aparelho.
  ///
  /// A janela flutuante do Android grava a MESMA preferência por fora do
  /// Flutter; sem reler, o app voltaria do segundo plano ainda com a persona
  /// antiga guardada na memória do plugin.
  Future<void> recarregar() => _prefs.reload();

  /// `false` quando o sistema não gravou; a persona em memória continua valendo
  /// na sessão e a tela avisa.
  Future<bool> salvar(Persona persona) => _prefs.setString(chave, persona.name);

  /// A confirmação da troca aparece só na primeira vez (decisão do dono).
  bool confirmacaoVista() => _prefs.getBool(chaveConfirmacao) ?? false;

  Future<bool> marcarConfirmacaoVista(bool vista) =>
      _prefs.setBool(chaveConfirmacao, vista);
}

/// Persona ativa durante a sessão, para quem não pode esperar uma leitura.
///
/// [FalaJarvis], a ponte de segundo plano e as telas consultam este ponto em
/// vez de cada um abrir as preferências. [carregar] roda na abertura do app.
class PersonaAtual {
  PersonaAtual._();

  static Persona atual = personaPadrao;

  /// Quem quiser reagir à troca (o tema da raiz do app) escuta isto.
  ///
  /// Sem o aviso, a paleta mudaria no núcleo mas a tela continuaria com as
  /// cores antigas até alguém reconstruir a árvore por acaso.
  static final ValueNotifier<Persona> mudancas =
      ValueNotifier<Persona>(personaPadrao);

  /// `true` quando a última leitura falhou ou ainda não aconteceu.
  static bool _carregada = false;

  static bool get carregada => _carregada;

  static Future<void> carregar() async {
    try {
      atual = (await PersonaStore.abrir()).carregar();
    } catch (_) {
      // Preferência indisponível não troca de persona: fica o JARVIS.
      atual = personaPadrao;
    }
    personaAtivaDoApp = atual;
    _carregada = true;
    // Antes do primeiro quadro: o app já abre na cor da persona gravada, sem
    // piscar azul quando o ULTRON estava ativo.
    PaletaAtual.definirPorPersona(atual);
    mudancas.value = atual;
    await _garantirHotword(atual);
  }

  /// Grava as frases de ativação da persona se ainda não houver linhas.
  ///
  /// O serviço Android escolhe as frases pela persona gravada; sem esta
  /// gravação, trocar para o ULTRON deixava a chave dele vazia e ele não
  /// acordava com “Ultron”.
  static Future<void> _garantirHotword(Persona persona) async {
    try {
      await HotwordStore(persona: persona).garantirGravado();
    } catch (_) {
      // A tela grava de novo quando a pessoa mexer; falha aqui não troca a persona.
    }
  }

  /// Troca a persona na sessão e grava no aparelho.
  ///
  /// Devolve `false` quando a gravação falhou; a troca da sessão vale assim
  /// mesmo, e quem chamou avisa que a escolha não sobrevive a fechar o app.
  static Future<bool> definir(Persona persona) async {
    atual = persona;
    _carregada = true;
    personaAtivaDoApp = persona;
    // Tema e persona são a mesma escolha: a troca vale na mesma hora.
    PaletaAtual.definirPorPersona(persona);
    mudancas.value = persona;
    await _garantirHotword(persona);
    try {
      return await (await PersonaStore.abrir()).salvar(persona);
    } catch (_) {
      return false;
    }
  }

  /// Relê a persona gravada no aparelho sem reiniciar o app.
  ///
  /// Chamado quando o app volta ao primeiro plano: o menu do núcleo flutuante
  /// troca a persona por fora do Flutter, e é aqui que tema, voz e desenho
  /// acompanham. Sem preferências, fica a persona da sessão.
  static Future<void> recarregar() async {
    try {
      final prefs = await PersonaStore.abrir();
      await prefs.recarregar();
      atual = prefs.carregar();
    } catch (_) {
      return;
    }
    personaAtivaDoApp = atual;
    _carregada = true;
    PaletaAtual.definirPorPersona(atual);
    mudancas.value = atual;
    await _garantirHotword(atual);
  }

  static void reiniciarParaTeste() {
    atual = personaPadrao;
    personaAtivaDoApp = personaPadrao;
    _carregada = false;
    PaletaAtual.reiniciarParaTeste();
    mudancas.value = personaPadrao;
  }
}
