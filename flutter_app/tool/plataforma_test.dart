// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/plataforma.dart';

void main() {
  assert(classificarPlataformaPlataforma(nativePlatform: true, plataformaNativa: 'android') == 'android');
  assert(classificarPlataformaPlataforma(nativePlatform: true, plataformaNativa: 'ios') == 'ios');
  assert(classificarPlataformaPlataforma(desktop: true) == 'desktop');
  assert(classificarPlataformaPlataforma() == 'web');
  assert(nomePlataformaPlataforma('android') == 'Android');
  final caps = capacidadesPlataformaPlataforma('android');
  assert(caps['vozNativa'] == true);
  assert(capacidadesPlataformaPlataforma('web')['arquivos'] == false);
  assert(classificarTelaPlataforma(1200) == 'ampla');
  assert(classificarTelaPlataforma(800) == 'media');
  assert(classificarTelaPlataforma(400) == 'compacta');
  print('ok plataforma');
}
