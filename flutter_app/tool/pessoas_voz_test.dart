/// Testes puros do bloco 2C: identificação entre pessoas, privacidade do
/// vínculo de voz e migração tolerante do registro de disparos.
///
/// Roda sem Flutter/emulador:
/// `dart --packages=... --enable-asserts tool/pessoas_voz_test.dart`.
library;

import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/pessoas.dart';
import 'package:jarvis_nova/core/registro_ativacao.dart';

int falhas = 0;
int rodados = 0;

void exigir(bool condicao, String mensagem) {
  rodados++;
  if (!condicao) {
    falhas++;
    print('FALHA: $mensagem');
  }
}

void perto(double? a, double b, String mensagem) {
  exigir(a != null && (a - b).abs() < 0.0001, '$mensagem (obtido: $a)');
}

void main() {
  // -------------------------------------------------- identificação entre pessoas
  final soUma = identificarEntrePessoas({'p_ana': 0.80});
  exigir(soUma.conhecida, 'perfil único acima do limiar identifica');
  exigir(soUma.pessoa == 'p_ana', 'perfil único devolve o id');
  perto(soUma.margem, 0.80, 'margem com um perfil é a similaridade menos zero');
  perto(soUma.confianca, 0.80, 'confiança é a similaridade');
  exigir(soUma.texto(nome: 'Ana') == 'Ana', 'texto usa o nome quando há');

  final duas = identificarEntrePessoas(
    {'p_ana': 0.84, 'p_bruno': 0.60},
    limiar: 0.62,
    margem: 0.08,
  );
  exigir(duas.conhecida && duas.pessoa == 'p_ana',
      'melhor acima do limiar e com margem identifica');
  perto(duas.margem, 0.24, 'margem = melhor - segunda');

  final empate = identificarEntrePessoas(
    {'p_ana': 0.80, 'p_bruno': 0.80},
  );
  exigir(!empate.conhecida, 'empate vira desconhecida');
  exigir(empate.texto(nome: 'Ana') == 'desconhecida',
      'texto de empate é "desconhecida"');
  perto(empate.margem, 0, 'margem do empate é zero');

  final margemCurta = identificarEntrePessoas(
    {'p_ana': 0.70, 'p_bruno': 0.65},
    limiar: 0.62,
    margem: 0.08,
  );
  exigir(!margemCurta.conhecida, 'margem curta vira desconhecida');
  perto(margemCurta.margem, 0.05, 'margem curta é reportada');

  final abaixo = identificarEntrePessoas(
    {'p_ana': 0.50, 'p_bruno': 0.10},
    limiar: 0.62,
  );
  exigir(!abaixo.conhecida, 'abaixo do limiar vira desconhecida');
  perto(abaixo.confianca, 0.50, 'confiança abaixo do limiar é a melhor');

  final vazio = identificarEntrePessoas(const {});
  exigir(!vazio.conhecida, 'mapa vazio vira desconhecida');
  exigir(vazio.texto() == 'desconhecida', 'mapa vazio usa "desconhecida"');

  final perfilAusente = identificarEntrePessoas({'p_ana': 0.90, '': 0.10});
  exigir(perfilAusente.conhecida && perfilAusente.pessoa == 'p_ana',
      'id vazio é ignorado como perfil ausente');

  final invalido = identificarEntrePessoas({'p_ana': double.nan});
  exigir(!invalido.conhecida, 'similaridade inválida não identifica');

  final limiarForaDaFaixa = identificarEntrePessoas(
    {'p_ana': 0.30},
    limiar: 0.05,
  );
  exigir(!limiarForaDaFaixa.conhecida,
      'limiar é preso à faixa segura (0,35–0,90) e não vira 0,05');

  // -------------------------------------------------- privacidade do vínculo
  final agora = DateTime(2026, 12, 23, 10, 0);
  final comVoz = Pessoa(
    id: 'p_1',
    nome: 'Ana',
    consentimento: true,
    vetorDeVoz: 'voz_p_1',
    criadaEm: agora,
    atualizadaEm: agora,
  );
  final json = comVoz.paraJson();
  exigir(!json.containsKey('vetorDeVoz'),
      'vetorDeVoz não entra no JSON exportado da ficha');
  exigir(!jsonDePessoas([comVoz]).contains('voz_p_1'),
      'JSON exportado das pessoas não contém a referência de voz');
  exigir(!comVoz.sanitizada().paraJson().containsKey('vetorDeVoz'),
      'ficha saneada também não exporta vetorDeVoz');

  final antigo = Pessoa.deJson({
    'id': 'p_2',
    'nome': 'Bruno',
    'consentimento': true,
    'criadaEm': '2026-12-01T09:00:00.000',
    'atualizadaEm': '2026-12-01T09:00:00.000',
  });
  exigir(antigo != null && antigo.vetorDeVoz == null,
      'JSON antigo sem o campo vira ficha com vetorDeVoz nulo');
  final comCampoDeJson = Pessoa.deJson({
    'id': 'p_3',
    'nome': 'Carla',
    'consentimento': true,
    'vetorDeVoz': 'voz_p_3',
    'criadaEm': '2026-12-01T09:00:00.000',
    'atualizadaEm': '2026-12-01T09:00:00.000',
  });
  exigir(comCampoDeJson != null && comCampoDeJson.vetorDeVoz == null,
      'JSON importado com vetorDeVoz ignora o campo (voz não vem de backup)');

  // -------------------------------------------------- registro de disparos
  final disparoSemVoz = DisparoDaAtivacao.deMapa({
    'momento': '2026-12-09T14:32:00',
    'palavra': 'Jarvis',
    'conjunto': 'jarvis',
  });
  exigir(disparoSemVoz != null && disparoSemVoz.locutor.isEmpty,
      'registro antigo sem locutor continua válido');
  exigir(disparoSemVoz!.margem == null, 'registro antigo sem margem fica nula');
  exigir(disparoSemVoz.quemFalouTexto == 'quem falou não informado',
      'registro sem nome não inventa quem falou');

  final disparoComVoz = DisparoDaAtivacao(
    momento: DateTime(2026, 12, 9, 14, 32),
    palavra: 'Jarvis',
    conjunto: Persona.jarvis,
    locutor: 'Ana',
    margem: 0.17,
  );
  final mapa = disparoComVoz.paraMapa();
  exigir(mapa['locutor'] == 'Ana', 'mapa guarda o locutor');
  perto((mapa['margem'] as double?), 0.17, 'mapa guarda a margem');
  final voltou = DisparoDaAtivacao.deMapa(mapa);
  exigir(voltou != null && voltou.locutor == 'Ana', 'locutor volta do mapa');
  perto(voltou!.margem, 0.17, 'margem volta do mapa');
  exigir(voltou.descricao.contains('quem falou: Ana'),
      'descrição inclui quem falou quando há nome');
  exigir(disparoSemVoz.descricao.contains('quem falou') == false,
      'descrição sem nome não acrescenta "quem falou"');

  final mapaComNomeSemMargem = {
    'momento': '2026-12-09T14:32:00',
    'palavra': 'Jarvis',
    'conjunto': 'jarvis',
    'locutor': 'Ana',
    'margem': 'lixo',
  };
  final semMargem = DisparoDaAtivacao.deMapa(mapaComNomeSemMargem);
  exigir(semMargem != null && semMargem.locutor == 'Ana' && semMargem.margem == null,
      'margem inválida vira nula sem perder o nome');

  if (falhas > 0) {
    print('\npessoas_voz: $falhas falha(s) em $rodados verificações.');
    throw StateError('pessoas_voz_test falhou');
  }
  print('OK: pessoas_voz — identificação por margem, privacidade do vínculo e '
      'registro tolerante a registros antigos ($rodados verificações).');
}
