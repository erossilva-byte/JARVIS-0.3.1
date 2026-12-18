# Mapa de dados e consentimentos — 2.4.0

| Dado | Onde fica | Sai do aparelho? | Quem acessa | Como apagar |
|---|---|---|---|---|
| Preferências, memória, histórico, persona | `SharedPreferences` (`jarvis.*`) | não | app | “Apagar todos os dados” ou limpar dados do app |
| Fichas de pessoas | `flutter_secure_storage` (`pessoas`) | só nome/relação resumidos no bloco de conversa, se a pessoa escolher | app e provedor de IA no pedido | excluir ficha ou “Apagar todos os dados” |
| Chaves de IA | `flutter_secure_storage` (`jarvis.ai.*`) | vão para o provedor dono da chave como autenticação | app | remover chave no provedor ou “Apagar todos os dados” |
| Tarefas, automações, rotinas | `SharedPreferences` | não | app | “Apagar todos os dados” |
| Backups cifrados | pasta privada `backups/` | só se você copiar o texto/arquivo | você, com senha | “Apagar todos os dados” remove os do prefixo do app |
| Pareamento com o PC | armazenamento do pareamento + auditoria local | token só no pareamento | app e PC pareado | “Esquecer o PC” (`/jarvis/esquerar` via app) |
| Auditoria local de pareamento/comando | memória do serviço (últimos 100 eventos) | não | app | fecha o app ou esquece o PC |
| Áudio anterior à palavra de ativação | memória do detector local | não | detector local | não é gravado em arquivo |
| Texto da pergunta e resposta recente | memória da conversa | sim, ao provedor de IA escolhido | provedor | apagar conversa / “Apagar todos os dados” |
| Texto da resposta para voz clonada | não persistido pelo app | sim, ao Fish Audio quando a voz externa está ativa | Fish Audio | desligar voz externa |
| Log de atualização | estado do app, sem conteúdo pessoal | só consulta GitHub | GitHub | — |

## Consentimentos

- **Ficha de pessoa**: exige `consentimento = true`; sem isso não salva.
- **Microfone/palavra de ativação**: pedido em contexto com explicação; recusa
  mantém o app utilizável sem escuta.
- **Contatos e telefone**: pedidos em contexto antes de ligar/mensagem por
  nome; recusa mostra o motivo e não finge chamada/mensagem.
- **Acessibilidade**: autorizada manualmente nas configurações do Android para
  envio assistido e leitura de tela; o app explica o que cada uso faz.
- **Notificações**: necessárias para o serviço em segundo plano no Android 13+.
- **Localização**: só para clima/rotas quando pedido.
- **Voz externa**: chave/ID só são usados quando você configura e ativa; o
  texto do diagnóstico mostra qual caminho de voz está ativo.

## Retenção

Nada é enviado a servidor do projeto. O tempo de retenção no provedor de IA,
Fish Audio, GitHub ou provedor de clima segue a política de cada um. No
aparelho, os dados ficam até apagar, desinstalar ou usar “Apagar todos os
dados”. A senha do backup não é armazenada; sem ela o arquivo é ilegível.
