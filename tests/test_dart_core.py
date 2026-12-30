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
    ("tool/documentos_test.dart",
     "documentos locais: PDF, DOCX, XLSX, CSV, TXT, busca e citações"),
    ("tool/arquivo_analise_test.dart",
     "anexos do chat: foto ou arquivo, pedido e resposta legível"),
    ("tool/agenda_test.dart",
     "agenda local: datas em português, aprovação e rascunho de e-mail"),
    ("tool/conta_google_test.dart",
     "conta Google: escopos mínimos, login, e-mails, rascunho e agenda"),
    ("tool/anexo_email_test.dart",
     "anexo de e-mail: documento local, escolha sem chute e MIME com anexo"),
    ("tool/sugestao_resposta_test.dart",
     "sugestão de resposta: escolha do e-mail, sugestão local, IA e resumo"),
    ("tool/agente_persistente_test.dart",
     "agente persistente: planos, estados, tentativa, agendamento e parar tudo"),
    ("tool/proatividade_test.dart",
     "proatividade: briefing, triagem, respostas curtas e estilo"),
    ("tool/administracao_test.dart",
     "administração ampliada: pastas, lote, PC, cenas, plugins e modelo local"),
    ("tool/plano_persistente_test.dart",
     "plano persistente: alias do agente persistente"),
    ("tool/tarefa_persistente_test.dart",
     "tarefa persistente: alias do agente persistente"),
    ("tool/plano_agente_test.dart",
     "plano agente: alias do agente persistente"),
    ("tool/memoria_sync_test.dart", "sincronização: envio, recebimento, conflito e ausência"),
    ("tool/sync_pacote_test.dart", "sync pacote: envelope assinado entre PC e celular"),
    ("tool/sync_aplicar_test.dart", "sync aplicar: conciliação de notas e rotinas"),
    ("tool/sync_licoes_test.dart", "lições na sincronização: pacote opcional, conflito e idempotência"),
    ("tool/wake_on_lan_test.dart", "wake-on-lan: pacote mágico e MAC"),
    ("tool/skills_catalogo_test.dart", "catálogo de skills: catálogo, busca, revisão e SHA-256"),
    ("tool/skills_instalar_test.dart", "instalação pura de skills: caminho, habilidade, mescla e casamento"),
    ("tool/regras_wifi_test.dart", "regras por Wi-Fi: validação, chegada, aviso e repetição"),
    ("tool/digest_memoria_test.dart", "digest noturno de memória: janela, fatos, dedupe e limite"),
    ("tool/digest_agendamento_test.dart", "agendamento do digest: janela noturna e repetição diária"),
    ("tool/reciclagem_kws_test.dart", "reciclagem KWS: timer de 8 min, anomalia e clamp"),
    ("tool/lembretes_condicionais_test.dart", "lembretes condicionais: condições, janela e toque"),
    ("tool/resultado_provado_test.dart", "resultado provado: texto, estado, modos e acento"),
    ("tool/motor_ativacao_test.dart", "motor de ativação: rotas, economia, nuvem e somente local"),
    ("tool/supervisor_tarefas_test.dart", "supervisor de tarefas: checkpoint, pausa, retomada e resumo"),
    ("tool/licoes_app_test.dart", "lições por app: prova, bloqueio, segredo, busca e plano"),
    ("tool/politica_voz_test.dart", "política de voz neural: rotas, economia, fallback e aviso de nuvem"),
    ("tool/plano_fala_politica_test.dart", "plano de fala ligado à política de voz: rota, economia e aviso de nuvem"),
    ("tool/politica_stt_test.dart", "política de STT: local/nuvem, economia, somente local e aviso de nuvem"),
    ("tool/politica_ajustes_test.dart", "ajustes salvos ligados às políticas de voz e STT (paridade JS/Dart)"),
    ("tool/estudo_test.dart", "estudo: classificação, resumo, flashcards, quiz, plano e progresso"),
    ("tool/academia_test.dart", "academia: focos, treinos de cultura, sessão, imagem e voz"),
    ("tool/treino_semanal_test.dart", "treino semanal: montar, editar, remover, analisar, inspirado e voz"),
    ("tool/modos_chat_test.dart", "modos de conversa: catálogo, sugestões, detecção de assunto e aviso"),
    ("tool/enem_test.dart", "modo ENEM: matérias, temas, perguntas e contas passo a passo"),
    ("tool/memoria_conflito_test.dart", "resolução de conflito: escolha e backup preservado"),
    ("tool/pessoas_test.dart", "pessoas: consentimento, ambiguidade e contexto seguro"),
    ("tool/pessoas_conversa_test.dart", "pessoas na conversa: bloco seguro, ausência e transparência"),
    ("tool/personalidade_test.dart", "personalidade: níveis, tom sensível, pressa e prompt"),
    ("tool/visao_test.dart", "visão: limite, prompt sem rosto, pedido multimodal e resposta"),
    ("tool/arquivos_test.dart", "arquivos: nome seguro, caminho confinado e operações reais"),
    ("tool/comandos_android_test.dart", "comandos Android: registro, interpretação e perguntas preservadas"),
    ("tool/circuito_test.dart", "simulador de circuitos: MNA, proteção e avisos elétricos"),
    ("tool/fundo_test.dart", "segundo plano: pronto, pendências, resumo e limites"),
    ("tool/seguranca_test.dart", "segurança: PIN, derivação, tentativas e biometria"),
    ("tool/localizacao_test.dart", "localização: estado, leitura, honestidade e comando"),
    ("tool/historico_voz_test.dart", "histórico de execuções: horário, origem, resultado e limites"),
    ("tool/ativacao_sensibilidade_test.dart", "sensibilidade da ativação: faixa, passo, limiar e rótulos"),
    ("tool/aparelho_resposta_test.dart", "sentinela de mensagens: chave, resposta direta e leitura"),
    ("tool/pergunta_livre_test.dart", "pergunta livre: pedido, personalidade, limpeza e corte"),
    ("tool/resumo_tatico_test.dart", "resumo tático: urgência, ruído, pedido, leitura e fala"),
    ("tool/habilidades_test.dart", "habilidades: caminho, frontmatter, casamento, bloco e registro"),
    ("tool/catalogo_vozes_neurais_test.dart", "catálogo de vozes neurais: validação, busca, filtro, mescla e revisão"),
    ("tool/fluxo_voz_test.dart", "fluxo de voz: estados, transições, retry, timeout e cancelamento"),
    ("tool/imagem_zoom_test.dart", "imagem zoom: zoom, pan, regiões, destaque e resumo"),
    ("tool/pecas_3d_test.dart", "peças 3D: caixa, projeção, rotação, zoom e partes"),
    ("tool/audio_pcm_test.dart", "audio pcm: pcm16, wav, reamostrar e duração"),
    ("tool/manutencao_test.dart", "manutenção: descrição de última verificação e agendamento"),
    ("tool/privacidade_test.dart", "privacidade: bytes formatados e resumo de tráfego"),
    ("tool/programacao_base_test.dart", "programação base: conceitos, busca, explicar, listar e tag"),
    ("tool/retomada_escuta_test.dart", "retomada escuta: deve retomar, atraso e tentativas"),
    ("tool/rodizio_chaves_test.dart", "rodízio chaves: pool, próxima, sucesso, erro e reset"),
    ("tool/estado_microfone_test.dart", "estado microfone: máquina de estados e transições"),
    ("tool/consumo_ia_test.dart", "consumo ia: ler uso, somar, resumo, linhas e total"),
    ("tool/cognicao_test.dart", "cognição: análise, plano, histórico, verificação e revisão"),
    ("tool/segundo_plano_test.dart", "segundo plano: explicar, microfone e frase"),
    ("tool/seguranca_ferramentas_test.dart", "segurança ferramentas: url, rate limiter e guarda ciclo"),
    ("tool/aprender_tarefa_test.dart",
     "aprender tarefa: pedido, passos, arquivo seguro, Markdown e gatilhos"),
    ("tool/reconhecimento_voz_test.dart",
     "reconhecimento de voz: idiomas, seleção, transcrição e aliases"),
    ("tool/fundo_conversa_test.dart",
     "fundo com conversa: classificação, histórico, resposta curta e aliases"),
    ("tool/comando_whatsapp_test.dart",
     "comando WhatsApp: detecção, extração, link e aliases"),
    ("tool/cadastro_voz_test.dart",
     "cadastro de voz: amostras, validação, ativação, verificação e aliases"),
    ("tool/acessibilidade_voz_test.dart",
     "acessibilidade por voz: comandos e aliases"),
    ("tool/ocr_local_test.dart",
     "OCR local: resultado, blocos, limpeza, resumo e aliases"),
    ("tool/instalacao_habilidade_remota_test.dart",
     "instalação remota de habilidade: verificação, registro e aliases"),
    ("tool/execucao_sandbox_test.dart",
     "execução sandbox: detecção, validação, timeout e aliases"),
    ("tool/rag_vetorial_test.dart",
     "RAG vetorial: indexação, busca, cosseno e aliases"),
    ("tool/mcp_remoto_test.dart",
     "MCP remoto: servidores, ferramentas, JSON-RPC e aliases"),
    ("tool/gerenciador_download_voz_neural_test.dart",
     "gerenciador download voz neural: fila, progresso e aliases"),
    ("tool/avatar_facial_test.dart",
     "avatar facial: visemas, blend shapes, rig e aliases"),
    ("tool/visema_tempo_test.dart",
     "visema tempo: linha do tempo, visema e aliases"),
    ("tool/permissoes_test.dart",
     "permissões: lista, explicação, negação, faltantes e aliases"),
    ("tool/contas_test.dart",
     "contas: ativa, troca, adicionar, remover seguro, duplicadas"),
    ("tool/seguranca_aparelho_test.dart",
     "segurança do aparelho: níveis, itens, recomendações e aliases"),
    ("tool/exemplos_ilustrados_test.dart",
     "exemplos ilustrados: catálogo, busca, id, tag, resumo, pedido"),
    ("tool/novidades_test.dart",
     "novidades: e-mails novos, vistos, alerta, notícias e pedido de manchetes"),
    ("tool/email_acoes_test.dart",
     "ações de e-mail: enviar, apagar, achar, ambiguidade e lixeira"),
    ("tool/aprendizado_erros_test.dart",
     "aprendizado com erros: lições, regras, sucesso, prompt e correção explícita"),
    ("tool/gestos_test.dart", "gestos: eixos, histerese, brilho, estado, resumo e limites"),
    ("tool/gestos_mao_test.dart",
     "gestos de mão: gestos, ações, modo, timeout, feedback e voz"),
    ("tool/cursor_mao_test.dart",
     "cursor de mão: posição, clique, arrasto, toque por coordenada, gestos e voz"),
    ("tool/timbre_voz_test.dart", "timbre: perfis, paridade do grave, faixas e limites"),
    ("tool/circuito_no_chat_test.dart", "circuito no chat: decisão, montagem e recusa"),
    ("tool/edicao_circuito_test.dart", "edição do circuito em uso: valor, recálculo e recusas"),
    ("tool/especialidades_test.dart", "especialidades: CADeSIMU, programação e limites"),
    ("tool/palco_test.dart", "palco: pedido, fontes sem chave, leitores e links"),
    ("tool/estado_modulos_test.dart", "estado dos módulos: cobertura, motivos e contagem"),
    ("tool/hermes_plano_test.dart", "hermes: agentes, roteamento, planos e mensagens"),
    ("tool/projetista_test.dart", "projetista: famílias, montagem simulada e recusas"),
    ("tool/voz_externa_test.dart", "voz externa: ID padrão, validação, URL e limites"),
    ("tool/frases_offline_test.dart",
     "catálogo offline: ids, personas, nomes, estimativa e tamanho"),
    ("tool/persona_test.dart",
     "persona: JARVIS e ULTRON, proibições, recuo e timbre local"),
    ("tool/paleta_test.dart",
     "paleta: azul de hoje, vermelho legível e tema pela persona"),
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
    ("tool/nucleo_visual_test.dart", "núcleo visual: estilos, cadência, casca e econômico"),
    ("tool/exemplos_test.dart", "exemplos ilustrados: lista, categorias e limites"),
    ("tool/exemplos_circuitos_test.dart", "exemplos de circuitos: medidas e respostas"),
    ("tool/exemplos_programacao_test.dart", "exemplos de programação: linguagem e saída"),
    ("tool/voz_motor_test.dart", "motor de voz: perfis, pitch, rate e escolha"),
    ("tool/voz_motor_neural_test.dart", "motor neural Dart: cosseno, média, curto, limiar, fallback e identificação"),
    ("tool/palma_voz_test.dart", "detector de palma Dart: transiente, silêncio, refratário e opções"),
    ("tool/timbre_neural_test.dart", "timbre neural: sexo, região, qualidade, fallback e desempate"),
    ("tool/comandos_compostos_test.dart", "comandos compostos: divisão, classificação e frases"),
    ("tool/cultura_test.dart", "cultura: receitas, bebidas, frutas, treinos e busca"),
    ("tool/humor_test.dart", "humor: tema, seriedade, sugestão, estilo e prosódia"),
    ("tool/memoria_sugestoes_test.dart", "memória sugestões: extração, aceitar, listar e rejeitar"),
    ("tool/fala_test.dart", "fala: limpeza, pontuação, termos, avaliação e WER"),
    ("tool/desfazer_test.dart", "desfazer: registrar, desfazer, pilha e reversores"),
    ("tool/hermes_test.dart", "hermes: norm, ativação, eco, erro, IA, visão e estado"),
    ("tool/memoria_regras_test.dart", "memória regras: sugerir, aceitar, listar e contexto"),
    ("tool/sistema_test.dart", "sistema: expressão, unidades, ferramentas e tarefas"),
    ("tool/atualizacao_pc_test.dart", "atualização pc: manifesto, versão, plano e notas"),
    ("tool/bloqueio_test.dart", "bloqueio: PIN, espera, derivação e digest"),
    ("tool/escuta_test.dart", "escuta: pré-roll, fim de fala e RMS"),
    ("tool/escuta_voz_test.dart", "escuta voz: nível, VAD, barge-in e junção"),
    ("tool/jogos_test.dart", "jogos: comando, extração e lista"),
    ("tool/modo_dev_test.dart", "modo dev: autorização, histórico e ligar/desligar"),
    ("tool/perfil_energia_test.dart", "perfil energia: perfis, limites e pedido"),
    ("tool/pilot_test.dart", "pilot: fila, bloqueio e provado"),
    ("tool/cofre_chaves_test.dart", "cofre chaves: disponibilidade, guardar, ler e apagar"),
    ("tool/descoberta_test.dart", "descoberta: anúncio, listar e fechar"),
    ("tool/memoria_pasta_test.dart", "memória pasta: caminho e resolver"),
    ("tool/reconhecimento_musica_test.dart", "reconhecimento música: provedor, fluxo e cache"),
    ("tool/sync_pc_test.dart", "sync pc: segredo, pacote e conciliar"),
    ("tool/utilidades_test.dart", "utilidades: cálculo, conversões, saúde, finanças e aleatoriedade"),
    ("tool/plataforma_test.dart", "plataforma: parte pura"),
    ("tool/capacidades_test.dart", "capacidades: sondagem pura"),
    ("tool/aprendizado_test.dart", "aprendizado: explícito reversível"),
    ("tool/avaliacao_test.dart", "avaliação: qualidade"),
    ("tool/visao_contexto_test.dart", "visão contexto: sessão visual"),
    ("tool/voz_pc_test.dart", "voz pc: regras e motor"),
    ("tool/cad_pc_test.dart", "cad pc: DXF e malha"),
    ("tool/controle_test.dart", "controle: LAN e pedido"),
    ("tool/eletrica_test.dart", "elétrica: dimensionamento e referências"),
    ("tool/cad_projeto_test.dart", "cad projeto: problemas e reparo"),
    ("tool/core_test.dart", "core: coordenação"),
    ("tool/cad_test.dart", "cad: parse, validação, malha, netlist, análise e armazenamento"),
    ("tool/identidade_test.dart", "identidade: validação, idade, consentimento, preparar e CRUD"),
    ("tool/orbita_puro_test.dart", "orbita: paletas de estado e movimento reduzido (parte pura)"),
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
