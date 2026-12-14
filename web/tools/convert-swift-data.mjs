// Zet de Swift-databases (ingrediënten, recepten, weetjes) om naar web/js/data.js.
// Gebruik: node web/tools/convert-swift-data.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url));
const res = join(here, '..', '..', 'IedereDagBeter', 'Resources');
const read = (f) => readFileSync(join(res, f), 'utf8');

// Enum-literals (.ontbijt) na een komma/haak omzetten naar strings.
const enums = (s) => s.replace(/(?<=[,\[(]\s*)\.([a-zA-Z]\w*)/g, "'$1'");

function arrayAfter(src, marker) {
  const start = src.indexOf('[', src.indexOf(marker) + marker.length);
  let depth = 0, inStr = false;
  for (let i = start; i < src.length; i++) {
    const c = src[i];
    if (inStr) { if (c === '\\') i++; else if (c === '"') inStr = false; continue; }
    if (c === '"') inStr = true;
    else if (c === '[') depth++;
    else if (c === ']') { depth--; if (depth === 0) return src.slice(start, i + 1); }
  }
  throw new Error('Geen einde voor ' + marker);
}

// Ingrediënten
const ingSrc = arrayAfter(read('IngredientDatabase.swift'), 'static let all: [Ingredient] =')
  .split('\n').filter((l) => !l.trim().startsWith('//')).join('\n');
const I = (id, name, category, kind, allergens, kcal, protein, carbs, fat, fiber, opts = {}) => ({
  id, name, category, kind, allergens, per100: { kcal, protein, carbs, fat, fiber },
  liquid: !!opts.liquid, piece: opts.piece ?? null, pieceName: opts.pieceName ?? null,
  pack: opts.pack ?? null, staple: !!opts.staple,
});
const ingJs = enums(ingSrc)
  .replace(/\bi\(/g, 'I(')
  // named args → één optie-object
  .replace(/,\s*((?:liquid|piece|pieceName|pack|staple):[^)]*)\)/g, (_, named) =>
    ', {' + named.replace(/(\w+):/g, '"$1":') + '})');
const ingredients = eval(ingJs);

// Recepten
const recFile = read('RecipeDatabase.swift');
const R = (id, name, slot, minutes, items, steps) => ({
  id, name, slot, minutes, items: items.map(([ing, g]) => ({ ing, g })), steps,
});
const toJs = (s) => enums(s)
  .replace(/\br\(/g, 'R(')
  .replace(/\("([^"]+)",\s*([\d.]+)\)/g, '["$1", $2]');
const recipes = ['breakfasts', 'lunches', 'dinners', 'snacks']
  .flatMap((n) => eval(toJs(arrayAfter(recFile, `static let ${n}: [Recipe] =`))));

// Weetjes
const factFile = read('FactDatabase.swift');
const sources = {};
for (const m of factFile.matchAll(/static let (\w+) = \("([^"]+)", "([^"]+)"\)/g)) sources[m[1]] = [m[2], m[3]];
const F = (id, category, src, title, text, tip) => ({
  id, category, title, text, tip, source: src[0], url: src[1], verifiedOn: null,
});
const factJs = enums(arrayAfter(factFile, 'static let all: [HealthFact] ='))
  .replace(/\bf\(/g, 'F(')
  .replace(/(F\('[^']+'|F\("[^"]+"),\s*('\w+'),\s*(\w+),/g, '$1, $2, sources.$3,');
const facts = eval(factJs);

// Controles
const ids = new Set(ingredients.map((i) => i.id));
for (const r of recipes) for (const it of r.items) if (!ids.has(it.ing)) throw new Error(`Onbekend ingrediënt ${it.ing} in ${r.id}`);
if (new Set(recipes.map((r) => r.id)).size !== recipes.length) throw new Error('Dubbele recept-id');

const out = `// AUTOMATISCH GEGENEREERD uit de Swift-databases met tools/convert-swift-data.mjs.
// Voedingswaarden zijn indicatieve gemiddelden per 100 g (NEVO-/etiketniveau, afgerond): schattingen.
export const INGREDIENTS = ${JSON.stringify(ingredients)};
export const RECIPES = ${JSON.stringify(recipes)};
export const FACTS = ${JSON.stringify(facts)};
`;
writeFileSync(join(here, '..', 'js', 'data.js'), out);
console.log(`${ingredients.length} ingrediënten, ${recipes.length} recepten, ${facts.length} weetjes`);
const bySlot = recipes.reduce((a, r) => ((a[r.slot] = (a[r.slot] || 0) + 1), a), {});
console.log(bySlot);
