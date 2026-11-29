import 'dart:convert';

import '../core/pareamento.dart';

/// Onde o texto do pareamento é guardado.
///
/// Fica como interface, e não como `SharedPreferences`, para o serviço de
/// pareamento continuar sendo Dart puro: o teste do protocolo roda com
/// `dart run`, sem Flutter, e a tela entrega a implementação de verdade.
abstract class ArmazenamentoDePareamento {
  String? ler(String chave);
  Future<bool> gravar(String chave, String valor);
  Future<bool> apagar(String chave);
}

/// Guarda o pareamento com o PC entre uma abertura e outra.
///
/// Antes deste bloco o registro só vivia na memória da tela de pareamento: ao
/// fechar a tela, o PC “sumia” e era preciso parear de novo. O controle do PC
/// depende de o celular lembrar do endereço e das credenciais, então elas
/// passam a ficar na preferência local do app.
///
/// O que fica gravado: nome do PC, IP, porta, token de leitura e a credencial
/// de controle (porta e token). O código de 6 dígitos **não** é gravado — ele
/// morre junto com a oferta.
class PareamentoStore {
  PareamentoStore(this._armazenamento);

  static const chave = 'jarvis.pareamento.v1';

  final ArmazenamentoDePareamento _armazenamento;

  RegistroPareamento? carregar() {
    final texto = _armazenamento.ler(chave);
    if (texto == null || texto.isEmpty) return null;
    try {
      return RegistroPareamento.deMapa(jsonDecode(texto));
    } on FormatException {
      return null;
    }
  }

  /// `false` quando o sistema não gravou; a tela avisa em vez de fingir.
  Future<bool> salvar(RegistroPareamento registro) =>
      _armazenamento.gravar(chave, jsonEncode(registro.paraMapa()));

  Future<bool> esquecer() => _armazenamento.apagar(chave);
}
