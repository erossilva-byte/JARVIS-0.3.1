import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/backup.dart';
import '../core/backup_cifra.dart';
import '../ui_common.dart';
import 'backup_service.dart';

/// Backup e restauração: um arquivo cifrado com o que é do usuário.
///
/// A tela não promete o que o arquivo não leva: conversas, histórico e a
/// configuração de bloqueio ficam de fora, e isso está escrito aqui. O que
/// entra — preferências, fichas de pessoas, tarefas e rotinas, a memória viva,
/// os documentos locais, a agenda local e as chaves do cofre — sai cifrado com uma senha que só
/// a pessoa conhece.
class BackupPage extends StatefulWidget {
  const BackupPage({super.key, this.servico});

  /// Serviço pronto (teste). Sem ele, a tela abre os armazenamentos do aparelho.
  final BackupService? servico;

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  late final Future<BackupService?> _servico = _abrirServico();
  List<ArquivoDeBackup> _arquivos = const <ArquivoDeBackup>[];
  ResultadoExportacao? _ultimaExportacao;
  String? _erro;
  String? _aviso;
  bool _ocupado = false;
  final _textoColado = TextEditingController();

  @override
  void initState() {
    super.initState();
    _servico.then((servico) {
      if (servico != null) _recarregar(servico);
    });
  }

  @override
  void dispose() {
    _textoColado.dispose();
    super.dispose();
  }

  Future<BackupService?> _abrirServico() async {
    if (widget.servico != null) return widget.servico;
    try {
      return await BackupService.abrir();
    } catch (_) {
      if (mounted) {
        setState(() => _erro =
            'Não foi possível abrir a pasta de backups deste aparelho.');
      }
      return null;
    }
  }

  Future<void> _recarregar(BackupService servico) async {
    final arquivos = await servico.listar();
    if (!mounted) return;
    setState(() => _arquivos = arquivos);
  }

  // ------------------------------------------------------------------ senha

  Future<String?> _pedirSenha({required bool confirmar}) async {
    final senha = TextEditingController();
    final repetida = TextEditingController();
    String? recado;
    final resposta = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, atualizar) => AlertDialog(
          title: Text(confirmar
              ? 'Senha do backup novo'
              : 'Senha do backup'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              confirmar
                  ? 'O arquivo guarda suas chaves de IA e suas fichas de pessoa. '
                      'Escolha uma senha de pelo menos 8 caracteres: sem ela o '
                      'arquivo não abre, nem por você.'
                  : 'Digite a senha usada quando este backup foi criado.',
              style: TextStyle(fontSize: 12, color: muted, height: 1.45),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('backup-senha'),
              controller: senha,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Senha'),
            ),
            if (confirmar) ...[
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('backup-senha-repetida'),
                controller: repetida,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Repita a senha'),
              ),
            ],
            if (recado != null) ...[
              const SizedBox(height: 10),
              Text(recado!,
                  key: const ValueKey('backup-senha-aviso'),
                  style: const TextStyle(fontSize: 12, color: Color(0xFFFF8A80))),
            ],
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(c).pop(),
                child: const Text('Cancelar')),
            FilledButton(
              key: const ValueKey('backup-senha-confirmar'),
              onPressed: () {
                final texto = senha.text;
                if (texto.trim().length < CofreDeBackup.tamanhoMinimoDaSenha) {
                  atualizar(() => recado =
                      'A senha precisa de pelo menos 8 caracteres.');
                  return;
                }
                if (confirmar && texto != repetida.text) {
                  atualizar(() => recado = 'As duas senhas não são iguais.');
                  return;
                }
                Navigator.of(c).pop(texto);
              },
              child: const Text('Usar esta senha'),
            ),
          ],
        ),
      ),
    );
    // Os controladores ficam vivos até o diálogo terminar de sair da árvore:
    // descartar aqui derruba o fechamento da rota.
    return resposta;
  }

  // --------------------------------------------------------------- exportar

  Future<void> _exportar() async {
    final servico = await _servico;
    if (servico == null) return;
    final senha = await _pedirSenha(confirmar: true);
    if (senha == null) return;
    setState(() {
      _ocupado = true;
      _erro = null;
      _aviso = null;
    });
    final resultado = await servico.exportar(senha: senha);
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _ultimaExportacao = resultado.ok ? resultado : null;
      _erro = resultado.ok ? null : resultado.erro;
      _aviso = resultado.ok
          ? 'Backup gravado: ${resultado.arquivo?.nome}. Guarde o arquivo fora '
              'do celular também.'
          : null;
    });
    await _recarregar(servico);
  }

  Future<void> _copiarTexto() async {
    final texto = _ultimaExportacao?.texto ?? '';
    if (texto.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: texto));
    if (!mounted) return;
    setState(() => _aviso =
        'O texto do backup foi copiado. Cole num lugar seguro — ele está '
        'cifrado pela sua senha.');
  }

  // ------------------------------------------------------------- apagar tudo

  Future<void> _apagarTudo() async {
    final servico = await _servico;
    if (servico == null || !mounted) return;
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Apagar todos os dados?'),
        content: const Text(
          'Isto apaga deste aparelho as preferências, a memória e o histórico, '
          'as fichas de pessoas, as chaves de IA do cofre e os backups '
          'guardados na pasta do app. Não dá para desfazer. Arquivos que você '
          'copiou para fora do app não são tocados.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: const Text('Cancelar')),
          FilledButton(
            key: const ValueKey('backup-apagar-tudo-confirmar'),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Apagar tudo'),
          ),
        ],
      ),
    );
    if (confirmou != true) return;
    setState(() {
      _ocupado = true;
      _erro = null;
      _aviso = null;
    });
    try {
      final total = await servico.apagarTudo();
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _ultimaExportacao = null;
        _aviso = '$total item(ns) apagados deste aparelho. Arquivos levados '
            'para fora do app não são tocados.';
      });
      await _recarregar(servico);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _erro = 'Não foi possível apagar todos os dados.';
      });
    }
  }

  // -------------------------------------------------------------- restaurar

  Future<void> _restaurarDoArquivo(ArquivoDeBackup arquivo) async {
    final servico = await _servico;
    if (servico == null) return;
    final senha = await _pedirSenha(confirmar: false);
    if (senha == null) return;
    setState(() => _ocupado = true);
    final conferencia = await servico.conferirArquivo(arquivo.caminho,
        senha: senha);
    if (!mounted) return;
    setState(() => _ocupado = false);
    await _aplicar(servico, conferencia, senha);
  }

  Future<void> _restaurarTextoColado() async {
    final servico = await _servico;
    if (servico == null) return;
    final texto = _textoColado.text.trim();
    if (texto.isEmpty) {
      setState(() => _erro = 'Cole o conteúdo do backup antes de conferir.');
      return;
    }
    final senha = await _pedirSenha(confirmar: false);
    if (senha == null) return;
    setState(() => _ocupado = true);
    final conferencia = await servico.conferirTexto(texto, senha: senha);
    if (!mounted) return;
    setState(() => _ocupado = false);
    await _aplicar(servico, conferencia, senha);
  }

  Future<void> _aplicar(
    BackupService servico,
    ConferenciaBackup conferencia,
    String senha,
  ) async {
    if (!conferencia.ok) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Conferência reprovada'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
                'Nada foi restaurado. O arquivo não passou na conferência:',
                style: TextStyle(fontSize: 12.5)),
            const SizedBox(height: 10),
            for (final problema in conferencia.problemas)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• $problema',
                    key: const ValueKey('backup-problema'),
                    style: TextStyle(fontSize: 12, color: muted)),
              ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(c).pop(),
                child: const Text('Entendi')),
          ],
        ),
      );
      return;
    }

    if (!mounted) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Restaurar este backup?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(resumoDoBackup(conferencia),
              key: const ValueKey('backup-resumo'),
              style: const TextStyle(fontSize: 13, height: 1.45)),
          const SizedBox(height: 10),
          for (final secao in conferencia.secoesPresentes)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Icon(Icons.check_circle_outline,
                    size: 14, color: cyan),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(
                        '${nomesDasSecoes[secao]}: '
                        '${conferencia.contagens[secao] ?? conferencia.contagens['pessoas'] ?? 0} '
                        'item(ns) verificados',
                        style: TextStyle(fontSize: 12, color: muted))),
              ]),
            ),
          const SizedBox(height: 10),
          Text(
              'Uma cópia do estado atual deste aparelho é gravada antes de '
              'sobrescrever. Conversas, histórico e bloqueio não são tocados.',
              key: ValueKey('backup-aviso-copia'),
              style: TextStyle(fontSize: 11.5, color: muted, height: 1.45)),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: const Text('Cancelar')),
          FilledButton(
            key: const ValueKey('backup-confirmar-restauracao'),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Restaurar agora'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;

    setState(() {
      _ocupado = true;
      _erro = null;
      _aviso = null;
    });
    final resultado = await servico.restaurar(conferencia, senha: senha);
    if (!mounted) return;
    await _recarregar(servico);
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _erro = resultado.ok ? null : resultado.erro;
    });
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(resultado.ok ? 'Backup restaurado' : 'Restauração parou'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final passo in resultado.passos)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(passo.ok ? Icons.check_circle : Icons.error_outline,
                    size: 15,
                    color: passo.ok ? cyan : const Color(0xFFFF8A80)),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(passo.mensagem,
                        key: ValueKey('backup-passo-${passo.secao}'),
                        style: const TextStyle(fontSize: 12, height: 1.4))),
              ]),
            ),
          if (resultado.snapshot != null) ...[
            const SizedBox(height: 8),
            Text(
                'Cópia do estado anterior: '
                '${resultado.snapshot!.split('/').last}',
                style: TextStyle(fontSize: 11, color: muted)),
          ],
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(c).pop(),
              child: const Text('Fechar')),
        ],
      ),
    );
    if (resultado.ok && mounted) {
      setState(() => _aviso = 'Restauração concluída: '
          '${resultado.passos.length} seção(ões) conferidas depois da escrita.');
    }
  }

  Future<void> _apagar(ArquivoDeBackup arquivo) async {
    final servico = await _servico;
    if (servico == null || !mounted) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Apagar este backup?'),
        content: Text('“${arquivo.nome}” será removido deste aparelho.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.of(c).pop(true),
              child: const Text('Apagar')),
        ],
      ),
    );
    if (confirmar != true) return;
    final apagou = await servico.apagar(arquivo.caminho);
    if (!mounted) return;
    setState(() => _aviso = apagou
        ? 'Backup apagado deste aparelho.'
        : 'Não foi possível apagar este arquivo.');
    await _recarregar(servico);
  }

  // ------------------------------------------------------------------- tela

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('Backup e restauração',
                style: TextStyle(fontSize: 15))),
        body: ListView(padding: const EdgeInsets.all(18), children: [
          const Eyebrow('ESTADO REAL'),
          const SizedBox(height: 8),
          const Text('Seus dados num arquivo, com senha',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w300)),
          const SizedBox(height: 7),
          Text(
            'Entram no arquivo: preferências do app (humor, palavra de '
            'ativação, voz externa, acessibilidade, Zero-Key, modelo por '
            'provedor), fichas de pessoas, tarefas, rotinas e automações, a '
            'memória viva, os documentos locais e as chaves de IA do cofre. '
            'Ficam de fora as conversas, '
            'o histórico e a configuração de bloqueio (PIN e biometria) — eles '
            'têm ciclo próprio e não são restaurados por aqui.',
            key: ValueKey('backup-explicacao'),
            style: TextStyle(color: muted, height: 1.5, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Text(
            'O arquivo sai cifrado (AES-256-GCM) com a senha que você digitar. '
            'Sem essa senha ele não abre — nem por você, nem por ninguém. '
            'Guarde-a junto do arquivo; se perder a senha, o backup é lixo.',
            key: ValueKey('backup-cifra'),
            style: TextStyle(color: muted, height: 1.5, fontSize: 12),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            key: const ValueKey('backup-exportar'),
            onPressed: _ocupado ? null : _exportar,
            icon: const Icon(Icons.save_alt_rounded),
            label: const Text('Criar backup agora'),
          ),
          if (_ocupado) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(minHeight: 2),
          ],
          if (_erro != null) ...[
            const SizedBox(height: 12),
            _Aviso(texto: _erro!, chave: 'backup-erro', erro: true),
          ],
          if (_aviso != null) ...[
            const SizedBox(height: 12),
            _Aviso(texto: _aviso!, chave: 'backup-aviso', erro: false),
          ],
          if (_ultimaExportacao?.arquivo != null) ...[
            const SizedBox(height: 14),
            _CartaoExportacao(
              arquivo: _ultimaExportacao!.arquivo!,
              resumo: resumoDoBackup(_ultimaExportacao!.conferencia!),
              digest: _ultimaExportacao!.conferencia!.digests['carga'] ?? '',
              aoCopiar: _copiarTexto,
            ),
          ],
          const SizedBox(height: 26),
          const Eyebrow('BACKUPS NESTE APARELHO'),
          const SizedBox(height: 8),
          if (_arquivos.isEmpty)
            Text(
              'Nenhum backup nesta pasta ainda. A pasta é privada do app: para '
              'levar o arquivo a outro celular, use “Copiar o texto” e cole lá.',
              key: ValueKey('backup-lista-vazia'),
              style: TextStyle(color: muted, fontSize: 12, height: 1.45),
            ),
          for (final arquivo in _arquivos)
            _LinhaBackup(
              arquivo: arquivo,
              aoRestaurar: _ocupado ? null : () => _restaurarDoArquivo(arquivo),
              aoApagar: _ocupado ? null : () => _apagar(arquivo),
            ),
          const SizedBox(height: 26),
          const Eyebrow('DE OUTRO APARELHO'),
          const SizedBox(height: 8),
          Text(
            'Cole aqui o conteúdo de um backup trazido de outro celular. O '
            'texto inteiro, do abre e fecha chaves até o fim.',
            style: TextStyle(color: muted, fontSize: 12, height: 1.45),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('backup-texto-colado'),
            controller: _textoColado,
            minLines: 3,
            maxLines: 6,
            style: const TextStyle(fontSize: 11.5),
            decoration: const InputDecoration(
                labelText: 'Conteúdo do backup',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const ValueKey('backup-conferir-colar'),
            onPressed: _ocupado ? null : _restaurarTextoColado,
            icon: const Icon(Icons.restore_rounded),
            label: const Text('Conferir e restaurar o texto colado'),
          ),
          const SizedBox(height: 26),
          const Eyebrow('PRIVACIDADE E LGPD'),
          const SizedBox(height: 8),
          Text(
            'Exportar já entrega todos os dados do app num arquivo cifrado. '
            'Para apagar tudo deste aparelho, use o botão abaixo: preferências, '
            'memória, fichas, chaves e backups locais são removidos.',
            key: const ValueKey('backup-lgpd-explicacao'),
            style: TextStyle(color: muted, fontSize: 12, height: 1.45),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const ValueKey('backup-apagar-tudo'),
            onPressed: _ocupado ? null : _apagarTudo,
            icon: const Icon(Icons.delete_forever_rounded),
            style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFFF8A80)),
            label: const Text('Apagar todos os dados'),
          ),
        ]),
      );
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.texto, required this.chave, required this.erro});

  final String texto;
  final String chave;
  final bool erro;

  @override
  Widget build(BuildContext context) => Container(
        key: ValueKey(chave),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: (erro ? const Color(0xFFFF8A80) : cyan).withValues(alpha: .08),
          border: Border.all(
              color: (erro ? const Color(0xFFFF8A80) : cyan)
                  .withValues(alpha: .45)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(texto,
            style: TextStyle(
                fontSize: 12,
                height: 1.45,
                color: erro ? const Color(0xFFFF8A80) : cyan)),
      );
}

class _CartaoExportacao extends StatelessWidget {
  const _CartaoExportacao({
    required this.arquivo,
    required this.resumo,
    required this.digest,
    required this.aoCopiar,
  });

  final ArquivoDeBackup arquivo;
  final String resumo;
  final String digest;
  final VoidCallback aoCopiar;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: panel, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Eyebrow('ÚLTIMO BACKUP'),
          const SizedBox(height: 6),
          Text(arquivo.nome,
              key: const ValueKey('backup-arquivo-nome'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(resumo,
              key: const ValueKey('backup-arquivo-resumo'),
              style: TextStyle(fontSize: 12, color: muted, height: 1.45)),
          const SizedBox(height: 4),
          Text('${(arquivo.tamanho / 1024).toStringAsFixed(1)} kB · '
              'SHA-256 ${digest.substring(0, digest.length < 16 ? digest.length : 16)}…',
              style: TextStyle(fontSize: 11, color: muted)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const ValueKey('backup-copiar-texto'),
            onPressed: aoCopiar,
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copiar o texto do backup'),
          ),
        ]),
      );
}

class _LinhaBackup extends StatelessWidget {
  const _LinhaBackup({
    required this.arquivo,
    required this.aoRestaurar,
    required this.aoApagar,
  });

  final ArquivoDeBackup arquivo;
  final VoidCallback? aoRestaurar;
  final VoidCallback? aoApagar;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
            color: panel, borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          Icon(Icons.inventory_2_outlined, size: 16, color: cyan),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(arquivo.nome,
                  style: const TextStyle(fontSize: 12),
                  overflow: TextOverflow.ellipsis),
              Text(
                  '${dataLegivel(arquivo.modificado.toIso8601String())} · '
                  '${(arquivo.tamanho / 1024).toStringAsFixed(1)} kB',
                  style: TextStyle(fontSize: 10.5, color: muted)),
            ]),
          ),
          TextButton(
            key: ValueKey('backup-restaurar-${arquivo.nome}'),
            onPressed: aoRestaurar,
            child: const Text('Restaurar', style: TextStyle(fontSize: 11.5)),
          ),
          IconButton(
            key: ValueKey('backup-apagar-${arquivo.nome}'),
            onPressed: aoApagar,
            icon: const Icon(Icons.delete_outline, size: 16),
            tooltip: 'Apagar este backup',
          ),
        ]),
      );
}
