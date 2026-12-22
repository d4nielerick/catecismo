// Roda a busca do site (assets/js/search.js) de verdade e grava o que ela devolve, para o teste em Swift comparar.
// Uso, de qualquer pasta:  node ios-catecismo/CatecismoTests/gera-esperados.mjs
// Rode de novo quando data/catecismo.json ou assets/js/search.js mudarem.
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { buscar } from '../../assets/js/search.js';

const aqui = path.dirname(fileURLToPath(import.meta.url));
const raiz = path.join(aqui, '..', '..');
const { paragrafos } = JSON.parse(readFileSync(path.join(raiz, 'data', 'catecismo.json'), 'utf-8'));

const consultas = [
  'eucaristia', 'sacramentos', 'oração', 'oracao', 'Trindade', 'trindade',
  'deus',                    // mais de 200: entra o corte por relevância
  'igreja', 'cristo', 'fé', 'amor', 'pecado',
  'a', '', '   ', ' é ',     // uma letra, vazia, só espaços
  'Espírito Santo', 'vida eterna', 'pai nosso', 'reino de deus', 'filho de deus',  // várias palavras
  '  batismo  ', 'BATISMO', 'coração', 'cora', 'ora', 'penitência e reconciliação',
  'símbolo dos apóstolos',   // só no título de capítulo/artigo em muitos parágrafos
  'artigo 3', 'são', 'n\'ele', 'xyzzy', 'santíssima', 'maria', 'anjos',
];

const saida = {
  origem: 'assets/js/search.js buscar(), sobre data/catecismo.json',
  paragrafos: paragrafos.length,
  consultas: consultas.map(consulta => {
    const r = buscar(consulta, paragrafos);
    return { consulta, total: r.total, numeros: r.paragrafos.map(p => p.numero) };
  }),
};
writeFileSync(path.join(aqui, 'esperados-busca.json'), JSON.stringify(saida) + '\n');
for (const c of saida.consultas) console.log(`${JSON.stringify(c.consulta).padEnd(34)} total ${String(c.total).padStart(4)}  mostrados ${c.numeros.length}`);
