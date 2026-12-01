"""Contrato do bloco 150 — núcleo próprio do ULTRON (casca angular).

O que este contrato prende:

1. a tabela do desenho mora num lugar só, no núcleo puro
   (`core/nucleo_visual.dart`): dois estilos, quatro humores cada, formato,
   clarões, partículas e modo econômico — sem Flutter;
2. o ULTRON gira mais rápido que o JARVIS em TODOS os humores, respira
   diferente e respira mais largo; o modo econômico reduz sem apagar;
3. a geometria da casca é OUTRA: 8 pontas, 14 vértices e 32 arestas, contra os
   42 vértices e 120 arestas da esfera geodésica do JARVIS;
4. o desenho do app usa essa geometria no ULTRON (casca, anéis partidos,
   núcleo interno e clarões) e continua desenhando a esfera no JARVIS;
5. a janela flutuante do Android faz o mesmo, lendo a mesma persona, com os
   MESMOS números de cadência e geometria do Dart, e sem quebrar a medição de
   quadros nem o modo econômico;
6. os testes novos estão na esteira.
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


visual = ler(LIB / "core" / "nucleo_visual.dart")
hologram = ler(LIB / "hologram.dart")
previa = ler(LIB / "nucleo" / "nucleo_previa.dart")
kt_nucleo = ler(APP / "android" / "JarvisNucleo.kt")
kt_tema = ler(APP / "android" / "JarvisTema.kt")
pacote = json.loads(ler(RAIZ / "package.json"))

# 1. Tabela no núcleo puro, um lugar só.
for termo in ("enum EstiloNucleo", "enum FormatoNucleo", "enum HumorNucleoVisual",
              "class CadenciaNucleo", "class DesenhoNucleo", "const desenhoJarvis",
              "const desenhoUltron", "desenhoDe", "estiloDaPersona", "estiloDeTema",
              "estiloAtual", "class MalhaAngular", "criarCascaUltron",
              "malhaCascaUltron", "corDoHumor"):
    exigir(termo in visual, f"nucleo_visual.dart sem {termo}")
exigir("package:flutter" not in visual, "o núcleo visual importou Flutter")
exigir(visual.count("HumorNucleoVisual.") >= 8,
       "a tabela não cobre os quatro humores nos dois estilos")


def cadencia_dart(marcador: str) -> dict[str, tuple[float, float, float]]:
    resto = visual.split(marcador, 1)[1]
    bloco = resto.split(");", 1)[0]
    achados = {}
    padrao = (r"HumorNucleoVisual\.(\w+):\s*CadenciaNucleo\(\s*giro:\s*([\d.]+),"
              r"\s*respiro:\s*([\d.]+),\s*amplitude:\s*([\d.]+)\)")
    for humor, giro, respiro, amplitude in re.findall(padrao, bloco):
        achados[humor] = (float(giro), float(respiro), float(amplitude))
    return achados


jarvis = cadencia_dart("const desenhoJarvis")
ultron = cadencia_dart("const desenhoUltron")
for humor in ("espera", "ouvindo", "pensando", "falando"):
    exigir(humor in jarvis, f"cadência do JARVIS sem {humor}")
    exigir(humor in ultron, f"cadência do ULTRON sem {humor}")

# 2. ULTRON mais rápido em todos os humores, respiro próprio.
for humor in ("espera", "ouvindo", "pensando", "falando"):
    exigir(ultron[humor][0] > jarvis[humor][0],
           f"o ULTRON não gira mais rápido que o JARVIS em {humor}")
    exigir(ultron[humor][1] != jarvis[humor][1],
           f"o respiro do ULTRON é cópia do JARVIS em {humor}")
    exigir(ultron[humor][2] >= jarvis[humor][2],
           f"o ULTRON respira menos que o JARVIS em {humor}")

# Formato, clarões e economia declarados na tabela.
exigir("formato: FormatoNucleo.esfera" in visual,
       "o JARVIS deixou de declarar a esfera")
exigir("formato: FormatoNucleo.casca" in visual,
       "o ULTRON não declara a casca angular")
exigir(re.search(r"const desenhoUltron.*?clarao: true", visual, re.S) is not None,
       "o ULTRON não declara clarões")
exigir(re.search(r"const desenhoJarvis.*?clarao: false", visual, re.S) is not None,
       "o JARVIS ganhou clarões")
particulas = re.findall(r"particulas: (\d+)", visual)
eco = re.findall(r"particulasEconomico: (\d+)", visual)
exigir(len(particulas) == 2 and len(eco) == 2, "faltam as contagens de partículas")
for normal, economia in zip(particulas, eco):
    exigir(int(economia) < int(normal), "o modo econômico não reduz partículas")

# 3. Geometria própria, com contagem diferente da esfera.
exigir("const tetraA" in visual and "const tetraB" in visual,
       "a casca não é feita de dois tetraedros")
exigir("malhaCascaUltron = criarCascaUltron()" in visual,
       "a casca não é construída")
for numero, rotulo in (("14", "vértices"), ("32", "arestas"), ("8", "pontas")):
    exigir(numero in visual, f"a casca não declara {rotulo}")
exigir("42" in visual and "120" in visual,
       "o núcleo visual não registra a contagem da esfera geodésica")

# 4. Desenho do app: o ULTRON não passa pela esfera.
for termo in ("_cascaAngular", "_aneisPartidos", "_nucleoInterno", "_claros",
              "FormatoNucleo.casca", "estiloEfetivo", "desenhoDe"):
    exigir(termo in hologram, f"hologram.dart sem {termo}")
inicio = hologram.index("void paint(Canvas canvas, Size size)")
pintura = hologram[inicio:hologram.index("void _fundo(")]
ramo_casca = pintura.split("FormatoNucleo.casca", 1)[1].split("} else {", 1)[0]
exigir("_cascaAngular(" in ramo_casca and "_nucleoInterno(" in ramo_casca,
       "o ramo do ULTRON não desenha a casca e o núcleo interno")
exigir("_esferaGeodesica" not in ramo_casca,
       "a esfera geodésica ainda é o desenho do ULTRON")
exigir("_esferaGeodesica(" in pintura.split("} else {", 1)[1].split("}", 1)[0],
       "o JARVIS perdeu a esfera geodésica")
exigir("if (economico) return;" in hologram,
       "os clarões não respeitam o modo econômico")
# O clarão tem relógio em segundos, e não a fração 0..1 da animação.
exigir("const intervaloClarao = 2.6" in visual
       and "const duracaoClarao = .22" in visual
       and "double? faseDoClarao(double segundos)" in visual,
       "o relógio dos clarões saiu do núcleo visual")
exigir("faseDoClarao(segundos)" in hologram,
       "os clarões não usam o relógio em segundos")
exigir("t / 2.6" not in hologram,
       "os clarões voltaram a contar na fração 0..1 do t")
exigir("final Duration ciclo" in hologram and "double get segundos" in hologram,
       "o painter não converte o ciclo da animação em segundos")
exigir("old.ciclo != ciclo" in hologram,
       "o painter não se redesenha quando o ciclo muda")
exigir("ciclo: giro.duration!" in previa,
       "a prévia não informa o próprio ciclo de 9 s")
exigir("economico ? desenho.particulasEconomico : desenho.particulas" in hologram,
       "o painel do app não usa as contagens da tabela")
exigir("0xFF368BFF" not in hologram,
       "o halo ainda tem o azul fixo do JARVIS")
exigir("HologramPainter" in previa and "fundo: false" in previa,
       "a prévia deixou de usar o desenho do núcleo")
exigir("estilo" not in previa or "HologramPainter(" in previa,
       "a prévia não usa o painter")

# 4b. Respiro, shouldRepaint e marcas de humor (correção da revisão do 4.4).
exigir("const frequenciaRespiro = 1.6" in visual
       and "double respiroDoNucleo(" in visual,
       "o respiro saiu do núcleo visual")
exigir("respiroDoNucleo(segundos, cadencia)" in hologram,
       "o painter do app não usa o respiro do núcleo visual")
exigir("formato == FormatoNucleo.casca ? respiro : 0" not in hologram,
       "só a casca respira no app; o JARVIS ficou parado")
exigir("sin(tempo * 1.6f * respiro)" in kt_nucleo,
       "a janela flutuante mudou a frequência do respiro")
exigir("estiloEfetivo = estilo ?? estiloAtual" in hologram,
       "o painter não resolve o estilo na construção")
exigir("old.estiloEfetivo != estiloEfetivo" in hologram,
       "o shouldRepaint não compara o estilo que cada painter desenhou")
exigir("old._desenho.estilo" not in hologram,
       "o shouldRepaint voltou a ler o estilo ao vivo")
for termo in ("enum FormaMarca", "class MarcasHumor", "marcasEsfera",
              "marcasCasca", "marcasDe", "pontosPoligono"):
    exigir(termo in visual, f"nucleo_visual.dart sem {termo}")
exigir("marcasDe(desenho.formato)" in hologram
       or "marcasDe(formato)" in hologram,
       "as marcas de humor não seguem o formato do desenho")
exigir("FormaMarca.hexagono" in hologram and "_anelMarca(" in hologram,
       "a casca voltou a receber anéis redondos por cima das pontas")

# 5. Kotlin: mesma tabela, mesma geometria, medição intacta.
exigir("internal object DesenhoNucleo" in kt_nucleo, "sem DesenhoNucleo no Kotlin")
exigir("fun cadencia(ultron: Boolean, humor: String)" in kt_nucleo,
       "o Kotlin não escolhe a cadência pelo estilo")
exigir("malhaCascaAngular" in kt_nucleo and "desenharCasca" in kt_nucleo,
       "a janela flutuante não desenha a casca angular")
for termo in ("desenharAneisPartidos", "desenharNucleoInterno",
              "desenharClaraoUltron", "PONTAS_CASCA", "VERTICES_CASCA",
              "ARESTAS_CASCA", "PARTICULAS_ULTRON_ECONOMICO",
              "FRAGMENTOS_ULTRON"):
    exigir(termo in kt_nucleo, f"JarvisNucleo.kt sem {termo}")
exigir("val tetraA = intArrayOf(0, 3, 5, 6)" in kt_nucleo
       and "val tetraB = intArrayOf(1, 2, 4, 7)" in kt_nucleo,
       "a casca do Kotlin não usa os mesmos tetraedros do Dart")
exigir("VERTICES_CASCA = 14" in kt_nucleo and "ARESTAS_CASCA = 32" in kt_nucleo
       and "PONTAS_CASCA = 8" in kt_nucleo,
       "a contagem da casca não bate entre Dart e Kotlin")

# Paridade da tabela: mesmo humor, mesmos números dos dois lados.
def mapa_kt(marcador: str) -> str:
    resto = kt_nucleo.split(marcador, 1)[1]
    return resto.split("\n    )", 1)[0]


kt_ultron = mapa_kt("private val ULTRON = mapOf(")
kt_jarvis = mapa_kt("private val JARVIS = mapOf(")
padrao_kt = (r"HumorNucleo\.(\w+) to Cadencia\(([\d.]+)f, ([\d.]+)f, "
             r"([\d.]+)f\)")
for rotulo, bloco, esperado in (("JARVIS", kt_jarvis, jarvis),
                                ("ULTRON", kt_ultron, ultron)):
    achados = {}
    for humor, giro, respiro, amplitude in re.findall(padrao_kt, bloco):
        achados[humor.lower()] = (float(giro), float(respiro), float(amplitude))
    exigir(len(achados) == 4, f"a cadência {rotulo} do Kotlin está incompleta")
    for humor, valores in esperado.items():
        exigir(humor in achados, f"{rotulo}: Kotlin sem o humor {humor}")
        for i, rotulo_campo in enumerate(("giro", "respiro", "amplitude")):
            exigir(abs(achados[humor][i] - valores[i]) < 1e-4,
                   f"{rotulo}/{humor}: {rotulo_campo} difere entre Dart e Kotlin")

# O desenho lê a persona de tempo em tempo, não a cada quadro, e usa a cor
# com a persona já resolvida.
exigir("ultimoTemaMs" in kt_nucleo and "JarvisTema.ehUltron(context)" in kt_nucleo,
       "o núcleo flutuante não relê a persona")
exigir("JarvisTema.corHumor(ultron, humor)" in kt_nucleo,
       "a cor do desenho não usa a persona resolvida")
exigir("fun corHumor(ultron: Boolean, estado: String)" in kt_tema,
       "falta a versão de corHumor com a persona resolvida")
exigir("if (ultron) {" in kt_nucleo and "desenharEsfera(" in kt_nucleo,
       "o Kotlin perdeu o caminho da esfera do JARVIS")

# Medição e modo econômico continuam como estavam.
for termo in ("fun medicao()", "normalQuadros", "ecoQuadros", "zerarMedicao",
              "fun definirEconomico", "ultimoQuadroEconomico", "saveLayerAlpha"):
    exigir(termo in kt_nucleo, f"medição/economia sem {termo}")
exigir("fun definirHumor(valor: String)" in kt_nucleo,
       "o humor do núcleo flutuante sumiu")
exigir("HumorNucleo.FALANDO" in kt_nucleo,
       "o núcleo perdeu o humor de fala")

# 6. Testes na esteira.
exigir((APP / "test" / "nucleo_ultron_test.dart").is_file(),
       "sem teste Flutter do núcleo do ULTRON")
exigir((APP / "tool" / "nucleo_visual_test.dart").is_file(),
       "sem teste puro do núcleo visual")
exigir("python3 tests/test_bloco_150.py" in pacote["scripts"]["test:all"],
       "test:all não roda o contrato do bloco 150")
dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/nucleo_visual_test.dart" in dart_core,
       "test_dart_core.py não roda o núcleo visual")

print("ok — bloco 150: casca angular do ULTRON nos dois desenhos, cadência igual")
sys.exit(0)
