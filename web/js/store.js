// Toestand en acties. Alles staat alleen in de browser (localStorage) op dit apparaat.
import * as X from './logic.js';

const KEY = 'iedere-dag-beter.v1';
const blank = () => ({
  version: 1, profile: null, menus: {}, days: {}, water: [], movement: [], weights: [], sleep: {}, reflections: {},
  shopping: {}, pantry: {}, factsShown: {}, favorites: [], milestones: {}, notified: {},
});

export let storageOK = true;
export let S = load();
const listeners = [];
export const onChange = (fn) => listeners.push(fn);

function load() {
  try { const raw = localStorage.getItem(KEY); return raw ? { ...blank(), ...JSON.parse(raw) } : blank(); } catch { storageOK = false; return blank(); }
}
export function save() {
  try { localStorage.setItem(KEY, JSON.stringify(S)); storageOK = true; } catch { storageOK = false; }
  listeners.forEach((f) => f());
}
const uid = () => Date.now().toString(36) + Math.random().toString(36).slice(2, 7);

// ---------- Hulpfuncties ----------
export const today = () => new Date();
export const todayKey = () => X.dayKey(today());
export const P = () => S.profile;
export const prefs = () => X.prefsFrom(S.profile);
export const programDays = () => (S.profile ? Math.max(0, X.daysBetween(X.fromKey(S.profile.programStart), today())) : 0);
export function currentWeight() {
  const w = [...S.weights].sort((a, b) => a.dayKey.localeCompare(b.dayKey) || a.at - b.at);
  return w.length ? w[w.length - 1].kg : S.profile?.startWeightKg;
}
export const plan = () => X.makePlan(X.planInput(S.profile, currentWeight()));
export const movementTarget = () => X.dailyMovement(S.profile.activityLevel, S.profile.movementGoal, S.profile.phase, programDays());
export const activities = (key) => S.days[key]?.activities || [];

// ---------- Intake ----------
export function completeOnboarding(profile, planResult) {
  const t = todayKey();
  S.profile = {
    ...profile, calorieTarget: planResult.calorieTarget, waterTargetMl: profile.waterTargetMl || planResult.water,
    planMode: planResult.mode, phase: 1, phaseStart: t, programStart: t, reminders: true, onboarded: true,
  };
  S.weights.push({ id: uid(), dayKey: t, at: Date.now(), kg: +profile.startWeightKg });
  generateMenu(X.weekKey(today()), true);
  ensureDays();
  save();
}

// ---------- Weekmenu ----------
export const menu = (wk) => S.menus[wk];
export function generateMenu(wk, approved = false) {
  const start = X.fromKey(wk); const t = todayKey();
  const existing = S.menus[wk];
  const gen = X.generateWeek(start, S.profile.calorieTarget, prefs(), X.hash(wk + (existing ? uid() : '')));
  const meals = [];
  for (const d of gen.days) {
    const keepOld = existing && d.dayKey < t;
    const old = existing ? existing.meals.filter((m) => m.dayKey === d.dayKey) : [];
    if (keepOld) { meals.push(...old); continue; }
    for (const m of d.meals) {
      const id = `${d.dayKey}-${m.slot}-${m.index}`;
      const prev = old.find((o) => o.id === id);
      if (prev?.completed) { meals.push(prev); continue; }
      meals.push({ id, dayKey: d.dayKey, slot: m.slot, index: m.index, recipeId: m.recipeId, portion: m.portion, completed: false, ...(m.evening ? { evening: true } : {}) });
    }
  }
  S.menus[wk] = { approved: approved || !!existing?.approved, warnings: gen.warnings, meals, created: Date.now() };
  if (S.menus[wk].approved) rebuildShopping(wk);
  rebuildDays();
}
export function approveMenu(wk) { S.menus[wk].approved = true; rebuildShopping(wk); rebuildDays(); save(); }
export const mealsOn = (key) => (S.menus[X.weekKey(X.fromKey(key))]?.meals || []).filter((m) => m.dayKey === key)
  .sort((a, b) => ['ontbijt', 'tussendoor', 'lunch', 'avondeten'].indexOf(a.slot) - ['ontbijt', 'tussendoor', 'lunch', 'avondeten'].indexOf(b.slot) || a.index - b.index);
export function findMeal(id) {
  for (const m of Object.values(S.menus)) { const x = m.meals.find((y) => y.id === id); if (x) return x; }
  return null;
}
function weekUsage(wk) { const u = {}; for (const m of S.menus[wk]?.meals || []) u[m.recipeId] = (u[m.recipeId] || 0) + 1; return u; }

/** Vervangt een maaltijd. Bij "lust ik niet" wordt het recept onthouden en ook later in de week vervangen. */
export function replaceMeal(id, dislike = false) {
  const meal = findMeal(id); if (!meal) return null;
  const old = X.REC[meal.recipeId];
  if (dislike) S.profile.dislikedRecipes = [...new Set([...(S.profile.dislikedRecipes || []), old.id])];
  const wk = X.weekKey(X.fromKey(meal.dayKey));
  const dayIds = mealsOn(meal.dayKey).map((m) => m.recipeId);
  const rep = X.replacement(old, meal.portion, prefs(), dayIds, weekUsage(wk), X.hash(id + Date.now()));
  if (!rep) return null;
  const targets = dislike
    ? Object.values(S.menus).flatMap((m) => m.meals).filter((m) => m.recipeId === old.id && m.dayKey >= todayKey() && !m.completed)
    : [meal];
  for (const m of targets) { m.recipeId = rep.recipe.id; m.portion = rep.portion; }
  for (const k of new Set(targets.map((m) => X.weekKey(X.fromKey(m.dayKey))))) if (S.menus[k]?.approved) rebuildShopping(k);
  rebuildDays();
  save();
  return rep.recipe;
}
export function setMealCompleted(id, done) {
  const meal = findMeal(id); if (!meal) return;
  meal.completed = done;
  for (const a of activities(meal.dayKey)) if (a.mealId === id) a.status = done ? 'afgerond' : 'gepland';
  save();
}
export function rescalePortions(newTarget) {
  S.profile.calorieTarget = newTarget;
  const t = todayKey();
  for (const m of Object.values(S.menus)) {
    for (const d of new Set(m.meals.filter((x) => x.dayKey >= t).map((x) => x.dayKey))) {
      const main = m.meals.filter((x) => x.dayKey === d && x.slot !== 'tussendoor');
      const base = main.reduce((s, x) => s + X.kcal(X.REC[x.recipeId]), 0);
      if (base > 0) { const ps = X.dayPortions(main, newTarget); main.forEach((x, i) => { if (!x.completed) x.portion = ps[i]; }); }
    }
  }
  for (const wk of Object.keys(S.menus)) if (S.menus[wk].approved && wk >= X.weekKey(today())) rebuildShopping(wk);
  save();
}
export function conflictingMeals() {
  const t = todayKey();
  return Object.values(S.menus).flatMap((m) => m.meals).filter((m) => m.dayKey >= t && !m.completed && X.conflicts([m.recipeId], prefs()).length);
}
export function replaceConflicting() {
  const bad = conflictingMeals().sort((a, b) => a.dayKey.localeCompare(b.dayKey));
  const badIds = new Set(bad.map((m) => m.id));
  const usage = {}; // per week: gebruik van recepten die blijven staan, zodat vervangers variëren
  for (const m of bad) {
    const wk = X.weekKey(X.fromKey(m.dayKey));
    usage[wk] ||= Object.fromEntries(Object.entries(weekUsage(wk)).map(([id, n]) => [id, n - S.menus[wk].meals.filter((x) => badIds.has(x.id) && x.recipeId === id).length]));
    // Niet hetzelfde recept als in de twee dagen ervoor of erna op hetzelfde moment.
    const near = S.menus[wk].meals.filter((x) => x.slot === m.slot && x.id !== m.id && Math.abs(X.daysBetween(X.fromKey(x.dayKey), X.fromKey(m.dayKey))) <= 2 && !badIds.has(x.id)).map((x) => x.recipeId);
    const rep = X.replacement(X.REC[m.recipeId], m.portion, prefs(), near, usage[wk], X.hash(m.id));
    if (rep) { m.recipeId = rep.recipe.id; m.portion = rep.portion; usage[wk][rep.recipe.id] = (usage[wk][rep.recipe.id] || 0) + 1; }
    badIds.delete(m.id);
  }
  for (const wk of Object.keys(S.menus)) if (S.menus[wk].approved) rebuildShopping(wk);
  rebuildDays(); save();
}

// ---------- Boodschappen en voorraad ----------
export function rebuildShopping(wk) {
  const m = S.menus[wk]; if (!m) return;
  const t = todayKey();
  const totals = X.aggregate(m.meals.filter((x) => x.dayKey >= t || wk > X.weekKey(today())), S.profile.persons || 1);
  const lines = X.buildList(totals, S.pantry);
  const old = S.shopping[wk] || [];
  const checked = new Set(old.filter((i) => i.checked).map((i) => i.id));
  const removed = new Set(old.filter((i) => i.removed).map((i) => i.id));
  S.shopping[wk] = [
    ...lines.map((l) => ({ id: `${wk}-${l.ingId}`, ingId: l.ingId, name: l.name, amount: l.amount, note: l.note, category: l.category, checked: checked.has(`${wk}-${l.ingId}`), removed: removed.has(`${wk}-${l.ingId}`) })),
    ...old.filter((i) => i.manual),
  ];
}
export function addManualItem(wk, name, amount, category) {
  (S.shopping[wk] ||= []).push({ id: `${wk}-hand-${uid()}`, name, amount, category, checked: false, manual: true, note: '' });
  save();
}
export function toggleItem(wk, id) { const i = S.shopping[wk].find((x) => x.id === id); i.checked = !i.checked; save(); }
export function removeItem(wk, id) {
  const i = S.shopping[wk].find((x) => x.id === id);
  if (i.manual) S.shopping[wk] = S.shopping[wk].filter((x) => x.id !== id); else i.removed = true;
  save();
}
export function restoreItems(wk) { (S.shopping[wk] || []).forEach((i) => { i.removed = false; }); save(); }
export function setPantry(ingId, grams) { S.pantry[ingId] = grams; refreshShoppingLists(); save(); }
export function removePantry(ingId) { delete S.pantry[ingId]; refreshShoppingLists(); save(); }
function refreshShoppingLists() { for (const wk of Object.keys(S.menus)) if (S.menus[wk].approved && wk >= X.weekKey(today())) rebuildShopping(wk); }

// ---------- Dagplanning ----------
export function ensureDays() {
  if (!S.profile) return;
  const now = today();
  const wk = X.weekKey(now);
  if (!S.menus[wk]) generateMenu(wk, true);
  // Op de voorbereidingsdag (of vanaf zaterdag) alvast een concept voor volgende week.
  const next = X.weekKey(X.addDays(now, 7));
  if (!S.menus[next] && X.isoWeekday(now) >= Math.min(S.profile.prepWeekday || 7, 6)) generateMenu(next, false);
  for (let i = 0; i < 3; i++) {
    const key = X.dayKey(X.addDays(now, i));
    if (!S.days[key]) buildDay(key);
  }
  // Oude dagen opruimen (> 120 dagen), statistieken blijven via registraties bewaard.
  const cutoff = X.dayKey(X.addDays(now, -120));
  for (const k of Object.keys(S.days)) if (k < cutoff) delete S.days[k];
}
export function buildDay(key) {
  const p = S.profile; const date = X.fromKey(key);
  const r = X.rhythm(p, date);
  const meals = mealsOn(key).map((m) => ({ id: m.id, slot: m.slot, index: m.index, evening: !!m.evening, name: X.REC[m.recipeId]?.name.toLowerCase() || 'maaltijd' }));
  const planned = X.planDay(key, r, meals, {
    waterTargetMl: p.waterTargetMl, movementMinutes: movementTarget(), weighDay: X.isoWeekday(date) === (p.weighWeekday || 1),
    prepDay: X.isoWeekday(date) === (p.prepWeekday || 7), reflection: p.reflectionEnabled !== false, limitation: !!p.limitation,
  });
  const old = Object.fromEntries(activities(key).map((a) => [a.id, a]));
  S.days[key] = {
    bed: r.bed,
    activities: planned.map((a) => {
      const o = old[a.id];
      const meal = a.mealId ? findMeal(a.mealId) : null;
      return {
        ...a, dayKey: key, planned: a.minutes,
        minutes: o?.status === 'uitgesteld' ? o.minutes : a.minutes,
        status: meal?.completed ? 'afgerond' : (o?.status || 'gepland'),
        reminder: o ? o.reminder : a.cat !== 'slapen', completedAt: o?.completedAt || null,
      };
    }),
  };
}
export function rebuildDays() {
  if (!S.profile) return;
  const t = todayKey();
  for (const k of Object.keys(S.days)) if (k >= t) buildDay(k);
  ensureDays();
}
export function profileChanged() { rebuildDays(); refreshShoppingLists(); save(); }

export function findActivity(id) {
  for (const d of Object.values(S.days)) { const a = d.activities.find((x) => x.id === id); if (a) return a; }
  return null;
}
export function setStatus(id, status) {
  const a = findActivity(id); if (!a) return;
  const was = a.status; a.status = status;
  a.completedAt = status === 'afgerond' ? Date.now() : null;
  if (a.mealId) { const m = findMeal(a.mealId); if (m) m.completed = status === 'afgerond'; }
  if (was !== 'afgerond' && status === 'afgerond') {
    if (a.waterMl) S.water.push({ id: uid(), dayKey: a.dayKey, at: Date.now(), ml: a.waterMl, kind: 'water', source: a.id });
    if (a.movementMinutes) S.movement.push({ id: uid(), dayKey: a.dayKey, at: Date.now(), minutes: a.movementMinutes, type: a.movementMinutes <= 5 ? 'beweegpauze' : 'wandelen', source: a.id });
  }
  if (was === 'afgerond' && status !== 'afgerond') {
    S.water = S.water.filter((w) => w.source !== a.id);
    S.movement = S.movement.filter((w) => w.source !== a.id);
  }
  evaluateMilestones();
  save();
}
export function postpone(id, by) {
  const a = findActivity(id); if (!a) return false;
  const day = S.days[a.dayKey];
  const others = day.activities.filter((x) => x.id !== id).map((x) => x.minutes);
  const m = X.postponedMinutes(Math.max(a.minutes, a.dayKey === todayKey() ? X.nowMinutes(today()) : 0), by, others, day.bed);
  if (m == null) return false;
  a.minutes = m; a.status = 'uitgesteld';
  delete S.notified[a.id];
  day.activities.sort((x, y) => x.minutes - y.minutes);
  save();
  return true;
}
export function toggleReminder(id) { const a = findActivity(id); a.reminder = !a.reminder; save(); }
export function nowAndNext(key = todayKey(), minutes = X.nowMinutes(today())) {
  const open = activities(key).filter((a) => a.status === 'gepland' || a.status === 'uitgesteld');
  const current = [...open].reverse().find((a) => a.minutes <= minutes && minutes - a.minutes <= 90) || null;
  const next = open.find((a) => a.minutes > minutes && a !== current) || null;
  return { current, next };
}

// ---------- Water, beweging, gewicht, slaap, reflectie ----------
export function addWater(ml, kind = 'water', key = todayKey()) {
  if (!(ml > 0 && ml <= 2000)) return 'Vul een hoeveelheid tussen 1 en 2000 ml in.';
  S.water.push({ id: uid(), dayKey: key, at: Date.now(), ml: Math.round(ml), kind });
  tickDrinkMoments(key, ml);
  evaluateMilestones(); save(); return null;
}
/** Wie via de drinkknoppen drinkt, hoeft de drinkmomenten niet ook nog af te vinken: die gaan vanzelf op afgerond. */
function tickDrinkMoments(key, ml) {
  const day = S.days[key]; if (!day) return;
  const until = key === todayKey() ? X.nowMinutes(today()) + 60 : 1440;
  let credit = (day.drinkCredit || 0) + ml;
  for (const a of day.activities.filter((x) => x.cat === 'water' && (x.status === 'gepland' || x.status === 'uitgesteld') && x.minutes <= until)) {
    if (credit < a.waterMl * 0.75) break;
    a.status = 'afgerond'; a.completedAt = Date.now(); a.autoWater = true; credit -= a.waterMl;
  }
  day.drinkCredit = Math.max(0, Math.min(credit, 1000));
}
export function removeWater(id) {
  const w = S.water.find((x) => x.id === id);
  if (w?.source) { const a = findActivity(w.source); if (a) a.status = 'gepland'; }
  S.water = S.water.filter((x) => x.id !== id); save();
}
export const waterOn = (key) => S.water.filter((w) => w.dayKey === key);
export const fluidTotal = (key) => waterOn(key).reduce((s, w) => s + w.ml, 0);
export function addMovement(minutes, type, key = todayKey()) {
  if (!(minutes > 0 && minutes <= 600)) return 'Vul een aantal minuten tussen 1 en 600 in.';
  S.movement.push({ id: uid(), dayKey: key, at: Date.now(), minutes: Math.round(minutes), type });
  evaluateMilestones(); save(); return null;
}
export function removeMovement(id) { S.movement = S.movement.filter((x) => x.id !== id); save(); }
export const movementOn = (key) => S.movement.filter((m) => m.dayKey === key).reduce((s, m) => s + m.minutes, 0);
export function addWeight(kg, key = todayKey()) {
  if (!(kg >= 35 && kg <= 300)) return 'Vul een gewicht tussen 35 en 300 kg in.';
  S.weights = S.weights.filter((w) => w.dayKey !== key);
  S.weights.push({ id: uid(), dayKey: key, at: Date.now(), kg: Math.round(kg * 10) / 10 });
  const wact = activities(key).find((a) => a.cat === 'wegen'); if (wact) wact.status = 'afgerond';
  evaluateMilestones(); save(); return null;
}
export function removeWeight(id) { S.weights = S.weights.filter((w) => w.id !== id); save(); }
export function setSleep(key, bed, wake, quality) {
  S.sleep[key] = { bed, wake, quality }; save();
}
export function saveReflection(key, rating, mood, note) {
  if (!rating || !mood) return 'Kies hoe je dag ging en hoe je je voelt.';
  S.reflections[key] = { rating, mood, note: note.slice(0, 500), isWorkday: X.rhythm(S.profile, X.fromKey(key)).workday, movement: movementOn(key), at: Date.now() };
  const a = activities(key).find((x) => x.cat === 'reflectie'); if (a) a.status = 'afgerond';
  evaluateMilestones(); save(); return null;
}
export const reflectionInsights = () => X.insights(Object.keys(S.reflections).sort().map((k) => S.reflections[k]));

// ---------- Statistieken ----------
export function dayStats(key) {
  const acts = activities(key).filter((a) => a.cat !== 'slapen');
  const sl = S.sleep[key];
  const bedPlanned = S.days[key]?.bed;
  return {
    key, planned: acts.length, completed: acts.filter((a) => a.status === 'afgerond').length,
    mainMeals: mealsOn(key).filter((m) => m.slot !== 'tussendoor' && m.completed).length,
    water: fluidTotal(key), waterTarget: S.profile.waterTargetMl, movement: movementOn(key), movementTarget: movementTarget(),
    reflection: !!S.reflections[key], bedtimeKept: !!(sl && bedPlanned != null && sl.bed <= bedPlanned + 30),
  };
}
export const lastDays = (n, includeToday = false) => [...Array(n)].map((_, i) => X.dayKey(X.addDays(today(), -(n - i) + (includeToday ? 1 : 0))));
export function adherence7() {
  const days = lastDays(7).filter((k) => S.days[k]);
  if (!days.length) return 0;
  return days.reduce((s, k) => s + X.adherence(dayStats(k)), 0) / days.length;
}
export function motivationText() {
  const prev = lastDays(7).filter((k) => k >= S.profile.programStart).map(dayStats);
  const fresh = Object.entries(S.milestones).find(([, k]) => k === todayKey());
  return X.motivation(dayStats(todayKey()), prev, fresh ? X.MILESTONES[fresh[0]][0].toLowerCase() : null);
}

// ---------- Weetjes ----------
export function factOfToday() {
  const f = X.factOfTheDay(todayKey(), S.profile.phase, S.factsShown);
  if (f && !S.factsShown[f.id]) { S.factsShown[f.id] = todayKey(); save(); }
  return f;
}
export function toggleFavorite(id) {
  S.favorites = S.favorites.includes(id) ? S.favorites.filter((x) => x !== id) : [...S.favorites, id]; save();
}

// ---------- Mijlpalen en fases ----------
export function evaluateMilestones() {
  if (!S.profile) return;
  const keys = Object.keys(S.days).concat(S.water.map((w) => w.dayKey)).filter((k, i, a) => a.indexOf(k) === i && k <= todayKey());
  const active = keys.filter((k) => X.isActive(dayStats(k)));
  const weekly = X.weeklyAverages(S.weights);
  const got = X.achievedMilestones({
    today: todayKey(), activeDays: active, programDays: programDays(), reflections: Object.keys(S.reflections).length,
    movementSessions: S.movement.filter((m) => m.source).length,
    waterDays: [...new Set(S.water.map((w) => w.dayKey))].filter((k) => fluidTotal(k) >= S.profile.waterTargetMl).length,
    startWeight: +S.profile.startWeightKg, latestAvg: weekly.length >= 2 ? weekly[weekly.length - 1].avg : null,
  });
  for (const k of got) if (!S.milestones[k]) S.milestones[k] = todayKey();
}
export const daysInPhase = () => X.daysBetween(X.fromKey(S.profile.phaseStart), today());
export const phaseAdvanceSuggested = () => X.readyForNextPhase(S.profile.phase, daysInPhase(), adherence7());
export function setPhase(n) { S.profile.phase = n; S.profile.phaseStart = todayKey(); rebuildDays(); save(); }

// ---------- Herinneringen (alleen terwijl de app open staat) ----------
export function dueReminders(now = today()) {
  const key = X.dayKey(now); const m = X.nowMinutes(now);
  const p = S.profile; if (!p?.reminders) return [];
  const due = activities(key).filter((a) => a.reminder && (a.status === 'gepland' || a.status === 'uitgesteld') && a.minutes <= m && m - a.minutes <= 5 && !S.notified[a.id]);
  for (const a of due) S.notified[a.id] = true;
  if (due.length) save();
  return due;
}
export function icsForDays(n = 7) {
  const list = [];
  for (let i = 0; i < n; i++) {
    const key = X.dayKey(X.addDays(today(), i));
    if (!S.days[key]) buildDay(key);
    list.push(...activities(key).filter((a) => a.reminder && a.status !== 'afgerond'));
  }
  save();
  return X.toICS(list);
}

// ---------- Back-up ----------
export const exportJSON = () => JSON.stringify({ ...S, exportedAt: new Date().toISOString(), app: 'iedere dag beter' }, null, 2);
export function importJSON(text) {
  let data;
  try { data = JSON.parse(text); } catch { return 'Dit bestand is geen geldige back-up.'; }
  if (!data || data.version !== 1 || !data.profile) return 'Dit bestand is geen back-up van iedere dag beter.';
  delete data.exportedAt; delete data.app;
  S = { ...blank(), ...data };
  ensureDays(); save(); return null;
}
export function deleteAll() {
  S = blank();
  try { localStorage.removeItem(KEY); } catch { /* niets */ }
  listeners.forEach((f) => f());
}

// ---------- Trek in de avond ----------
/** result: 'over' (trek ging voorbij) of 'gegeten' (toch gegeten — geen oordeel, alleen om patronen te zien). */
export function logCraving(result) { S.cravings ||= {}; (S.cravings[todayKey()] ||= []).push({ at: X.nowMinutes(new Date()), result }); save(); }
export function cravingStats(days = 7) {
  const out = { over: 0, gegeten: 0 }; const t = today();
  for (let i = 0; i < days; i++) for (const c of S.cravings?.[X.dayKey(X.addDays(t, -i))] || []) out[c.result] = (out[c.result] || 0) + 1;
  return out;
}
