// Genera mapa_compartido/mapa_compartido.json a partir de los datos de
// scripts/costa_violeta.gd (distrito), scripts/city.gd (ciudad infinita) y
// gta6-minecraft-caos/www/mapas.js (temas Bahia/Cubos/San Sombra, muestreados).
// Uso: node tools/gen_mapa_compartido.js   (determinista: misma salida siempre)
const fs = require('fs'), path = require('path');
const h2 = (a, b) => { const s = Math.sin(a * 127.1 + b * 311.7) * 43758.5453; return s - Math.floor(s); };
const vn = (x, y) => { const xi = Math.floor(x), yi = Math.floor(y), xf = x - xi, yf = y - yi, u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf);
  return (h2(xi, yi) * (1 - u) + h2(xi + 1, yi) * u) * (1 - v) + (h2(xi, yi + 1) * (1 - u) + h2(xi + 1, yi + 1) * u) * v; };
const r1 = v => Math.round(v * 100) / 100;

// ---------- Costa Violeta (metros; x = hacia el mar +, z = norte/sur) ----------
const calles = [
  { id: 'av_costa', tipo: 'avenida', a: [0, -78], b: [0, 70], ancho: 14, doble_sentido: true },
  { id: 'av_oeste', tipo: 'avenida', a: [-92.5, -78], b: [-92.5, 70], ancho: 14, doble_sentido: true },
  { id: 'calle_norte', tipo: 'calle', a: [-92.5, -69.5], b: [0, -69.5], ancho: 11, doble_sentido: true },
  { id: 'calle_sur', tipo: 'calle', a: [-92.5, 62.5], b: [0, 62.5], ancho: 11, doble_sentido: true },
  { id: 'paseo_maritimo', tipo: 'peatonal', a: [18, -83], b: [18, 77], ancho: 4, doble_sentido: false },
];
const aceras = [-97, -7, 7].map(x => ({ eje: 'z', x, z0: -82, z1: 76, ancho: 1.5 }))
  .concat([-75, 70].map(z => ({ eje: 'x', z, x0: -99, x1: 5, ancho: 1.5 })));
const tonos = ['#e7aab6', '#84c3b9', '#ece0bf', '#a2b5dc'];
const letreros = ['HOTEL VIOLETA', 'SALON LUNA', 'PASEO AZUL', 'CLUB MAREA', 'RADIO COSTA', 'CAFÉ PALMA'];
const tipos_fila = ['hotel', 'tienda', 'tienda', 'tienda', 'tienda', 'tienda'];
const edificios = [], tiendas = [];
let n = 0;
for (let row = 0; row < 6; row++) for (let col = 0; col < 4; col++) {
  const x = -18 - col * 20.5, z = -54 + row * 21, alto = r1(9 + h2(row * 7 + 1, col * 3 + 2) * 11);
  const id = `ed_${row}_${col}`;
  const e = { id, x, z, w: 13, d: 16, alto, tono: tonos[(row + col) % 4], fila: row, col, tipo: 'residencial' };
  if (col === 0) { e.tipo = tipos_fila[row]; e.letrero = letreros[row]; }
  if (row === 2 && col === 1) { e.tipo = 'banco'; e.letrero = 'BANCO VIOLETA'; }
  edificios.push(e);
  if (e.tipo === 'tienda' || e.tipo === 'hotel') tiendas.push({ id: 'tienda_' + (++n), edificio: id, nombre: e.letrero, puerta: [r1(x + 6.6), r1(z)], categoria: e.tipo });
}
const banco = edificios.filter(e => e.tipo === 'banco').map(e => ({ id: 'banco_1', edificio: e.id, nombre: e.letrero, puerta: [r1(e.x + 6.6), e.z] }));
const manzanas = [];
for (let row = 0; row < 6; row++) manzanas.push({ id: 'mz_' + row, x0: -18 - 3 * 20.5 - 6.5, x1: -18 + 6.5, z0: -54 + row * 21 - 8, z1: -54 + row * 21 + 8, edificios: [0, 1, 2, 3].map(c => `ed_${row}_${c}`) });
const palmeras = [], farolas = [];
for (let row = 0; row < 6; row++) {
  const z = -54 + row * 21;
  palmeras.push({ x: 11, z: z + 3, alto: r1(4.2 + h2(row, 9) * 2.3) });
  farolas.push({ x: 8.6, z: z - 4, color: row % 2 === 0 ? '#ffb1ae' : '#68d7ff' });
}
const portales = [
  { id: 'a_ciudad_infinita', desde: 'costa_violeta', pos: [0, 0, 24], radio: 3, destino: 'ciudad_infinita', destino_pos: [1003, 0.6, 3], nota: 'en leonida-city se activa tecleando "gato"' },
  { id: 'a_costa_violeta', desde: 'ciudad_infinita', pos: [1000, 0, 0], radio: 3, destino: 'costa_violeta', destino_pos: [4, 1, 26.5], nota: 'plaza de la ciudad infinita; tecla Q o teclear "costa"' },
];
const spawns = {
  jugador: [4, 1, 26.5], coche: [2.5, 0.67, 24],
  peatones: { x0: 10.5, x1: 12.5, z0: -58, z1: 58, cantidad: 12 },
  trafico: { circuito: 'bucle', max: 10 },
};
const rutas = {
  carrera: [[2.5, -35], [-54, -69.5], [-92.5, 0], [-55, 62.5], [2.5, 34]],
  bucle: [[2.5, -69.5], [-92.5, -69.5], [-92.5, 62.5], [2.5, 62.5]],
  entregas: [[2.5, -20], [12, 40], [-40, -69.5], [-92.5, -30], [-92.5, 35], [-30, 62.5], [14, -60], [-70, -69.5], [-75, 62.5], [2.5, 55]],
};
const zonas = [
  { id: 'distrito', tipo: 'asfalto', x0: -112, x1: 24, z0: -84, z1: 78 },
  { id: 'playa', tipo: 'arena', x0: 7, x1: 31, z0: -84, z1: 78 },
  { id: 'oceano', tipo: 'agua', x0: 15, x1: 165, z0: -153, z1: 147 },
  { id: 'limite_jugable', tipo: 'limite', x0: -110, x1: 29.5, z0: -83.5, z1: 77 },
];
const costa = { id: 'costa_violeta', origen: [0, 0], calles, aceras, manzanas, edificios, tiendas, banco, palmeras, farolas,
  portales: portales.filter(p => p.desde === 'costa_violeta'), spawns, rutas, zonas };

// ---------- Ciudad infinita (city.gd): reglas, no lista ----------
const chunkH = (cx, cz, k) => { const s = Math.sin(cx * 127.1 + cz * 311.7 + k * 74.7) * 43758.5453; return s - Math.floor(s); };
const infinita = {
  id: 'ciudad_infinita', origen: [1000, 0], chunk: 60, radio_carga: 2, lotes_por_chunk: 4,
  parque_prob: 0.16, alto: { min: 8, max: 60, curva: 'cuadrado' }, ancho: { min: 13, max: 21 },
  chunk_gato: [9, -7], plaza: [0, 0],
  paletas: ['#e7aab6', '#84c3b9', '#a2b5dc', '#ece0bf', '#c9a0ff', '#ff9a7a'],
  hash: 'fposmod(sin(cx*127.1 + cz*311.7 + k*74.7) * 43758.5453, 1.0)',
  portales: portales.filter(p => p.desde === 'ciudad_infinita'),
  muestra_hash: [[0, 0, 0], [3, -2, 1], [9, -7, 3], [-5, 4, 30]].map(([a, b, k]) => ({ cx: a, cz: b, k, v: Math.round(chunkH(a, b, k) * 1e6) / 1e6 })),
};

// ---------- Temas de gta6-minecraft-caos/www/mapas.js (muestreados 40x40 celdas) ----------
const SEA = 168, isHouse = (i, j) => h2(i >> 1, (j >> 1) + 31) > .965, biome = (i, j) => vn(i / 40, j / 40 + 9);
const T = {
  cubos: (i, j) => { if (isHouse(i, j)) return 2; const nn = vn(i / 7, j / 7) * .7 + vn(i / 2.6, j / 2.6) * .3, b = biome(i, j); return Math.max(0, Math.floor(nn * (b > .6 ? 9 : 7)) - 1); },
  bahia: (i, j) => { const x = i * 6; if (x >= SEA - 26) return 0; const d = h2(Math.floor(i / 14), Math.floor(j / 14) + 3), r = h2(i >> 1, j >> 1); if (x > SEA - 70) return 2 + Math.floor(r * 4); return d > .72 ? 6 + Math.floor(r * 7) : 1 + Math.floor(r * 3); },
  sombra: (i, j) => { if (j < -28) { const nn = vn(i / 5, j / 5); return Math.min(13, Math.floor((-28 - j) * .22 + nn * 5)); } if (i > 50) return h2(i, j) < .06 ? 1 : 0; const dc = Math.hypot(i - 6, j - 6); if (dc < 13) return 5 + Math.floor(h2(i >> 1, j >> 1) * 8); return h2(i >> 1, j >> 1) < .55 ? 1 + Math.floor(h2(i, j + 5) * 2) : 0; },
};
const meta = {
  cubos: { nombre: 'Mundo de Cubos', mar_x: null, cielo: { hor: [.75, .88, 1], top: [.25, .48, .95] } },
  bahia: { nombre: 'Bahía Neón 80s', mar_x: SEA, cielo: { hor: [1, .75, .62], top: [.15, .45, .95] } },
  sombra: { nombre: 'San Sombra 90s', mar_x: null, cielo: { hor: [1, .7, .45], top: [.35, .45, .72] } },
};
const temas = {};
for (const k of Object.keys(T)) {
  const g = []; for (let j = -20; j < 20; j++) { const row = []; for (let i = -20; i < 20; i++) row.push(T[k](i, j)); g.push(row); }
  temas[k] = Object.assign({ celda_m: 6, origen_celda: [-20, -20], ancho: 40, alto: 40, formula: 'gta6-minecraft-caos/www/mapas.js h(i,j)', alturas: g }, meta[k]);
}

const mapa = {
  esquema: 'mapa_compartido/1', version: '1.0.0', unidad: 'metros', ejes: 'x=este(mar), z=sur; y=arriba',
  generado_por: 'tools/gen_mapa_compartido.js', fuentes: ['scripts/costa_violeta.gd', 'scripts/city.gd', 'gta6-minecraft-caos/www/mapas.js'],
  distritos: { costa_violeta: costa, ciudad_infinita: infinita }, temas_cuadricula: temas,
};
const out = path.join(__dirname, '..', 'mapa_compartido', 'mapa_compartido.json');
fs.writeFileSync(out, JSON.stringify(mapa, null, 1) + '\n');
console.log('escrito', out, fs.statSync(out).size, 'bytes');
