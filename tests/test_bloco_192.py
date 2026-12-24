#!/usr/bin/env python3
"""Contrato do Bloco 192 — tile de configurações rápidas para trocar a persona.

O bloco fecha o último gatilho da Fase 5.5 do roteiro: a troca já vinha da voz,
da pílula e do atalho do ícone; faltava o tile do painel de configurações
rápidas do Android.

O que este contrato prende:

1. `core/tile_modo.dart` tem id, ação Android, pedido próprio, rótulos, estado
   e plano com a origem `tileDeConfiguracoes`;
2. `TrocaPelaIlha.origemDe` reconhece o pedido do tile e não mistura origens;
3. `JarvisTileModo.kt` é um `TileService` com a ação `ACAO_TILE`, os mesmos
   rótulos do Dart, o estado ativo só no ULTRON e o toque que abre o app;
4. `MainActivity.kt` traduz `ACAO_TILE` para `trocarModoTile`;
5. o preparador do Android copia o `.kt`, declara o serviço com a permissão
   `BIND_QUICK_SETTINGS_TILE` e a ação `QS_TILE`, e confere o ícone;
6. os testes existem, estão registrados, e este contrato roda em
   `npm run test:all`.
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


def contrato_do_tile() -> None:
    tile = ler(LIB / "core" / "tile_modo.dart")
    if tile:
        for marca in (
            "class TileDoModo",
            "static const String id = 'jarvis_tile_modo';",
            "static const String acaoAndroid = 'com.jarvis.nova.ACAO_TILE';",
            "static const String acaoNoApp = 'trocarModoTile';",
            "static bool reconhece(String acao)",
            "static String rotulo(Persona atual) => atual.curto;",
            "static String dica(Persona atual) => 'Trocar para ${atual.outra.curto}';",
            "static bool ativo(Persona atual) => atual == Persona.ultron;",
            "static PlanoDeTroca plano(Persona atual)",
            "origem: OrigemDaTroca.tileDeConfiguracoes",
        ):
            exigir(marca in tile, f"core/tile_modo.dart sem «{marca}»")


def contrato_da_origem() -> None:
    toque = ler(LIB / "core" / "troca_ilha.dart")
    if toque:
        for marca in (
            "import 'tile_modo.dart';",
            "if (TileDoModo.reconhece(limpo)) "
            "return OrigemDaTroca.tileDeConfiguracoes;",
            "return OrigemDaTroca.pilula;",
            "return OrigemDaTroca.atalho;",
        ):
            exigir(marca in toque, f"core/troca_ilha.dart sem «{marca}»")

    servico = ler(LIB / "services" / "troca_ilha_service.dart")
    if servico:
        for marca in (
            "final origem = TrocaPelaIlha.origemDe(acao);",
            "SistemaAndroid.intencoes.listen",
            "TrocaPelaIlha.origemDe(intencao.acao)",
            "await const PersonaService().gravar(concluido.para);",
        ):
            exigir(marca in servico, f"troca_ilha_service.dart sem «{marca}»")


def contrato_do_android() -> None:
    tile = ler(ANDROID / "JarvisTileModo.kt")
    if tile:
        for marca in (
            "package com.jarvis.nova",
            "class JarvisTileModo : TileService()",
            'const val ACAO_TILE = "com.jarvis.nova.ACAO_TILE"',
            'const val ROTULO_JARVIS = "JARVIS"',
            'const val ROTULO_ULTRON = "ULTRON"',
            'const val DICA_PARA_ULTRON = "Trocar para ULTRON"',
            'const val DICA_PARA_JARVIS = "Trocar para JARVIS"',
            "override fun onStartListening()",
            "override fun onClick()",
            "JarvisTextosDoModo.ehUltron(this)",
            "Tile.STATE_ACTIVE",
            "Tile.STATE_INACTIVE",
            "startActivityAndCollapse",
            "PendingIntent.FLAG_IMMUTABLE",
            "R.drawable.ic_tile_modo",
            "tile.updateTile()",
        ):
            exigir(marca in tile, f"JarvisTileModo.kt sem «{marca}»")
        exigir("Intent(this, MainActivity::class.java)" in tile,
               "o tile precisa abrir o MainActivity")
        exigir("action = ACAO_TILE" in tile,
               "o tile precisa disparar a ação ACAO_TILE")

    atividade = ler(ANDROID / "MainActivity.kt")
    if atividade:
        for marca in (
            'const val ACAO_TILE = "com.jarvis.nova.ACAO_TILE"',
            'ACAO_TILE -> mapOf("acao" to "trocarModoTile", "texto" to "")',
        ):
            exigir(marca in atividade, f"MainActivity.kt sem «{marca}»")

    preparador = ler(APP / "tool" / "prepare_android_sistema.py")
    if preparador:
        for marca in (
            'shutil.copy2(ANDROID / "JarvisTileModo.kt", kotlin / "JarvisTileModo.kt")',
            "SERVICO_TILE",
            'android:name=".JarvisTileModo"',
            'android:permission="android.permission.BIND_QUICK_SETTINGS_TILE"',
            'android:exported="true"',
            "android.service.quicksettings.action.QS_TILE",
            'android:resource="@xml/shortcuts"',
            'if ".JarvisTileModo" not in texto:',
            'n.get(NS + "name") == ".JarvisTileModo"',
            "BIND_QUICK_SETTINGS_TILE",
            "QS_TILE",
            "ic_tile_modo.xml",
        ):
            exigir(marca in preparador,
                   f"prepare_android_sistema.py sem «{marca}»")
        faltando = [a.name for a in sorted(ANDROID.glob("*.kt"))
                    if f'ANDROID / "{a.name}"' not in preparador]
        exigir(not faltando,
               "prepare_android_sistema.py não copia: " + ", ".join(faltando))

    icone = ler(ANDROID / "sistema" / "res" / "drawable" / "ic_tile_modo.xml")
    if icone:
        exigir("<vector" in icone, "o ícone do tile deveria ser um vetor")
        exigir("24dp" in icone, "o ícone do tile deveria ter 24dp")

    strings = ler(ANDROID / "sistema" / "res" / "values" / "jarvis_sistema.xml")
    if strings:
        exigir('<string name="tile_modo_nome">' in strings,
               "falta o nome do tile em jarvis_sistema.xml")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "tile_modo_test.dart")
    if puro:
        for termo in (
            "id do tile no Android",
            "ação Android que o tile dispara",
            "o pedido do tile tem origem própria",
            "no JARVIS o tile mostra JARVIS",
            "no ULTRON o tile mostra ULTRON",
            "no JARVIS a linha de baixo diz o destino",
            "o tile fica ativo no ULTRON",
            "o tile fica inativo no modo neutro do JARVIS",
            "a origem é o tile de configurações",
            "a troca pelo tile não apaga a conversa",
            "no ULTRON o tile volta ao JARVIS",
        ):
            exigir(termo in puro, f"tile_modo_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "troca_ilha_service_test.dart")
    if widget:
        for termo in (
            "o tile abre o takeover com origem própria e grava a persona",
            "no ULTRON o tile volta ao JARVIS",
            "servico.receber('trocarModoTile')",
            "OrigemDaTroca.tileDeConfiguracoes",
        ):
            exigir(termo in widget,
                   f"troca_ilha_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/tile_modo_test.dart" in nucleo,
           "o teste do tile não está em tests/test_dart_core.py")

    sistema = ler(RAIZ / "tests" / "test_sistema_android.py")
    if sistema:
        for termo in (".JarvisTileModo", "BIND_QUICK_SETTINGS_TILE",
                      "QS_TILE", "JarvisTileModo.kt"):
            exigir(termo in sistema,
                   f"tests/test_sistema_android.py sem «{termo}»")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_192.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 192", "TileDoModo", "JarvisTileModo",
                      "Fase 5.5", "ic_tile_modo"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_192-tile-de-configuracoes-rapidas.md")
    if relatorio:
        for termo in ("Fase 5.5", "TileService", "BIND_QUICK_SETTINGS_TILE",
                      "ULTRON", "Limites", "tile_modo"):
            exigir(termo in relatorio, f"relatório 192 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_tile()
    contrato_da_origem()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 192: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 192 — tile de configurações rápidas abre o mesmo takeover "
          "com origem própria e estado por persona.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
