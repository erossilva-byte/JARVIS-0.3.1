#!/usr/bin/env python3
"""Contrato do Bloco 195 — a pílula respeita tela bloqueada, privacidade e app em foco.

O bloco 194 declarou nos limites que o retrato ainda não tinha tela bloqueada,
microfone/câmera em uso e app em foco. Este bloco fecha esses três:

1. `core/ambiente_da_pilula.dart` traduz o mapa do Android em tela bloqueada,
   app em foco, microfone/câmera em uso e disponibilidade;
2. `LeituraDaPilula.deFontes` recebe o ambiente e repassa para o retrato;
3. `PilulaService` lê o ambiente pelo método `ambiente` do canal da ilha, com
   queda própria, e esconder/indicar privacidade reenvia o retrato;
4. o Android lê tela bloqueada, último pacote da acessibilidade e microfone/
   câmera por AppOps (API 30+), e o preparador copia o `.kt` novo.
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
    ambiente = ler(LIB / "core" / "ambiente_da_pilula.dart")
    if ambiente:
        for marca in (
            "class AmbienteDaPilula",
            "this.telaBloqueada = false,",
            "this.appEmFoco = '',",
            "this.microfoneEmUso = false,",
            "this.cameraEmUso = false,",
            "this.privacidadeDisponivel = false,",
            "static AmbienteDaPilula deMapa(Object? dados)",
            "telaBloqueada: dados['telaBloqueada'] == true,",
            "appEmFoco: pacote,",
            "microfoneEmUso: dados['microfoneEmUso'] == true,",
            "cameraEmUso: dados['cameraEmUso'] == true,",
            "privacidadeDisponivel: dados['privacidadeDisponivel'] == true,",
            "Dart puro",
        ):
            exigir(marca in ambiente, f"ambiente_da_pilula.dart sem «{marca}»")

    leitura = ler(LIB / "core" / "leitura_da_pilula.dart")
    if leitura:
        for marca in (
            "import 'ambiente_da_pilula.dart';",
            "AmbienteDaPilula? ambiente,",
            "telaBloqueada: ambiente?.telaBloqueada ?? false,",
            "appEmFoco: ambiente?.appEmFoco ?? '',",
            "microfoneEmUso: ambiente?.microfoneEmUso ?? false,",
            "cameraEmUso: ambiente?.cameraEmUso ?? false,",
        ):
            exigir(marca in leitura,
                   f"leitura_da_pilula.dart sem «{marca}»")


def contrato_do_servico() -> None:
    ilha = ler(LIB / "services" / "ilha_service.dart")
    if ilha:
        for marca in (
            "import '../core/ambiente_da_pilula.dart';",
            "Future<AmbienteDaPilula> lerAmbiente() async",
            "AmbienteDaPilula.deMapa(await _chamar('ambiente'))",
        ):
            exigir(marca in ilha, f"ilha_service.dart sem «{marca}»")

    servico = ler(LIB / "services" / "pilula_service.dart")
    if servico:
        for marca in (
            "import '../core/ambiente_da_pilula.dart';",
            "Future<AmbienteDaPilula> Function()? lerAmbiente,",
            ".lerAmbiente",
            "AmbienteDaPilula? ambiente;",
            "ambiente = await _lerAmbiente();",
            "ambiente = null;",
            "ambiente: ambiente,",
            "telaBloqueada: _leitura.telaBloqueada,",
            "appEmFoco: _leitura.appEmFoco,",
            "microfoneEmUso: _leitura.microfoneEmUso,",
            "cameraEmUso: _leitura.cameraEmUso,",
        ):
            exigir(marca in servico, f"pilula_service.dart sem «{marca}»")
        exigir(servico.count("catch (_)") >= 4,
               "o ambiente precisa da sua própria queda no lerRetrato")


def contrato_do_android() -> None:
    ambiente = ler(ANDROID / "JarvisAmbiente.kt")
    if ambiente:
        for marca in (
            "object JarvisAmbiente",
            "fun ler(contexto: Context): Map<String, Any>",
            "isKeyguardLocked",
            "JarvisAcessibilidade.pacoteEmFoco()",
            "AppOpsManager.OPSTR_RECORD_AUDIO",
            "AppOpsManager.OPSTR_CAMERA",
            "startWatchingActive(",
            "Build.VERSION_CODES.R",
            '"telaBloqueada" to bloqueada',
            '"appEmFoco" to JarvisAcessibilidade.pacoteEmFoco()',
            '"microfoneEmUso" to (disponivel && microfoneEmUso)',
            '"cameraEmUso" to (disponivel && cameraEmUso)',
            '"privacidadeDisponivel" to disponivel',
        ):
            exigir(marca in ambiente, f"JarvisAmbiente.kt sem «{marca}»")

    atividade = ler(ANDROID / "MainActivity.kt")
    if atividade:
        for marca in (
            '"ambiente" -> result.success(JarvisAmbiente.ler(this))',
            "JarvisIlha.CANAL",
        ):
            exigir(marca in atividade, f"MainActivity.kt sem «{marca}»")

    acessibilidade = ler(ANDROID / "JarvisAcessibilidade.kt")
    if acessibilidade:
        exigir("fun pacoteEmFoco(): String = pacoteAtual" in acessibilidade,
               "JarvisAcessibilidade.kt sem o pacote em foco público")

    preparador = ler(APP / "tool" / "prepare_android_sistema.py")
    if preparador:
        exigir(
            'shutil.copy2(ANDROID / "JarvisAmbiente.kt", kotlin / "JarvisAmbiente.kt")'
            in preparador,
            "prepare_android_sistema.py não copia JarvisAmbiente.kt",
        )


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "ambiente_da_pilula_test.dart")
    if puro:
        for termo in (
            "tela bloqueada vem do Android",
            "app em foco vem do Android",
            "microfone em uso vem do Android",
            "sem mapa não há indicador de privacidade",
            "tela bloqueada esconde a pílula",
            "app de vídeo esconde a pílula",
            "app comum mantém a pílula visível",
            "microfone em uso aparece no indicador",
            "câmera em uso aparece no indicador",
            "indicador de privacidade novo precisa reenviar o retrato",
            "ambiente igual não gasta a ponte",
        ):
            exigir(termo in puro,
                   f"ambiente_da_pilula_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "pilula_service_test.dart")
    if widget:
        for termo in (
            "tela bloqueada e app em vídeo escondem a pílula",
            "microfone em uso aparece no indicador e reenvia o retrato",
            "falha ao ler o ambiente não esconde a pílula nem lança",
            "lerAmbiente:",
            "video_ou_jogo",
            "microfone em uso",
        ):
            exigir(termo in widget, f"pilula_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/ambiente_da_pilula_test.dart" in nucleo,
           "o teste do ambiente da pílula não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_195.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 195", "AmbienteDaPilula", "JarvisAmbiente",
                      "pacoteEmFoco", "lerAmbiente"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_195-pilula-respeita-ambiente.md")
    if relatorio:
        for termo in ("Fase 4", "tela bloqueada", "app em foco",
                      "microfone", "Limites", "AppOps"):
            exigir(termo in relatorio, f"relatório 195 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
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
        print(f"\nBloco 195: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 195 — a pílula esconde na tela bloqueada e em vídeo/jogo, "
          "mostra microfone/câmera em uso e cai no honesto sem o Android.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
