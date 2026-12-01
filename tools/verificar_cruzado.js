// Verifica que TODOS los repos conectados leen exactamente el mismo mapa compartido.
// Uso: node tools/verificar_cruzado.js [carpeta_base]   (por defecto: C:\Users\Admin\Documents\saaaaa)
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const base = process.argv[2] || 'C:\\Users\\Admin\\Documents\\saaaaa';
const MC = require('../mapa_compartido/mapa_compartido.js');
const repos = {
  'leonida-city': '_repos/leonida-city/mapa_compartido/mapa_compartido.json',
  'bahia-omega': 'bahia_omega/mapa_compartido/mapa_compartido.json',
  'caos-2d-v2': 'caos-2d-v2/www/mapa_compartido.json',
  'gta6-minecraft-caos': 'gta6-minecraft-caos/www/mapa_compartido.json',
  'neon-coast': 'neon_coast/mapa_compartido.json',
};
let ref = null, bad = 0;
for (const [n, rel] of Object.entries(repos)) {
  const f = path.join(base, rel);
  if (!fs.existsSync(f)) { console.log('NO CONECTADO', n, '(falta ' + rel + ')'); bad++; continue; }
  const raw = fs.readFileSync(f), sha = crypto.createHash('sha256').update(raw.toString('utf8').replace(/\r\n/g, '\n')).digest('hex').slice(0, 16);
  const h = MC.huella(JSON.parse(raw));
  if (!ref) ref = { sha, h, n };
  const ok = sha === ref.sha && h === ref.h;
  if (!ok) bad++;
  console.log((ok ? 'IGUAL  ' : 'DISTINTO'), n.padEnd(20), 'sha256/16=' + sha, 'edificios=' + /edificios=(\d+)/.exec(h)[1], 'celdas=' + /celdas_tema=(\d+)/.exec(h)[1]);
}
console.log(bad ? 'RESULTADO: ' + bad + ' repo(s) con problema' : 'RESULTADO: todos los repos leen el mismo mapa');
process.exit(bad ? 1 : 0);
