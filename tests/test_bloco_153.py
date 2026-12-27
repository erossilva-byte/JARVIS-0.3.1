"""Contrato do bloco 153 — correção da palavra de ativação (3.1.0 / 301000).

O que este contrato prende, sem aparelho:

1. as frases do ULTRON usam só tokens que existem no `tokens.txt` do modelo e
   reconstroem a palavra escrita (antes `▁UL` não existia e a linha era
   descartada pelo motor);
2. o serviço Android escolhe as frases gravadas pela persona ativa
   (`jarvis.hotword.linhas` ou `jarvis.hotword.linhas.ultron`), com reserva
   para quem já usava o ULTRON antes da correção;
3. a troca de persona grava as linhas da persona no aparelho e religa o
   detector; a tela mostra a tabela da persona ativa e traduz o nome ouvido;
4. a calibração não começa sem detector disponível nem quando o início falha,
   e pede a palavra da persona (“Jarvis” ou “Ultron”);
5. o motor aceita 16 frases (o mesmo limite do Dart, não 12) e devolve o
   `keywords.txt` dos assets quando a seleção chega vazia ou inválida;
6. uma falha do detector preserva sensibilidade, limiar e contagem de frases no
   diagnóstico da tela;
7. versão, CHANGELOG, LEIA-ME, registro de build e `test:all` estão na 3.1.0.
"""
from __future__ import annotations

from _versao import atual, pelo_menos
import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
ANDROID = APP / "android"
LIB = APP / "lib"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: object, mensagem: str) -> None:
    if not condicao:
        raise SystemExit("FALHOU: " + mensagem)


versao = json.loads(ler(RAIZ / "VERSAO.json"))
pubspec = ler(APP / "pubspec.yaml")
pacote = json.loads(ler(RAIZ / "package.json"))
app_js = ler(RAIZ / "app.js")
indice = ler(RAIZ / "index.html")
changelog = ler(RAIZ / "CHANGELOG.md")
leia = ler(RAIZ / "LEIA-ME.md")
backup = ler(LIB / "services" / "backup_service.dart")

ultron = ler(LIB / "core" / "hotword_ultron.dart")
loja = ler(LIB / "services" / "hotword_store.dart")
persona_store = ler(LIB / "services" / "persona_store.dart")
tela = ler(LIB / "services" / "kws_settings_page.dart")
calibracao = ler(LIB / "core" / "calibracao_ativacao.dart")
controlador = ler(LIB / "services" / "kws_controller.dart")
casa = ler(LIB / "home_screen.dart")
servico = ler(ANDROID / "KwsForegroundService.kt")
motor = ler(RAIZ / "JarvisKwsEngine.java")
fixture = ler(APP / "test" / "fixtures" / "kws" / "tokens.txt")

# 1. Versão, documentação e registro de build.
version, code = atual()
exigir(versao.get("version") == version and versao.get("versionCode") == code,
       "VERSAO.json fora da versão vigente")
exigir(versao.get("versao") == version, "campo 'versao' divergente no VERSAO.json")
exigir(code >= 301000, "versionCode anterior ao mínimo do bloco")
exigir(pelo_menos(pubspec), "pubspec.yaml abaixo da versão mínima do bloco")
exigir(pacote.get("version") == version, "package.json fora da versão vigente")
exigir(("const VERSAO_APP = '%s'" % version) in app_js, "app.js com VERSAO_APP antigo")
exigir(indice.count("v" + version) >= 6, "marcadores do index.html fora da versão vigente")
exigir(("versaoApp = '%s'" % version) in backup and ("versionCode = %d" % code) in backup,
       "backup_service.dart fora da versão vigente")

build = versao.get("build") or {}
exigir(build.get("resultado") == "success",
       "VERSAO.json deveria registrar o build publicado")
exigir(re.fullmatch(r"[0-9a-f]{64}", str(build.get("sha256", ""))) is not None,
       "build publicado sem sha256 de 64 dígitos")
exigir(isinstance(build.get("bytes"), int) and build["bytes"] > 0,
       "build publicado sem tamanho válido")
texto_versao = (versao.get("status", "") + " " + versao.get("notas", "")).lower()
for termo in ("palavra de ativação", "android-v3.1.0",
              "aparelho físico"):
    exigir(termo in texto_versao, f"VERSAO.json não declara {termo!r}")

exigir(changelog.lstrip().startswith("## " + version),
       "CHANGELOG sem a seção da versão vigente no topo")
exigir("## 3.1.0" in changelog, "CHANGELOG perdeu a seção 3.1.0")
secao_changelog = changelog.split("## 3.1.0", 1)[1].split("\n## ", 1)[0].lower()
for termo in ("palavra de ativação", "ultron", "calibra", "16"):
    exigir(termo in secao_changelog,
           f"CHANGELOG da 3.1.0 sem {termo!r}")
exigir(leia.startswith("# J.A.R.V.I.S. Nova " + version),
       "LEIA-ME com título fora da versão vigente")
exigir("## 3.1.0" in leia and "versionCode 301000" in leia,
       "LEIA-ME sem a seção 3.1.0 com o versionCode")
secao_leia = leia.split("## 2.3.1")[0].lower()
for termo in ("palavra de ativação", "ultron", "calibra"):
    exigir(termo in secao_leia, f"LEIA-ME da 3.1.0 sem {termo!r}")

relatorio = RAIZ / "docs" / "relatorios" / "2026-12-18_153-palavra-de-ativacao.md"
exigir(relatorio.is_file(), "relatório do bloco 153 ausente")
for secao in ("## 3. O que foi feito", "## 4. Evidência", "## 6. Não verificado"):
    exigir(secao in ler(relatorio), f"relatório 153 sem a seção {secao}")
exigir("python3 tests/test_bloco_153.py" in pacote["scripts"]["test:all"],
       "test:all não roda o contrato do bloco 153")

# 2. Frases do ULTRON com tokens válidos e que formam a palavra escrita.
vocabulario = set()
for linha in fixture.splitlines():
    partes = linha.strip().split()
    if partes:
        vocabulario.add(partes[0])
exigir(vocabulario, "fixture de tokens vazia")

acentos = str.maketrans("ÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ", "AAAAAEEEEIIIIOOOOOUUUUC")


def letras_da_frase(frase: str) -> str:
    return re.sub(r"[^A-Z]", "", frase.upper().translate(acentos))


frases_ultron = []
for bloco in ultron.split("VarianteHotword(")[1:]:
    trecho = bloco.split("),")[0]
    ident = re.search(r"id:\s*'([^']+)'", trecho)
    if ident is None:
        continue
    frase = re.search(r"frase:\s*'([^']+)'", trecho)
    tokens = re.search(r"tokens:\s*'([^']+)'", trecho)
    exigir(frase is not None and tokens is not None,
           f"variante do ULTRON sem frase/tokens: {trecho.strip()[:80]}")
    frases_ultron.append((ident.group(1), frase.group(1), tokens.group(1),
                          "padrao: true" in trecho))

exigir(len(frases_ultron) >= 4, f"tabela do ULTRON com poucas frases: {len(frases_ultron)}")
ids_ultron = [f[0] for f in frases_ultron]
exigir(len(ids_ultron) == len(set(ids_ultron)),
       "identificador repetido na tabela do ULTRON")
for ident, frase, tokens, _ in frases_ultron:
    for token in tokens.split(" "):
        exigir(token in vocabulario,
               f"token {token!r} de {frase} (ULTRON) não existe no tokens.txt")
    exigir(tokens.replace("▁", "").replace(" ", "").upper() == letras_da_frase(frase),
           f"tokens de {frase} (ULTRON) não formam a palavra")
exigir(all("▁UL" not in tokens for _, _, tokens, _ in frases_ultron),
       "ULTRON voltou a usar o token inexistente ▁UL")
exigir(any("▁A U T RO N" == tokens for _, _, tokens, _ in frases_ultron),
       "ULTRON sem a pronúncia brasileira sem o L (Autron)")
padrao_ultron = {tokens for _, _, tokens, padrao in frases_ultron if padrao}
bloco_padrao = servico.split("private const val LINHAS_ULTRON_PADRAO =")[1]
bloco_padrao = bloco_padrao.split("// Sensibilidade")[0]
texto_padrao = "".join(re.findall(r'"([^"]*)"', bloco_padrao)).replace("\\n", "\n")
linhas_kotlin = [l.strip() for l in texto_padrao.splitlines() if l.strip()]
exigir(set(linhas_kotlin) == padrao_ultron
       and len(linhas_kotlin) == len(padrao_ultron),
       "frases de fábrica do ULTRON no Kotlin diferem da tabela Dart: "
       f"{sorted(linhas_kotlin)} x {sorted(padrao_ultron)}")
exigir("for (final variante in variantes)" in ultron
       and "HotwordPortugues.nomeAmigavel(ouvido)" in ultron,
       "HotwordUltron.nomeAmigavel não confere a própria tabela antes do JARVIS")
teste_ultron = ler(APP / "test" / "hotword_portugues_test.dart")
exigir("HotwordUltron.nomeAmigavel" in teste_ultron
       and "HotwordUltron.variantes" in teste_ultron,
       "teste Dart não confere tokens e nome legível do ULTRON")

# 3. Serviço Android escolhe as frases pela persona gravada.
exigir('CHAVE_HOTWORD_LINHAS_ULTRON = "flutter.jarvis.hotword.linhas.ultron"' in servico,
       "serviço sem a chave das linhas do ULTRON")
exigir('CHAVE_PERSONA = "flutter.jarvis.persona.ativa"' in servico,
       "serviço não lê a persona gravada")
exigir("fun ehUltron(context: Context): Boolean" in servico,
       "serviço sem leitura da persona")
exigir("val chave = if (ul) CHAVE_HOTWORD_LINHAS_ULTRON else CHAVE_HOTWORD_LINHAS" in servico,
       "escolha da chave de frases não segue a persona")
trecho_linhas = servico.split("fun linhasHotwordDe(context: Context): String")[1][:700]
exigir('prefs.getString(chave, "")' in trecho_linhas
       and "if (ul) return LINHAS_ULTRON_PADRAO" in trecho_linhas
       and "CHAVE_HOTWORD_LINHAS_ULTRON" in trecho_linhas
       and "CHAVE_HOTWORD_LINHAS" in trecho_linhas,
       "linhasHotwordDe não usa a chave da persona nem as frases de fábrica do ULTRON")
exigir("outro.ifBlank" not in trecho_linhas and "val reserva" not in trecho_linhas,
       "ULTRON ainda cai nas frases do JARVIS quando a chave dele está vazia")
exigir("quantasHotwordsDe(context: Context): Int" in servico
       and "linhasHotwordDe(context)" in servico,
       "contagem de frases não usa a mesma escolha da persona")

# 4. Troca de persona grava as linhas e religa o detector; tela segue a persona.
exigir("Future<Set<String>> garantirGravado()" in loja,
       "loja sem garantirGravado")
exigir("HotwordStore(persona: persona).garantirGravado()" in persona_store,
       "troca/leitura de persona não garante as linhas de ativação")
exigir("versaoHotwordUltron = '2'" in loja and "novosPadraoUltronVersao2" in loja,
       "loja não acrescenta as pronúncias novas do ULTRON em quem já usava")
exigir("PersonaAtual.atual != antes" in casa
       and casa.count("jarvisKwsController.aplicarHotword()") >= 2,
       "troca de persona não religa o detector com as frases novas")
exigir("import '../core/hotword_ultron.dart';" in tela
       and "import 'persona_store.dart';" in tela,
       "tela não importa a tabela do ULTRON/persona")
exigir("_persona = widget.persona ?? PersonaAtual.atual;" in tela,
       "tela não segue a persona ativa")
exigir("HotwordStore(persona: _persona)" in tela,
       "tela não usa a loja da persona ativa")
exigir("HotwordUltron.variantes" in tela,
       "tela não mostra a tabela do ULTRON")
exigir("'Palavras que acordam o ULTRON'" in tela
       and "'Palavras que acordam o JARVIS'" in tela,
       "título das frases não muda com a persona")
exigir("PersonaAtual.mudancas.addListener(_aoMudarPersona)" in tela,
       "tela não acompanha a troca de persona")
exigir("HotwordUltron.nomeAmigavel(controller.lastWake!)" in tela,
       "última ativação não usa o nome legível do ULTRON")
teste_pagina = ler(APP / "test" / "hotword_page_test.dart")
exigir("Palavras que acordam o ULTRON" in teste_pagina,
       "teste de tela não cobre o modo ULTRON")

# 5. Calibração honesta e com a palavra da persona.
exigir("this.frase = 'Jarvis'" in calibracao and "$frase”" in calibracao,
       "calibração não aceita a palavra da persona")
inicio_cal = tela.split("Future<void> _iniciarCalibracao()")[1][:1500]
exigir("if (!antes.available || !antes.ok)" in inicio_cal
       and "não está disponível" in inicio_cal,
       "calibração começa sem detector disponível")
exigir("if (!controller.status.listening)" in inicio_cal
       and "Não foi possível iniciar o detector para calibrar" in inicio_cal,
       "calibração começa mesmo quando o detector não iniciou")
exigir("frase: _fraseAtivacao" in inicio_cal
       and "String get _fraseAtivacao" in tela,
       "calibração não pede a palavra da persona")

# 6. Motor: limite único de 16 e volta ao keywords.txt dos assets.
exigir("if (lista.size() >= LIMITE_FRASES) break;" in motor,
       "motor ainda corta as frases em 12 em vez do limite de 16")
exigir("lista.size() >= 12" not in motor,
       "motor ainda tem o corte antigo de 12 frases")
exigir("private void restaurarPalavrasChaveDosAssets(File dir)" in motor,
       "motor sem restauração do keywords.txt dos assets")
exigir(motor.count("restaurarPalavrasChaveDosAssets(dir);") >= 3,
       "motor não restaura os assets na seleção vazia/inválida")
exigir("if (validas.isEmpty()) return 0;" not in motor,
       "seleção inválida ainda mantém o arquivo antigo sem restaurar os assets")

# 7. Falha preserva o diagnóstico.
falha = controlador.split("void _fail(Object error)")[1][:900]
for campo in ("sensibilidade: _status.sensibilidade",
              "limiar: _status.limiar",
              "hotword: _status.hotword"):
    exigir(campo in falha, f"_fail não preserva {campo}")
teste_controlador = ler(APP / "test" / "kws_controller_test.dart")
exigir("preserva sensibilidade, limiar e frases" in teste_controlador,
       "teste do controlador não cobre a preservação do diagnóstico")

# 8. Proibições de sempre continuam valendo.
for arquivo, texto in (("KwsForegroundService.kt", servico),
                       ("JarvisKwsEngine.java", motor)):
    exigir("GlobalScope" not in texto, f"{arquivo} usa GlobalScope")
    exigir("Runtime.getRuntime().exec" not in texto, f"{arquivo} executa shell")

print("ok — bloco 153: palavra de ativação corrigida (ULTRON, calibração, motor e diagnóstico)")
raise SystemExit(0)
