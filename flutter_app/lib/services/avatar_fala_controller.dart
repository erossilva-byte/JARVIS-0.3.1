import 'package:flutter/foundation.dart';

/// Texto que o avatar 3D está falando no momento. O chat atualiza quando fala;
/// a tela do avatar escuta e anima a boca com os visemas desse texto.
final ValueNotifier<String?> avatarTextoFalado = ValueNotifier<String?>(null);

/// Marca o início da fala de um texto.
void avatarIniciarFala(String texto) {
  avatarTextoFalado.value = texto;
}

/// Marca o fim da fala.
void avatarPararFala() {
  avatarTextoFalado.value = null;
}