"""Bloco 144 — M8: controle do Windows pelo celular.

O que este teste prende:

1. a lista fechada é **a mesma** nos dois lados (Dart e JS), com os mesmos
   argumentos e as mesmas ações perigosas;
2. o celular recebe a credencial de controle no pareamento, guarda no
   aparelho e recusa credencial torta sem derrubar a leitura;
3. o serviço do celular fala `POST /jarvis/controle`, espera confirmação e
   não inventa sucesso;
4. a tela explica o que falta sem pareamento e escreve os limites;
5. o PC abre o servidor só na LAN, exige token, aplica prazo, `id` único,
   ritmo e confirmação na janela para dormir/desligar;
6. o módulo “Controle do Windows” deixou de ser ausente e abre tela própria,
   também por voz;
7. o contrato roda no `test:all`, junto com o teste Node do servidor.

A versão **não** anda neste bloco de propósito: o dono pediu para juntar as
mudanças e só compilar/publicar quando ele mandar. O bump para 2.2.0 e a seção
nova do CHANGELOG acontecem no passo de publicação.
"""

from __future__ import annotations

import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
TESTES = FLUTTER / "test"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Núcleo do celular.
nucleo = ler(LIB / "core" / "controle_pc.dart")
for termo in ("portaControlePc = 47601", "janelaDoControleSegundos = 60",
              "segundosDeConfirmacao = 30", "class AcaoDoPc",
              "const acoesDoPc", "credencialDeControleDe",
              "pedidoDeControle", "lerRespostaDeControle",
              "EstadoDoControle", "class CredencialDeControle"):
    exigir(termo in nucleo, f"núcleo do controle sem {termo!r}")
exigir("perigosa: true" in nucleo, "nenhuma ação perigosa declarada no celular")

# 2. Lista fechada igual nos dois lados.
servidor = ler(RAIZ / "platforms" / "desktop" / "controle.js")

bloco_js = re.search(r"const ACOES_DO_PC = \{(.*?)\n\};", servidor, re.S)
exigir(bloco_js is not None, "controle.js sem ACOES_DO_PC")
acoes_js = dict(re.findall(r"(\w+): \[([^\]]*)\]", bloco_js.group(1)))
acoes_js = {chave: re.findall(r"'([^']+)'", valores) for chave, valores in acoes_js.items()}

bloco_dart = re.search(r"const acoesDoPc = <AcaoDoPc>\[(.*?)\n\];", nucleo, re.S)
exigir(bloco_dart is not None, "controle_pc.dart sem acoesDoPc")
acoes_dart = {}
for trecho in bloco_dart.group(1).split("AcaoDoPc(")[1:]:
    chave = re.search(r"chave: '([^']+)'", trecho)
    argumentos = re.search(r"argumentos: \{(.*?)\},", trecho, re.S)
    valores = re.findall(r"'([^']+)':", argumentos.group(1)) if argumentos else []
    if chave:
        acoes_dart[chave.group(1)] = valores

exigir(acoes_dart == acoes_js,
       f"lista do celular e do PC divergem:\ncelular={acoes_dart}\nPC={acoes_js}")
exigir(list(acoes_js) == ["midia", "volume", "abrir_programa",
                          "bloquear_tela", "dormir", "desligar"],
       "a lista fechada mudou sem contrato novo")

perigosas_js = re.search(r"const ACOES_PERIGOSAS = \[([^\]]*)\]", servidor)
exigir(perigosas_js is not None, "controle.js sem ACOES_PERIGOSAS")
exigir(re.findall(r"'([^']+)'", perigosas_js.group(1)) == ["dormir", "desligar"],
       "ações perigosas do PC fora do combinado")
for trecho in bloco_dart.group(1).split("AcaoDoPc(")[1:]:
    chave = re.search(r"chave: '([^']+)'", trecho)
    if chave and chave.group(1) in ("dormir", "desligar"):
        exigir("perigosa: true" in trecho,
               f"ação {chave.group(1)} não pede confirmação no celular")

# 3. Credencial no pareamento e armazenamento no aparelho.
servico_pareamento = ler(LIB / "services" / "pareamento_service.dart")
exigir("credencialDeControleDe(corpo['controle'])" in servico_pareamento,
       "o pareamento não lê o bloco de controle enviado pelo PC")
exigir("store" in servico_pareamento and "guardado.salvar" in servico_pareamento,
       "o pareamento não grava no armazenamento")
pareamento_core = ler(LIB / "core" / "pareamento.dart")
exigir("CredencialDeControle? controle" in pareamento_core
       or "final CredencialDeControle? controle" in pareamento_core,
       "RegistroPareamento não guarda a credencial de controle")
exigir("credencialDeControleDe(dados['controle'])" in pareamento_core,
       "o registro não relê a credencial do mapa")
exigir((LIB / "services" / "pareamento_store.dart").is_file(),
       "falta o armazenamento do pareamento")
exigir("jarvis.pareamento.v1" in ler(LIB / "services" / "pareamento_store.dart"),
       "chave de armazenamento do pareamento ausente")

# 4. Serviço e tela do celular.
servico = ler(LIB / "services" / "controle_pc_service.dart")
for termo in ("/jarvis/controle", "Authorization", "credencial.cabecalho",
              "pendente", "consultasMaximas", "_FalhaDeRede"):
    exigir(termo in servico, f"serviço de controle sem {termo!r}")
exigir("aoAguardar" in servico, "o serviço não avisa a tela do pedido pendente")

pagina = ler(LIB / "services" / "controle_pc_page.dart")
for chave in ("controle-pc-estado", "controle-pc-sem-pareamento",
              "controle-pc-sem-credencial", "controle-pc-abrir-pareamento",
              "controle-pc-acao-", "controle-pc-arg-", "controle-pc-confirmar-",
              "controle-pc-resultado", "controle-pc-pendente",
              "controle-pc-limites"):
    exigir(chave in pagina, f"tela de controle sem a chave {chave!r}")
# O “Sem TLS” do bloco 144 virou “canal HTTPS com certificado preso” no bloco
# 145: o limite que a tela precisa declarar é que a rede é local e o desconfiado
# não passa. Não é afrouxamento — é a promessa do bloco seguinte.
for texto in ("lista fechada", "certificado", "aceite"):
    exigir(texto in pagina, f"tela de controle não explica {texto!r}")
exigir("showDialog<bool>" in pagina, "ação perigosa não confirma na tela do celular")

# 5. Servidor do PC.
for termo in ("criarServidorDeControle", "timingSafeEqual", "JANELA_MS = 60000",
              "MAX_POR_MINUTO = 20", "CONFIRMACAO_MS = 30000", "202",
              "enderecoLocal", "arquivoAuditoria", "pedirConfirmacao"):
    exigir(termo in servidor, f"servidor de controle sem {termo!r}")
exigir("/jarvis/controle/" in servidor, "servidor sem rota de consulta")
exigir("fora da rede local" in servidor, "servidor não recusa fora da LAN")

pareamento_pc = ler(RAIZ / "platforms" / "desktop" / "pareamento.js")
exigir("controle: credencialDeControle" in pareamento_pc,
       "o PC não entrega a credencial de controle no pareamento")
exigir("normalizarControle" in pareamento_pc,
       "o PC não valida a credencial que grava")

main_js = ler(RAIZ / "platforms" / "desktop" / "main.js")
exigir("criarServidorDeControle" in main_js, "o app do PC não sobe o servidor de controle")
exigir("executarAcaoDeControle" in main_js, "o app do PC não tem executor de ações")
exigir("pedirConfirmacao" in main_js and "showMessageBox" in main_js,
       "o PC não pede confirmação na janela")
exigir("controle-auditoria.log" in main_js, "o PC não registra o que foi pedido")

# 6. Módulo e caminhos de abertura.
modulos = ler(LIB / "core" / "estado_modulos.dart")
exigir("controlePc" in modulos, "TelaModulo não tem controlePc")
inicio = modulos.index("nome: 'Controle do Windows'")
trecho = modulos[inicio:modulos.index("SituacaoModulo(", inicio)]
exigir("estado: EstadoModulo.pronto" in trecho,
       "módulo de controle não está como pronto")
exigir("TelaModulo.controlePc" in trecho, "módulo de controle não abre tela própria")

exigir("TelaModulo.controlePc" in ler(LIB / "pages.dart"),
       "pages.dart não abre a tela de controle")
exigir("abrir-controle-pc" in ler(LIB / "pages.dart"),
       "a tela de controle não tem botão de abertura")
exigir("TelaJarvis.controlePc" in ler(LIB / "core" / "pedido_abrir.dart"),
       "pedido por voz não reconhece o controle do PC")
exigir("TelaJarvis.controlePc" in ler(LIB / "services" / "abrir_tela.dart"),
       "abrir_tela.dart não leva à tela de controle")
kt_abrir = ler(FLUTTER / "android" / "JarvisAbrirTela.kt")
exigir('"controle_pc"' in kt_abrir, "o Android não mapeia a chave controle_pc")
exigir('"controle do windows"' in kt_abrir, "o Android não reconhece “controle do windows”")
mapa = ler(FLUTTER / "android" / "JarvisMapaVoz.kt")
exigir("TOTAL_TELAS = 38" in mapa, "o total de telas por voz não subiu para 38")

# 7. Testes e suíte.
for nome in ("controle_pc_test.dart", "controle_pc_service_test.dart",
             "controle_pc_page_test.dart", "pareamento_controle_test.dart"):
    exigir((TESTES / nome).is_file(), f"falta o teste {nome}")
exigir((RAIZ / "tests" / "test_controle_pc.js").is_file(),
       "falta o teste Node do servidor de controle")
pagina_teste = ler(TESTES / "controle_pc_page_test.dart")
exigir("controle-pc-confirmar-desligar" in pagina_teste,
       "o teste de tela não cobre a confirmação da ação perigosa")

import json

pacote = json.loads(ler(RAIZ / "package.json"))
suite = pacote["scripts"]["test:all"]
exigir("node tests/test_controle_pc.js" in suite,
       "test:all não roda o teste Node do controle")
exigir("python3 tests/test_bloco_144.py" in suite,
       "test:all não roda tests/test_bloco_144.py")

# 8. Documentação do bloco (sem bump de versão, de propósito).
relatorio = RAIZ / "docs" / "relatorios" / "2026-11-29_144-estado-do-app-e-proximo-bloco.md"
exigir(relatorio.is_file(), "falta o relatório 144")
exigir("Controle do Windows" in ler(relatorio), "relatório não fala do próximo bloco")
changelog = ler(RAIZ / "CHANGELOG.md")
exigir(changelog.lstrip().startswith("## 3.16.0"),
       "o CHANGELOG não deve ganhar seção nova antes da publicação")

print("ok — bloco 144: controle do Windows pelo celular (lista fechada, confirmação no PC)")
