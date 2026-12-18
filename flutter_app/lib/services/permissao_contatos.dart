import 'package:material_ui/material_ui.dart';

import 'aparelho_service.dart';
import '../core/texto_vivo.dart';

/// Texto mostrado **antes** do popup do Android.
///
/// O Android só aceita pedir uma permissão depois que a pessoa entende para que
/// ela serve; o app explica em português o que lê, o que não sai do aparelho e
/// como revogar. Nada de jargão de permissão.
String get explicacaoContatos => comPersona(
    'O JARVIS usa a agenda para achar o número de quem você pedir por voz — '
    '“mande mensagem para o Ricardo”, “ligue para a Ana” — e para exportar seus '
    'contatos quando você mandar.\n\n'
    'A leitura acontece só neste aparelho: nenhum contato é enviado para a '
    'internet nem guardado fora do celular. O acesso pode ser retirado a '
    'qualquer momento em Ajustes › Apps › JARVIS Nova › Permissões.');

/// Explicação quando o Android já negou (inclusive com “não perguntar de novo”).
String get negadoContatos => comPersona(
    'O Android não liberou a agenda, então o JARVIS não consegue buscar contatos '
    'nem mandar mensagem para alguém pelo nome.\n\n'
    'Se o popup não apareceu, é porque a permissão foi negada antes: dá para '
    'liberar à mão em Ajustes › Apps › JARVIS Nova › Permissões › Contatos.');

/// Garante o acesso aos contatos com explicação antes do popup.
///
/// Devolve `true` só quando o Android confirmou a permissão. Fora do Android
/// (testes, Windows) devolve `false` e a tela continua funcionando.
Future<bool> garantirContatos(
    BuildContext context, AparelhoService servico) async {
  var concedida = false;
  try {
    concedida = await servico.permissaoConcedida('contatos');
  } on AparelhoIndisponivel {
    return false;
  }
  if (concedida) return true;
  if (!context.mounted) return false;

  final quer = await showDialog<bool>(
    context: context,
    builder: (contexto) => AlertDialog(
      title: const Text('Ler os contatos?'),
      content: Text(explicacaoContatos),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(contexto).pop(false),
          child: const Text('Agora não'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(contexto).pop(true),
          child: const Text('Autorizar'),
        ),
      ],
    ),
  );
  if (quer != true || !context.mounted) return false;

  try {
    final pedido = await servico.pedirPermissao('contatos');
    if (pedido.ok) return true;
  } on AparelhoIndisponivel {
    return false;
  }
  if (!context.mounted) return false;

  // Negado: a única saída é a tela de Ajustes do próprio app.
  final ajustes = await showDialog<bool>(
    context: context,
    builder: (contexto) => AlertDialog(
      title: const Text('Contatos sem acesso'),
      content: Text(negadoContatos),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(contexto).pop(false),
          child: const Text('Fechar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(contexto).pop(true),
          child: const Text('Abrir Ajustes'),
        ),
      ],
    ),
  );
  if (ajustes == true) {
    try {
      await servico.abrirAjustes('app');
    } on AparelhoIndisponivel {
      return false;
    }
  }
  return false;
}
