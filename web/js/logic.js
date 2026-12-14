// Pure rekenlogica van "iedere dag beter" (geen DOM, geen opslag) — getest met node --test.
import { INGREDIENTS, RECIPES, FACTS } from './data.js';

// ---------- Labels ----------
export const L = {
  sex: { man: 'Man', vrouw: 'Vrouw', anders: 'Anders / zeg ik liever niet' },
  work: { zittend: 'Vooral zittend', staand: 'Veel staan en lopen', lichamelijk: 'Lichamelijk zwaar', geen: 'Ik werk niet' },
  activity: { weinig: 'Weinig beweging', licht: 'Licht actief', gemiddeld: 'Gemiddeld actief', actief: 'Actief' },
  activityInfo: {
    weinig: 'Vooral zitten, minder dan 15 minuten per dag bewegen',
    licht: 'Dagelijks wat wandelen of fietsen, 15–30 minuten',
    gemiddeld: 'Dagelijks 30–60 minuten bewegen of 2–3× per week sporten',
    actief: 'Dagelijks meer dan een uur bewegen of vaak sporten',
  },
  slot: { ontbijt: 'Ontbijt', lunch: 'Lunch', avondeten: 'Avondeten', tussendoor: 'Tussendoortje' },
  allergen: {
    gluten: 'Gluten', melk: 'Melk (koemelkeiwit)', lactose: 'Lactose', ei: 'Ei', vis: 'Vis', schaaldieren: 'Schaaldieren',
    pinda: 'Pinda', noten: 'Noten', soja: 'Soja', selderij: 'Selderij', mosterd: 'Mosterd', sesam: 'Sesam',
  },
  diet: {
    vegetarisch: 'Vegetarisch', veganistisch: 'Veganistisch', pescotarisch: 'Pescotarisch (wel vis, geen vlees)',
    geenVarkensvlees: 'Geen varkensvlees', geenRundvlees: 'Geen rundvlees',
  },
  shop: {
    groente: 'Groente', fruit: 'Fruit', brood: 'Brood', zuivel: 'Zuivel en eieren', vleesVis: 'Vlees en vis',
    vegetarisch: 'Vegetarische producten', rijstPasta: 'Rijst, pasta en granen', kruiden: 'Kruiden', diepvries: 'Diepvries', overig: 'Overig',
  },
  cat: {
    opstaan: 'Opstaan', ontbijt: 'Ontbijt', lunch: 'Lunch', avondeten: 'Avondeten', tussendoor: 'Tussendoortje', water: 'Water drinken',
    bewegen: 'Bewegen', reflectie: 'Avondreflectie', ontspannen: 'Ontspannen', slapen: 'Slapen', wegen: 'Wegen', weekvoorbereiding: 'Weekvoorbereiding',
  },
  status: { gepland: 'Gepland', afgerond: 'Afgerond', uitgesteld: 'Uitgesteld', overgeslagen: 'Overgeslagen' },
  rating: { heelGoed: 'Heel goed', goed: 'Goed', redelijk: 'Redelijk', moeilijk: 'Moeilijk' },
  mood: { energiek: 'Energiek', goed: 'Goed', vermoeid: 'Vermoeid', gestrest: 'Gestrest', anders: 'Anders' },
  move: { wandelen: 'Wandelen', fietsen: 'Fietsen', sport: 'Sporten', beweegpauze: 'Beweegpauze', overig: 'Overig' },
  factCat: {
    voeding: 'Gezonde voeding', afvallen: 'Verantwoord afvallen', beweging: 'Beweging', slaap: 'Slaap',
    hydratatie: 'Hydratatie', motivatie: 'Motivatie', gewoontes: 'Gewoontevorming', keuzes: 'Gezonde keuzes',
  },
};
export const SHOP_ORDER = Object.keys(L.shop);
const PAL = { weinig: 1.4, licht: 1.5, gemiddeld: 1.6, actief: 1.75 };
const START_MIN = { weinig: 10, licht: 20, gemiddeld: 30, actief: 40 };
const DIET_EXCLUDES = {
  vegetarisch: ['kip', 'rund', 'varken', 'vis', 'schaaldier'],
  veganistisch: ['kip', 'rund', 'varken', 'vis', 'schaaldier', 'zuivel', 'ei'],
  pescotarisch: ['kip', 'rund', 'varken'],
  geenVarkensvlees: ['varken'],
  geenRundvlees: ['rund'],
};

// ---------- Datum en opmaak ----------
const pad = (n) => String(n).padStart(2, '0');
export const dayKey = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
export const fromKey = (k) => { const [y, m, d] = k.split('-').map(Number); return new Date(y, m - 1, d); };
export const addDays = (d, n) => { const x = new Date(d.getFullYear(), d.getMonth(), d.getDate() + n); return x; };
export const isoWeekday = (d) => ((d.getDay() + 6) % 7) + 1; // 1 = maandag … 7 = zondag
export const startOfWeek = (d) => addDays(d, 1 - isoWeekday(d));
export const weekKey = (d) => dayKey(startOfWeek(d));
export const daysBetween = (a, b) => Math.round((fromKey(dayKey(b)) - fromKey(dayKey(a))) / 86400000);
export const nowMinutes = (d) => d.getHours() * 60 + d.getMinutes();
export const dateAt = (key, minutes) => { const d = fromKey(key); d.setMinutes(minutes); return d; };

const DAYS = ['zondag', 'maandag', 'dinsdag', 'woensdag', 'donderdag', 'vrijdag', 'zaterdag'];
const MONTHS = ['januari', 'februari', 'maart', 'april', 'mei', 'juni', 'juli', 'augustus', 'september', 'oktober', 'november', 'december'];
export const fmt = {
  num: (v, digits = 1) => Number(v).toLocaleString('nl-NL', { minimumFractionDigits: 0, maximumFractionDigits: digits }),
  kg: (v) => `${fmt.num(v, 1)} kg`,
  time: (min) => { const m = ((Math.round(min) % 1440) + 1440) % 1440; return `${pad(Math.floor(m / 60))}:${pad(m % 60)}`; },
  weekday: (d) => DAYS[d.getDay()],
  date: (d) => `${d.getDate()} ${MONTHS[d.getMonth()]} ${d.getFullYear()}`,
  dayTitle: (d) => `${DAYS[d.getDay()]} ${d.getDate()} ${MONTHS[d.getMonth()]}`,
  short: (d) => DAYS[d.getDay()].slice(0, 2),
  liters: (ml) => `${fmt.num(ml / 1000, 2)} l`,
  duration: (min) => (min >= 60 ? `${Math.floor(min / 60)} u ${min % 60 ? `${min % 60} min` : ''}`.trim() : `${min} min`),
};
export const parseTime = (s) => { const [h, m] = String(s).split(':').map(Number); return h * 60 + (m || 0); };

// ---------- Deterministische toeval ----------
export function hash(str) { // FNV-1a 32 bit
  let h = 0x811c9dc5;
  for (let i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 0x01000193) >>> 0; }
  return h >>> 0;
}
export function rng(seed) { // mulberry32
  let a = seed >>> 0;
  return () => { a = (a + 0x6d2b79f5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}

// ---------- Ingrediënten en recepten ----------
export const ING = Object.fromEntries(INGREDIENTS.map((i) => [i.id, i]));
export const REC = Object.fromEntries(RECIPES.map((r) => [r.id, r]));
const zero = () => ({ kcal: 0, protein: 0, carbs: 0, fat: 0, fiber: 0 });
const addN = (a, b, f = 1) => { for (const k in a) a[k] += b[k] * f; return a; };

const cache = new Map();
export function recipeInfo(r) {
  if (cache.has(r.id)) return cache.get(r.id);
  const n = zero(); const allergens = new Set(); const kinds = new Set(); let veg = 0;
  for (const it of r.items) {
    const ing = ING[it.ing]; if (!ing) continue;
    addN(n, ing.per100, it.g / 100);
    ing.allergens.forEach((a) => allergens.add(a)); kinds.add(ing.kind);
    if (ing.category === 'groente' && !['aardappel', 'zoeteaardappel'].includes(ing.id)) veg += it.g;
  }
  const has = (list) => list.some((k) => kinds.has(k));
  const info = {
    n, allergens, kinds, veg,
    vegetarian: !has(DIET_EXCLUDES.vegetarisch), vegan: !has(DIET_EXCLUDES.veganistisch),
    fish: kinds.has('vis'), redMeat: kinds.has('rund') || kinds.has('varken'),
  };
  info.labels = [info.vegan ? 'Veganistisch' : info.vegetarian ? 'Vegetarisch' : null, info.fish ? 'Vis' : null, r.minutes <= 10 ? 'Snel klaar' : null].filter(Boolean);
  cache.set(r.id, info);
  return info;
}
export const kcal = (r) => recipeInfo(r).n.kcal;

// Vaste basis per maaltijd ("ik ontbijt altijd met skyr", "ik lunch altijd met brood").
const uses = (r, ids) => r.items.some((i) => ids.includes(i.ing));
export const hasFruit = (r) => r.items.some((i) => ING[i.ing]?.category === 'fruit');
/** Vullend tussendoortje (zuivel of ei): geschikt voor de avond. */
export const isFillingSnack = (r) => r.items.some((i) => ['zuivel'].includes(ING[i.ing]?.category) || i.ing === 'ei');
export const isSoup = (r) => /soep/i.test(r.name) || r.items.some((i) => i.ing === 'bouillon');
const usesCat = (r, cat) => r.items.some((i) => ING[i.ing]?.category === cat);
export const BASES = {
  ontbijt: {
    skyr: ['Skyr', (r) => uses(r, ['skyr'])],
    kwark: ['Kwark', (r) => uses(r, ['kwark'])],
    yoghurt: ['Yoghurt', (r) => uses(r, ['yoghurt', 'sojayoghurt'])],
    havermout: ['Havermout', (r) => uses(r, ['havermout'])],
    brood: ['Brood', (r) => usesCat(r, 'brood')],
  },
  lunch: {
    // Soep met een boterham erbij telt niet als broodmaaltijd.
    brood: ['Brood (boterhammen, wraps of knäckebröd)', (r) => usesCat(r, 'brood') && !isSoup(r)],
    boterham: ['Boterhammen (volkoren- of roggebrood)', (r) => uses(r, ['volkorenbrood', 'roggebrood']) && !isSoup(r)],
    salade: ['Zonder brood (salade of bowl)', (r) => !usesCat(r, 'brood')],
  },
};
export function prefsFrom(p) {
  return {
    allergens: p.allergens || [], diets: p.diets || [], dislikedIngredients: p.dislikedIngredients || [],
    dislikedRecipes: p.dislikedRecipes || [], maxCookMinutes: p.maxCookMinutes ?? 30,
    bases: { ontbijt: p.baseOntbijt || '', lunch: p.baseLunch || '' }, simple: !!p.simpleKitchen,
  };
}
/** "Gewoon en vertrouwd": recepten met deze minder alledaagse ingrediënten worden overgeslagen. */
export const UNCOMMON = new Set(['chiazaad', 'lijnzaad', 'quinoa', 'couscous', 'tempeh', 'tofu', 'edamame', 'mango', 'avocado', 'hummus', 'pesto', 'kokosmelk', 'sojadrink', 'sojayoghurt', 'sojasaus', 'volkorennoedels', 'pitabroodje', 'volkorenwrap', 'feta', 'rucola', 'zoeteaardappel', 'kikkererwten', 'zwartebonen', 'linzen', 'rodelinzen', 'wokgroenten', 'roggebrood']);
export const isUncommon = (r) => r.items.some((i) => UNCOMMON.has(i.ing));
const baseTest = (slot, prefs) => BASES[slot]?.[prefs.bases?.[slot]]?.[1];
/** relax 1: vaste basis loslaten; relax 2: ook "gewoon en vertrouwd" loslaten. */
export function isAllowed(r, prefs, relax = 0) {
  const info = recipeInfo(r);
  const test = relax < 1 && baseTest(r.slot, prefs);
  if (test && !test(r)) return false;
  if (relax < 2 && prefs.simple && isUncommon(r)) return false;
  if (prefs.allergens.some((a) => info.allergens.has(a))) return false;
  const excluded = new Set(prefs.diets.flatMap((d) => DIET_EXCLUDES[d] || []));
  if ([...info.kinds].some((k) => excluded.has(k))) return false;
  if (r.items.some((it) => prefs.dislikedIngredients.includes(it.ing))) return false;
  if (prefs.dislikedRecipes.includes(r.id)) return false;
  return true;
}
/** Past de vaste basis niet bij allergieën/dieet/kooktijd, dan valt de app terug op alle toegestane recepten. */
export const relaxLevel = (slot, prefs) => [0, 1, 2].find((lv) => RECIPES.some((r) => r.slot === slot && isAllowed(r, prefs, lv))) ?? 2;
export const baseUnavailable = (slot, prefs) => !!baseTest(slot, prefs) && relaxLevel(slot, prefs) >= 1;
export function candidates(slot, prefs, extra = 0) {
  const allowed = RECIPES.filter((r) => r.slot === slot && isAllowed(r, prefs, relaxLevel(slot, prefs)));
  const inTime = allowed.filter((r) => r.minutes <= prefs.maxCookMinutes + extra);
  return inTime.length ? inTime : allowed;
}
export const conflicts = (ids, prefs) => ids.filter((id) => !REC[id] || !isAllowed(REC[id], prefs, relaxLevel(REC[id].slot, prefs)));

// ---------- Energie en plan ----------
export function age(birthDate, now = new Date()) {
  const b = fromKey(birthDate); let a = now.getFullYear() - b.getFullYear();
  if (now.getMonth() < b.getMonth() || (now.getMonth() === b.getMonth() && now.getDate() < b.getDate())) a--;
  return a;
}
export function bmr(weight, height, ageY, sex) {
  const base = 10 * weight + 6.25 * height - 5 * ageY;
  return base + (sex === 'man' ? 5 : sex === 'vrouw' ? -161 : -78);
}
export const bmi = (w, h) => (h > 0 ? w / (h / 100) ** 2 : 0);
export const minIntake = (sex) => (sex === 'man' ? 1500 : sex === 'vrouw' ? 1200 : 1350);
export function waterTarget(activity, workType, fluidRestriction) {
  if (fluidRestriction) return 1500;
  let ml = 1500;
  if (activity === 'gemiddeld' || activity === 'actief') ml += 250;
  if (workType === 'lichamelijk') ml += 250;
  return Math.min(ml, 2250);
}
export function validate(i) {
  const e = [];
  if (!(i.age >= 14 && i.age <= 110)) e.push('Vul een leeftijd tussen 14 en 110 jaar in.');
  if (!(i.heightCm >= 120 && i.heightCm <= 230)) e.push('Vul een lengte tussen 120 en 230 cm in.');
  if (!(i.weightKg >= 35 && i.weightKg <= 300)) e.push('Vul een gewicht tussen 35 en 300 kg in.');
  if (!(i.targetWeightKg >= 35 && i.targetWeightKg <= 300)) e.push('Vul een streefgewicht tussen 35 en 300 kg in.');
  return e;
}
export function planInput(p, currentWeight, now = new Date()) {
  return {
    age: age(p.birthDate, now), sex: p.sex, heightCm: +p.heightCm, weightKg: +(currentWeight ?? p.startWeightKg),
    targetWeightKg: +p.targetWeightKg, activity: p.activityLevel, workType: p.workType, targetDate: p.targetDate || null,
    condition: !!p.condition, medication: !!p.medication, pregnant: !!p.pregnant, eatingDisorder: !!p.eatingDisorder,
    fluidRestriction: !!p.fluidRestriction,
  };
}
export function makePlan(i, now = new Date()) {
  const b = bmr(i.weightKg, i.heightCm, i.age, i.sex);
  const pal = PAL[i.activity] + (i.workType === 'lichamelijk' ? 0.1 : 0);
  const tdee = b * pal;
  const bmiV = bmi(i.weightKg, i.heightCm);
  const targetBmi = bmi(i.targetWeightKg, i.heightCm);
  const sexTerm = i.sex === 'man' ? '+ 5' : i.sex === 'vrouw' ? '− 161' : '− 78 (gemiddelde)';
  const steps = [
    `Ruststofwisseling (Mifflin-St Jeor): 10 × ${fmt.num(i.weightKg)} kg + 6,25 × ${fmt.num(i.heightCm)} cm − 5 × ${i.age} jaar ${sexTerm} = ${Math.round(b)} kcal.`,
    `Activiteitsfactor ${fmt.num(pal, 2)} (${L.activity[i.activity].toLowerCase()}${i.workType === 'lichamelijk' ? ', lichamelijk werk' : ''}) → totale energiebehoefte ≈ ${Math.round(tdee)} kcal per dag.`,
    `BMI: ${fmt.num(bmiV)} (gewicht ÷ lengte²).`,
  ];
  const referral = [];
  if (i.age < 18) referral.push('Je bent jonger dan 18 jaar.');
  if (i.pregnant) referral.push('Je bent zwanger of geeft borstvoeding.');
  if (i.eatingDisorder) referral.push('Je hebt (gehad) te maken met een eetprobleem.');
  if (i.condition) referral.push('Je hebt een medische aandoening die je voeding beïnvloedt.');
  if (i.medication) referral.push('Je gebruikt medicatie die relevant is voor gewicht of bloedsuiker.');
  if (bmiV < 18.5) referral.push('Je BMI is lager dan 18,5.');

  const messages = [];
  const wantsLoss = i.targetWeightKg < i.weightKg - 0.5;
  let mode; let deficit = 0; let warning = null; let realistic = null;
  if (referral.length && wantsLoss) {
    mode = 'referral';
    messages.push('Omdat afvallen in jouw situatie extra begeleiding vraagt, schrijft de app geen calorietekort voor. Bespreek een persoonlijk plan met je huisarts of een diëtist. De app helpt je wel met structuur, regelmatig en gezond eten, drinken, bewegen en slapen.');
  } else if (referral.length) {
    mode = 'referral';
    messages.push('De app schrijft geen calorietekort voor en volgt een gezond eetpatroon op onderhoudsniveau. Overleg bij twijfel met je huisarts of diëtist.');
  } else if (wantsLoss && bmiV >= 20) {
    mode = 'gradualLoss';
    deficit = Math.min(500, Math.round(tdee * 0.2));
    if (targetBmi < 18.5) messages.push('Je streefgewicht geeft een BMI onder 18,5. Dat is te laag voor een gezond gewicht; overweeg een hoger streefgewicht.');
  } else {
    mode = 'maintenance';
    if (wantsLoss) messages.push('Je gewicht ligt al in of onder het gezonde gebied. De app richt zich op gezonde routines in plaats van afvallen.');
  }
  let target = Math.round(tdee - deficit);
  const floor = Math.max(minIntake(i.sex), Math.round(b));
  if (mode === 'gradualLoss' && target < floor) {
    target = Math.min(Math.round(tdee), floor);
    deficit = Math.max(0, Math.round(tdee) - target);
    messages.push(`Je dagdoel is begrensd op ${target} kcal zodat je niet onder je ruststofwisseling of een veilige ondergrens komt.`);
    if (deficit < 100) {
      mode = 'maintenance'; deficit = 0; target = Math.round(tdee);
      messages.push('Een verantwoord tekort is bij jouw energiebehoefte nauwelijks mogelijk. Focus op meer bewegen en gezonde routines; overleg eventueel met een diëtist.');
    }
  }
  target = Math.round(target / 10) * 10;
  if (mode === 'gradualLoss' && target < floor) target = Math.ceil(floor / 10) * 10; // afronden nooit onder de ondergrens
  const perWeek = mode === 'gradualLoss' ? Math.min(0.5, (deficit * 7) / 7700) : 0;
  if (mode === 'gradualLoss') {
    steps.push(`Voorzichtig tekort: ${deficit} kcal (maximaal 500 kcal en maximaal 20% van je behoefte) → dagdoel ≈ ${target} kcal.`);
    steps.push(`Verwacht tempo: ongeveer ${fmt.num(perWeek, 2)} kg per week (1 kg lichaamsvet ≈ 7.700 kcal). In de praktijk verloopt dit niet lineair.`);
    const toLose = i.weightKg - i.targetWeightKg;
    const weeks = Math.ceil(toLose / Math.max(perWeek, 0.1));
    realistic = addDays(now, weeks * 7);
    if (i.targetDate) {
      const avail = Math.max(1, daysBetween(now, fromKey(i.targetDate)) / 7);
      const rate = toLose / avail;
      if (rate > 0.5) warning = `Je streefdatum vraagt ${fmt.num(rate, 2)} kg per week. Dat is sneller dan verantwoord. Een realistischere datum is rond ${fmt.date(realistic)}.`;
    }
  } else {
    steps.push(`Geen calorietekort: dagrichtlijn ≈ ${target} kcal op onderhoudsniveau.`);
  }
  const refW = bmiV > 30 ? 25 * (i.heightCm / 100) ** 2 : i.weightKg;
  const protein = Math.round(refW);
  steps.push(`Eiwit: ongeveer ${protein} g per dag (1 g per kg${bmiV > 30 ? ' referentiegewicht' : ' lichaamsgewicht'}). Vezels: 30–40 g, groente 250 g en 2 porties fruit (Schijf van Vijf).`);
  if (i.fluidRestriction) messages.push('Je gaf aan een vochtbeperking te hebben. Stel je drinkdoel in volgens het advies van je arts.');
  return {
    mode, bmr: Math.round(b), tdee: Math.round(tdee), calorieTarget: target, deficit, protein, fiber: 30,
    water: waterTarget(i.activity, i.workType, i.fluidRestriction), bmi: bmiV, perWeek,
    realisticDate: realistic ? dayKey(realistic) : null, warning, messages, referral, steps, floor: Math.ceil(floor / 10) * 10,
  };
}

// ---------- Weekmenu ----------
const PORTION = { step: 0.25, min: 0.75, max: 2.0 };
/** Maaltijden worden niet onrealistisch groot (ontbijt hoogstens 1¼, lunch en avondeten 1¾ portie); de rest gaat naar tussendoortjes. */
export const MAX_PORTION = { ontbijt: 1.25, lunch: 1.75, avondeten: 1.75 };
/** Porties voor de hoofdmaaltijden van één dag. meals: [{ slot, recipeId }] → portie per maaltijd. */
export function dayPortions(meals, target) {
  const k = meals.map((x) => kcal(REC[x.recipeId]));
  if (!(k.reduce((a, b) => a + b, 0) > 0)) return meals.map(() => 1);
  const goal = target * 0.9; const out = meals.map(() => null);
  for (let round = 0; round < meals.length; round++) {
    const fixed = out.reduce((s, v, i) => s + (v != null ? v * k[i] : 0), 0);
    const rest = k.reduce((s, v, i) => s + (out[i] == null ? v : 0), 0);
    if (!(rest > 0)) break;
    const f = roundPortion((goal - fixed) / rest);
    const over = meals.map((x, i) => (out[i] == null && MAX_PORTION[x.slot] && f > MAX_PORTION[x.slot] ? i : -1)).filter((i) => i >= 0);
    if (!over.length) return out.map((v) => (v != null ? v : f));
    over.forEach((i) => { out[i] = MAX_PORTION[meals[i].slot]; });
  }
  return out.map((v) => v ?? roundPortion(1));
}
export const roundPortion = (v) => Math.min(Math.max(Math.round(v / PORTION.step) * PORTION.step, PORTION.min), PORTION.max);

function best(pool, rand, score) {
  let pick = pool[0]; let top = -Infinity;
  for (const r of pool) { const s = score(r) + rand(); if (s > top) { top = s; pick = r; } }
  return pick;
}

/** Genereert 7 dagen vanaf weekStart (maandag). keepDays: dayKeys die niet opnieuw worden gekozen. */
export function generateWeek(weekStart, calorieTarget, prefs, seed) {
  const rand = rng(seed);
  const days = []; const warnings = new Set(); const usage = {}; const lastDay = {}; const weekIng = new Set();
  let fish = 0; let red = 0;
  const target = Math.max(calorieTarget, 1200);
  for (let d = 0; d < 7; d++) {
    const date = addDays(weekStart, d); const wd = isoWeekday(date); const weekend = wd >= 6;
    const meals = []; const chosen = [];
    for (const slot of ['ontbijt', 'lunch', 'avondeten']) {
      if (baseUnavailable(slot, prefs)) warnings.add(`Je vaste ${L.slot[slot].toLowerCase()} (${BASES[slot][prefs.bases[slot]][0].toLowerCase()}) past niet bij je allergieën of eetwijze. De app kiest daarom uit alle passende recepten.`);
      const pool = candidates(slot, prefs, weekend ? 30 : 0);
      if (!pool.length) { warnings.add(`Er is geen passend recept voor ${L.slot[slot].toLowerCase()} gevonden met jouw voorkeuren en allergieën.`); continue; }
      const pick = best(pool, rand, (r) => {
        const info = recipeInfo(r); let s = -(usage[r.id] || 0) * 1.5;
        if (lastDay[r.id] !== undefined && d - lastDay[r.id] < 3) s -= 6;
        const rel = r.items.filter((it) => ING[it.ing] && !ING[it.ing].staple);
        if (rel.length) s += (rel.filter((it) => weekIng.has(it.ing)).length / rel.length) * 0.8;
        if (slot === 'avondeten') {
          if (info.fish && fish === 0 && d >= 2) s += 3;
          if (info.fish && fish >= 2) s -= 1.5;
          if (info.redMeat && red >= 2) s -= 4;
          s += Math.min(info.veg / 200, 1) * 0.6;
        }
        return s;
      });
      chosen.push(pick); meals.push({ slot, index: 0, recipeId: pick.id, portion: 1 });
      usage[pick.id] = (usage[pick.id] || 0) + 1; lastDay[pick.id] = d;
      pick.items.forEach((it) => weekIng.add(it.ing));
      if (slot === 'avondeten') { if (recipeInfo(pick).fish) fish++; if (recipeInfo(pick).redMeat) red++; }
    }
    const portions = dayPortions(meals, target);
    meals.forEach((m, i) => { m.portion = portions[i]; });
    let remaining = target - meals.reduce((s, m) => s + kcal(REC[m.recipeId]) * m.portion, 0);
    const snackPool = candidates('tussendoor', prefs);
    let si = 0;
    // 1) Elke dag een tussendoortje met fruit (richtlijn: 2 porties fruit per dag).
    // 2) Een vast, gepland avondtussendoortje met eiwit: dat helpt tegen trek en eetbuien in de avond.
    // 3) Is er nog ruimte, dan een extra tussendoortje overdag.
    while (si < 3 && snackPool.length && (si <= 1 || remaining >= 80)) {
      const evening = si === 1;
      let fit = snackPool.filter((r) => kcal(r) <= Math.max(remaining, 80) + 60 && !meals.some((m) => m.recipeId === r.id));
      const fruit = fit.filter(hasFruit); const filling = fit.filter(isFillingSnack);
      if (si === 0 && fruit.length) fit = fruit;
      if (evening && filling.length) fit = filling;
      if (!fit.length) break;
      const snack = best(fit, rand, (r) => -(usage[r.id] || 0) * 0.8 + (recipeInfo(r).kinds.has('plantaardig') ? 0.2 : 0));
      meals.push({ slot: 'tussendoor', index: si, recipeId: snack.id, portion: 1, ...(evening ? { evening: true } : {}) });
      usage[snack.id] = (usage[snack.id] || 0) + 1;
      snack.items.forEach((it) => weekIng.add(it.ing));
      remaining -= kcal(snack); si++;
    }
    // Nog ver onder het dagdoel (hoog doel)? Dan lunch en avondeten toch wat groter maken, zodat je niet te weinig eet.
    for (let guard = 0; remaining > target * 0.1 && guard < 8; guard++) {
      const grow = meals.filter((m) => (m.slot === 'lunch' || m.slot === 'avondeten') && m.portion < PORTION.max).sort((a, b) => a.portion - b.portion)[0];
      if (!grow) break;
      const next = Math.min(PORTION.max, grow.portion + PORTION.step); remaining -= kcal(REC[grow.recipeId]) * (next - grow.portion); grow.portion = next;
    }
    days.push({ dayKey: dayKey(date), meals });
  }
  return { days, warnings: [...warnings].sort() };
}

export function replacement(current, portion, prefs, excluding, weekUsage, seed) {
  const rand = rng(seed);
  const pool = candidates(current.slot, prefs, 15).filter((r) => r.id !== current.id && !excluding.includes(r.id));
  if (!pool.length) return null;
  const ck = kcal(current);
  const pick = best(pool, rand, (r) => -Math.abs(kcal(r) - ck) / 150 - (weekUsage[r.id] || 0) * 1.2);
  let newPortion = current.slot === 'tussendoor' ? 1 : kcal(pick) > 0 ? roundPortion((ck * portion) / kcal(pick)) : 1;
  if (MAX_PORTION[current.slot]) newPortion = Math.min(newPortion, MAX_PORTION[current.slot]);
  return { recipe: pick, portion: newPortion };
}

export function dayNutrition(meals) {
  const n = zero();
  for (const m of meals) if (REC[m.recipeId]) addN(n, recipeInfo(REC[m.recipeId]).n, m.portion);
  return n;
}

// ---------- Boodschappen ----------
export function aggregate(meals, persons) {
  const totals = {}; const people = Math.max(1, persons || 1);
  for (const m of meals) {
    const r = REC[m.recipeId]; if (!r) continue;
    for (const it of r.items) totals[it.ing] = (totals[it.ing] || 0) + it.g * m.portion * people;
  }
  return totals;
}
export const unit = (ing) => (ing.liquid ? 'ml' : 'g');

// ---------- Huishoudmaten (indicatief, afgerond) ----------
// [enkelvoud, meervoud, gram per maat, kleinste aantal waarbij deze maat gebruikt wordt]
const EL = ['eetlepel', 'eetlepels']; const TL = ['theelepel', 'theelepels'];
// o: { whole: alleen hele aantallen, max: daarboven gewoon grammen tonen }; lepels e.d. gebruiken geen derden.
const m = (one, many, g, min = 0.5, o = {}) => [one, many, g, min, { max: 10, ...o }];
const SCH = m('kom', 'kommen', 250, 0.5, { max: 2 });
const OSL = m('opscheplepel', 'opscheplepels', 50, 0.5, { max: 8 });
const HAND = (g) => m('handje', 'handjes', g, 0.5, { max: 5 });
const PIECE = (one, many, g, min = 0.5, o = {}) => m(one, many, g, min, { thirds: true, max: 40, ...o });
const W = { whole: true };
export const MEASURES = {
  havermout: [m(...EL, 10)], muesli: [m(...EL, 10)],
  volkorenbrood: [PIECE('sneetje', 'sneetjes', 35, 0.5, W)], roggebrood: [PIECE('sneetje', 'sneetjes', 50, 0.5, W)],
  knackebrod: [PIECE('knäckebröd', 'knäckebröd', 10, 0.5, W)], volkorenwrap: [PIECE('wrap', 'wraps', 60)], pitabroodje: [PIECE('pitabroodje', 'pitabroodjes', 70)],
  aardappel: [PIECE('aardappel', 'aardappels', 80)], zoeteaardappel: [PIECE('zoete aardappel', 'zoete aardappels', 300, 0.25)],
  kwark: [SCH, m(...EL, 20)], yoghurt: [SCH, m(...EL, 15)], skyr: [SCH, m(...EL, 20)], sojayoghurt: [SCH, m(...EL, 15)],
  melk: [m('glas', 'glazen', 150), m(...EL, 15)], sojadrink: [m('glas', 'glazen', 150), m(...EL, 15)],
  kaas30: [PIECE('plak', 'plakken', 20, 0.5, W)], huttenkase: [m(...EL, 20)], feta: [m(...EL, 10)], parmezaan: [m(...EL, 5)],
  mozzarella: [PIECE('bol', 'bollen', 125, 0.25)],
  ei: [PIECE('ei', 'eieren', 55, 0.5, W)], kipbeleg: [PIECE('plakje', 'plakjes', 15, 0.5, W)], gerooktezalm: [PIECE('plakje', 'plakjes', 15, 0.5, W)],
  kikkererwten: [OSL], zwartebonen: [OSL], kidneybonen: [OSL], linzen: [OSL], edamame: [OSL],
  broccoli: [OSL], sperziebonen: [OSL], wokgroenten: [OSL], andijvie: [OSL], boerenkool: [OSL], zuurkool: [OSL], pompoen: [OSL], tomatenblokjes: [OSL],
  spinazie: [HAND(25)], sla: [HAND(20)], rucola: [HAND(20)],
  paprika: [PIECE('paprika', "paprika's", 150, 0.25)], tomaat: [PIECE('tomaat', 'tomaten', 100, 0.25)],
  cherrytomaat: [PIECE('cherrytomaatje', 'cherrytomaatjes', 15, 0.5, W)],
  komkommer: [PIECE('komkommer', 'komkommers', 350, 0.25), PIECE('plakje', 'plakjes', 5, 0.5, W)],
  wortel: [PIECE('wortel', 'wortels', 80, 0.25)], ui: [PIECE('ui', 'uien', 100, 0.1)], rodeui: [PIECE('rode ui', 'rode uien', 100, 0.1)],
  knoflook: [PIECE('teentje', 'teentjes', 4, 0.5, W)], courgette: [PIECE('courgette', 'courgettes', 300, 0.25)],
  champignons: [PIECE('champignon', 'champignons', 20, 0.5, W)], bloemkool: [PIECE('bloemkool', 'bloemkolen', 600, 0.25)],
  prei: [PIECE('prei', 'preien', 200, 0.25)], spitskool: [PIECE('spitskool', 'spitskolen', 500, 0.25)],
  mais: [m(...EL, 15)], rodebiet: [PIECE('bietje', 'bietjes', 100, 0.5, W)], avocado: [PIECE('avocado', "avocado's", 140, 0.2)],
  citroen: [PIECE('citroen', 'citroenen', 100, 0.25), m('eetlepel citroensap', 'eetlepels citroensap', 15)],
  banaan: [PIECE('banaan', 'bananen', 100)], appel: [PIECE('appel', 'appels', 150, 0.25)], peer: [PIECE('peer', 'peren', 160, 0.25)],
  mandarijn: [PIECE('mandarijn', 'mandarijnen', 60)], kiwi: [PIECE('kiwi', "kiwi's", 75)], mango: [PIECE('mango', "mango's", 300, 0.25)],
  aardbeien: [PIECE('aardbei', 'aardbeien', 15, 0.5, W)], druiven: [PIECE('druif', 'druiven', 5, 0.5, W)],
  blauwebessen: [HAND(50)], frambozen: [HAND(50)], bosvruchten: [HAND(50)],
  olijfolie: [m(...EL, 10), m(...TL, 4)], kokosmelk: [m(...EL, 15)], sojasaus: [m(...EL, 15), m(...TL, 5)],
  pesto: [m(...EL, 15)], hummus: [m(...EL, 15)], pindakaas: [m(...EL, 15), m(...TL, 5)],
  noten: [HAND(25), m(...EL, 10)], amandelen: [HAND(25), m(...EL, 10)], walnoten: [HAND(25), m(...EL, 10)],
  couscous: [m(...EL, 12)], quinoa: [m(...EL, 12)], zilvervliesrijst: [m(...EL, 12)], rodelinzen: [m(...EL, 12)],
  chiazaad: [m(...EL, 10)], lijnzaad: [m(...EL, 10)], mosterd: [m(...TL, 5)],
  kaneel: [m(...TL, 2.5)], kerrie: [m(...TL, 2.5)], paprikapoeder: [m(...TL, 2.5)], italiaansekruiden: [m(...TL, 1)],
};
const FRACS = [[0, ''], [0.25, '¼'], [1 / 3, '⅓'], [0.5, '½'], [2 / 3, '⅔'], [0.75, '¾'], [1, '']];
/** Rondt af op ¼, ⅓, ½, ⅔ of ¾; vanaf 4 op hele aantallen. Geeft [waarde, tekst]. */
export function niceCount(x, o = {}) {
  if (x >= 4 || o.whole) { const n = Math.max(1, Math.round(x)); return [n, String(n)]; }
  // Vanaf 1 alleen hele en halve: "2 eetlepels" of "1½ paprika", niet "1¾" of "1⅓".
  if (x >= 1) { const h = Math.round(x * 2) / 2; return [h, `${Math.floor(h)}${h % 1 ? '½' : ''}`]; }
  let whole = Math.floor(x); let best = FRACS[0];
  for (const f of FRACS.filter((f) => o.thirds || ![1 / 3, 2 / 3].includes(f[0]))) if (Math.abs(x - whole - f[0]) < Math.abs(x - whole - best[0])) best = f;
  if (best[0] === 1) { whole += 1; best = FRACS[0]; }
  if (whole === 0 && best[0] === 0) best = FRACS[1];
  return [whole + best[0], `${whole || ''}${best[1]}` || '¼'];
}
function pickMeasure(list, g) {
  const pick = list.find(([, , per, min]) => g / per >= min - 1e-9) || list[list.length - 1];
  return g / pick[2] > pick[4].max ? null : pick;
}
/** Huishoudmaat, bijv. "2 sneetjes" of "1½ eetlepel". null als er geen handige maat is. */
export function measureText(ingId, g) {
  const list = MEASURES[ingId]; if (!list || !(g > 0)) return null;
  const pick = pickMeasure(list, g); if (!pick) return null;
  const [one, many, per, , o] = pick; const [v, t] = niceCount(g / per, o);
  return `${t} ${v >= 2 ? many : one}`;
}
/** Grammen netjes afgerond: onder 20 op hele grammen, daarboven op vijftallen. */
export const gramsText = (ing, g) => `${g < 20 ? Math.round(g) : Math.round(g / 5) * 5} ${unit(ing)}`;
const norm = (t) => t.normalize('NFD').replace(/[^a-z]/g, '');
/** Korte regel voor op een maaltijdkaart: "2 sneetjes volkorenbrood", "1 banaan", "30 g couscous". */
export function shortQuantity(ingId, g) {
  const ing = ING[ingId]; const mt = measureText(ingId, g);
  if (!mt) return `${gramsText(ing, g)} ${ing.name.toLowerCase()}`;
  const n = norm(pickMeasure(MEASURES[ingId], g)[0]);
  return norm(ingId).includes(n.slice(0, 4)) || n.includes(norm(ingId)) ? mt : `${mt} ${ing.name.toLowerCase()}`;
}
/** "2 sneetjes (70 g)" of "70 g". */
export const quantityText = (ing, g) => { const mt = measureText(ing.id, g); const base = gramsText(ing, g); return mt ? `${mt} (${base})` : base; };
export function roundedAmount(g) { const step = g > 500 ? 50 : g > 50 ? 10 : 5; return Math.ceil(g / step) * step; }
export function amountText(ing, g) {
  const u = unit(ing); const amount = roundedAmount(g);
  if (ing.piece && ing.pieceName) return `${Math.max(1, Math.ceil(g / ing.piece))} × ${ing.pieceName} (≈ ${amount} ${u})`;
  if (ing.pack) return `${amount} ${u} · ${Math.max(1, Math.ceil(g / ing.pack))} × verpakking van ${ing.pack} ${u}`;
  return `${amount} ${u}`;
}
/** pantry: { ingId: grams | null } — null = aanwezig, hoeveelheid onbekend. */
export function buildList(totals, pantry = {}) {
  const lines = [];
  for (const [id, total] of Object.entries(totals)) {
    const ing = ING[id]; if (!ing || total <= 0) continue;
    let needed = total; let note = '';
    if (id in pantry) {
      if (pantry[id] != null) {
        needed = Math.max(0, total - pantry[id]);
        if (needed <= 0) continue;
        note = `Rekening gehouden met ${Math.round(pantry[id])} ${unit(ing)} in huis.`;
      } else note = 'Staat in je voorraad (hoeveelheid onbekend): controleer of je genoeg hebt.';
    } else if (ing.staple) note = 'Voorraadkast: controleer of je dit nog hebt.';
    lines.push({ ingId: id, name: ing.name, grams: needed, category: ing.category, amount: amountText(ing, needed), note });
  }
  return lines.sort((a, b) => SHOP_ORDER.indexOf(a.category) - SHOP_ORDER.indexOf(b.category) || a.name.localeCompare(b.name, 'nl'));
}
export function shareText(items) {
  let t = 'Boodschappenlijst – iedere dag beter\n';
  for (const c of SHOP_ORDER) {
    const list = items.filter((i) => i.category === c && !i.checked);
    if (!list.length) continue;
    t += `\n${L.shop[c].toUpperCase()}\n`;
    for (const i of list) t += `☐ ${i.name}${i.amount ? ` – ${i.amount}` : ''}\n`;
  }
  return t;
}

// ---------- Dagritme en planning ----------
export const round5 = (m) => Math.round(m / 5) * 5;
export function rhythm(p, date) {
  const wd = isoWeekday(date);
  const workday = p.workType !== 'geen' && (p.workdays || []).includes(wd);
  const free = !workday;
  const wake = free && p.freeWake != null ? p.freeWake : p.wake;
  const bedRaw = free && p.freeBed != null ? p.freeBed : p.bed;
  return {
    wake, bed: bedRaw <= wake ? bedRaw + 1440 : bedRaw, workday,
    workStart: p.workStart ?? 510, workEnd: p.workEnd ?? 1020, lunchStart: p.lunchStart ?? 750,
    lunchDuration: p.lunchDuration ?? 30, workType: p.workType,
  };
}
export function mealTimes(r) {
  const breakfast = r.wake + 30;
  const lunch = r.workday ? Math.max(r.lunchStart, breakfast + 150) : Math.max(750, breakfast + 180);
  let dinner = r.workday ? Math.max(r.workEnd + 60, 1050) : 1080;
  dinner = Math.min(dinner, r.bed - 180);
  dinner = Math.max(dinner, lunch + 180);
  return { breakfast: round5(breakfast), lunch: round5(lunch), dinner: round5(dinner) };
}
export function dailyMovement(level, goal, phase, programDays) {
  const start = START_MIN[level] ?? 20;
  let m = start + 5 * Math.max(0, Math.floor(programDays / 7));
  if (phase <= 1) m = Math.min(m, start + 5);
  return Math.min(Math.max(m, 10), Math.max(goal || 0, start));
}
export function movementSessions(total, r, lunchT, dinnerT, limitation) {
  if (total <= 0) return [];
  const gentle = limitation ? ' Beweeg rustig en binnen je eigen mogelijkheden.' : '';
  const out = []; let rem = total;
  if (r.workday) {
    const walk = Math.min(rem, Math.max(0, Math.min(20, r.lunchDuration - 15)));
    if (walk >= 10) {
      out.push({ minutes: lunchT + 15, duration: walk, title: `Lunchwandeling (${walk} min)`, detail: `Een korte wandeling in je lunchpauze geeft energie voor de middag.${gentle}` });
      rem -= walk;
    }
    if (r.workType === 'zittend') {
      for (const s of [r.workStart + 105, r.workEnd - 75]) {
        if (s > r.workStart && s < r.workEnd && Math.abs(s - lunchT) > 45) {
          out.push({ minutes: round5(s), duration: 3, title: 'Beweegpauze', detail: `Sta op, loop even rond of haal water. Kort onderbreken van zitten helpt.${gentle}` });
        }
      }
    }
  } else {
    const main = Math.min(rem, Math.max(15, Math.floor((rem * 2) / 3)));
    out.push({ minutes: round5(Math.max(r.wake + 150, 630)), duration: main, title: `Wandelen of fietsen (${main} min)`, detail: `Ga lekker naar buiten. Een rustig tempo is prima.${gentle}` });
    rem -= main;
  }
  if (rem >= 10) out.push({ minutes: dinnerT + 45, duration: rem, title: `Wandeling na het eten (${rem} min)`, detail: `Een ommetje na het avondeten is een fijne gewoonte.${gentle}` });
  else if (rem > 0) { const last = [...out].reverse().find((s) => s.duration >= 10); if (last) last.duration += rem; }
  return out;
}

const FIXED = new Set(['opstaan', 'slapen', 'ontbijt', 'lunch', 'avondeten']);
export function resolveConflicts(items, bed) {
  const sorted = [...items].sort((a, b) => a.minutes - b.minutes);
  const result = sorted.filter((i) => FIXED.has(i.cat));
  for (const it of sorted.filter((i) => !FIXED.has(i.cat))) {
    const item = { ...it };
    while (result.some((o) => Math.abs(o.minutes - item.minutes) < 10)) item.minutes += 5;
    if (item.minutes >= bed) continue;
    result.push(item);
  }
  return result.sort((a, b) => a.minutes - b.minutes);
}

/** meals: [{id, slot, index, name}] */
export function planDay(key, r, meals, o) {
  const items = []; const bed = r.bed; const t = mealTimes(r);
  const add = (id, minutes, title, detail, cat, extra = {}) => items.push({ id: `${key}-${id}`, minutes, title, detail, cat, waterMl: 0, movementMinutes: 0, mealId: null, ...extra });
  add('opstaan', r.wake, 'Opstaan en een glas water', 'Begin de dag rustig met een glas water.', 'opstaan', { waterMl: 250 });
  if (o.weighDay) add('wegen', r.wake + 10, 'Weegmoment', 'Weeg jezelf na het opstaan, na toiletbezoek en vóór het ontbijt. Zo meet je steeds op dezelfde manier.', 'wegen');
  for (const [slot, time] of [['ontbijt', t.breakfast], ['lunch', t.lunch], ['avondeten', t.dinner]]) {
    for (const m of meals.filter((x) => x.slot === slot)) add(`${slot}-${m.index}`, time, `${L.slot[slot]}: ${m.name}`, 'Neem rustig de tijd om te eten.', slot, { mealId: m.id });
  }
  const all = meals.filter((m) => m.slot === 'tussendoor').sort((a, b) => a.index - b.index);
  const snacks = all.filter((m) => !m.evening);
  const sTimes = snacks.length >= 2 ? [round5((t.breakfast + t.lunch) / 2), round5((t.lunch + t.dinner) / 2)] : [round5((t.lunch + t.dinner) / 2)];
  snacks.slice(0, sTimes.length).forEach((s, i) => add(`tussendoor-${s.index}`, sTimes[i], `Tussendoortje: ${s.name}`, 'Een klein, gezond tussendoortje.', 'tussendoor', { mealId: s.id }));
  for (const s of all.filter((m) => m.evening)) {
    const when = round5(Math.max(t.dinner + 60, Math.min(t.dinner + 150, bed - 75)));
    add(`tussendoor-${s.index}`, when, `Avondtussendoortje: ${s.name}`, 'Dit is gepland, dus eet het rustig en met aandacht op. Daarna is de keuken dicht.', 'tussendoor', { mealId: s.id });
  }
  movementSessions(o.movementMinutes, r, t.lunch, t.dinner, o.limitation).forEach((s, i) => add(`bewegen-${i}`, s.minutes, s.title, s.detail, 'bewegen', { movementMinutes: s.duration }));
  if (o.prepDay) add('weekvoorbereiding', round5(Math.max(r.wake + 150, 600)), 'Weekvoorbereiding', 'Bekijk je week, keur het nieuwe weekmenu goed en controleer je boodschappenlijst.', 'weekvoorbereiding');
  if (o.reflection) add('reflectie', bed - 90, 'Avondreflectie', 'Drie korte vragen over je dag. Kost ongeveer een minuut.', 'reflectie');
  add('ontspannen', bed - 60, 'Rustiger aan doen', 'Schermen weg, licht dimmen en ontspannen.', 'ontspannen');
  add('slapen', bed, 'Naar bed', 'Een vast slaapritme helpt je lichaam en je energie.', 'slapen');

  const busy = items.map((i) => i.minutes); const water = []; const last = bed - 120;
  for (let w = t.breakfast + 90; w <= last; w += 120) {
    for (const off of [0, 30, -30, 45, -45]) {
      const c = round5(w + off);
      if (c <= last && busy.every((b) => Math.abs(b - c) >= 30) && water.every((x) => Math.abs(x - c) >= 60)) { water.push(c); break; }
    }
  }
  if (water.length) {
    const per = Math.min(500, Math.max(150, Math.round(Math.max(0, o.waterTargetMl - 250) / water.length / 50) * 50));
    water.forEach((m, i) => add(`water-${i}`, m, 'Drinkmoment', `Drink ongeveer ${per} ml water, thee of ander vocht zonder suiker.`, 'water', { waterMl: per }));
  }
  return resolveConflicts(items, bed);
}

/** Nieuw tijdstip (minuten) bij uitstellen, of null als het niet meer vóór bedtijd − 15 past. */
export function postponedMinutes(current, by, others, bed) {
  let c = current + by; let g = 0;
  while (others.some((o) => Math.abs(o - c) < 10) && g < 48) { c += 5; g++; }
  return c <= bed - 15 ? c : null;
}

// ---------- Fases, gewoontes, motivatie ----------
export const PHASES = [
  { id: 1, name: 'Fundament', focus: ['Regelmatig eten', 'Voldoende drinken', 'Dagstructuur ontwikkelen', 'Kennismaken met de app'], text: 'Je legt de basis: drie maaltijden op vaste tijden, genoeg drinken en een herkenbaar dagritme.', facts: ['voeding', 'hydratatie', 'gewoontes'], minDays: 10 },
  { id: 2, name: 'In beweging', focus: ['Dagelijkse beweging', 'Wandelen', 'Minder lang stilzitten', 'Kleine beweeggewoontes'], text: 'Beweging wordt een vast onderdeel van je dag, in kleine en haalbare stappen.', facts: ['beweging', 'gewoontes', 'motivatie'], minDays: 14 },
  { id: 3, name: 'Gezonde keuzes', focus: ['Bewustere voedingskeuzes', 'Variatie', 'Portiegroottes', 'Gezonde routines'], text: 'Je kijkt bewuster naar wat en hoeveel je eet, zonder streng te worden.', facts: ['voeding', 'afvallen', 'keuzes'], minDays: 14 },
  { id: 4, name: 'Volhouden', focus: ['Consistentie', 'Omgaan met moeilijke dagen', 'Gezonde gewoontes versterken'], text: 'Je bouwt aan consistentie en leert omgaan met dagen die anders lopen.', facts: ['motivatie', 'gewoontes', 'slaap'], minDays: 21 },
  { id: 5, name: 'Duurzame leefstijl', focus: ['Langdurig volhouden', 'Gezond gewicht', 'Zelfstandigheid', 'Gezonde routines behouden'], text: 'Je gezonde routines worden vanzelfsprekend. De app ondersteunt, jij bepaalt.', facts: Object.keys(L.factCat), minDays: 0 },
];
export const phase = (id) => PHASES[Math.max(0, Math.min(id - 1, PHASES.length - 1))];
export const readyForNextPhase = (cur, days, adherence) => cur < PHASES.length && days >= phase(cur).minDays && adherence >= 0.7;

export const HABITS = {
  maaltijden: { title: 'Drie maaltijden op vaste tijden', done: (s) => s.mainMeals >= 3 },
  drinken: { title: 'Drinkdoel gehaald', done: (s) => s.waterTarget > 0 && s.water >= s.waterTarget },
  bewegen: { title: 'Dagelijks bewegen', done: (s) => (s.movementTarget > 0 ? s.movement >= s.movementTarget : s.movement >= 10) },
  planning: { title: 'Dagplanning grotendeels gevolgd', done: (s) => adherence(s) >= 0.7 },
  reflectie: { title: 'Avondreflectie ingevuld', done: (s) => s.reflection },
  slaap: { title: 'Op tijd naar bed', done: (s) => s.bedtimeKept },
};
export const adherence = (s) => (s.planned ? s.completed / s.planned : 0);
export const isActive = (s) => s.completed > 0 || s.water > 0 || s.movement > 0 || s.reflection;
export function habitsForPhase(p) {
  if (p === 1) return ['maaltijden', 'drinken', 'planning'];
  if (p === 2) return ['bewegen', 'maaltijden', 'drinken', 'planning'];
  if (p === 3) return ['maaltijden', 'bewegen', 'drinken', 'planning'];
  return ['maaltijden', 'drinken', 'bewegen', 'planning', 'reflectie', 'slaap'];
}
export const focusHabit = (p, key) => { const l = habitsForPhase(p); return l[hash(key) % l.length]; };

const GENERAL = [
  'Je hoeft niet perfect te zijn. Blijf gewoon doorgaan.', 'Een kleine gezonde keuze is ook een stap vooruit.',
  'Je bouwt aan iets wat je langdurig wilt volhouden.', 'Iedere dag een beetje beter. Dat is genoeg.',
  'Structuur geeft rust. Volg vandaag gewoon je planning.', 'Elke maaltijd is een nieuwe kans voor een goede keuze.', 'Rustig aan is ook vooruit.',
];
const RESTART = [
  'Vandaag liep anders dan gepland. Morgen is er weer een nieuwe kans.',
  'Fijn dat je er weer bent. Pak gewoon het volgende moment in je planning op.',
  'Een dag overslaan is geen probleem. Het gaat om wat je meestal doet.',
];
export function activeStreak(days) { let c = 0; for (const d of [...days].reverse()) { if (!isActive(d)) break; c++; } return c; }
export function motivation(today, previous, milestone) {
  if (milestone) return `Mooi bereikt: ${milestone}. Wees daar gerust trots op.`;
  const y = previous[previous.length - 1];
  if (y && !isActive(y) && previous.slice(0, -1).some(isActive)) return RESTART[hash(today.key) % RESTART.length];
  if (today.completed >= 4) return `Je hebt vandaag al ${today.completed} onderdelen van je planning afgerond. Goed bezig!`;
  const streak = activeStreak(previous);
  if (streak >= 3) return `Je bent al ${streak} dagen op rij actief met je gezonde routines. Dat is echte vooruitgang.`;
  return GENERAL[hash(today.key) % GENERAL.length];
}

// ---------- Weetjes ----------
export function factOfTheDay(key, phaseId, shown) {
  const existing = Object.entries(shown).find(([, k]) => k === key);
  if (existing) { const f = FACTS.find((x) => x.id === existing[0]); if (f) return f; }
  const unseen = FACTS.filter((f) => !shown[f.id]);
  const pref = new Set(phase(phaseId).facts);
  let pool;
  if (unseen.length) { const m = unseen.filter((f) => pref.has(f.category)); pool = m.length ? m : unseen; } else {
    const sorted = [...FACTS].sort((a, b) => (shown[a.id] || '').localeCompare(shown[b.id] || ''));
    pool = sorted.slice(0, Math.max(1, Math.floor(sorted.length / 4)));
  }
  return pool.length ? pool[hash(key) % pool.length] : null;
}

// ---------- Gewicht en voortgang ----------
export function weeklyAverages(entries) {
  const g = {};
  for (const e of entries) { const w = weekKey(fromKey(e.dayKey)); (g[w] ||= []).push(e.kg); }
  return Object.entries(g).map(([week, kgs]) => ({ week, avg: kgs.reduce((a, b) => a + b, 0) / kgs.length, count: kgs.length })).sort((a, b) => a.week.localeCompare(b.week));
}
export function slope(ys) {
  const n = ys.length; if (n < 2) return 0;
  const mx = (n - 1) / 2; const my = ys.reduce((a, b) => a + b, 0) / n;
  let num = 0; let den = 0;
  ys.forEach((y, x) => { num += (x - mx) * (y - my); den += (x - mx) ** 2; });
  return den ? num / den : 0;
}
export function trend(weekly) {
  const recent = weekly.slice(-6);
  if (recent.length < 3) return { kind: 'insufficient' };
  const s = slope(recent.map((w) => w.avg));
  if (Math.abs(s) < 0.1) return { kind: 'stable' };
  return s < 0 ? { kind: 'losing', rate: -s } : { kind: 'gaining', rate: s };
}
export function trendMessage(t) {
  switch (t.kind) {
    case 'insufficient': return 'Na een paar weken wegen laat de app hier je trend zien. Je gewicht schommelt van dag tot dag; weekgemiddelden geven een eerlijker beeld.';
    case 'losing': return t.rate > 1
      ? `Je gewicht daalt de afgelopen weken snel (ongeveer ${fmt.num(t.rate)} kg per week). Langzamer afvallen is vaak beter vol te houden; let erop dat je genoeg eet.`
      : `Je weekgemiddelde daalt rustig, ongeveer ${fmt.num(t.rate)} kg per week. Precies het tempo waarmee je het lang volhoudt.`;
    case 'stable': return 'Je gewicht is de afgelopen weken stabiel. Dat is heel normaal: gewicht verloopt niet in een rechte lijn. Je gezonde gewoontes tellen ook, kijk ook naar je andere voortgang.';
    default: return 'Je weekgemiddelde is iets gestegen. Schommelingen door vocht, zout en ritme zijn normaal. Blijf gewoon je planning volgen; de trend over meerdere weken telt.';
  }
}
export function adjustmentSuggestion(weekly, current, floor, mode) {
  if (mode !== 'gradualLoss' || weekly.length < 4) return null;
  const s = slope(weekly.slice(-4).map((w) => w.avg));
  if (s > -0.1 && current - 100 >= floor) return { target: current - 100, reason: 'Je gewicht is al 4 weken ongeveer gelijk. Als je wilt, kun je je dagrichtlijn voorzichtig met 100 kcal verlagen. Meer bewegen is ook een goede optie.' };
  if (s < -1) return { target: current + 150, reason: 'Je valt sneller af dan verantwoord (meer dan 1 kg per week). Het is verstandig om je dagrichtlijn met 150 kcal te verhogen.' };
  return null;
}

export function insights(points) {
  if (points.length < 10) return [];
  const out = [];
  const work = points.filter((p) => p.isWorkday); const free = points.filter((p) => !p.isWorkday);
  if (work.length >= 5 && free.length >= 3) {
    const wt = work.filter((p) => p.mood === 'vermoeid').length; const ft = free.filter((p) => p.mood === 'vermoeid').length;
    const diff = wt / work.length - ft / free.length;
    if (diff >= 0.25) out.push(`Je geeft aan dat je op werkdagen vaker vermoeid bent (${wt} van ${work.length} werkdagen) dan op vrije dagen (${ft} van ${free.length}).`);
    else if (diff <= -0.25) out.push(`Je geeft aan dat je op vrije dagen vaker vermoeid bent (${ft} van ${free.length}) dan op werkdagen (${wt} van ${work.length}).`);
  }
  const moved = points.filter((p) => p.movement >= 15); const not = points.filter((p) => p.movement < 15);
  if (moved.length >= 4 && not.length >= 4) {
    const good = (l) => l.filter((p) => p.rating === 'heelGoed' || p.rating === 'goed').length / l.length;
    if (good(moved) - good(not) >= 0.25) out.push(`Op dagen waarop je minstens 15 minuten beweegt, beoordeel je je dag vaker als (heel) goed (${Math.round(good(moved) * 100)}% tegenover ${Math.round(good(not) * 100)}%).`);
  }
  const recent = points.slice(-14); const stressed = recent.filter((p) => p.mood === 'gestrest').length;
  if (recent.length >= 7 && stressed / recent.length >= 0.4) out.push(`Je gaf de afgelopen ${recent.length} reflecties ${stressed} keer aan gestrest te zijn. Neem dat serieus; praten met iemand of je huisarts kan helpen.`);
  if (out.length) out.push('Dit zijn patronen in je eigen antwoorden, geen bewezen oorzaak en gevolg.');
  return out;
}

export const MILESTONES = {
  eersteDag: ['Eerste dag afgerond', 'Je hebt je eerste dag met de app afgerond.'],
  eersteReflectie: ['Eerste avondreflectie', 'Je hebt voor het eerst stilgestaan bij je dag.'],
  eersteWeek: ['Eerste week bezig', 'Een week lang gewerkt aan je gezonde routines.'],
  tienWandelingen: ['Tien keer bewogen', 'Tien geplande beweegmomenten afgerond.'],
  drinkdoelZevenDagen: ['Zeven dagen je drinkdoel gehaald', 'Zeven dagen je persoonlijke drinkdoel gehaald.'],
  vierWeken: ['Vier weken bezig', 'Vier weken bezig. Gewoontes beginnen te ontstaan.'],
  gewoonteGevormd: ['Nieuwe gezonde gewoonte ontwikkeld', '21 dagen je drinkdoel gehaald: dit is een echte gewoonte.'],
  eersteKilo: ['Eerste kilo eraf', 'Je weekgemiddelde ligt een kilo onder je startgewicht.'],
  vijfProcent: ['5% van je startgewicht', '5% gewichtsverlies heeft al gezondheidsvoordelen.'],
};
export function achievedMilestones(i) {
  const r = new Set();
  if (i.activeDays.some((k) => k < i.today)) r.add('eersteDag');
  if (i.reflections >= 1) r.add('eersteReflectie');
  if (i.programDays >= 6 && i.activeDays.length >= 4) r.add('eersteWeek');
  if (i.movementSessions >= 10) r.add('tienWandelingen');
  if (i.waterDays >= 7) r.add('drinkdoelZevenDagen');
  if (i.programDays >= 27 && i.activeDays.length >= 14) r.add('vierWeken');
  if (i.waterDays >= 21) r.add('gewoonteGevormd');
  if (i.latestAvg != null && i.startWeight > 0) {
    if (i.startWeight - i.latestAvg >= 1) r.add('eersteKilo');
    if ((i.startWeight - i.latestAvg) / i.startWeight >= 0.05) r.add('vijfProcent');
  }
  return r;
}

// ---------- Agenda-export (.ics) als vervanging voor achtergrondmeldingen ----------
const icsDate = (d) => `${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}T${pad(d.getHours())}${pad(d.getMinutes())}00`;
const icsText = (s) => String(s).replace(/\\/g, '\\\\').replace(/[,;]/g, (c) => `\\${c}`).replace(/\n/g, '\\n');
/** activities: [{id, dayKey, minutes, title, detail}] — lokale tijd (floating), met herinnering op het moment zelf. */
export function toICS(activities, stamp = new Date()) {
  const lines = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//iedere dag beter//NL', 'CALSCALE:GREGORIAN', 'X-WR-CALNAME:Iedere dag beter'];
  for (const a of activities) {
    const start = dateAt(a.dayKey, a.minutes);
    const end = new Date(start.getTime() + 10 * 60000);
    lines.push('BEGIN:VEVENT', `UID:${a.id}@iederedagbeter.local`, `DTSTAMP:${icsDate(stamp)}`, `DTSTART:${icsDate(start)}`, `DTEND:${icsDate(end)}`,
      `SUMMARY:${icsText(a.title)}`, `DESCRIPTION:${icsText(a.detail || '')}`,
      'BEGIN:VALARM', 'ACTION:DISPLAY', `DESCRIPTION:${icsText(a.title)}`, 'TRIGGER:PT0M', 'END:VALARM', 'END:VEVENT');
  }
  lines.push('END:VCALENDAR');
  return lines.join('\r\n');
}
