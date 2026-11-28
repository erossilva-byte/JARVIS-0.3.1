"""Bloco 136 — M1 do roteiro: versão 2.0.0 e permissão de Contatos de verdade.

Confere, no texto dos arquivos:

1. versão 2.0.0 com versionCode 200000 em VERSAO.json, pubspec, package.json
   e no núcleo web (VERSAO_APP), com o versionCode maior que o anterior;
2. READ_CONTACTS declarada no manifesto que o app Flutter gera — sem ela o
   Android nega o pedido na hora, sem popup;
3. o app pergunta ao Android se a permissão já existe antes de pedir;
4. a explicação aparece **antes** do popup, em português, dizendo o que é lido
   e que nada sai do aparelho;
5. busca, exportação e o botão “Autorizar contatos” passam pelo mesmo caminho;
6. quando o Android já negou de vez, a tela oferece abrir os Ajustes do app.

Não executa Android, Flutter nem rede: é contrato de código.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
ANDROID = FLUTTER / "android"
TOOL = FLUTTER / "tool"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Versão 2.0.0 no esquema MAIOR.MÉDIO.CORREÇÃO.
versao = json.loads(ler(RAIZ / "VERSAO.json"))
exigir(versao.get("version") == "2.0.0", "VERSAO.json sem a versão 2.0.0")
exigir(versao.get("versao") == "2.0.0", "campo 'versao' divergente no VERSAO.json")
exigir(versao.get("versionCode") == 200000,
       "versionCode diferente de 200000 (200000 = 2×100000)")
exigir(versao.get("androidAppId") == "com.jarvis.nova",
       "appId mudou: isso quebraria a atualização por cima")
exigir(versao["versionCode"] > 111100,
       "versionCode menor que o anterior: o Android recusaria a instalação")

pubspec = ler(FLUTTER / "pubspec.yaml")
exigir("version: 2.0.0+200000" in pubspec, "pubspec.yaml fora da 2.0.0+200000")

pacote = json.loads(ler(RAIZ / "package.json"))
exigir(pacote.get("version") == "2.0.0", "package.json fora da 2.0.0")

app = ler(RAIZ / "app.js")
exigir("const VERSAO_APP = '2.0.0'" in app, "app.js com VERSAO_APP antigo")

bloqueio = json.loads(ler(RAIZ / "package-lock.json"))
exigir(bloqueio.get("version") == "2.0.0", "package-lock.json fora da 2.0.0")

# Nenhum resquício da versão estourada nos campos de versão. As notas do
# VERSAO.json podem citar a 1.111.0 como histórico; o campo não pode.
for caminho in (RAIZ / "package.json", RAIZ / "package-lock.json",
                FLUTTER / "pubspec.yaml", RAIZ / "app.js"):
    exigir("1.111.0" not in ler(caminho), f"{caminho.name} ainda cita 1.111.0")
exigir('"version": "1.111.0"' not in ler(RAIZ / "VERSAO.json"),
       "VERSAO.json ainda declara a versão 1.111.0")

# 2. Permissão declarada no manifesto gerado.
gerador = ler(TOOL / "prepare_android_sistema.py")
exigir("android.permission.READ_CONTACTS" in gerador,
       "manifesto gerado sem READ_CONTACTS: o Android nega sem mostrar popup")
permissao_legado = ler(RAIZ / "patch_manifest.py")
exigir("READ_CONTACTS" in permissao_legado,
       "patch_manifest.py (app Capacitor) perdeu a READ_CONTACTS")

# 3. Estado da permissão consultado antes do pedido.
kotlin = ler(ANDROID / "JarvisAparelho.kt")
exigir('"permissaoConcedida" ->' in kotlin,
       "ponte nativa sem o método permissaoConcedida")
exigir("private fun permissaoConcedida" in kotlin,
       "Kotlin sem a função que confere a permissão")
exigir("READ_CONTACTS" in kotlin, "Kotlin não cita READ_CONTACTS")
exigir("ACTION_APPLICATION_DETAILS_SETTINGS" in kotlin,
       "sem atalho para a tela de permissões do próprio app")

servico = ler(LIB / "services" / "aparelho_service.dart")
exigir("Future<bool> permissaoConcedida(String recurso)" in servico,
       "serviço Dart sem permissaoConcedida")
exigir("'permissaoConcedida'" in servico, "serviço Dart não chama o método nativo")

# 4. Explicação antes do popup, sem jargão.
consulta = ler(LIB / "services" / "permissao_contatos.dart")
exigir("Future<bool> garantirContatos" in consulta,
       "sem o caminho único de pedido de contatos")
exigir("explicacaoContatos" in consulta and "negadoContatos" in consulta,
       "textos de explicação ausentes")
exigir("Antes do popup" in consulta or "antes do popup" in consulta,
       "comentário não registra a ordem explicação → popup")
exigir(consulta.index("explicacaoContatos") < consulta.index("pedirPermissao"),
       "o pedido aparece antes da explicação")
for termo in ("Ajustes", "Permissões", "nenhum contato é enviado",
              "Agora não", "Autorizar"):
    exigir(termo in consulta, f"explicação sem o termo {termo!r}")

# 5. Os três caminhos da tela passam pela explicação.
pagina = ler(LIB / "services" / "aparelho_page.dart")
exigir("permissao_contatos.dart" in pagina, "tela não importa a explicação")
exigir(pagina.count("garantirContatos(context, servico)") >= 3,
       "busca, exportação e botão não pedem a permissão do mesmo jeito")
exigir("servico.pedirPermissao('contatos')" not in pagina,
       "a tela ainda pede a permissão direto, sem explicação")
exigir("Sem acesso aos contatos" in pagina,
       "busca sem permissão ainda pode ser confundida com agenda vazia")
exigir("_exportarContatos" in pagina and "_autorizarContatos" in pagina,
       "tela sem os métodos de exportar/autorizar")
exigir("contato-pedir-permissao" in pagina and "contatos-exportar" in pagina,
       "botões da tela de contatos sumiram")

# 6. Negado de vez: a tela oferece os Ajustes do app.
exigir("abrirAjustes('app')" in consulta,
       "sem oferecer a tela de permissões quando o Android já negou")
exigir('"app" -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)' in kotlin,
       "atalho 'app' não abre a página do aplicativo")

# 7. Documentação da versão.
changelog = ler(RAIZ / "CHANGELOG.md")
exigir(changelog.lstrip().startswith("## 2.0.0"),
       "CHANGELOG sem a seção 2.0.0 no topo")
leia = ler(RAIZ / "LEIA-ME.md")
exigir(leia.startswith("# J.A.R.V.I.S. Nova 2.0.0"),
       "LEIA-ME com título fora da 2.0.0")
exigir(re.search(r"versionCode 200000", leia), "LEIA-ME não explica o versionCode")

print("ok — bloco 136: versão 2.0.0 (200000) e permissão de Contatos com "
      "explicação antes do popup")
