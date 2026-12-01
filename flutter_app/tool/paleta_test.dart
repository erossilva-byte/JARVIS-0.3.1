import 'dart:io';

import 'package:jarvis_nova/core/paleta.dart';
import 'package:jarvis_nova/core/persona.dart';

void main() {
  // 1. Duas paletas completas e distintas.
  assert(paletaJarvis.valores.length == 8, 'paleta do JARVIS incompleta');
  assert(paletaUltron.valores.length == 8, 'paleta do ULTRON incompleta');
  assert(paletaJarvis.tema == TemaDoApp.jarvis, 'tema errado no azul');
  assert(paletaUltron.tema == TemaDoApp.ultron, 'tema errado no vermelho');
  for (var i = 0; i < paletaJarvis.valores.length; i++) {
    assert(paletaJarvis.valores[i] != paletaUltron.valores[i],
        'as duas paletas repetem a cor $i');
  }

  // 2. O JARVIS continua com as cores da 2.2.0 — esta versão não muda o visual
  //    de quem não ativou o ULTRON.
  assert(paletaJarvis.primaria == 0xFF55DFFF, 'primária do JARVIS mudou');
  assert(paletaJarvis.fundo == 0xFF050A12, 'fundo do JARVIS mudou');
  assert(paletaJarvis.painel == 0xFF0B1725, 'painel do JARVIS mudou');
  assert(paletaJarvis.fraco == 0xFF8CA5B9, 'texto fraco do JARVIS mudou');

  // 3. O vermelho é vermelho e legível sobre o próprio fundo.
  final vermelho = paletaUltron.primaria;
  final r = (vermelho >> 16) & 0xFF;
  final g = (vermelho >> 8) & 0xFF;
  final b = vermelho & 0xFF;
  assert(r > 200 && g < 120 && b < 120, 'a primária do ULTRON não é vermelha');
  assert(r > b + 100, 'a primária do ULTRON parece o azul repintado');
  assert(razaoDeContraste(paletaUltron.primaria, paletaUltron.fundo) >= 4.5,
      'texto primário do ULTRON sem contraste suficiente');
  assert(razaoDeContraste(paletaUltron.fraco, paletaUltron.fundo) >= 4.5,
      'texto secundário do ULTRON sem contraste suficiente');
  assert(razaoDeContraste(paletaJarvis.primaria, paletaJarvis.fundo) >= 4.5,
      'a paleta azul deveria manter o contraste que já tinha');
  assert(paletaUltron.painel != paletaUltron.fundo,
      'painel e fundo do ULTRON se confundem');

  // 4. Tema e persona são a mesma escolha, e voltam.
  assert(temaDaPersona(Persona.jarvis) == TemaDoApp.jarvis, 'tema do JARVIS');
  assert(temaDaPersona(Persona.ultron) == TemaDoApp.ultron, 'tema do ULTRON');
  for (final persona in Persona.values) {
    assert(personaDoTema(temaDaPersona(persona)) == persona,
        'a ida e volta da persona ${persona.name} perdeu o valor');
  }
  assert(paletaDe(TemaDoApp.ultron) == paletaUltron, 'paletaDe errou o vermelho');
  assert(paletaDe(TemaDoApp.jarvis) == paletaJarvis, 'paletaDe errou o azul');

  // 5. O ponto único em vigor acompanha.
  PaletaAtual.reiniciarParaTeste();
  assert(PaletaAtual.atual == paletaJarvis, 'começa no azul, não no vermelho');
  PaletaAtual.definirPorPersona(Persona.ultron);
  assert(PaletaAtual.atual == paletaUltron, 'a paleta não seguiu o ULTRON');
  PaletaAtual.definir(TemaDoApp.jarvis);
  assert(PaletaAtual.atual == paletaJarvis, 'a volta ao azul não pegou');
  PaletaAtual.reiniciarParaTeste();

  // 6. A razão de contraste é a mesma conta da WCAG (preto x branco = 21).
  final contraste = razaoDeContraste(0xFF000000, 0xFFFFFFFF);
  assert(contraste > 20.9 && contraste < 21.1,
      'razão de contraste fora da faixa: $contraste');
  assert(razaoDeContraste(0xFF000000, 0xFF000000) > 0.99 &&
      razaoDeContraste(0xFF000000, 0xFF000000) < 1.01,
      'cor igual deveria dar razão 1');

  stdout.writeln('ok — paleta: azul de hoje, vermelho legível e tema pela persona');
}
