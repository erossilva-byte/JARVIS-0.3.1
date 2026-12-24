#!/usr/bin/env python3
"""Contrato da Fase 6 — imagens na conversa.

Fase 6 do roteiro:
1. Blocos de conversa (`texto`, `imagem`, `cartao`) com migração transparente
   do JSON antigo (só `texto`): `core/mensagem_blocos.dart` e `core/conversa.dart`.
2. Anexo de imagem: validação (JPEG/PNG/WebP, até 6 MB, até 3 por mensagem),
   miniatura local (512 px) em `getApplicationSupportDirectory()/conversa_anexos`,
   nome de arquivo seguro e texto alternativo: `core/anexo.dart`.
3. Serviços: `AnexoStore`, `AnexoService` (decodifica com `package:image`,
   miniatura + bytes de envio só em memória; imagem antiga não é reenviada),
   `BlocoImagemView`/`BlocoCartaoView`/`BlocosDaMensagem` e `CompositorAnexo`
   (galeria/câmera, prévia, remoção, limite de 3, aviso sem consentimento).
4. Chat: `_enviar` aceita anexo sem texto; persiste a mensagem antes do
   provedor; sem consentimento responde `avisoSemConsentimento`; com
   consentimento analisa via `VisaoService`. Palco: pergunta do usuário +
   até 3 cartões no histórico, com cache de 24 h (`jarvis.palco.cache.v1`) e
   miniaturas locais. Sem página nova (imagem ampliada é diálogo).
5. Testes Dart puros registrados em `tests/test_dart_core.py`; contrato em
   `npm run test:all`. Miniaturas ficam fora do backup.
6. Fechamento: versão 3.13.0 (313000), maior que 311000 da 3.11.0; build
   pendente sem APK compilado; CHANGELOG abre em `## 3.13.0`; relatório de
   fechamento presente.
"""
from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
TESTES = RAIZ / "tests"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


# ---------------------------------------------------------------- Núcleo puro
anexo = ler(LIB / "core" / "anexo.dart")
for termo, desc in (
    ("anexoTamanhoMaximo = 6 * 1024 * 1024", "limite de 6 MB"),
    ("anexoLadoMiniatura = 512", "miniatura de 512 px"),
    ("anexosPorMensagem = 3", "limite de 3 anexos por mensagem"),
    ("mimesDeAnexo", "lista de mimes aceitos"),
    ("image/jpeg", "JPEG aceito"),
    ("image/png", "PNG aceito"),
    ("image/webp", "WebP aceito"),
    ("validarAnexoBytes", "validação com recusa explicada"),
    ("calcularMiniatura", "cálculo de miniatura"),
    ("nomeArquivoSeguro", "nome de arquivo seguro"),
    ("idLocalDeAnexo", "id local do anexo"),
    ("textoAlternativoDeImagem", "texto alternativo"),
    ("avisoSemConsentimento", "aviso sem consentimento"),
    ("explicacaoSemAnalise", "explicação de recusa"),
    ("imagemEmBase64", "imagem em base64"),
):
    exigir(termo in anexo, f"anexo.dart sem {desc}")
for proibido in ("getApplicationSupportDirectory", "http.", "SharedPreferences"):
    exigir(proibido not in anexo, f"anexo.dart (puro) não pode usar {proibido}")

blocos = ler(LIB / "core" / "mensagem_blocos.dart")
for termo, desc in (
    ("enum TipoBloco", "tipos de bloco"),
    ("enum OrigemImagem", "origem da imagem"),
    ("sealed class BlocoConversa", "bloco selado"),
    ("class BlocoTexto", "bloco de texto"),
    ("class BlocoImagem", "bloco de imagem"),
    ("class BlocoCartao", "bloco de cartão"),
    ("blocosParaJson", "blocos para JSON"),
    ("blocosDeJson", "blocos do JSON"),
    ("mensagemDeBlocosLegado", "mensagem antiga vira bloco de texto"),
    ("migrarBlocosDaMensagem", "migração do JSON antigo"),
    ("textoDeBlocos", "texto dos blocos"),
    ("descricaoDaImagemParaModelo", "descrição para o modelo"),
    ("resumoDoCartao", "resumo do cartão"),
    ("conteudoParaProvedor", "conteúdo para o provedor"),
    ("mensagensParaProvedor", "mensagens para o provedor"),
    ("jsonDeMigracao", "JSON de conferência da migração"),
):
    exigir(termo in blocos, f"mensagem_blocos.dart sem {desc}")
for origem in ("anexo", "galeria", "camera", "palco", "gerada"):
    exigir(origem in blocos, f"OrigemImagem sem {origem}")
exigir("image_url" in blocos, "provedor com imagem usa image_url")
exigir("permitirImagem" in blocos, "só o turno autorizado leva imagem")
exigir("data URI" in blocos or "data:" in blocos, "imagem vira data URI")

conversa = ler(LIB / "core" / "conversa.dart")
for termo, desc in (
    ("import 'mensagem_blocos.dart'", "conversa importa os blocos"),
    ("List<BlocoConversa> blocos", "mensagem com blocos"),
    ("bool get temImagem", "consulta temImagem"),
    ("bool get temCartao", "consulta temCartao"),
    ("List<BlocoConversa> get todosOsBlocos", "todosOsBlocos"),
    ("textoParaHistorico", "texto para título/histórico"),
    ("migrarBlocosDaMensagem(bruto)", "leitura de JSON antigo e novo"),
    ("if (blocos.isNotEmpty) 'blocos'", "grava blocos só quando existem"),
    ("Set<String> get idsDeImagem", "ids de imagem para limpeza de órfãs"),
    ("tituloDe(mensagem.textoParaHistorico)", "título usa texto dos blocos"),
):
    exigir(termo in conversa, f"conversa.dart sem {desc}")

palco_chat = ler(LIB / "core" / "palco_chat.dart")
for termo, desc in (
    ("miniaturaSegura", "URL de miniatura segura (https)"),
    ("cartoesDoPalco", "itens do palco viram cartões"),
    ("limite = 3", "limite de 3 cartões"),
    ("fraseDosCartoes", "frase curta dos cartões"),
    ("pedidoEntraNoChat", "pedido do palco entra no chat"),
    ("chaveCacheDoPalco", "chave do cache do palco"),
    ("chaveMiniaturaDoPalco", "chave da miniatura local"),
    ("validadeCacheDoPalco = Duration(hours: 24)", "cache válido por 24 h"),
    ("cacheDoPalcoValido", "validade do cache"),
    ("itemPalcoParaJson", "item do palco para JSON"),
    ("itemPalcoDeJson", "item do palco do JSON"),
):
    exigir(termo in palco_chat, f"palco_chat.dart sem {desc}")

palco_core = ler(LIB / "core" / "palco.dart")
exigir("miniaturaLocal" in palco_core,
       "ItemPalco precisa do campo miniaturaLocal")

# ----------------------------------------------------------------- Serviços
store = ler(LIB / "services" / "anexo_store.dart")
for termo, desc in (
    ("getApplicationSupportDirectory", "pasta de suporte do app"),
    ("/conversa_anexos", "pasta própria das miniaturas"),
    ("salvarMiniatura", "gravar miniatura"),
    ("lerMiniatura", "ler miniatura"),
    ("lerArquivo", "ler miniatura por caminho"),
    ("existe", "existência"),
    ("apagar", "apagar uma miniatura"),
    ("idsNoDisco", "listar ids no disco"),
    ("limparOrfas", "apagar órfãs"),
    ("tamanhoTotalBytes", "tamanho em disco"),
    ("apagarTudo", "apagar tudo"),
):
    exigir(termo in store, f"anexo_store.dart sem {desc}")

servico = ler(LIB / "services" / "anexo_service.dart")
for termo, desc in (
    ("package:image/image.dart", "decodificação com package:image"),
    ("prepararAnexo", "preparar anexo"),
    ("validarAnexoBytes", "validação antes de decodificar"),
    ("calcularMiniatura", "miniatura 512 px"),
    ("encodeJpg", "JPEG da miniatura"),
    ("copyResize", "redimensionamento"),
    ("1024", "bytes de envio até 1024 px"),
    ("removerMiniatura", "remover miniatura"),
    ("limparOrfasDasConversas", "limpeza de órfãs das conversas"),
    ("palco-", "preserva miniaturas do palco"),
):
    exigir(termo in servico, f"anexo_service.dart sem {desc}")

tela = ler(LIB / "services" / "bloco_conversa.dart")
for termo, desc in (
    ("class BlocoImagemView", "vista de imagem"),
    ("class BlocoCartaoView", "vista de cartão"),
    ("class BlocosDaMensagem", "blocos da mensagem"),
    ("Image.memory", "miniatura local"),
    ("Image.network", "imagem por rede"),
    ("Image.file", "miniatura local do cartão"),
    ("Imagem indisponível", "estado de erro"),
    ("carregando", "estado de carregamento"),
    ("Semantics", "texto alternativo para leitor de tela"),
    ("mostrarImagemAmpliada", "imagem ampliada em diálogo"),
    ("showDialog", "diálogo (sem página nova)"),
    ("rodapeFonte", "fonte e licença"),
):
    exigir(termo in tela, f"bloco_conversa.dart sem {desc}")
for chave in ("imagem-placeholder", "imagem-erro", "imagem-memoria"):
    exigir(chave in tela, f"bloco_conversa.dart sem chave {chave}")

compositor = ler(LIB / "services" / "compositor_anexo.dart")
for termo, desc in (
    ("class CompositorAnexo", "compositor de anexos"),
    ("anexo-galeria", "botão da galeria"),
    ("anexo-camera", "botão da câmera"),
    ("anexo-preview", "pré-visualização"),
    ("anexo-remover", "remover anexo"),
    ("anexo-aviso-sem-consentimento", "aviso sem consentimento"),
    ("anexo-autorizar-visao", "atalho para autorizar"),
    ("anexo-erro", "erro explicado"),
    ("anexosPorMensagem", "limite de anexos"),
    ("onChanged", "devolve a lista atualizada"),
    ("onBytes", "devolve os bytes de envio em memória"),
):
    exigir(termo in compositor, f"compositor_anexo.dart sem {desc}")

palco_service = ler(LIB / "services" / "palco_service.dart")
for termo, desc in (
    ("jarvis.palco.cache.v1", "chave do cache do palco"),
    ("chaveCacheDoPalco", "chave por tipo+consulta"),
    ("cacheDoPalcoValido", "validade de 24 h"),
    ("validarAnexoBytes", "miniatura baixada é imagem válida"),
    ("limiteMiniaturaBytes", "limite de tamanho da miniatura"),
    ("salvarMiniatura", "guarda miniatura no AnexoStore"),
    ("miniaturaLocal", "cartão com miniatura local"),
    ("ultimoDoCache", "marca de resposta do cache"),
    ("ultimoVencido", "marca de cache vencido usado offline"),
    ("forcar", "permite forçar busca nova"),
):
    exigir(termo in palco_service, f"palco_service.dart sem {desc}")

conversa_store = ler(LIB / "services" / "conversa_store.dart")
exigir("limparOrfasDasConversas" in conversa_store,
       "conversa_store.dart precisa limpar miniaturas órfãs ao apagar")

backup = ler(LIB / "services" / "backup_service.dart") + \
    ler(LIB / "core" / "backup.dart")
exigir("conversa_anexos" not in backup,
       "miniaturas de anexo ficam fora do backup")

# ------------------------------------------------------------------ Conversa
voz = ler(LIB / "services" / "voice_conversation_page.dart")
for termo, desc in (
    ("AnexoService", "serviço de anexo no chat"),
    ("_anexos", "lista de anexos em construção"),
    ("_bytesDeAnexo", "bytes de envio só em memória"),
    ("_consentimentoVisao", "consentimento de visão na tela"),
    ("ConsentimentoVisao.ler()", "lê o consentimento antes de enviar"),
    ("CompositorAnexo(", "compositor acima do campo de texto"),
    ("BlocosDaMensagem(", "blocos desenhados na bolha"),
    ("_enviarComAnexos", "envio com anexo"),
    ("avisoSemConsentimento", "resposta sem consentimento"),
    ("VisaoService(secrets: PlatformSecretStore())",
     "análise pela visão configurada"),
    ("explicacaoSemAnalise", "recusa explicada"),
    ("_inserirCartoesDoPalco", "cartões do palco no histórico"),
    ("cartoesDoPalco(", "conversão em até 3 cartões"),
    ("fraseDosCartoes(", "frase curta dos cartões"),
    ("_abrirCartao", "abrir cartão"),
):
    exigir(termo in voz, f"voice_conversation_page.dart sem {desc}")
exigir("if ((texto.isEmpty && _anexos.isEmpty) || enviando) return;" in voz,
       "enviar precisa aceitar anexo sem texto")
exigir("_enviarComAnexos(texto, List<BlocoImagem>.of(_anexos))" in voz,
       "_enviar precisa encaminhar anexos antes do provedor de texto")
exigir("await _persistir();" in voz.split("Future<void> _enviarComAnexos")[1][:4000],
       "mensagem com imagem precisa ser persistida antes do provedor")
exigir("PalcoPage(pedidoInicial: palco)" in voz,
       "tela do palco continua abrindo (comportamento anterior)")
exigir("imageUrl" not in voz and "image_url" not in voz,
       "o provedor de conversa é só texto: imagem vai pela visão")

# Páginas novas: nenhuma nesta fase (imagem ampliada é diálogo).
novas_paginas = [p.name for p in (LIB / "services").glob("*_page.dart")
                 if p.name in ("galeria_page.dart", "imagem_page.dart",
                               "anexo_page.dart", "conversa_anexo_page.dart")]
exigir(not novas_paginas, f"Fase 6 não cria página nova: {novas_paginas}")

# ------------------------------------------------------------------- Testes
dart_core = ler(TESTES / "test_dart_core.py")
for nome, rotulo in (
    ("tool/anexo_test.dart", "anexo"),
    ("tool/mensagem_blocos_test.dart", "mensagem em blocos"),
    ("tool/palco_chat_test.dart", "palco no chat"),
):
    exigir(nome in dart_core, f"{nome} precisa estar em tests/test_dart_core.py")
    exigir((APP / nome).is_file(), f"{nome} ausente")

pacote = json.loads(ler(RAIZ / "package.json"))
test_all = pacote.get("scripts", {}).get("test:all", "")
exigir("tests/test_fase_6.py" in test_all,
       "tests/test_fase_6.py precisa rodar em npm run test:all")
exigir("tests/test_fase_5.py" in test_all,
       "tests/test_fase_5.py precisa continuar em npm run test:all")
exigir(test_all.index("tests/test_fase_5.py") <
       test_all.index("tests/test_fase_6.py"),
       "test_fase_6.py roda depois de test_fase_5.py")

# ------------------------------------------------------------------- Docs
exigir((RAIZ / "docs" / "FASE-6-IMAGENS-NA-CONVERSA.md").is_file(),
       "documento da Fase 6 ausente")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-6.md").is_file(),
       "relatório da Fase 6 ausente")

# Fechamento da Fase 6: versão 3.13.0 / 313000, build pendente.
versao = json.loads(ler(RAIZ / "VERSAO.json"))
exigir(versao.get("version") == "3.13.0",
       "versão precisa ser 3.13.0 (fechamento da Fase 6)")
exigir(versao.get("versionCode") == 313000,
       "versionCode precisa ser 313000 (fechamento da Fase 6)")
exigir(versao.get("build", {}).get("resultado") == "pendente",
       "build 3.13.0 precisa ficar pendente sem APK compilado")
exigir(ler(RAIZ / "CHANGELOG.md").lstrip().startswith("## 3.13.0"),
       "CHANGELOG.md precisa abrir com a seção 3.13.0")
exigir((RAIZ / "docs" / "relatorios" /
       "2026-12-24_fase-6-fechamento.md").is_file(),
       "relatório de fechamento da Fase 6 ausente")
exigir("version: 3.13.0+313000" in ler(APP / "pubspec.yaml"),
       "pubspec.yaml precisa dizer 3.13.0+313000")
exigir('"version": "3.13.0"' in ler(RAIZ / "package.json"),
       "package.json precisa dizer 3.13.0")

if falhas:
    for f in falhas:
        if f:
            print(f"FALHA: {f}")
    print(f"\nFase 6: {len(falhas)} problema(s).")
    raise SystemExit(1)
print("OK: Fase 6 — imagens na conversa (blocos com migração, anexo com "
      "miniatura local, consentimento da visão, cartões do palco com cache "
      "de 24 h, testes puros e documentação).")
