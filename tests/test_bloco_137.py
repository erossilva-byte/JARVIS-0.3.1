"""Bloco 137 — aba Tutorial: chaves, permissões e funções atuais.

Confere, no texto dos arquivos:

1. a aba existe, abre pela gaveta e é ligada na tela inicial;
2. cada link de chave é https, do provedor que o app realmente usa, com o
   mesmo `id` de `aiProviders`, e o provedor sem chave não pede chave;
3. toda permissão listada está declarada no manifesto gerado (sistema ou KWS) —
   é isso que impede o tutorial de prometer permissão que o Android nega;
4. Ligar e SMS entraram no manifesto (mesmo defeito que Contatos tinha);
5. as funções listadas vêm da tabela real de estado, com os três estados;
6. os botões agem de verdade: abrir link, pedir permissão, abrir Ajustes;
7. os testes de tela cobrem link, pedido e a lista;
8. CHANGELOG e LEIA-ME registram a aba.

Não executa Android, Flutter nem rede: é contrato de código.
"""
from __future__ import annotations

import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
CORE = LIB / "core"
SERVICOS = LIB / "services"
TOOL = FLUTTER / "tool"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


conteudo = ler(CORE / "tutorial.dart")
pagina = ler(SERVICOS / "tutorial_page.dart")
gaveta = ler(LIB / "drawer.dart")
inicio = ler(LIB / "home_screen.dart")

# 1. A aba existe e está ligada.
for arquivo in ("tutorial.dart", "tutorial_page.dart"):
    exigir((CORE / arquivo).exists() or (SERVICOS / arquivo).exists(),
           f"{arquivo} não existe")
exigir("const TutorialPage(" in pagina and "class _TutorialPageState" in pagina,
       "sem a tela do tutorial")
exigir("_openTutorial" in inicio and "const TutorialPage()" in inicio,
       "tela inicial não abre o Tutorial")
exigir("onTutorial: _openTutorial" in inicio, "gaveta sem o atalho do Tutorial")
exigir("'Tutorial'" in gaveta and "onTutorial()" in gaveta,
       "gaveta sem o item Tutorial acionando a aba")

# 2. Chaves: https, provedor real e sem chave tratado à parte.
urls = re.findall(r"url: '([^']+)'", conteudo)
exigir(len(urls) >= 5, "menos de cinco links de chave")
for url in urls:
    exigir(url.startswith("https://"), f"link não é https: {url}")

provedores = ler(SERVICOS / "provider_service.dart")
ids_app = set(re.findall(r"^\s+id: '([a-z]+)',", provedores, re.M))
ids_tutorial = set(re.findall(r"^\s+id: '([a-z]+)',", conteudo, re.M))
exigir(ids_tutorial == ids_app,
       f"tutorial e provedores divergem: {sorted(ids_tutorial)} != {sorted(ids_app)}")
exigir("semChave: true" in conteudo, "provedor sem chave não está marcado")
exigir("!link.semChave" in pagina,
       "o provedor sem chave ganharia botão de pegar chave")
exigir("depois de copiar a chave" in conteudo.lower(),
       "sem instrução de onde colar a chave")
exigir("ProviderSettingsPage" in pagina,
       "tutorial não leva à tela de provedores")

# 3. Toda permissão listada existe no manifesto gerado.
manifesto_sistema = ler(TOOL / "prepare_android_sistema.py")
manifesto_kws = ler(TOOL / "prepare_android_kws.py")
declaradas = manifesto_sistema + manifesto_kws
permissoes = re.findall(r"permissaoAndroid: '([^']+)'", conteudo)
exigir(len(permissoes) >= 10, "lista de permissões curta demais")
for permissao in permissoes:
    exigir(permissao in declaradas,
           f"tutorial lista {permissao}, que não está no manifesto gerado")

# 4. SMS continua fora do manifesto (contrato do bloco 117). CALL_PHONE
# entrou no F2 (2.3.0) para ligar de verdade, com confirmação; o tutorial só
# pode listar permissão que existe no manifesto.
for proibida in ("SEND_SMS",):
    exigir(proibida not in manifesto_sistema,
           f"{proibida} voltou ao manifesto gerado")
    exigir(proibida not in conteudo,
           f"tutorial lista a permissão proibida {proibida}")
exigir("CALL_PHONE" in manifesto_sistema,
       "CALL_PHONE deveria estar no manifesto gerado (F2)")
exigir("limitesDeAcao" in conteudo, "tutorial sem a lista do que ele não faz")
for termo in ("discador", "SMS", "acessibilidade"):
    exigir(termo in conteudo.split("limitesDeAcao")[1],
           f"limites de ação sem {termo!r}")
exigir("limitesDeAcao" in pagina, "a tela não mostra o que o app não faz")

# 5. Funções atuais vêm da tabela real.
exigir("situacaoDe(" in pagina, "tutorial não usa a tabela de estado dos módulos")
for estado in ("EstadoModulo.pronto", "EstadoModulo.parcial",
               "EstadoModulo.ausente"):
    exigir(estado in pagina, f"tutorial não trata {estado}")
for texto in ("funciona", "em parte", "não existe"):
    exigir(f"'{texto}'" in pagina, f"rótulo curto '{texto}' ausente")
exigir("modules" in pagina and "catalog.dart" in pagina,
       "tutorial não lista o catálogo de módulos")

# 6. Os botões agem de verdade.
exigir("SistemaAndroid.abrirUrl" in pagina, "link não abre no navegador")
exigir("servico.pedirPermissao" in pagina, "botão não pede a permissão")
exigir("abrirAjustes('app')" in pagina, "sem atalho para os Ajustes do app")
exigir("garantirContatos(context, servico)" in pagina,
       "Contatos não passa pela explicação antes do popup")
exigir("aparelho_service.dart" in pagina and "sistema_android.dart" in pagina,
       "tutorial não usa as pontes reais do aparelho")
exigir("AparelhoIndisponivel" in pagina,
       "fora do Android o tutorial não trata a falta da ponte")
exigir("tutorial-aviso" in pagina, "resultado da ação não aparece na tela")

# 7. Testes de tela.
teste = ler(FLUTTER / "test" / "tutorial_page_test.dart")
for termo in ("tutorial-chave-groq", "tutorial-permitir-microfone",
              "abrirUrl", "pedirPermissao", "1. CHAVES DE IA",
              "2. PERMISSÕES", "3. O QUE ELE NÃO FAZ",
              "4. O QUE O APP FAZ HOJE"):
    exigir(termo in teste, f"teste de tela sem {termo}")

# 8. Documentação.
historico = ler(RAIZ / "CHANGELOG.md")
exigir("Tutorial" in historico.split("## 1.111.0")[0],
       "CHANGELOG da 2.0.0 sem a aba Tutorial")
leia = ler(RAIZ / "LEIA-ME.md")
exigir("Tutorial" in leia.split("## 1.111.0")[0],
       "LEIA-ME sem a aba Tutorial na 2.0.0")

print("ok — bloco 137: Tutorial com chaves, permissões conferidas no manifesto "
      "e funções atuais")
