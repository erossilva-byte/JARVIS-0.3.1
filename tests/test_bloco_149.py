"""Contrato do bloco 149 — tema trocável JARVIS azul / ULTRON vermelho.

O que este contrato prende:

1. a paleta mora num lugar só, no núcleo puro, com as cores do JARVIS iguais às
   da 2.2.0 (quem não ativou o ULTRON não vê o app mudar) e um vermelho legível;
2. os nomes de cor do app continuam valendo (`cyan`, `bg`, `panel`, `muted`),
   agora lidos em tempo de execução — não são mais `const`, e o `const` saiu de
   onde a cor é dinâmica;
3. o `ThemeData` da raiz e o tema saem da persona, e a troca avisa a árvore (a
   tela muda sem reiniciar);
4. nenhuma cor da paleta ficou escrita à mão fora de `core/paleta.dart` e do
   espelho Kotlin;
5. o Kotlin acompanha: painel do núcleo flutuante, esfera e notificação usam a
   mesma paleta e a mesma preferência de persona, com os MESMOS hex;
6. o aviso da troca para ULTRON diz que o tema muda, e a suíte roda os testes
   novos.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: object, mensagem: str) -> None:
    if not condicao:
        raise SystemExit("FALHOU: " + mensagem)


paleta = ler(LIB / "core" / "paleta.dart")
ui = ler(LIB / "ui_common.dart")
tema = ler(LIB / "tema.dart")
principal = ler(LIB / "main.dart")
gaveta = ler(LIB / "drawer.dart")
hologram = ler(LIB / "hologram.dart")
armazem = ler(LIB / "services" / "persona_store.dart")
persona = ler(LIB / "core" / "persona.dart")
kt_tema = ler(APP / "android" / "JarvisTema.kt")
kt_nucleo = ler(APP / "android" / "JarvisNucleo.kt")
kt_servico = ler(APP / "android" / "KwsForegroundService.kt")
pacote = json.loads(ler(RAIZ / "package.json"))

# 1. Paleta única e completa no núcleo puro.
for termo in ("enum TemaDoApp", "class Paleta", "const paletaJarvis",
              "const paletaUltron", "paletaDe", "temaDaPersona",
              "personaDoTema", "class PaletaAtual", "razaoDeContraste"):
    exigir(termo in paleta, f"paleta.dart sem {termo}")
exigir("package:flutter" not in paleta, "a paleta do núcleo importou Flutter")
for hexa in ("0xFF55DFFF", "0xFF050A12", "0xFF0B1725", "0xFF8CA5B9"):
    exigir(hexa in paleta, f"cor do JARVIS fora da paleta: {hexa}")
exigir(re.search(r"paletaJarvis = Paleta\((?:[^)]*nucleoFalando: 0xFF)", paleta)
       is not None, "paleta do JARVIS incompleta")
exigir(paleta.count("Paleta(") >= 2, "falta uma das duas paletas")


def campos(texto: str, marcador: str) -> dict[str, int]:
    resto = texto.split(marcador, 1)[1]
    bloco = resto.split(");", 1)[0]
    achados = {}
    for nome, valor in re.findall(r"(\w+)\s*[:=]\s*0x([0-9A-Fa-f]{8})", bloco):
        achados[nome] = int(valor, 16)
    return achados


def lum(cor: int) -> float:
    def canal(v: int) -> float:
        v = v / 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4

    return (0.2126 * canal((cor >> 16) & 0xFF)
            + 0.7152 * canal((cor >> 8) & 0xFF)
            + 0.0722 * canal(cor & 0xFF))


def contraste(a: int, b: int) -> float:
    x, y = lum(a), lum(b)
    maior, menor = max(x, y), min(x, y)
    return (maior + 0.05) / (menor + 0.05)


azul = campos(paleta, "const paletaJarvis")
vermelho = campos(paleta, "const paletaUltron")
for nome in ("primaria", "fundo", "painel", "fraco", "erro", "nucleoOuvindo",
             "nucleoPensando", "nucleoFalando"):
    exigir(nome in azul, f"paleta do JARVIS sem {nome}")
    exigir(nome in vermelho, f"paleta do ULTRON sem {nome}")
    exigir(azul[nome] != vermelho[nome], f"as duas paletas repetem {nome}")
exigir(azul["primaria"] == 0xFF55DFFF and azul["fundo"] == 0xFF050A12,
       "a paleta do JARVIS deixou de ser a da 2.2.0")
exigir(vermelho["primaria"] >> 16 & 0xFF > 200,
       "a primária do ULTRON não é vermelha")
exigir(contraste(vermelho["primaria"], vermelho["fundo"]) >= 4.5,
       "a primária do ULTRON não tem contraste sobre o fundo")
exigir(contraste(vermelho["fraco"], vermelho["fundo"]) >= 4.5,
       "o texto fraco do ULTRON não tem contraste sobre o fundo")

# 2. Nomes antigos preservados, agora lidos da paleta; const removido do lugar
#    onde a cor passou a ser dinâmica.
for termo in ("Color get cyan", "Color get bg", "Color get panel",
              "Color get muted"):
    exigir(termo in ui, f"ui_common sem o getter {termo}")
exigir("const cyan" not in ui, "cyan voltou a ser const")
exigir("PaletaAtual.atual" in ui, "as cores da interface não leem a paleta")
ruins = []
for arquivo in LIB.rglob("*.dart"):
    if arquivo.name == "paleta.dart":
        continue
    texto = ler(arquivo)
    if re.search(r"const\s+\w*TextStyle\([^;]{0,80}\bcyan\b", texto):
        ruins.append(str(arquivo.relative_to(APP)))
exigir(not ruins, "const com cor dinâmica sobrou em: " + ", ".join(ruins[:3]))

# 3. Tema pela persona, com aviso para a árvore.
exigir("temaDoApp" in tema and "seedColor" in tema,
       "o tema do Material não vem da paleta")
exigir("temaDoApp(persona)" in principal,
       "a raiz do app não usa o tema da persona")
exigir("PersonaAtual.mudancas" in principal and "ValueListenableBuilder" in principal,
       "a raiz não escuta a troca de persona")
exigir("seedColor: cyan" not in principal, "a raiz ainda usa o azul fixo")
exigir("PaletaAtual.definirPorPersona" in armazem,
       "a troca de persona não atualiza a paleta")
exigir(armazem.count("PaletaAtual.definirPorPersona") >= 2,
       "carregar e trocar deveriam atualizar a paleta")
exigir("backgroundColor: panel" in gaveta, "a gaveta manteve a cor fixa")
exigir("0xFF080F1B" not in gaveta, "a cor fixa antiga da gaveta voltou")
exigir("PaletaAtual.atual" in hologram,
       "a prévia do núcleo não segue a paleta")
exigir("tema" in persona.split("oQueMudaNoUltron")[1][:600],
       "o aviso da troca não diz que o tema muda")

# 4. Nenhuma cor da paleta espalhada pelo Flutter.
cores = {f"0x{valor:08X}": nome
         for nome, valor in list(azul.items()) + list(vermelho.items())}
espalhadas = []
for arquivo in LIB.rglob("*.dart"):
    if arquivo.name == "paleta.dart":
        continue
    texto = ler(arquivo).upper()
    for hexa in cores:
        if hexa in texto:
            espalhadas.append(f"{hexa} em {arquivo.relative_to(APP)}")
exigir(not espalhadas, "cor da paleta escrita à mão: " + "; ".join(espalhadas[:3]))

# 5. Kotlin: mesma paleta, mesma persona, painel, esfera e notificação.
exigir("object JarvisTema" in kt_tema, "sem JarvisTema no Kotlin")
exigir("flutter.jarvis.persona.ativa" in kt_tema,
       "o Kotlin não lê a persona gravada pelo Flutter")
# O Kotlin chama as cores do núcleo pelo humor; o Dart usa o prefixo nucleo.
NOME_KT = {
    "primaria": "primaria", "fundo": "fundo", "painel": "painel",
    "fraco": "fraco", "erro": "erro", "nucleoOuvindo": "ouvindo",
    "nucleoPensando": "pensando", "nucleoFalando": "falando",
}
for nome, valor in azul.items():
    exigir(f"{NOME_KT[nome].upper()} = 0X{valor:08X}" in kt_tema.upper(),
           f"o azul do Kotlin não bate com o Dart em {nome}")
for nome, valor in vermelho.items():
    exigir(f"{NOME_KT[nome].upper()} = 0X{valor:08X}" in kt_tema.upper(),
           f"o vermelho do Kotlin não bate com o Dart em {nome}")
exigir("JarvisTema.atual(" in kt_nucleo and "JarvisTema.borda(" in kt_nucleo,
       "o painel do núcleo flutuante não segue o tema")
exigir("JarvisTema.corHumor(" in kt_nucleo,
       "a esfera do núcleo flutuante não segue o tema")
exigir("0x5535E6FF" not in kt_nucleo and "0xFF7DE9FF" not in kt_nucleo,
       "cor fixa antiga do painel do núcleo voltou")
exigir("setColor(JarvisTema.atual(this).primaria)" in kt_servico,
       "a notificação não segue o tema")

# 6. Testes na esteira.
exigir((APP / "test" / "paleta_tema_test.dart").is_file(),
       "sem teste Flutter da paleta/tema")
exigir((APP / "tool" / "paleta_test.dart").is_file(),
       "sem teste puro da paleta")
exigir("python3 tests/test_bloco_149.py" in pacote["scripts"]["test:all"],
       "test:all não roda o contrato do bloco 149")
dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/paleta_test.dart" in dart_core,
       "test_dart_core.py não roda a paleta")

print("ok — bloco 149: paleta única, tema pela persona e Kotlin acompanhando")
sys.exit(0)
