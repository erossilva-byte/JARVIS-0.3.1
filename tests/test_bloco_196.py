#!/usr/bin/env python3
"""Contrato do Bloco 196 — tocar faixa no Deezer e no YouTube Music.

O bloco 181 levou o toque na busca até o Spotify e declarou nos limites que
Deezer e YouTube Music ficavam para outro bloco. Este bloco generaliza o
caminho da faixa para os três apps:

1. `core/aparelho.dart` lê o app de música citado no pedido de faixa e o tira
   do nome da faixa; `PedidoSpotify` ganha `app`, `pacote` e `nomeDoApp`;
2. `core/tocar_faixa.dart` decide os endereços de busca por app;
3. o serviço manda o pacote ao Android e relata o nome do app pedido;
4. `JarvisAparelho.kt` usa o pacote na busca de mídia, no endereço de busca e
   no toque pela acessibilidade, e nomeia o app nas frases.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
ANDROID = APP / "android"

falhas: list[str] = []
verificacoes = 0


def exigir(condicao: bool, motivo: str) -> None:
    global verificacoes
    verificacoes += 1
    if not condicao:
        falhas.append(motivo)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"arquivo ausente: {caminho.relative_to(RAIZ)}")
        return ""
    return caminho.read_text(encoding="utf-8")


def contrato_do_nucleo() -> None:
    musica = ler(LIB / "core" / "musica_do_aparelho.dart")
    if musica:
        exigir("List<String> apelidosDoAppDeMusica(AppDeMusica app)" in musica,
               "musica_do_aparelho.dart sem apelidosDoAppDeMusica")

    aparelho = ler(LIB / "core" / "aparelho.dart")
    if aparelho:
        for marca in (
            "import 'musica_do_aparelho.dart';",
            "this.faixa = '', this.uri = '', this.app});",
            "final AppDeMusica? app;",
            "String get pacote => app?.pacote ?? 'com.spotify.music';",
            "String get nomeDoApp => app?.nome ?? 'Spotify';",
            "final appCitado = appDeMusicaCitado(texto);",
            "appCitado != null;",
            "final app = appCitado ?? appDeMusicaPorId('spotify');",
            "apelidosDoAppDeMusica(app)",
            "return PedidoSpotify(AcaoSpotify.tocar,",
            "faixa: faixa, uri: uri, app: appCitado);",
        ):
            exigir(marca in aparelho, f"aparelho.dart sem «{marca}»")

    faixa = ler(LIB / "core" / "tocar_faixa.dart")
    if faixa:
        for marca in (
            "List<String> urisDeBuscaDaFaixa(String pacote, String faixa)",
            "case 'com.spotify.music':",
            "return ['spotify:search:$q'];",
            "case 'deezer.android.app':",
            "'deezer://www.deezer.com/search/$q',",
            "'https://www.deezer.com/search/$q',",
            "case 'com.google.android.apps.youtube.music':",
            "'https://music.youtube.com/search?q=$q'",
            "return const [];",
        ):
            exigir(marca in faixa, f"tocar_faixa.dart sem «{marca}»")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "aparelho_service.dart")
    if servico:
        exigir("'pacote': pedido.pacote," in servico,
               "aparelho_service.dart não manda o pacote ao Android")

    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if tarefas:
        exigir("app: pedido.nomeDoApp," in tarefas,
               "tarefas_da_voz.dart não relata o app pedido")
        exigir("app: 'Spotify'," not in tarefas,
               "o relato da faixa não pode mais fixar Spotify")


def contrato_do_android() -> None:
    aparelho = ler(ANDROID / "JarvisAparelho.kt")
    if aparelho:
        for marca in (
            'private const val PACOTE_DEEZER = "deezer.android.app"',
            'private const val PACOTE_YOUTUBE_MUSIC =',
            '"com.google.android.apps.youtube.music"',
            'call.argument<String>("pacote").orEmpty(),',
            "private fun nomeDoAppDeMidia(pacote: String): String",
            "private fun tocarFaixa(",
            "    private fun abrirBuscaNoApp(alvo: String, pacote: String): Boolean",
            '"deezer://www.deezer.com/search/$q",',
            '"https://www.deezer.com/search/$q",',
            '"https://music.youtube.com/search?q=$q"',
            "private fun tentarBuscaDeMidia(alvo: String, pacote: String): Boolean",
            "val toque = JarvisFaixaSemToque.tocar(",
            "activity, pacote, alvo",
            "nomeApp: String,",
            "tocarFaixa(faixa.trim(), uri.trim(), pacote.trim(), result)",
        ):
            exigir(marca in aparelho, f"JarvisAparelho.kt sem «{marca}»")
        exigir('setPackage(PACOTE_SPOTIFY)\n            putExtra(SearchManager.QUERY' not in aparelho,
               "a busca de mídia não pode mais fixar o pacote do Spotify")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "tocar_faixa_test.dart")
    if puro:
        for termo in (
            "tocar faixa no Deezer foi reconhecido",
            "“no Deezer” sai do nome da faixa",
            "pacote do Deezer vai para o Android",
            "tocar faixa no YouTube Music foi reconhecido",
            "o app citado no pedido é o YouTube Music",
            "sem app citado o pacote continua o do Spotify",
            "“toca no Deezer” sem faixa continua sendo retomada, não busca",
            "busca do Deezer abre o esquema do app",
            "busca do YouTube Music usa o endereço de busca do app",
            "app fora da lista não ganha endereço de busca inventado",
            "a frase do Deezer não cita o Spotify",
        ):
            exigir(termo in puro, f"tocar_faixa_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "tarefas_execucao_test.dart")
    if widget:
        for termo in (
            "toca a faixa no Deezer e relata o app pedido",
            "toca a faixa no YouTube Music e relata o app pedido",
            "deezer.android.app",
            "com.google.android.apps.youtube.music",
            "isNot(contains('Spotify'))",
        ):
            exigir(termo in widget,
                   f"tarefas_execucao_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/tocar_faixa_test.dart" in nucleo,
           "o teste da faixa não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_196.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 196", "urisDeBuscaDaFaixa", "nomeDoApp",
                      "Deezer", "YouTube Music"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_196-faixa-no-deezer-e-youtube-music.md")
    if relatorio:
        for termo in ("Fase 1", "Deezer", "YouTube Music", "Limites",
                      "MEDIA_PLAY_FROM_SEARCH", "acessibilidade"):
            exigir(termo in relatorio, f"relatório 196 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.15.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_servico()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 196: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 196 — a busca da faixa aponta para o app pedido (Spotify, "
          "Deezer ou YouTube Music) e relata o nome certo.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
