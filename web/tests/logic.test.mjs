// Draai met: node --test web/tests/logic.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import * as X from '../js/logic.js';
import { RECIPES, FACTS } from '../js/data.js';

const base = { age: 40, sex: 'man', heightCm: 180, weightKg: 95, targetWeightKg: 85, activity: 'licht', workType: 'zittend' };
const prefs = (o = {}) => ({ allergens: [], diets: [], dislikedIngredients: [], dislikedRecipes: [], maxCookMinutes: 30, ...o });
const monday = new Date(2026, 11, 14);

test('Energie: Mifflin-St Jeor klopt met handberekening', () => {
  assert.equal(Math.round(X.bmr(95, 180, 40, 'man')), 1880); // 950 + 1125 − 200 + 5
  assert.equal(Math.round(X.bmr(70, 165, 35, 'vrouw')), 1395); // 700 + 1031,25 − 175 − 161
});

test('Energie: voorzichtig tekort, max 500 en 20%, afgerond op 10', () => {
  const p = X.makePlan(base, monday);
  assert.equal(p.mode, 'gradualLoss');
  assert.ok(p.deficit <= 500 && p.deficit <= p.tdee * 0.2 + 1);
  assert.equal(p.calorieTarget % 10, 0);
  assert.ok(p.calorieTarget >= p.floor);
  assert.ok(p.perWeek <= 0.5);
});

test('Veiligheid: risicofactoren geven verwijzing en geen tekort', () => {
  for (const flag of ['pregnant', 'eatingDisorder', 'condition', 'medication']) {
    const p = X.makePlan({ ...base, [flag]: true }, monday);
    assert.equal(p.mode, 'referral', flag);
    assert.equal(p.deficit, 0);
  }
  assert.equal(X.makePlan({ ...base, age: 16 }).mode, 'referral');
  assert.equal(X.makePlan({ ...base, weightKg: 55, targetWeightKg: 50 }).mode, 'referral'); // BMI < 18,5
});

test('Veiligheid: nooit onder ondergrens, te snelle streefdatum geeft waarschuwing', () => {
  const small = X.makePlan({ ...base, sex: 'vrouw', heightCm: 152, weightKg: 58, targetWeightKg: 52, age: 70, activity: 'weinig' });
  assert.ok(small.mode === 'maintenance' || small.calorieTarget >= 1200);
  const fast = X.makePlan({ ...base, targetDate: '2027-01-14' }, monday);
  assert.match(fast.warning, /sneller dan verantwoord/);
});

test('Validatie van invoer', () => {
  assert.equal(X.validate({ ...base, age: 5, heightCm: 50, weightKg: 10, targetWeightKg: 500 }).length, 4);
  assert.equal(X.validate(base).length, 0);
});

test('Drinkdoel', () => {
  assert.equal(X.waterTarget('weinig', 'zittend', false), 1500);
  assert.equal(X.waterTarget('actief', 'lichamelijk', false), 2000);
  assert.equal(X.waterTarget('actief', 'lichamelijk', true), 1500);
});

test('Recepten: genoeg per maaltijdmoment en alle ingrediënten bekend', () => {
  assert.ok(RECIPES.length >= 100);
  for (const r of RECIPES) { assert.ok(r.items.every((i) => X.ING[i.ing]), r.id); assert.ok(X.kcal(r) > 0, r.id); }
  assert.ok(FACTS.length >= 30);
});

test('Allergenen en dieet worden strikt gefilterd', () => {
  const p = prefs({ allergens: ['gluten', 'melk'], diets: ['vegetarisch'] });
  for (const slot of ['ontbijt', 'lunch', 'avondeten']) {
    for (const r of X.candidates(slot, p)) {
      const info = X.recipeInfo(r);
      assert.ok(!info.allergens.has('gluten') && !info.allergens.has('melk'), r.id);
      assert.ok(info.vegetarian, r.id);
    }
  }
  const vegan = X.generateWeek(monday, 2000, prefs({ diets: ['veganistisch'] }), 1);
  for (const d of vegan.days) for (const m of d.meals) assert.ok(X.recipeInfo(X.REC[m.recipeId]).vegan, m.recipeId);
});

test('Weekmenu: 7 dagen, 3 hoofdmaaltijden, variatie, vis, energie in de buurt van doel', () => {
  for (const target of [1500, 1800, 2200, 2600]) {
    const menu = X.generateWeek(monday, target, prefs(), 42);
    assert.equal(menu.days.length, 7);
    for (const d of menu.days) {
      assert.equal(d.meals.filter((m) => m.slot !== 'tussendoor').length, 3);
      const k = X.dayNutrition(d.meals).kcal;
      assert.ok(k >= target * 0.75 && k <= target * 1.2, `${target}: ${Math.round(k)}`);
    }
    const dinners = menu.days.map((d) => d.meals.find((m) => m.slot === 'avondeten').recipeId);
    assert.ok(new Set(dinners).size >= 6);
    assert.ok(dinners.some((id) => X.recipeInfo(X.REC[id]).fish));
  }
  assert.deepEqual(X.generateWeek(monday, 2000, prefs(), 7), X.generateWeek(monday, 2000, prefs(), 7));
});

test('Vaste basis: ontbijt altijd met skyr, lunch altijd met brood, met variatie', () => {
  const p = prefs({ bases: { ontbijt: 'skyr', lunch: 'brood' } });
  const menu = X.generateWeek(monday, 2000, p, 11);
  const ids = (slot) => menu.days.map((d) => d.meals.find((m) => m.slot === slot).recipeId);
  for (const id of ids('ontbijt')) assert.ok(X.REC[id].items.some((i) => i.ing === 'skyr'), id);
  for (const id of ids('lunch')) assert.ok(X.REC[id].items.some((i) => X.ING[i.ing].category === 'brood'), id);
  for (const id of ids('lunch')) assert.ok(!X.isSoup(X.REC[id]), `${id} is soep, geen boterham`);
  assert.ok(X.conflicts(['lunch-broccolisoep-ei'].filter((id) => X.REC[id]), p).length === ['lunch-broccolisoep-ei'].filter((id) => X.REC[id]).length);
  assert.ok(new Set(ids('ontbijt')).size >= 5);
  assert.deepEqual(menu.warnings, []);
  const rep = X.replacement(X.REC[ids('ontbijt')[0]], 1, p, [], {}, 5);
  assert.ok(rep.recipe.items.some((i) => i.ing === 'skyr'));
  // Skyr bevat melk: bij een melkallergie valt de app terug en waarschuwt.
  const allergic = X.generateWeek(monday, 2000, prefs({ allergens: ['melk'], bases: { ontbijt: 'skyr' } }), 11);
  assert.equal(allergic.days[0].meals.filter((m) => m.slot === 'ontbijt').length, 1);
  assert.match(allergic.warnings.join(' '), /vaste ontbijt/);
  assert.deepEqual(X.conflicts(['ontbijt-havermout-banaan'], p), ['ontbijt-havermout-banaan']);
});

test('Vervangen: ander recept, zelfde moment, respecteert "lust ik niet"', () => {
  const cur = X.REC['ontbijt-havermout-banaan'];
  const rep = X.replacement(cur, 1, prefs({ dislikedRecipes: [cur.id] }), [], {}, 3);
  assert.ok(rep && rep.recipe.id !== cur.id && rep.recipe.slot === 'ontbijt');
});

test('Boodschappen: optellen × personen, voorraad aftrekken, sorteren', () => {
  const totals = X.aggregate([{ recipeId: 'ontbijt-havermout-banaan', portion: 1 }, { recipeId: 'ontbijt-havermout-banaan', portion: 1 }], 2);
  assert.equal(totals.havermout, 200);
  const list = X.buildList(totals, { havermout: 150, melk: null });
  assert.equal(list.find((l) => l.ingId === 'havermout').grams, 50);
  assert.match(list.find((l) => l.ingId === 'melk').note, /onbekend/);
  assert.ok(!X.buildList(totals, { havermout: 500 }).some((l) => l.ingId === 'havermout'));
  const order = list.map((l) => X.SHOP_ORDER.indexOf(l.category));
  assert.deepEqual(order, [...order].sort((a, b) => a - b));
  assert.match(X.amountText(X.ING.banaan, 250), /^3 × banaan/);
});

const profile = { workType: 'zittend', workdays: [1, 2, 3, 4, 5], wake: 420, bed: 1380, freeWake: 480, freeBed: 1410, workStart: 510, workEnd: 1020, lunchStart: 750, lunchDuration: 30 };
const meals = [
  { id: 'm1', slot: 'ontbijt', index: 0, name: 'A' }, { id: 'm2', slot: 'lunch', index: 0, name: 'B' },
  { id: 'm3', slot: 'avondeten', index: 0, name: 'C' }, { id: 'm4', slot: 'tussendoor', index: 0, name: 'D' }, { id: 'm5', slot: 'tussendoor', index: 1, name: 'E' },
];
const opts = { waterTargetMl: 2000, movementMinutes: 30, weighDay: true, prepDay: false, reflection: true, limitation: false };

test('Dagplanning: chronologisch, geen botsingen, niets na bedtijd, drinken niet laat', () => {
  for (const date of [monday, new Date(2026, 11, 19)]) {
    const r = X.rhythm(profile, date);
    const plan = X.planDay(X.dayKey(date), r, meals, opts);
    const mins = plan.map((p) => p.minutes);
    assert.deepEqual(mins, [...mins].sort((a, b) => a - b));
    for (let i = 1; i < plan.length; i++) assert.ok(mins[i] - mins[i - 1] >= 10 || ['opstaan', 'ontbijt', 'lunch', 'avondeten', 'slapen'].includes(plan[i].cat) && ['opstaan', 'ontbijt', 'lunch', 'avondeten', 'slapen'].includes(plan[i - 1].cat), `${plan[i - 1].id} / ${plan[i].id}`);
    assert.ok(plan.every((p) => p.minutes <= r.bed));
    assert.ok(plan.filter((p) => p.cat === 'water').every((p) => p.minutes <= r.bed - 120));
    assert.equal(new Set(plan.map((p) => p.id)).size, plan.length);
    assert.ok(plan.some((p) => p.cat === 'wegen'));
    const water = plan.reduce((s, p) => s + p.waterMl, 0);
    assert.ok(water >= 1500, `water ${water}`);
  }
});

test('Dagplanning: werkdag lunch op lunchtijd, bedtijd na middernacht werkt', () => {
  const r = X.rhythm(profile, monday);
  assert.equal(X.mealTimes(r).lunch, 750);
  const late = X.rhythm({ ...profile, bed: 30 }, monday);
  assert.equal(late.bed, 1470);
  const plan = X.planDay('x', late, meals, opts);
  assert.equal(plan.at(-1).cat, 'slapen');
});

test('Uitstellen: botst niet en niet na bedtijd', () => {
  assert.equal(X.postponedMinutes(600, 15, [615], 1380), 625);
  assert.equal(X.postponedMinutes(1360, 30, [], 1380), null);
});

test('Beweging bouwt geleidelijk op', () => {
  assert.equal(X.dailyMovement('weinig', 30, 1, 0), 10);
  assert.equal(X.dailyMovement('weinig', 30, 1, 60), 15);
  assert.equal(X.dailyMovement('weinig', 30, 2, 21), 25);
  assert.equal(X.dailyMovement('weinig', 30, 3, 200), 30);
});

test('Gewichtstrend en voorstel', () => {
  const entries = [95, 94.6, 94.2, 93.8, 93.4].map((kg, i) => ({ dayKey: X.dayKey(X.addDays(monday, i * 7)), kg }));
  const weekly = X.weeklyAverages(entries);
  assert.equal(weekly.length, 5);
  const t = X.trend(weekly);
  assert.equal(t.kind, 'losing');
  assert.ok(Math.abs(t.rate - 0.4) < 0.01);
  assert.equal(X.trend(weekly.slice(0, 2)).kind, 'insufficient');
  const flat = [90, 90.1, 89.9, 90].map((kg, i) => ({ week: `w${i}`, avg: kg }));
  assert.equal(X.adjustmentSuggestion(flat, 2000, 1500, 'gradualLoss').target, 1900);
  assert.equal(X.adjustmentSuggestion(flat, 2000, 1500, 'maintenance'), null);
});

test('Motivatie: herstartbericht na gemiste dag, streak', () => {
  const day = (active) => ({ completed: active ? 3 : 0, water: 0, movement: 0, reflection: false });
  const today = { key: '2026-12-14', completed: 0 };
  assert.match(X.motivation(today, [day(true), day(false)]), /kans|ervoor|overslaan|weer/);
  assert.match(X.motivation(today, [day(true), day(true), day(true)]), /3 dagen op rij/);
});

test('Weetjes: stabiel per dag, geen herhaling zolang er ongezien zijn', () => {
  const shown = {};
  const a = X.factOfTheDay('2026-12-14', 1, shown);
  assert.equal(X.factOfTheDay('2026-12-14', 1, shown).id, a.id);
  shown[a.id] = '2026-12-14';
  assert.equal(X.factOfTheDay('2026-12-14', 1, shown).id, a.id);
  const b = X.factOfTheDay('2026-12-15', 1, shown);
  assert.notEqual(b.id, a.id);
});

test('Inzichten alleen bij genoeg reflecties', () => {
  const p = (isWorkday, mood) => ({ isWorkday, mood, rating: 'goed', movement: 0 });
  assert.deepEqual(X.insights([p(true, 'vermoeid')]), []);
  const many = [...Array(6)].map(() => p(true, 'vermoeid')).concat([...Array(4)].map(() => p(false, 'goed')));
  assert.match(X.insights(many)[0], /werkdagen vaker vermoeid/);
});

test('Mijlpalen', () => {
  const m = X.achievedMilestones({ today: '2026-12-20', activeDays: ['2026-12-14', '2026-12-15', '2026-12-16', '2026-12-17'], programDays: 6, reflections: 1, movementSessions: 10, waterDays: 7, startWeight: 100, latestAvg: 95 });
  for (const k of ['eersteDag', 'eersteReflectie', 'eersteWeek', 'tienWandelingen', 'drinkdoelZevenDagen', 'eersteKilo', 'vijfProcent']) assert.ok(m.has(k), k);
});

test('Agenda-export is geldige iCalendar met herinnering', () => {
  const ics = X.toICS([{ id: 'a', dayKey: '2026-12-14', minutes: 450, title: 'Ontbijt; havermout', detail: '' }]);
  assert.match(ics, /BEGIN:VCALENDAR[\s\S]*DTSTART:20261214T073000[\s\S]*BEGIN:VALARM[\s\S]*END:VCALENDAR/);
  assert.match(ics, /Ontbijt\\; havermout/);
});

test('Huishoudmaten: aantallen naast grammen', () => {
  assert.equal(X.measureText('volkorenbrood', 70), '2 sneetjes');
  assert.equal(X.measureText('volkorenbrood', 52.5), '2 sneetjes');
  assert.equal(X.measureText('havermout', 30), '3 eetlepels');
  assert.equal(X.measureText('ei', 110), '2 eieren');
  assert.equal(X.measureText('champignons', 50), '3 champignons'); // telbaar: geen breuken
  assert.equal(X.measureText('pindakaas', 10), '¾ eetlepel'); // lepels: geen derden
  assert.equal(X.measureText('mango', 100), '⅓ mango');
  assert.equal(X.measureText('spinazie', 300), null); // te veel handjes: dan grammen
  assert.equal(X.measureText('kipfilet', 100), null);
  assert.equal(X.shortQuantity('banaan', 100), '1 banaan');
  assert.equal(X.shortQuantity('volkorenbrood', 70), '2 sneetjes volkorenbrood');
  assert.equal(X.shortQuantity('kipfilet', 100), '100 g kipfilet');
  assert.equal(X.quantityText(X.ING.melk, 150), '1 glas (150 ml)');
  for (const r of Object.values(X.REC)) for (const i of r.items) for (const p of [0.75, 1, 1.5, 2]) assert.ok(X.shortQuantity(i.ing, i.g * p), `${r.id}/${i.ing}`);
});

test('Gewoon en vertrouwd: geen quinoa, tofu of hummus, wel genoeg variatie', () => {
  const p = prefs({ simple: true, bases: { ontbijt: 'skyr', lunch: 'brood' } });
  const menu = X.generateWeek(monday, 2000, p, 3);
  const all = menu.days.flatMap((d) => d.meals.map((m) => X.REC[m.recipeId]));
  for (const r of all) assert.ok(!X.isUncommon(r), r.id);
  for (const slot of ['ontbijt', 'lunch', 'avondeten']) assert.ok(new Set(menu.days.map((d) => d.meals.find((m) => m.slot === slot).recipeId)).size >= 5, slot);
  assert.deepEqual(X.conflicts(['diner-quinoabowl'].filter((id) => X.REC[id]), p), ['diner-quinoabowl'].filter((id) => X.REC[id]));
  // Niets meer over (bijv. veganistisch + alleen skyr)? Dan valt de app terug in plaats van leeg te blijven.
  const strict = X.generateWeek(monday, 2000, prefs({ simple: true, diets: ['veganistisch'] }), 3);
  assert.equal(strict.days[0].meals.filter((m) => m.slot === 'avondeten').length, 1);
});

test('Elke dag fruit in het menu', () => {
  for (const p of [prefs(), prefs({ simple: true, bases: { ontbijt: 'skyr', lunch: 'brood' } })]) for (const kcal of [1600, 2000, 2600]) {
    const menu = X.generateWeek(monday, kcal, p, 5);
    for (const d of menu.days) assert.ok(d.meals.some((m) => m.slot === 'tussendoor' && X.hasFruit(X.REC[m.recipeId])), `${d.dayKey} ${kcal}`);
  }
});

test('Realistische porties: ontbijt hoogstens 1¼, dag blijft boven de ondergrens', () => {
  const p = prefs({ simple: true, bases: { ontbijt: 'skyr', lunch: 'brood' } });
  for (let seed = 1; seed < 6; seed++) for (const d of X.generateWeek(monday, 2370, p, seed).days) {
    for (const m of d.meals) assert.ok(m.slot === 'ontbijt' ? m.portion <= 1.25 : m.portion <= 2, `${m.slot} ${m.portion}`);
    const total = d.meals.reduce((s, m) => s + X.kcal(X.REC[m.recipeId]) * m.portion, 0);
    assert.ok(total >= 1900, `${d.dayKey}: ${Math.round(total)} kcal`);
    const skyr = d.meals.find((m) => m.slot === 'ontbijt'); const g = X.REC[skyr.recipeId].items.find((i) => i.ing === 'skyr').g * skyr.portion;
    assert.ok(g <= 250, `${g} g skyr`);
  }
  assert.equal(X.measureText('skyr', 250), '1 kom');
});

test('Avond: vast, vullend avondtussendoortje dat ook in de dagplanning staat', () => {
  const p = prefs({ simple: true, bases: { ontbijt: 'skyr', lunch: 'brood' } });
  for (const kcal of [1800, 2370]) for (const d of X.generateWeek(monday, kcal, p, 2).days) {
    const eve = d.meals.filter((m) => m.evening);
    assert.equal(eve.length, 1, `${d.dayKey} ${kcal}`);
    assert.ok(X.isFillingSnack(X.REC[eve[0].recipeId]), eve[0].recipeId);
  }
  const r = { wake: 420, bed: 1380, workday: true, lunchStart: 750, workEnd: 1020 };
  const meals = [{ id: 'o', slot: 'ontbijt', index: 0, name: 'o' }, { id: 'l', slot: 'lunch', index: 0, name: 'l' }, { id: 'a', slot: 'avondeten', index: 0, name: 'a' },
    { id: 's0', slot: 'tussendoor', index: 0, name: 'appel' }, { id: 's1', slot: 'tussendoor', index: 1, name: 'kwark', evening: true }, { id: 's2', slot: 'tussendoor', index: 2, name: 'peer' }];
  const day = X.planDay('2026-12-14', r, meals, { waterTargetMl: 1500, movementMinutes: 20, reflection: true });
  const snacks = day.filter((a) => a.cat === 'tussendoor');
  assert.equal(snacks.length, 3, 'alle drie de tussendoortjes staan in de planning');
  const eve = snacks.find((a) => a.mealId === 's1'); const dinner = day.find((a) => a.cat === 'avondeten');
  assert.ok(eve.minutes > dinner.minutes && eve.minutes < 1380, `avond om ${eve.minutes}`);
});

test('Gemak: huishoudmaten zonder rare breuken', () => {
  assert.equal(X.measureText('ei', 192), '3 eieren');
  assert.equal(X.measureText('knoflook', 7), '2 teentjes');
  assert.equal(X.measureText('paprika', 262), '1½ paprika');
  assert.equal(X.measureText('muesli', 37), '3½ eetlepels');
  assert.equal(X.measureText('olijfolie', 7.5), '¾ eetlepel');
});
