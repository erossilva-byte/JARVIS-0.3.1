import 'package:material_ui/material_ui.dart';

import '../core/diagnostico_voz.dart';
import '../core/frases_offline.dart';
import '../core/persona.dart';
import '../core/plano_fala.dart';
import '../core/voz_externa.dart';
import '../ui_common.dart';
import 'frases_offline_service.dart';
import 'voz_externa_service.dart';

/// Voz externa: o ID, a chave e o botão de teste.
///
/// A tela fala a verdade em três estados — sem chave, chave cadastrada mas voz
/// desligada, e voz ligada. A chave é escrita no cofre do aparelho e nunca é
/// relida para a tela.
class VozExternaPage extends StatefulWidget {
  const VozExternaPage({super.key, this.servico, this.frasesOffline});

  final VozExternaService? servico;

  /// Pacote de frases offline; testes e telas podem injetar outra pasta.
  final FrasesOfflineService? frasesOffline;

  @override
  State<VozExternaPage> createState() => _VozExternaPageState();
}

class _VozExternaPageState extends State<VozExternaPage> {
  late final VozExternaService _servico = widget.servico ?? VozExternaService();
  late final FrasesOfflineService _offline =
      widget.frasesOffline ?? FrasesOfflineService(voz: _servico);
  final campoId = TextEditingController();
  final campoIdUltron = TextEditingController();
  final campoChave = TextEditingController();
  String id = idVozPadrao;
  String idUltron = idVozPadraoUltron;
  bool ativa = false;
  bool temChave = false;
  /// Este build traz chave(s) de `FISHAUDIO_API_KEY_1/2/3`; a do cofre fica de
  /// reserva apenas quando o build não traz nenhuma.
  bool chavesDoBuild = false;
  bool sempre = false;
  int prazoSegundos = prazoVozExternaPadrao.inSeconds;
  String status = '';
  bool ocupado = false;
  EstadoPacoteOffline? _pacote;
  bool _gerando = false;
  String _statusPacote = '';

  @override
  void initState() {
    super.initState();
    _carregar();
    // Só LÊ o que já está no aparelho: nada é gerado nem baixado sozinho.
    _carregarPacote();
  }

  Future<void> _carregar() async {
    final atual = await _servico.id();
    final atualUltron =
        await _servico.idDaPersona(Persona.ultron) ?? idVozPadraoUltron;
    final ligada = await _servico.ativa();
    final chave = await _servico.lerChave();
    // Preferências novas: aparelho antigo ou cofre indisponível cai no padrão.
    bool sempreSalvo = false;
    int prazoSalvo = prazoVozExternaPadrao.inSeconds;
    try {
      sempreSalvo = await _servico.sempre();
      prazoSalvo = prazoDeSegundos(await _servico.prazoSegundos()).inSeconds;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      id = atual;
      campoId.text = atual;
      idUltron = atualUltron;
      campoIdUltron.text = atualUltron;
      ativa = ligada;
      temChave = chave != null;
      chavesDoBuild = chavesDoAmbiente().isNotEmpty;
      sempre = sempreSalvo;
      prazoSegundos = prazoSalvo;
      status = resumoVozExterna(atual, ativa: ligada, temChave: chave != null);
    });
    // A conversa lê este retrato em vez de consultar o cofre a cada frase.
    VozExternaConfig.definir(
      ativa: ligada,
      temChave: chave != null,
      sempre: sempreSalvo,
      prazoSegundos: prazoSalvo,
    );
  }

  @override
  void dispose() {
    campoId.dispose();
    campoIdUltron.dispose();
    campoChave.dispose();
    super.dispose();
  }

  Future<void> _salvarId() async {
    await _servico.gravarId(campoId.text);
    await _carregar();
  }

  /// ID secundário: é a voz que o ULTRON usa quando a persona dele está ativa.
  Future<void> _salvarIdUltron() async {
    final texto = campoIdUltron.text.trim();
    await _servico.gravarIdDaPersona(
        Persona.ultron, idVozValido(texto) ? texto : '');
    await _carregar();
    if (!mounted) return;
    setState(() => status = idVozValido(texto)
        ? 'ID de voz do ULTRON salvo. Ao ativar o ULTRON, a voz muda para ele.'
        : 'ID do ULTRON apagado: ele volta ao ID padrão do ULTRON.');
  }

  Future<void> _salvarChave() async {
    final texto = campoChave.text.trim();
    if (texto.isEmpty) {
      setState(() => status = 'Cole a chave do serviço para salvar.');
      return;
    }
    await _servico.gravarChave(texto);
    campoChave.clear();
    await _carregar();
    if (!mounted) return;
    setState(() => status = 'Chave salva no cofre do aparelho. Ela não volta '
        'para a tela.');
  }

  Future<void> _alternar(bool valor) async {
    await _servico.definirAtiva(valor);
    await _carregar();
    VozExternaConfig.definir(
      ativa: valor,
      temChave: await _servico.lerChave() != null,
      sempre: sempre,
      prazoSegundos: prazoSegundos,
    );
  }

  /// “Sempre externa”: vale na resposta seguinte, sem reiniciar o app.
  Future<void> _alternarSempre(bool valor) async {
    await _servico.definirSempre(valor);
    if (!mounted) return;
    setState(() => sempre = valor);
    VozExternaConfig.definir(
        ativa: ativa, temChave: temChave, sempre: valor);
  }

  Future<void> _definirPrazo(int segundos) async {
    await _servico.definirPrazoSegundos(segundos);
    if (!mounted) return;
    setState(() => prazoSegundos = prazoDeSegundos(segundos).inSeconds);
    VozExternaConfig.definir(
        ativa: ativa, temChave: temChave, prazoSegundos: prazoSegundos);
  }

  Future<void> _testar() async {
    setState(() {
      ocupado = true;
      status = 'Gerando o áudio…';
    });
    final resultado = await _servico
        .gerar('Bom dia. Eu sou o JARVIS. Esta é a voz externa configurada.');
    if (!mounted) return;
    if (!resultado.ok) {
      setState(() {
        ocupado = false;
        status = resultado.erro ?? 'Não foi possível gerar o áudio.';
      });
      return;
    }
    final tocou = await _servico.tocar(resultado.audio!);
    if (!mounted) return;
    setState(() {
      ocupado = false;
      status = tocou
          ? 'Áudio gerado e tocado neste aparelho.'
          : 'Áudio gerado (${resultado.audio!.length} bytes), mas este aparelho '
              'não tocou: o canal de voz do Android não respondeu.';
    });
  }

  /// Mostra o que aconteceu de verdade na última tentativa — sem a chave.
  void _abrirDiagnostico() {
    final texto = resumoDoDiagnostico(
      DiarioDaVoz.ultimo,
      ativa: ativa,
      temChave: temChave,
      prazo: prazoVozExternaPadrao,
    );
    showDialog<void>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('Diagnóstico da voz', style: TextStyle(fontSize: 16)),
        content: SingleChildScrollView(
          child: Text(texto,
              key: const ValueKey('voz-externa-diagnostico-texto'),
              style: const TextStyle(fontSize: 12, height: 1.5)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> _carregarPacote() async {
    final estado = await _offline.estado();
    if (!mounted) return;
    setState(() => _pacote = estado);
  }

  Future<void> _gerarPacote() async {
    setState(() {
      _gerando = true;
      _statusPacote = 'Gerando 0 de ${frasesOffline.length} frases…';
    });
    final resultado = await _offline.gerar(aoProgredir: (feitas, total) {
      if (!mounted) return;
      setState(() => _statusPacote = 'Gerando $feitas de $total frases…');
    });
    final estado = await _offline.estado();
    if (!mounted) return;
    final faltam = resultado.total - resultado.prontas;
    setState(() {
      _gerando = false;
      _pacote = estado;
      _statusPacote = faltam == 0 && resultado.total > 0
          ? 'Pacote completo: ${estado.prontas} frases, '
              '${formatarBytes(estado.bytes)}.'
          : 'Ficaram $faltam frases de fora. ${resultado.motivo} '
              'A voz do aparelho continua valendo.';
    });
  }

  Future<void> _apagarPacote() async {
    final apagou = await _offline.apagar();
    final estado = await _offline.estado();
    if (!mounted) return;
    setState(() {
      _pacote = estado;
      _statusPacote = apagou
          ? 'Pacote apagado. As frases voltam a precisar de internet.'
          : 'Não consegui apagar o pacote neste aparelho.';
    });
  }

  Future<void> _conferirVozAndroid() async {
    final tem = await _offline.vozAndroidPtBr();
    if (!mounted) return;
    setState(() => _statusPacote = tem
        ? 'O Android confirmou voz pt-BR instalada: ela fala offline '
            'qualquer texto, com qualidade menor que a do ID.'
        : 'O Android não confirmou voz pt-BR instalada. Abra a voz do Android '
            'e baixe o pacote de português do Brasil.');
  }

  Future<void> _abrirVozAndroid() async {
    final abriu = await _offline.abrirVozAndroid();
    if (!mounted) return;
    setState(() => _statusPacote = abriu
        ? 'Abri a tela de voz do Android. O download do idioma é feito lá, '
            'não pelo JARVIS.'
        : 'O Android não abriu a tela de voz deste aparelho.');
  }

  String get _textoPacote {
    final pacote = _pacote;
    if (pacote == null) return 'Conferindo o pacote no aparelho…';
    if (pacote.total == 0) return 'Nenhuma frase prevista no catálogo.';
    final quando = pacote.atualizadoEm;
    final data = quando == null
        ? ''
        : ' · atualizado em ${quando.day.toString().padLeft(2, '0')}/'
            '${quando.month.toString().padLeft(2, '0')}';
    final corrompidas = pacote.corrompidas > 0
        ? ' · ${pacote.corrompidas} arquivo(s) corrompido(s)'
        : '';
    return '${pacote.prontas} de ${pacote.total} frases prontas · '
        '${formatarBytes(pacote.bytes)}$data$corrompidas';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title:
              const Text('Voz externa (ID)', style: TextStyle(fontSize: 15))),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        const Eyebrow('VOZ EXTERNA'),
        const SizedBox(height: 8),
        const Text('Uma voz por ID',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w300)),
        const SizedBox(height: 7),
        Text(resumoVozExterna(id, ativa: ativa, temChave: temChave),
            key: const ValueKey('voz-externa-resumo'),
            style: TextStyle(color: muted, height: 1.5, fontSize: 12)),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('voz-id-campo'),
          controller: campoId,
          decoration: InputDecoration(
              labelText: 'ID de voz (reference_id)',
              hintText: idVozPadrao,
              helperText: 'No Fish Audio, abra a voz escolhida e copie o ID. '
                  'Padrão do app: $idVozPadrao'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey('voz-id-salvar'),
          onPressed: _salvarId,
          icon: const Icon(Icons.save_rounded, size: 18),
          label: const Text('Salvar ID'),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('voz-id-ultron-campo'),
          controller: campoIdUltron,
          decoration: InputDecoration(
              labelText: 'ID de voz do ULTRON (secundário)',
              hintText: idVozPadraoUltron,
              helperText: 'Separado do ID do JARVIS: ao ativar o ULTRON, a voz '
                  'passa a ser esta. Padrão do app: $idVozPadraoUltron'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey('voz-id-ultron-salvar'),
          onPressed: _salvarIdUltron,
          icon: const Icon(Icons.save_rounded, size: 18),
          label: const Text('Salvar ID do ULTRON'),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('voz-chave-campo'),
          controller: campoChave,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
              labelText: 'Chave da API ($nomeServicoVoz)',
              helperText: chavesDoBuild
                  ? 'Este build usa as chaves definidas em '
                      '$nomeChaveVoz1/$nomeChaveVoz2/$nomeChaveVoz3; a chave '
                      'salva aqui só vale quando o build não traz nenhuma.'
                  : temChave
                      ? 'Já existe uma chave salva no cofre; cole outra só '
                          'para trocar.'
                      : 'Crie a chave em fish.audio → API keys. Ela fica no '
                          'cofre do aparelho e não volta para a tela.'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey('voz-chave-salvar'),
          onPressed: _salvarChave,
          icon: const Icon(Icons.key_rounded, size: 18),
          label: const Text('Salvar chave'),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          key: const ValueKey('voz-externa-ativa'),
          value: ativa,
          onChanged: _alternar,
          contentPadding: EdgeInsets.zero,
          title: const Text('Usar esta voz nas respostas',
              style: TextStyle(fontSize: 12.5)),
          subtitle: Text(
              'Desligada, o JARVIS fala com a voz do aparelho.',
              style: TextStyle(color: muted, fontSize: 10.5)),
        ),
        SwitchListTile(
          key: const ValueKey('voz-externa-sempre'),
          value: sempre,
          onChanged: _alternarSempre,
          contentPadding: EdgeInsets.zero,
          title: const Text('Sempre externa',
              style: TextStyle(fontSize: 12.5)),
          subtitle: Text(
              'Em rede móvel ou bateria baixa, continua na voz da nuvem em '
              'vez de trocar pela do aparelho.',
              style: TextStyle(color: muted, fontSize: 10.5)),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final segundos in prazosDeVozExterna)
              ChoiceChip(
                key: ValueKey('voz-externa-prazo-$segundos'),
                selected: prazoSegundos == segundos,
                onSelected: (_) => _definirPrazo(segundos),
                label: Text('$segundos s'),
              ),
          ],
        ),
        Text('Prazo da voz da nuvem antes de o aparelho falar.',
            style: TextStyle(color: muted, fontSize: 10.5)),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const ValueKey('voz-externa-testar'),
          onPressed: ocupado ? null : _testar,
          icon: const Icon(Icons.play_circle_outline_rounded),
          label: Text(ocupado ? 'Testando…' : 'Testar voz'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey('voz-externa-diagnostico'),
          onPressed: _abrirDiagnostico,
          icon: const Icon(Icons.monitor_heart_outlined, size: 18),
          label: const Text('Diagnóstico da voz'),
        ),
        const SizedBox(height: 12),
        if (status.isNotEmpty)
          Text(status,
              key: const ValueKey('voz-externa-status'),
              style: TextStyle(color: cyan, fontSize: 11, height: 1.45)),
        const SizedBox(height: 18),
        const Eyebrow('VOZ OFFLINE'),
        const SizedBox(height: 6),
        Text(
          'A voz do ID é um clone na nuvem: os pesos não são baixáveis. Sem '
          'internet, tocam apenas as frases previstas abaixo, geradas uma vez '
          'com essa voz. Qualquer outro texto continua precisando da nuvem.',
          key: const ValueKey('voz-offline-explicacao'),
          style: TextStyle(color: muted, fontSize: 10.5, height: 1.45),
        ),
        const SizedBox(height: 8),
        Text(_textoPacote,
            key: const ValueKey('voz-offline-estado'),
            style: TextStyle(color: cyan, fontSize: 11, height: 1.45)),
        const SizedBox(height: 4),
        Text(
          'Tamanho estimado do pacote: '
          '${formatarBytes(bytesEstimadosDoPacote())}. Nada é baixado sozinho '
          'e nada entra no APK.',
          key: const ValueKey('voz-offline-estimativa'),
          style: TextStyle(color: muted, fontSize: 10.5, height: 1.45),
        ),
        const SizedBox(height: 8),
        if (!temChave)
           Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Sem chave salva, as frases não podem ser geradas agora. A voz '
              'do aparelho continua valendo.',
              key: ValueKey('voz-offline-sem-chave'),
              style: TextStyle(color: muted, fontSize: 10.5, height: 1.45),
            ),
          ),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              key: const ValueKey('voz-offline-gerar'),
              onPressed: (_gerando || !temChave) ? null : _gerarPacote,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(_gerando ? 'Gerando…' : 'Gerar/atualizar'),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            key: const ValueKey('voz-offline-apagar'),
            onPressed: _gerando ? null : _apagarPacote,
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Apagar'),
          ),
        ]),
        const SizedBox(height: 12),
        const Text('Voz do Android (pt-BR)',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400)),
        const SizedBox(height: 4),
         Text(
          'O próprio Android sintetiza qualquer texto sem internet, com '
          'qualidade menor. O pacote de idioma é baixado na tela do sistema, '
          'nunca pelo JARVIS.',
          key: ValueKey('voz-offline-android-texto'),
          style: TextStyle(color: muted, fontSize: 10.5, height: 1.45),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const ValueKey('voz-offline-android-abrir'),
              onPressed: _abrirVozAndroid,
              icon: const Icon(Icons.record_voice_over_outlined, size: 18),
              label: const Text('Abrir voz do Android'),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            key: const ValueKey('voz-offline-android-conferir'),
            onPressed: _conferirVozAndroid,
            icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
            label: const Text('Conferir'),
          ),
        ]),
        if (_statusPacote.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_statusPacote,
                key: const ValueKey('voz-offline-status'),
                style:
                     TextStyle(color: cyan, fontSize: 11, height: 1.45)),
          ),
        const SizedBox(height: 18),
        const Eyebrow('O QUE ISSO MUDA'),
        const SizedBox(height: 6),
        for (final limite in limitesVozExterna)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 14, color: muted),
              const SizedBox(width: 7),
              Expanded(
                  child: Text(limite,
                      key: const ValueKey('voz-externa-limite'),
                      style: TextStyle(
                          color: muted, fontSize: 10.5, height: 1.45))),
            ]),
          ),
      ]));
}
