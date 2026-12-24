"""Roda os testes Dart puros do núcleo da interface, quando há SDK do Dart.

O núcleo da conversa (agrupamento de tokens do streaming) não depende do Flutter, então pode
ser testado sem emulador e sem `flutter test`. Este passo procura o Dart no PATH, em DART_SDK
ou no SDK temporário usado no desenvolvimento; se não encontrar, avisa e não reprova — o CI
com Flutter roda `flutter analyze` e `flutter test`, e o workflow nativo chama o teste puro
diretamente.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def localizar_dart() -> str | None:
    no_path = shutil.which("dart")
    if no_path:
        return no_path
    candidatos = []
    sdk = os.environ.get("DART_SDK")
    if sdk:
        candidatos.append(Path(sdk) / "bin" / "dart")
    candidatos.append(Path("/tmp/dart-sdk/bin/dart"))
    candidatos.append(Path("/tmp/flutter/bin/dart"))
    for caminho in candidatos:
        if caminho.is_file():
            return str(caminho)
    return None


CASOS = (
    ("tool/stream_buffer_test.dart", "agrupamento de tokens (32 ms)"),
    ("tool/sse_test.dart", "parser SSE do streaming"),
    ("tool/conversa_test.dart", "modelo de conversa e título automático"),
    ("tool/memoria_test.dart", "memória: Markdown, busca, citação e orçamento"),
    ("tool/memoria_sync_test.dart", "sincronização: envio, recebimento, conflito e ausência"),
    ("tool/memoria_conflito_test.dart", "resolução de conflito: escolha e backup preservado"),
    ("tool/pessoas_test.dart", "pessoas: consentimento, ambiguidade e contexto seguro"),
    ("tool/pessoas_conversa_test.dart", "pessoas na conversa: bloco seguro, ausência e transparência"),
    ("tool/pessoas_voz_test.dart", "pessoas: identificação por voz com margem e vínculo fora do JSON"),
    ("tool/grafias_ultron_test.dart", "escuta híbrida: grafias do ULTRON e rejeições"),
    ("tool/portao_voz_test.dart", "escuta híbrida: portão de energia adaptativo"),
    ("tool/motor_escuta_test.dart", "STT local: motor explícito, avisos e persistência"),
    ("tool/nuvem_escuta_test.dart", "nuvem (Groq): aviso, chave, WAV e erros sem fallback"),
    ("tool/modelo_kws_ptbr_test.dart", "modelo KWS pt-BR: seleção, preferência, fallback e avisos"),
    ("tool/tts_local_test.dart", "TTS local: perfis, ordem de fala, cache e fallback"),
    ("tool/locutor_fase3_test.dart", "locutor Fase 3: qualidade, piso e fallback PIN"),
    ("tool/detector_hibrido_test.dart", "detector híbrido: KWS, ASR e combinação"),
    ("tool/conta_google_test.dart", "conta Google: PKCE, escopos, renovação e estado"),
    ("tool/gmail_test.dart", "Gmail: consulta, leitura, MIME, risco e confirmação"),
    ("tool/agenda_google_test.dart", "agenda Google: eventos, tarefas, consulta e resumos"),
    ("tool/noticias_manchetes_test.dart", "manchetes: 3 com fonte, cache e deduplicação"),
    ("tool/ferramentas_fase4_test.dart", "ferramentas Fase 4: comandos de voz, risco e confirmação"),
    ("tool/briefing_test.dart", "briefing: configuração, estado do dia, classificação, resumo extrativo e cache"),
    ("tool/briefing_coletor_test.dart", "briefing: coleta paralela, timeout, offline e falha por seção"),
    ("tool/ferramentas_fase5_test.dart", "ferramentas Fase 5: resumo do dia, desligar aviso e silenciar hoje"),
    ("tool/personalidade_test.dart", "personalidade: níveis, tom sensível, pressa e prompt"),
    ("tool/visao_test.dart", "visão: limite, prompt sem rosto, pedido multimodal e resposta"),
    ("tool/arquivos_test.dart", "arquivos: nome seguro, caminho confinado e operações reais"),
    ("tool/comandos_android_test.dart", "comandos Android: registro, interpretação e perguntas preservadas"),
    ("tool/circuito_test.dart", "simulador de circuitos: MNA, proteção e avisos elétricos"),
    ("tool/fundo_test.dart", "segundo plano: pronto, pendências, resumo e limites"),
    ("tool/seguranca_test.dart", "segurança: PIN, derivação, tentativas e biometria"),
    ("tool/localizacao_test.dart", "localização: estado, leitura, honestidade e comando"),
    ("tool/historico_voz_test.dart", "histórico de execuções: horário, origem, resultado e limites"),
    ("tool/ativacao_sensibilidade_test.dart", "sensibilidade da ativação: faixa, passo, limiar, boosting e rótulos"),
    ("tool/medicao_escuta_test.dart", "medição da escuta: p50/p95, janela, teto, locutor, engano e JSON"),
    ("tool/locutor_test.dart", "locutor: margem, cosseno, limiar seguro, textos e limites"),
    ("tool/aparelho_resposta_test.dart", "sentinela de mensagens: chave, resposta direta e leitura"),
    ("tool/pergunta_livre_test.dart", "pergunta livre: pedido, personalidade, limpeza e corte"),
    ("tool/resumo_tatico_test.dart", "resumo tático: urgência, ruído, pedido, leitura e fala"),
    ("tool/habilidades_test.dart", "habilidades: caminho, frontmatter, casamento, bloco e registro"),
    ("tool/gestos_test.dart", "gestos: eixos, histerese, brilho, estado, resumo e limites"),
    ("tool/timbre_voz_test.dart", "timbre: perfis, paridade do grave, faixas e limites"),
    ("tool/circuito_no_chat_test.dart", "circuito no chat: decisão, montagem e recusa"),
    ("tool/edicao_circuito_test.dart", "edição do circuito em uso: valor, recálculo e recusas"),
    ("tool/especialidades_test.dart", "especialidades: CADeSIMU, programação e limites"),
    ("tool/palco_test.dart", "palco: pedido, fontes sem chave, leitores e links"),
    ("tool/estado_modulos_test.dart", "estado dos módulos: cobertura, motivos e contagem"),
    ("tool/hermes_plano_test.dart", "hermes: agentes, roteamento, planos e mensagens"),
    ("tool/projetista_test.dart", "projetista: famílias, montagem simulada e recusas"),
    ("tool/voz_externa_test.dart", "voz externa: ID padrão, validação, URL e limites"),
    ("tool/modo_visita_test.dart", "modo de visita: prompt, respostas locais, ajustes vazios e limites"),
    ("tool/programacao_test.dart", "programação: tarefas, validação, blocos, arquivo e prompt"),
    ("tool/recorrencia_test.dart", "recorrência: dia da semana, mês, ano e próxima data"),
    ("tool/palco_enquadramento_test.dart", "palco: moldura por forma da imagem, vídeo e notícia"),
    ("tool/fala_em_fluxo_test.dart", "fala em fluxo: frases durante a resposta e resto no fim"),
    ("tool/palco_regras_test.dart", "palco: regras por tipo, limiares e JSON"),
    ("tool/avatar3d_test.dart", "avatar 3D: giro, perspectiva, malha, rosto e órbitas"),
    ("tool/pedido_abrir_test.dart", "abrir telas por voz: tela certa, app de terceiro e perguntas"),
    ("tool/pedido_app_test.dart", "abrir app com ação: conversa, rascunho, busca, rota e recusa"),
    ("tool/nome_contato_test.dart", "nomes de contato: apelido, emoji, erro de fala e empate"),
    ("tool/pedido_apelido_test.dart", "apelido de contato: ensinar, esquecer e não sequestrar conversa"),
    ("tool/mapa_voz_test.dart", "mapa da voz: pergunta, catálogo e total de telas"),
    ("tool/aparelho_test.dart", "aparelho: estado, volume, brilho, voz e ligação"),
    ("tool/dispositivo_test.dart", "dispositivo: central do aparelho e honestidade"),
    ("tool/engenharia_test.dart", "engenharia: unidades, fórmulas e limites"),
    ("tool/pedido_ficha_test.dart", "pedido de ficha: dados, confirmação e cancelamento"),
    ("tool/tarefas_test.dart", "tarefas e automações: estado, ordem e limites"),
    ("tool/segredo_pedido_test.dart", "PIN no histórico: 4 a 8 dígitos mascarados, telefone preservado"),
    ("tool/pin_sem_colisao_test.dart", "máscara de PIN não atrapalha apelido com número nem envio com número"),
    ("tool/ligacao_paridade_test.dart", "ligação: mesmos verbos do segundo plano e destino limpo"),
    ("tool/hora_data_test.dart", "hora e data no aparelho: frases, falas e ação do histórico"),
    ("tool/status_plataforma_test.dart", "status do PC e do celular: campos, títulos, formatação e vazio honesto"),
    ("tool/pareamento_test.dart", "pareamento: código, prova, token, oferta, registro e rede local"),
    ("tool/comando_remoto_test.dart", "comando remoto: protocolo 2, negociação, envelope e rota"),
    ("tool/pareamento_rede_test.dart", "pareamento em rede: oferta, token, leitura, esquecimento e expiração"),
    ("tool/clima_test.dart", "clima: endereço sem chave, leitura, frase e pedido"),
    ("tool/qr_pareamento_test.dart", "QR do pareamento: host, porta e código, sem segredo"),
    ("tool/lexico_test.dart", "léxico único: 200 frases, mesmas formas e conversa preservada"),
    ("tool/canal_fala_test.dart", "canal de fala: uma voz por turno, prazo e volta da externa"),
    ("tool/execucao_test.dart", "execução: sete etapas em ordem, falha no ponto e sucesso só com efeito"),
    ("tool/entendimento_test.dart", "entendimento: 50 frases difíceis, variantes, distância, nomes e correção"),
    ("tool/ilha_test.dart", "ilha do topo: hora, estados, botões, gestos, convivência e retrato"),
    ("tool/persona_test.dart", "personas: dados, tratamento, gatilhos, takeover e rotação de chaves"),
    ("tool/humor_ultron_test.dart", "humor do ULTRON: ideologia, tema, determinismo, segurança e prompt"),
    ("tool/troca_ilha_test.dart", "troca pela pílula: toque, destino, plano, modo e preferência"),
    ("tool/pilula_viva_test.dart", "pílula viva: modo, escuta, áudio, visibilidade e o que muda"),
    ("tool/atalho_modo_test.dart", "atalho do modo: ids, rótulos, origem e plano"),
    ("tool/hotword_modo_test.dart", "palavra por modo: tokens, conjuntos, guarda cruzada, chaves e limiar"),
    ("tool/registro_ativacao_test.dart", "registro de ativação: limite, ordem, campos, mapa e resumo"),
    ("tool/confirmacao_ativacao_test.dart", "confirmação da ativação: desenhos por persona, duração e descrição"),
    ("tool/conjunto_empacotado_test.dart", "conjunto empacotado: caminhos, comentários, repetidas, limite e validade"),
    ("tool/medicao_ativacao_test.dart", "medição da ativação: contagem, taxa, alvo de 50, limite e JSON"),
    ("tool/entrada_audio_test.dart", "entrada de áudio: automático, escolha, lista e resumo"),
    ("tool/wakelog_aparelhos_test.dart", "diário por aparelho: nome, agrupamento, amostra e comparação"),
    ("tool/discreicao_test.dart", "modo discrição: estado, voz muda, efeitos e limites"),
    ("tool/modo_tatico_test.dart", "modos táticos: grupos, bloqueios, catálogo e recusa"),
    ("tool/ponte_remota_test.dart", "ponte de túnel: faixa, chave, assinatura e recusa"),
    ("tool/portao_tatico_test.dart", "modo tático nas ações do aparelho: modos, comandos e recusa"),
    ("tool/luz_da_casa_test.dart", "luz da casa: pedido, escolha, Shelly e recusas"),
    ("tool/modo_confiante_test.dart", "modo confiante: app conhecido, risco, recusas e relato"),
    ("tool/chip_da_ligacao_test.dart", "chip da ligação: frase, texto sem a marca e recusa"),
    ("tool/musica_do_aparelho_test.dart", "música do aparelho: app citado, escolha, estado da sessão e retomada"),
    ("tool/encerrar_ligacao_test.dart", "encerrar ligação: formas do léxico, resumo e alvos que não são chamada"),
    ("tool/retentativa_de_envio_test.dart", "retentativa do envio: motivo, tentativas, explicação e relato"),
    ("tool/inicio_da_rota_test.dart", "início da rota: situação, confirmação, explicação, dica e relato"),
    ("tool/tocar_faixa_test.dart", "tocar a faixa certa: situação, confirmação, explicação, dica, relato e plano"),
    ("tool/ligacao_pelo_discador_test.dart", "ligação pelo discador: situação, confirmação, explicação, dica e relato"),
    ("tool/motor_de_voz_test.dart", "motor de voz: Google, leitura, escolha, ULTRON (Google preferido também avisa), avisos e resumo"),
    ("tool/voz_de_reserva_test.dart", "voz do aparelho como reserva: regras, ordem, motivos e resumo"),
    ("tool/textos_do_servico_test.dart", "textos do serviço por persona: JARVIS e ULTRON, sem menção cruzada"),
    ("tool/textos_da_conversa_test.dart", "textos da conversa por persona: título, autor, processamento e dica"),
    ("tool/textos_da_inicio_test.dart", "textos da tela inicial por persona: barra, subtítulo, faixas e menu"),
    ("tool/textos_das_telas_test.dart", "textos de módulos, bloqueio, visita, acessibilidade e tarefas por persona"),
    ("tool/sons_da_troca_test.dart", "sons do takeover: lista fechada, ordem de toque e plano das duas personas"),
    ("tool/texto_vivo_test.dart", "texto vivo: JARVIS/ULTRON na persona e nomes próprios protegidos"),
    ("tool/tile_modo_test.dart", "tile do modo: ids, origem própria, rótulos por persona e plano do takeover"),
    ("tool/acoes_da_pilula_test.dart", "ações da pílula: botões com estado, gestos, troca de modo e ignorados"),
    ("tool/leitura_da_pilula_test.dart", "leitura da pílula: bateria, mídia, botões, fontes ausentes e retrato"),
    ("tool/ambiente_da_pilula_test.dart", "ambiente da pílula: tela bloqueada, app em foco, privacidade e reenvio"),
    ("tool/parar_tudo_test.dart", "parar tudo: reconhecimento, plano por estado e relato honesto"),
    ("tool/silencio_temporizado_test.dart", "silêncio temporizado: opções, pedido, comando e estado"),
    ("tool/proximo_alarme_test.dart", "próximo alarme: leitura, texto, distância, painel e retrato"),
    ("tool/ultimos_comandos_test.dart", "últimos comandos: limite, linhas, ordem, painel e retrato"),
    ("tool/proximo_timbre_test.dart", "próximo timbre: ciclo, relato, falha e pílula"),
    ("tool/atalho_da_pilula_test.dart", "atalho da pílula: palco, visão, catálogo de telas e ação"),
    ("tool/uso_do_dia_test.dart", "uso do dia: tokens, virada do dia, SSE e painel da pílula"),
    ("tool/responder_notificacao_test.dart", "responder notificação: pedido, texto, app, falta de texto e pílula"),
    ("tool/audio_da_pilula_test.dart", "áudio da pílula: falando, ouvindo, tocando, silêncio e retrato"),
    ("tool/eco_da_fala_test.dart", "eco da fala: captura abrindo cala o TTS em andamento"),
    ("tool/correcao_na_conversa_test.dart", "correção na conversa: negação, repetição e destino"),
    ("tool/perda_de_foco_test.dart", "perda de foco: perda pausa a fala; abaixar e ganho não"),
    ("tool/continuidade_resposta_test.dart", "continuidade da resposta: resto pendente, validade, partes e JSON"),
    ("tool/historico_notificacoes_test.dart", "histórico de notificações: banco, reciclagem 7/14/30, teto, dia e JSON"),
    ("tool/triagem_notificacoes_test.dart", "triagem de notificações: urgência, silêncio, noite, lista, JSON e resumo"),
    ("tool/anexo_test.dart", "anexo: mimes, validação, miniatura, nome seguro, id e textos"),
    ("tool/mensagem_blocos_test.dart", "mensagem em blocos: JSON, migração, texto e provedor"),
    ("tool/palco_chat_test.dart", "palco no chat: cartões, frase, cache de 24 h e miniaturas locais"),
    ("tool/ferramentas_test.dart", "ferramentas 7A: registro, risco, validação e recibos"),
    ("tool/roteador_test.dart", "roteador único 7A: uma rota por pedido e conversa preservada"),
    ("tool/laco_agente_test.dart", "laço de agente 7B: tetos, repetição, emergência e resposta honesta"),
    ("tool/plano_persistente_test.dart", "plano persistente 7C: JSON, retomada, permissão, vencimento e aviso"),
    ("tool/web_segura_test.dart", "web segura 7D: URL pública, bloqueio SSRF e redirecionamento"),
    ("tool/web_busca_test.dart", "busca web 7D: extração, citação, consulta e resumo só com fonte"),
    ("tool/sandbox_codigo_test.dart", "sandbox de código 7E: modo restrito, PC pareado, limites e resposta"),
    ("tool/memoria_fts_test.dart", "memória FTS 7F: formato v2, migração, BM25, híbrida e esquema FTS5"),
    ("tool/memoria_fatos_test.dart", "memória de fatos 7F: extração, conflito preservado e resumo de sessão"),
    ("tool/acessibilidade_objetivo_test.dart", "acessibilidade orientada a objetivo 7G: apps bloqueados, barra de PARAR e verificação"),
    ("tool/tela_objetivo_test.dart", "acessibilidade orientada a objetivo: tela, apps bloqueados e verificação"),
    ("tool/canais_remotos_test.dart", "canais remotos 7H: suporte, autorização e histórico idempotente"),
    ("tool/mcp_test.dart", "MCP 7H: JSON-RPC, ferramentas, recursos e prompts"),
    ("tool/seguranca_qualidade_medicao_test.dart", "Fase 8: segurança, qualidade e medição do agente"),
    ("tool/acessibilidade_orientada_objetivo_test.dart", "teste puro registrado (alias)"),
    ("tool/automacao_objetivo_test.dart", "teste puro registrado (alias)"),
    ("tool/avaliacao_test.dart", "teste puro registrado (alias)"),
    ("tool/avaliador_rotas_test.dart", "teste puro registrado (alias)"),
    ("tool/avaliador_test.dart", "teste puro registrado (alias)"),
    ("tool/canais_mcp_test.dart", "teste puro registrado (alias)"),
    ("tool/canais_remoto_test.dart", "teste puro registrado (alias)"),
    ("tool/canais_remotos_mcp_test.dart", "teste puro registrado (alias)"),
    ("tool/canais_test.dart", "teste puro registrado (alias)"),
    ("tool/canal_remoto_test.dart", "teste puro registrado (alias)"),
    ("tool/diagnostico_test.dart", "teste puro registrado (alias)"),
    ("tool/fase8_test.dart", "teste puro registrado (alias)"),
    ("tool/fase_8_test.dart", "teste puro registrado (alias)"),
    ("tool/filtro_prompt_test.dart", "teste puro registrado (alias)"),
    ("tool/injecao_prompt_test.dart", "teste puro registrado (alias)"),
    ("tool/injecao_test.dart", "teste puro registrado (alias)"),
    ("tool/mcp_canais_test.dart", "teste puro registrado (alias)"),
    ("tool/mcp_cliente_test.dart", "teste puro registrado (alias)"),
    ("tool/mcp_remoto_test.dart", "teste puro registrado (alias)"),
    ("tool/mcp_servidor_test.dart", "teste puro registrado (alias)"),
    ("tool/medicao_aparelho_test.dart", "teste puro registrado (alias)"),
    ("tool/medicao_test.dart", "teste puro registrado (alias)"),
    ("tool/objetivo_acessibilidade_test.dart", "teste puro registrado (alias)"),
    ("tool/painel_diagnostico_test.dart", "teste puro registrado (alias)"),
    ("tool/plugins_test.dart", "teste puro registrado (alias)"),
    ("tool/privacidade_test.dart", "teste puro registrado (alias)"),
    ("tool/prompt_injection_test.dart", "teste puro registrado (alias)"),
    ("tool/qualidade_test.dart", "teste puro registrado (alias)"),
    ("tool/remotos_mcp_test.dart", "teste puro registrado (alias)"),
    ("tool/revisao_privacidade_test.dart", "teste puro registrado (alias)"),
    ("tool/seguranca_agente_test.dart", "teste puro registrado (alias)"),
    ("tool/seguranca_fase8_test.dart", "teste puro registrado (alias)"),
    ("tool/seguranca_qualidade_test.dart", "teste puro registrado (alias)"),
)


def main() -> int:
    dart = localizar_dart()
    if dart is None:
        print("AVISO: Dart não encontrado — testes puros do núcleo não rodaram.")
        return 0
    for caminho, rotulo in CASOS:
        r = subprocess.run(
            [dart, "run", "--enable-asserts", caminho],
            cwd=RAIZ / "flutter_app",
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
        if r.returncode != 0:
            print((r.stdout or "") + (r.stderr or ""))
            print(f"FALHOU: {rotulo}.")
            return 1
    print("OK: núcleo Dart — " + "; ".join(rotulo for _, rotulo in CASOS))
    return 0

if __name__ == "__main__":
    sys.exit(main())
