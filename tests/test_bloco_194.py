#!/usr/bin/env python3
"""Contrato do Bloco 194 — a pílula mostra o estado real do aparelho.

O bloco 154 ligou a pílula ao Flutter, mas deixou registrado nos limites que o
retrato ainda era de fachada: bateria `?`, áudio “quieto”, fase de escuta fixa
e botões sempre no estado de ligar. Este bloco liga `AparelhoService`,
`ExecutorComandosAndroid.estado()` e a fase real do detector ao retrato:

1. `core/leitura_da_pilula.dart` traduz aparelho e sessão de mídia em bateria,
   carregamento, áudio, faixa, lanterna, música tocando e mudo, sem inventar
   nada quando a fonte falta;
2. `PilulaViva.montar` aceita o estado dos botões e `mudou` reenvia o retrato
   quando um rótulo muda;
3. `PilulaService` lê `AparelhoService.status`, `AparelhoService.midiaAtual`,
   `ExecutorComandosAndroid.estado` e a fase do `jarvisKwsController`, com
   queda honesta por fonte;
4. os testes existem, estão registrados, e este contrato roda em
   `npm run test:all`.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
APP = RAIZ / "flutter_app"
LIB = APP / "lib"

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


def contrato_da_leitura() -> None:
    leitura = ler(LIB / "core" / "leitura_da_pilula.dart")
    if leitura:
        for marca in (
            "class LeituraDaPilula",
            "static LeituraDaPilula deFontes(",
            "EstadoAparelho? aparelho,",
            "Map<Object?, Object?>? midia,",
            "bool lanternaAcesa = false,",
            "final tocando = midia?['tocando'] == true;",
            "final titulo = '${midia?['titulo'] ?? ''}'.trim();",
            "final artista = '${midia?['artista'] ?? ''}'.trim();",
            "bruta != null && bruta >= 0 && bruta <= 100 ? bruta : null;",
            "audio: tocando ? EstadoDeAudio.tocando : EstadoDeAudio.silencio,",
            "musicaTocando: tocando,",
            "mudo: volume != null && volume <= 0,",
            "lanternaAcesa: lanternaAcesa,",
            "Dart puro",
        ):
            exigir(marca in leitura, f"leitura_da_pilula.dart sem «{marca}»")


def contrato_do_retrato() -> None:
    viva = ler(LIB / "core" / "pilula_viva.dart")
    if viva:
        for marca in (
            "bool lanternaAcesa = false,",
            "bool musicaTocando = false,",
            "bool mudo = false,",
            "lanternaAcesa: lanternaAcesa,",
            "musicaTocando: musicaTocando,",
            "mudo: mudo,",
            "anterior.lanternaAcesa != agora.lanternaAcesa",
            "anterior.musicaTocando != agora.musicaTocando",
            "anterior.mudo != agora.mudo",
        ):
            exigir(marca in viva, f"pilula_viva.dart sem «{marca}»")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "pilula_service.dart")
    if servico:
        for marca in (
            "Future<EstadoAparelho> Function()? lerAparelho,",
            "Future<ResultadoAparelho> Function()? lerMidia,",
            "Future<EstadoDosComandos?> Function()? lerComandos,",
            "AparelhoService().status",
            "AparelhoService().midiaAtual",
            "ExecutorComandosAndroid().estado",
            "static String _fasePadrao() => jarvisKwsController.phase.name;",
            "Future<RetratoDaIlha> lerRetrato() async",
            "LeituraDaPilula.deFontes(",
            "final primeiro = await lerRetrato();",
            "final novo = await lerRetrato();",
            "audio: _leitura.audio,",
            "faixa: _leitura.faixa,",
            "bateria: _leitura.bateria,",
            "carregando: _leitura.carregando,",
            "lanternaAcesa: _leitura.lanternaAcesa,",
            "musicaTocando: _leitura.musicaTocando,",
            "mudo: _leitura.mudo,",
            "IlhaService.compartilhada",
        ):
            exigir(marca in servico, f"pilula_service.dart sem «{marca}»")
        exigir(servico.count("catch (_)") >= 3,
               "cada fonte do aparelho precisa de queda própria")
        exigir("faseEscuta ?? (() => 'idle')" not in servico,
               "a fase da escuta não pode mais ser fixa em idle")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "leitura_da_pilula_test.dart")
    if puro:
        for termo in (
            "bateria lida do aparelho",
            "carregando vem do aparelho",
            "lanterna acesa vem dos comandos",
            "sem sessão de mídia o áudio fica quieto",
            "volume 0 é mudo",
            "sessão tocando vira áudio tocando",
            "título da faixa",
            "artista da faixa",
            "posição da faixa em ms",
            "sem duração a barra fica em zero",
            "música pausada é silêncio",
            "bateria acima de 100 fica nula",
            "bateria negativa fica nula",
            "botão da lanterna mostra apagar",
            "botão da música mostra pausar",
            "botão do silêncio mostra desmutar",
            "só a lanterna acesa já muda o rótulo do toque",
            "retrato igual não gasta a ponte",
        ):
            exigir(termo in puro,
                   f"leitura_da_pilula_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "pilula_service_test.dart")
    if widget:
        for termo in (
            "retrato carrega bateria, faixa e botões reais do aparelho",
            "mudança no aparelho reenvia o retrato",
            "falha ao ler o aparelho deixa o retrato honesto e não lança",
            "lerAparelho:",
            "lerMidia:",
            "lerComandos:",
            "apagar lanterna",
            "bateriaTexto, contains('73%')",
        ):
            exigir(termo in widget,
                   f"pilula_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/leitura_da_pilula_test.dart" in nucleo,
           "o teste da leitura da pílula não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_194.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 194", "LeituraDaPilula", "lerRetrato",
                      "pilula_service.dart", "midiaAtual"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_194-pilula-com-estado-real.md")
    if relatorio:
        for termo in ("Fase 4", "bateria", "mídia", "ULTRON",
                      "Limites", "lerRetrato"):
            exigir(termo in relatorio, f"relatório 194 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_da_leitura()
    contrato_do_retrato()
    contrato_do_servico()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 194: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 194 — a pílula lê bateria, mídia, lanterna, mudo e a fase "
          "da escuta do aparelho, sem inventar o que falta.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
