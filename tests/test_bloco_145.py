"""Contrato do bloco 145 — TLS no pareamento celular ↔ PC e descoberta na LAN.

O que este contrato prende, sem aparelho e sem rede:

1. o canal do celular e o canal de controle do PC só sobem com TLS;
2. a credencial de controle carrega a impressão do certificado do PC, e sem ela
   o celular não controla nada;
3. a impressão é conferida dos dois lados (celular prende a do PC, PC prende a
   do celular);
4. o anúncio de descoberta usa a mesma porta, o mesmo tipo e a mesma validade
   nos dois lados, e não carrega código nem token;
5. ninguém voltou a falar HTTP puro no caminho de pareamento/controle.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def ler(caminho: str) -> str:
    return (RAIZ / caminho).read_text(encoding="utf-8")


def exigir(condicao: object, mensagem: str) -> None:
    if not condicao:
        raise SystemExit("FALHOU: " + mensagem)


dart_pareamento = ler("flutter_app/lib/services/pareamento_service.dart")
dart_certificado = ler("flutter_app/lib/core/certificado.dart")
dart_controle = ler("flutter_app/lib/core/controle_pc.dart")
dart_servico = ler("flutter_app/lib/services/controle_pc_service.dart")
dart_anuncio = ler("flutter_app/lib/core/anuncio.dart")
dart_estado = ler("flutter_app/lib/core/estado_modulos.dart")

js_pareamento = ler("platforms/desktop/pareamento.js")
js_controle = ler("platforms/desktop/controle.js")
js_certificado = ler("platforms/desktop/certificado.js")
js_descoberta = ler("platforms/desktop/descoberta.js")
js_main = ler("platforms/desktop/main.js")
js_painel = ler("pareamento.js")
index_html = ler("index.html")
app_js = ler("app.js")
pacote = ler("package.json")

# 1. TLS de verdade nos dois servidores.
exigir("HttpServer.bindSecure" in dart_pareamento,
       "o canal do celular não usa bindSecure")
exigir("useCertificateChainBytes" in dart_pareamento and
       "usePrivateKeyBytes" in dart_pareamento,
       "o celular não entrega certificado e chave ao servidor TLS")
exigir("https.createServer" in js_controle,
       "o servidor de controle do PC não abre HTTPS")
exigir("opcoes.tls" in js_controle and "certificadoPem" in js_controle,
       "o servidor de controle não recebe certificado")
exigir("tls: {" in js_main and "certificadoDoPC()" in js_main,
       "o app do PC não liga o certificado ao servidor de controle")
exigir("gerarCertificado" in js_certificado and "X509Certificate" in js_certificado,
       "o PC não gera/lê o próprio certificado")
exigir("gerarCertificadoDoCanal" in dart_certificado and
       "impressaoDoPem" in dart_certificado,
       "o celular não gera/mede o próprio certificado")

# 2. Credencial de controle com impressão presa.
exigir("required this.certificado" in dart_controle,
       "a credencial do celular não exige certificado")
exigir("canalSeguro" in dart_controle and "codigoCurto" in dart_controle,
       "a credencial não expõe canal seguro e código curto")
exigir("certificado: certificadoDoServidor" in js_pareamento,
       "o PC não envia a impressão do próprio certificado no pareamento")
exigir("if (!/^[0-9a-f]{64}$/.test(certificado)) return null;" in js_pareamento,
       "o PC aceita credencial de controle sem impressão")

# 3. Impressão conferida dos dois lados.
exigir("impressaoConfiada" in dart_servico and
       "badCertificateCallback" in dart_servico,
       "o celular não prende a impressão do PC")
exigir("impressaoEsperada" in js_pareamento and
       "getPeerCertificate" in js_pareamento,
       "o PC não prende a impressão do celular")
exigir("agent: false" in js_pareamento,
       "o PC reaproveita conexão e pode herdar impressão de outra sessão")
exigir("certificado-mudou" in js_pareamento,
       "o PC não explica quando o certificado do celular muda")
exigir("certificado do PC mudou" in dart_servico,
       "o celular não explica quando o certificado do PC muda")

# 4. Descoberta espelhada nos dois lados.
porta_dart = re.search(r"portaDescoberta = (\d+)", dart_anuncio)
porta_js = re.search(r"PORTA_DESCOBERTA = (\d+)", js_descoberta)
exigir(porta_dart and porta_js, "os dois lados precisam declarar a porta de descoberta")
exigir(porta_dart.group(1) == porta_js.group(1),
       "porta de descoberta diferente no celular e no PC")
exigir(porta_dart.group(1) == "47602", "a porta de descoberta mudou sem contrato")
exigir("tipoAnuncioPareamento = 'pareamento'" in dart_anuncio and
       "tipo !== 'pareamento'" in js_descoberta,
       "o tipo do anúncio de pareamento divergiu")
exigir("validadeAnuncioSegundos = 20" in dart_anuncio and
       "VALIDADE_MS = 20000" in js_descoberta,
       "a validade do anúncio divergiu")
for proibido in ("'codigo'", '"codigo"', "token"):
    exigir(proibido not in js_descoberta.split("function lerAnuncio")[1][:1200],
           "o anúncio do celular carrega campo proibido: " + proibido)
exigir("impressao" in dart_anuncio and "impressao" in js_descoberta,
       "o anúncio precisa levar a impressão, não o segredo")
exigir("broadcastEnabled = true" in ler("flutter_app/lib/services/descoberta_service.dart"),
       "o celular não se anuncia em broadcast")
exigir("DESCOBERTA.criarDescoberta" in js_main and
       "descobertaDoPC().iniciar()" in js_main,
       "o PC não escuta a descoberta")
exigir("pareamento_descoberta" in js_main and "pareamento_descoberta" in app_js,
       "a descoberta não chega à interface do PC")
exigir("sc-descoberta" in index_html and "resumoDescoberta" in js_painel,
       "a lista de celulares achados não aparece na tela")

# 5. Nada de HTTP puro no caminho do pareamento/controle.
for arquivo, conteudo in (("pareamento.js", js_pareamento), ("controle_pc_service.dart", dart_servico)):
    exigir("'http://" not in conteudo and '"http://' not in conteudo,
           "voltou HTTP puro em " + arquivo)

# 6. Módulo fechado no catálogo.
trecho = dart_estado.split("nome: 'Pareamento Windows'")[1][:900]
exigir("estado: EstadoModulo.pronto" in trecho,
       "Pareamento Windows deveria estar como pronto")
exigir("HTTPS" in trecho and "descoberta" in trecho.lower(),
       "o estado do módulo não conta o TLS nem a descoberta")

# 7. Testes novos presos na esteira.
for comando in ("node tests/test_certificado_pc.js",
                "node tests/test_descoberta_pc.js",
                "python3 tests/test_bloco_145.py"):
    exigir(comando in pacote, "test:all não roda: " + comando)

print("ok — bloco 145: TLS no pareamento, impressão presa e descoberta na LAN")
sys.exit(0)
