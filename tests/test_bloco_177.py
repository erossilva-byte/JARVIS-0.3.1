#!/usr/bin/env python3
"""Contrato do bloco 177 — escolher o app de música e dar play quando nada toca.

O roteiro (Fase 1, item 4.4) diz que faltava “escolher o app certo (hoje pega
Spotify ou a sessão que estiver tocando) e retomar quando nada está tocando
(abrir o app e dar play)”.

O contrato prende:

1. o núcleo tem a lista de apps de música, reconhece o app citado e escolhe
   entre pedido explícito, sessão aberta e lista instalada;
2. a escolha recusa app pedido que não existe, em vez de abrir outro;
3. o estado da sessão só é “lido” quando o Android devolveu os campos;
4. “dá play”, “toca no Deezer” e “continua no YouTube Music” viram retomada,
   e “abre o Deezer” sozinho não vira play;
5. a ponte pede a lista de apps de música instalados e manda tocar;
6. a conversa só manda play quando o estado lido pede, e recusa antes de abrir
   qualquer coisa quando o app pedido não existe;
7. o Android controla quem está tocando (não o Spotify às cegas), abre o app,
   manda a tecla de play e só responde `ok` com a sessão tocando;
8. testes e registros existem.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


def contrato_do_nucleo() -> None:
    nucleo = ler(LIB / "core" / "musica_do_aparelho.dart")
    if not nucleo:
        return
    for marca in (
        "class AppDeMusica",
        "const appsDeMusica = <AppDeMusica>[",
        "List<String> get pacotesDeMusica",
        "AppDeMusica? appDeMusicaPorPacote(String pacote)",
        "AppDeMusica? appDeMusicaCitado(String texto)",
        "class EscolhaDeMusica",
        "EscolhaDeMusica escolherAppDeMusica({",
        "final daSessao = appDeMusicaPorPacote(tocando);",
        "não está instalado neste aparelho",
        "class EstadoDaMusica",
        "static EstadoDaMusica? deMapa(Object? dados)",
        "bool get precisaPlay => !tocando;",
        "class RetomadaDeMusica",
        "RetomadaDeMusica? interpretarRetomada(String texto)",
        "“YouTube” sozinho não vale",
    ):
        exigir(marca in nucleo, f"core/musica_do_aparelho.dart sem «{marca}»")

    for proibido in ("MethodChannel", "package:flutter/", "http"):
        exigir(proibido not in nucleo,
               f"o núcleo da música não pode usar «{proibido}»")

    # O pedido explícito não pode ser trocado por outro app.
    pedido = nucleo.find("if (tem.contains(citado.pacote)) return EscolhaDeMusica(citado);")
    padrao = nucleo.find(
        "if (tem.contains(app.pacote)) return EscolhaDeMusica(app);")
    exigir(0 <= pedido < padrao,
           "o app citado precisa ser conferido antes do app padrão")

    # Mapa vazio não é estado lido.
    leitura = nucleo.find("static EstadoDaMusica? deMapa(Object? dados)")
    chaves = nucleo.find("containsKey('disponivel')", leitura)
    exigir(leitura < chaves,
           "o estado só pode ser aceito quando o mapa tem os campos da sessão")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "aparelho_service.dart")
    if servico:
        for marca in (
            "import '../core/musica_do_aparelho.dart';",
            "Future<List<String>> appsDeMusicaInstalados()",
            "'pacotes': pacotesDeMusica",
            "Future<ResultadoAparelho> tocarMusica(String pacote)",
            "'midiaTocar', {'pacote': pacote}",
        ):
            exigir(marca in servico, f"aparelho_service.dart sem «{marca}»")

    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if tarefas:
        for marca in (
            "import '../core/musica_do_aparelho.dart';",
            "final citouAppDeMusica = appDeMusicaCitado(texto) != null;",
            "if (musica.acao == AcaoSpotify.continuar)",
            "final estado = await _estadoDaMusica();",
            "if (estado != null && estado.precisaPlay)",
            "final retomada = interpretarRetomada(texto);",
            "final escolha = escolherAppDeMusica(",
            "if (!escolha.escolhido)",
            "_aparelho.tocarMusica(app.pacote)",
        ):
            exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")

        escolha = tarefas.find("if (!escolha.escolhido)")
        play = tarefas.find("_aparelho.tocarMusica(app.pacote)")
        exigir(0 <= escolha < play,
               "app não instalado precisa ser recusado antes de abrir qualquer app")

        # O toque na tela não pode engolir “toca no Deezer”.
        guarda = tarefas.find("final citouAppDeMusica = appDeMusicaCitado(texto) != null;")
        retomada = tarefas.find("final retomada = interpretarRetomada(texto);")
        exigir(0 <= guarda < retomada,
               "a guarda do toque na tela precisa liberar o app de música")


def contrato_do_android() -> None:
    aparelho = ler(APP / "android" / "JarvisAparelho.kt")
    if not aparelho:
        return
    for marca in (
        "import android.view.KeyEvent",
        "private fun controladorDeMidia(preferido: String? = null)",
        "private fun appsMusica(pacotes: List<String>)",
        "private fun retomarMusica(pacote: String, result: MethodChannel.Result)",
        "private fun verificarPlay(",
        "KeyEvent.KEYCODE_MEDIA_PLAY",
        "it.playbackState?.state == PlaybackState.STATE_PLAYING",
        "nenhuma sessão de mídia ficou",
        "Nada foi aberto.",
        'call.argument<List<String>>("pacotes").orEmpty()',
        'appsMusica(call.argument',
        '"midiaTocar" -> retomarMusica(',
        'O play foi confirmado pela sessão de mídia.',
    ):
        exigir(marca in aparelho, f"JarvisAparelho.kt sem «{marca}»")

    # Quem está tocando vem antes do Spotify na escolha do controlador.
    inicio = aparelho.find("private fun controladorDeMidia(")
    tocando = aparelho.find("val tocando = sessoes.firstOrNull {", inicio)
    spotify = aparelho.find("it.packageName.contains(\"spotify\")", inicio)
    exigir(0 <= tocando < spotify,
           "a sessão que está tocando precisa vir antes do Spotify")

    # O play é mandado antes da conferência.
    play = aparelho.find("KeyEvent.KEYCODE_MEDIA_PLAY")
    confere = aparelho.find("verificarPlay(alvo, nome, abriu, result)")
    exigir(0 <= play < confere,
           "o Android precisa mandar o play antes de conferir a sessão")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "musica_do_aparelho_test.dart"
    exigir(puro.is_file(), "tool/musica_do_aparelho_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("toca no deezer", "dá play", "abre o deezer",
                      "escolherAppDeMusica", "precisaPlay", "interpretarRetomada"):
            exigir(termo in texto, f"musica_do_aparelho_test.dart sem «{termo}»")

    tarefas = ler(APP / "test" / "tarefas_execucao_test.dart")
    if tarefas:
        for termo in ("nada tocando: abre o app certo e dá play",
                      "continua com pausa lida pede play ao app que está aberto",
                      "toca no deezer abre o app citado",
                      "app citado não instalado recusa sem abrir nada",
                      "continua com sessão tocando vai ao player, não abre app",
                      "appsDeMusicaInstalados", "tocarMusica"):
            exigir(termo in tarefas,
                   f"tarefas_execucao_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/musica_do_aparelho_test.dart" in nucleo,
           "o teste da música não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_177.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 177", "escolherAppDeMusica", "4.4"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-13_177-app-de-musica-e-play.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("4.4", "play", "sessão", "Limites"):
            exigir(termo in texto, f"relatório 177 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_servico()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 177: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 177 — o app de música é escolhido de verdade e o play só "
          "é relatado quando a sessão confirma.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
