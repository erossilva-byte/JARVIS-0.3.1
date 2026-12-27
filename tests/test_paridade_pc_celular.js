'use strict';
const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '..');

const ler = (p) => fs.readFileSync(path.join(root, p), 'utf8');

let falhas = 0, total = 0;
function ok(nome, condicao, detalhe) {
  total++;
  if (condicao) {
    console.log('OK: ' + nome);
  } else {
    falhas++;
    console.log('FALHA: ' + nome + (detalhe ? ' -> ' + detalhe : ''));
  }
}

const html = ler('index.html');
ok('painel PC tem seção Status do PC', /Status do PC/.test(html));
ok('painel PC tem seção Status do celular', /Status do celular/.test(html));
ok('painel PC tem lista de status do celular', /sc-linhas|sc-pareamento/.test(html));
ok('painel PC tem lista de status do PC', /sp-linhas/.test(html));

const pareamentoPc = ler('platforms/desktop/pareamento.js');
ok('pareamento PC define protocolo jarvis/2', /PROTOCOLO = 'jarvis\/2'/.test(pareamentoPc));
ok('pareamento PC define ações remotas', /ACOES_REMOTAS/.test(pareamentoPc));

const controlePc = ler('platforms/desktop/controle.js');
ok('controle do PC define ações fechadas', /ACOES_DO_PC/.test(controlePc));
ok('controle do PC define ações perigosas', /ACOES_PERIGOSAS/.test(controlePc));

ok('módulo sync_pacote.js existe', fs.existsSync(path.join(root, 'sync_pacote.js')));
ok('módulo wake_on_lan.js existe', fs.existsSync(path.join(root, 'wake_on_lan.js')));
ok('módulo pareamento.js (web) existe', fs.existsSync(path.join(root, 'pareamento.js')));

ok('Flutter tem payload_qr.dart', fs.existsSync(path.join(root, 'flutter_app', 'lib', 'core', 'payload_qr.dart')));
ok('Flutter tem qr_pareamento.dart', fs.existsSync(path.join(root, 'flutter_app', 'lib', 'services', 'qr_pareamento.dart')));

ok('CSS do PC existe (core.css)', fs.existsSync(path.join(root, 'core.css')));
ok('CSS do PC existe (nucleo_v3.css)', fs.existsSync(path.join(root, 'nucleo_v3.css')));

console.log(`\nParidade PC ↔ celular: ${total - falhas}/${total} verificações aprovadas.`);
if (falhas > 0) process.exit(1);