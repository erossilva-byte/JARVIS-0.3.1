"""Bloco 143 — M7: backup e restauração completos.

O que este teste prende:

1. versão 2.3.0 com versionCode 301000 em VERSAO.json, pubspec, package.json e
   app.js — funcionalidade nova anda o segundo número;
2. o núcleo do backup: formato próprio, quatro seções, SHA-256 por seção e do
   conjunto, recusa de arquivo de versão futura e seção sem conferência;
3. a cifra: AES-256-GCM com chave por PBKDF2-SHA256, custo mínimo, senha
   mínima de 8 e recusa de envelope com custo enfraquecido;
4. o serviço: exportar, conferir, restaurar com cópia do estado anterior,
   releitura e comparação do digest depois de escrever, e apagar;
5. a tela: o que entra e o que fica de fora dito antes dos botões, senha
   confirmada, lista de backups, restauração por arquivo e por texto colado;
6. o módulo “Backup e restauração” como pronto, com tela e atalho no app;
7. documentação e suíte: CHANGELOG, LEIA-ME, VERSAO.json e o contrato no
   `test:all`.
"""

from __future__ import annotations

from _versao import atual, pelo_menos

import json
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


# 1. Versão vigente no esquema MAIOR.MÉDIO.CORREÇÃO.
versao = json.loads(ler(RAIZ / "VERSAO.json"))
version, code = atual()
exigir(versao.get("version") == version, "VERSAO.json sem a versão vigente")
exigir(versao.get("versao") == version, "campo 'versao' divergente no VERSAO.json")
exigir(versao.get("versionCode") == code and code >= 301000,
       "versionCode fora da versão vigente")
exigir(versao["versionCode"] > 210000,
       "versionCode menor que o anterior: o Android recusaria a instalação")
exigir(versao.get("androidAppId") == "com.jarvis.nova",
       "appId mudou: isso quebraria a atualização por cima")

pubspec = ler(FLUTTER / "pubspec.yaml")
exigir(pelo_menos(pubspec), "pubspec.yaml abaixo da versão mínima do bloco")
exigir("cryptography:" in pubspec,
       "pubspec sem a dependência de cifra (cryptography)")

pacote = json.loads(ler(RAIZ / "package.json"))
exigir(pacote.get("version") == version, "package.json fora da versão vigente")

app = ler(RAIZ / "app.js")
exigir(("const VERSAO_APP = '%s'" % version) in app, "app.js com VERSAO_APP antigo")

bloqueio = json.loads(ler(RAIZ / "package-lock.json"))
exigir(bloqueio.get("version") == version, "package-lock.json fora da versão vigente")

# 2. Núcleo do backup.
nucleo = ler(LIB / "core" / "backup.dart")
for termo in ("formatoBackup = 'jarvis-backup'", "versaoBackup = 1",
              "secaoPreferencias", "secaoPessoas", "secaoTarefas",
              "secaoCofre", "secoesDoBackup", "jsonCanonico",
              "digestSha256", "montarCargaBackup", "conferirCargaBackup"):
    exigir(termo in nucleo, f"núcleo do backup sem {termo!r}")
exigir("sha256.convert" in nucleo, "o digest não é SHA-256")
exigir("versao > versaoBackup" in nucleo or "arquivo de uma versão mais nova"
       in nucleo.lower() or "versão mais nova" in nucleo.lower(),
       "backup de versão futura não é recusado")

# A lista de preferências é fechada: conversa, memória, histórico e bloqueio
# não são ajuste do app e ficam fora do arquivo.
for prefixo in ("jarvis.humor", "jarvis.personalidade", "jarvis.hotword",
                "jarvis.voz_externa", "jarvis.acessibilidade", "jarvis.zero_key",
                "jarvis.modelo.", "jarvis.consentimento"):
    exigir(f"'{prefixo}'" in nucleo, f"prefixo de preferência {prefixo!r} ausente")
for fora in ("conversa", "memoria", "historico", "bloqueio", "pin"):
    exigir(f"jarvis.{fora}" not in nucleo,
           f"{fora!r} entrou na lista de preferências do backup")

# 3. Cifra do arquivo.
cifra = ler(LIB / "core" / "backup_cifra.dart")
for termo in ("aes-256-gcm", "pbkdf2-sha256", "iteracoesDeBackup",
              "iteracoesMinimas", "iteracoesMaximas",
              "tamanhoMinimoDaSenha = 8", "BackupProtegidoException",
              "AesGcm.with256bits()", "Pbkdf2("):
    exigir(termo in cifra, f"cifra sem {termo!r}")
exigir("iteracoesDeBackup = 120000" in cifra,
       "custo do PBKDF2 abaixo do esperado no arquivo novo")
exigir("envelope.iteracoes < iteracoesMinimas" in cifra,
       "leitura não recusa envelope com custo enfraquecido")
exigir("SecretBoxAuthenticationError" in cifra,
       "senha errada/adulteração não tem tratamento próprio")

# 4. Serviço.
servico = ler(LIB / "services" / "backup_service.dart")
for termo in ("Future<ResultadoExportacao> exportar",
              "Future<ConferenciaBackup> conferirTexto",
              "Future<ConferenciaBackup> conferirArquivo",
              "Future<ResultadoRestauracao> restaurar",
              "Future<bool> apagar", "prefixoDoArquivo"):
    exigir(termo in servico, f"serviço sem {termo!r}")
exigir("conferencia.ok" in servico and "nada foi restaurado" in servico.lower(),
       "restauração não recusa conferência reprovada")
exigir(servico.count("exportar(senha: senha)") >= 1,
       "restauração não grava a cópia do estado atual antes de sobrescrever")
exigir("digestSha256(relido) != esperado" in servico,
       "restauração não relê a seção nem compara o digest depois de escrever")
exigir("while (await destino.exists())" in servico,
       "a cópia pode sobrescrever o arquivo original")
exigir(("versaoApp = '%s'" % version) in servico and ("versionCode = %d" % code) in servico,
       "serviço grava versão antiga no arquivo")

# 5. Tela.
pagina = ler(LIB / "services" / "backup_page.dart")
for chave in ("backup-explicacao", "backup-cifra", "backup-exportar",
              "backup-senha", "backup-senha-repetida", "backup-senha-confirmar",
              "backup-arquivo-nome", "backup-lista-vazia",
              "backup-restaurar-", "backup-apagar-", "backup-texto-colado",
              "backup-conferir-colar", "backup-resumo",
              "backup-confirmar-restauracao", "backup-passo-"):
    exigir(chave in pagina, f"tela sem a chave de teste {chave!r}")
for texto in ("Ficam de fora as conversas", "AES-256-GCM", "cópia do estado"):
    exigir(texto in pagina, f"tela não explica {texto!r}")
exigir("showDialog<String>" in pagina and "As duas senhas não são iguais"
       in pagina, "senha nova não é pedida duas vezes")
exigir(pagina.index("backup-explicacao") < pagina.index("backup-exportar"),
       "o botão de exportar aparece antes da explicação")

# 6. Módulo pronto e caminho de abertura.
modulos = ler(LIB / "core" / "estado_modulos.dart")
exigir("'Backup e restauração'" in modulos, "catálogo sem o módulo de backup")
inicio = modulos.index("'Backup e restauração'")
fim = modulos.find("SituacaoModulo(", inicio + 10)
trecho = modulos[inicio:fim if fim > 0 else inicio + 900]
exigir("estado: EstadoModulo.pronto" in trecho,
       "módulo de backup não está como pronto")
exigir("TelaModulo.backup" in trecho, "módulo de backup não abre tela própria")
exigir("TelaModulo.backup" in ler(LIB / "pages.dart"),
       "pages.dart não abre a tela de backup")
exigir("abrir-backup" in ler(LIB / "pages.dart"),
       "tela de backup sem botão de abertura")
exigir("backup" in ler(LIB / "core" / "pedido_abrir.dart"),
       "pedido por voz não reconhece 'backup'")
exigir("TelaJarvis.backup" in ler(LIB / "services" / "abrir_tela.dart"),
       "abrir_tela.dart não leva à tela de backup")

# 7. Testes do bloco.
for nome in ("backup_test.dart", "backup_cifra_test.dart",
             "backup_service_test.dart", "backup_page_test.dart"):
    exigir((TESTES / nome).is_file(), f"falta o teste {nome}")
nucleo_teste = ler(TESTES / "backup_test.dart")
exigir("conferirCargaBackup" in nucleo_teste and "digest" in nucleo_teste,
       "teste do núcleo não cobre a conferência")
cifra_teste = ler(TESTES / "backup_cifra_test.dart")
exigir("senha errada" in cifra_teste.lower(),
       "teste da cifra não cobre senha errada")
servico_teste = ler(TESTES / "backup_service_test.dart")
exigir("restaurar" in servico_teste and "conferir" in servico_teste,
       "teste do serviço não cobre restaurar/conferir")

# 8. Documentação e suíte.
changelog = ler(RAIZ / "CHANGELOG.md")
exigir("\n## 2.2.0 " in changelog,
       "CHANGELOG perdeu a seção 2.2.0")
for termo in ("backup", "restaura", "aes-256-gcm", "pbkdf2"):
    exigir(termo in changelog.lower(), f"CHANGELOG sem {termo!r} na 2.2.0")
leia = ler(RAIZ / "LEIA-ME.md")
exigir(leia.startswith("# J.A.R.V.I.S. Nova %s" % version),
       "LEIA-ME com título fora da versão vigente")
exigir(("versionCode %d" % code) in leia, "LEIA-ME não explica o versionCode")
exigir("backup" in leia.lower(), "LEIA-ME não fala do backup")
exigir("backup" in (versao.get("status", "") + " " + versao.get("notas", "")).lower(),
       "VERSAO.json sem o backup no status/notas")
exigir("tests/test_bloco_143.py" in pacote["scripts"]["test:all"],
       "package.json não roda tests/test_bloco_143.py no test:all")

print("ok — bloco 143: backup e restauração completos na 2.3.0 (301000)")
