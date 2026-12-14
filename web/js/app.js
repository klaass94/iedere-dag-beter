// Schermen en interactie van "iedere dag beter".
import * as X from './logic.js';
import * as St from './store.js';
import { FACTS, INGREDIENTS } from './data.js';

const $ = (s, r = document) => r.querySelector(s);
const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
const S = () => St.S;
const P = () => St.S.profile;

// ---------- Iconen ----------
const I = {
  sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
  fork: '<path d="M7 2v8a2 2 0 0 0 4 0V2M9 10v12M17 2c-2 2-2 6-2 9h4V2zM17 11v11"/>',
  chart: '<path d="M3 21h18M6 17V11M11 17V6M16 17v-4M21 17V8"/>',
  leaf: '<path d="M5 19c0-9 6-14 15-14 0 9-5 15-14 15"/><path d="M5 19 13 11"/>',
  more: '<circle cx="5" cy="12" r="1.6"/><circle cx="12" cy="12" r="1.6"/><circle cx="19" cy="12" r="1.6"/>',
  check: '<path d="m5 12 5 5 9-10"/>',
  x: '<path d="M6 6l12 12M18 6 6 18"/>',
  star: '<path d="m12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"/>',
};
const icon = (n, cls = '') => `<svg class="${cls}" viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${I[n]}</svg>`;
const CAT_EMOJI = { ontbijt: '🥣', lunch: '🥪', avondeten: '🍲', tussendoor: '🍎', water: '💧', bewegen: '🚶', wegen: '⚖️', reflectie: '✍️', ontspannen: '🌙', slapen: '😴', opstaan: '🌅', weekvoorbereiding: '🛒' };
const SLOT_EMOJI = { ontbijt: '🥣', lunch: '🥪', avondeten: '🍲', tussendoor: '🍎' };
const CAT_COLOR = { ontbijt: 'var(--orange)', lunch: 'var(--orange)', avondeten: 'var(--orange)', tussendoor: 'var(--orange)', water: 'var(--blue)', bewegen: 'var(--green)', wegen: 'var(--muted)', reflectie: 'var(--muted)', ontspannen: 'var(--muted)', slapen: 'var(--muted)', opstaan: 'var(--green)', weekvoorbereiding: 'var(--green)' };

// ---------- UI-toestand ----------
const TABS = [['vandaag', 'Vandaag', 'sun'], ['menu', 'Mijn menu', 'fork'], ['voortgang', 'Voortgang', 'chart'], ['gewoontes', 'Gewoontes', 'leaf'], ['meer', 'Meer', 'more']];
const ui = {
  tab: TABS.some((t) => t[0] === location.hash.slice(1)) ? location.hash.slice(1) : 'vandaag',
  menuTab: 'vandaag', week: 0, sheet: null, confirm: null, q: '', slot: 'alle', factView: 'gezien', factCat: 'alle',
  ob: { step: 0, d: null, err: [] }, err: '',
};
const defaults = () => ({
  name: '', birthDate: '1985-01-01', sex: 'vrouw', heightCm: '', startWeightKg: '', targetWeightKg: '', targetDate: '',
  workType: 'zittend', workdays: [1, 2, 3, 4, 5], workStart: 510, workEnd: 1020, lunchStart: 750, lunchDuration: 30,
  wake: 420, bed: 1380, freeWake: 480, freeBed: 1410, activityLevel: 'licht', movementGoal: 30, limitation: false,
  allergens: [], diets: [], dislikedIngredients: [], dislikedRecipes: [], maxCookMinutes: 30, persons: 1, baseOntbijt: '', baseLunch: '', simpleKitchen: false,
  pregnant: false, eatingDisorder: false, condition: false, medication: false, fluidRestriction: false,
  weighWeekday: 1, prepWeekday: 7, reflectionEnabled: true, theme: 'systeem',
});

function toast(msg) {
  const t = $('#toast'); t.textContent = msg; t.hidden = false;
  clearTimeout(toast.h); toast.h = setTimeout(() => { t.hidden = true; }, 2600);
}

// ---------- Formulierhulpen ----------
const WD = [[1, 'ma'], [2, 'di'], [3, 'wo'], [4, 'do'], [5, 'vr'], [6, 'za'], [7, 'zo']];
const WD_LONG = { 1: 'maandag', 2: 'dinsdag', 3: 'woensdag', 4: 'donderdag', 5: 'vrijdag', 6: 'zaterdag', 7: 'zondag' };
const timeIn = (name, v) => `<input type="time" id="f-${name}" name="${name}" data-t="time" value="${X.fmt.time(v ?? 0)}" required>`;
// Tekstveld met cijfertoetsenbord: accepteert zowel komma als punt (iPhone met Nederlandse instellingen geeft een komma).
const numIn = (name, v, attrs = '') => `<input type="text" inputmode="decimal" autocomplete="off" id="f-${name}" name="${name}" data-t="num" value="${esc(v == null ? '' : String(v).replace('.', ','))}" ${attrs.replace(/\b(min|max|step)="[^"]*"/g, '')}>`;
const field = (name, label, input, hint = '') => `<div><label for="f-${name}">${label}${hint ? ` <small>${hint}</small>` : ''}</label>${input}</div>`;
const select = (name, options, v, t = '') => `<select id="f-${name}" name="${name}" ${t ? `data-t="${t}"` : ''}>${options.map(([k, l]) => `<option value="${esc(k)}" ${String(k) === String(v) ? 'selected' : ''}>${esc(l)}</option>`).join('')}</select>`;
const chips = (name, options, values, type = 'checkbox', t = 'list') => `<div class="chips" role="group">${options.map(([k, l]) => `<label class="chip"><input type="${type}" name="${name}" value="${esc(k)}" data-t="${t}" ${(type === 'radio' ? String(values) === String(k) : values.map(String).includes(String(k))) ? 'checked' : ''}>${esc(l)}</label>`).join('')}</div>`;
const toggle = (name, label, v) => `<label class="check"><input type="checkbox" name="${name}" data-t="bool" ${v ? 'checked' : ''}><span>${label}</span></label>`;

function readFields(root) {
  const out = {};
  for (const el of root.querySelectorAll('[name]')) {
    const t = el.dataset.t; const n = el.name;
    if (t === 'list') { out[n] ||= []; if (el.checked) out[n].push(/^\d+$/.test(el.value) ? +el.value : el.value); } else if (t === 'bool') out[n] = el.checked;
    else if (el.type === 'radio') { if (el.checked) out[n] = el.value; } else if (t === 'time') out[n] = el.value ? X.parseTime(el.value) : null;
    else if (t === 'num') { const s = String(el.value).trim().replace(',', '.'); out[n] = s === '' ? null : /^-?\d+(\.\d+)?$/.test(s) ? Number(s) : NaN; }
    else if (t === 'int') out[n] = +el.value;
    else out[n] = el.value;
  }
  return out;
}

// ---------- Profielsecties (intake én instellingen) ----------
const sections = {
  personal: (d) => `
    ${field('name', 'Hoe mag de app je noemen?', `<input id="f-name" name="name" autocomplete="given-name" value="${esc(d.name)}" maxlength="40">`)}
    ${field('birthDate', 'Geboortedatum', `<input type="date" id="f-birthDate" name="birthDate" value="${esc(d.birthDate)}">`)}
    <label>Geslacht <small>(voor de berekening van je energiebehoefte)</small></label>${chips('sex', Object.entries(X.L.sex), d.sex, 'radio', '')}
    <div class="grid2">${field('heightCm', 'Lengte (cm)', numIn('heightCm', d.heightCm, 'min="120" max="230"'))}${field('startWeightKg', 'Huidig gewicht (kg)', numIn('startWeightKg', d.startWeightKg, 'step="0.1" min="35" max="300"'))}</div>`,
  rhythm: (d) => `
    ${field('workType', 'Werk', select('workType', Object.entries(X.L.work), d.workType))}
    <label>Werkdagen</label>${chips('workdays', WD, d.workdays)}
    <div class="grid2">${field('workStart', 'Werk begint', timeIn('workStart', d.workStart))}${field('workEnd', 'Werk eindigt', timeIn('workEnd', d.workEnd))}
    ${field('lunchStart', 'Lunchpauze', timeIn('lunchStart', d.lunchStart))}${field('lunchDuration', 'Lunchpauze (min)', numIn('lunchDuration', d.lunchDuration, 'min="0" max="120"'))}</div>
    <h3 style="margin-top:18px">Werkdagen</h3><div class="grid2">${field('wake', 'Opstaan', timeIn('wake', d.wake))}${field('bed', 'Naar bed', timeIn('bed', d.bed))}</div>
    <h3 style="margin-top:18px">Vrije dagen</h3><div class="grid2">${field('freeWake', 'Opstaan', timeIn('freeWake', d.freeWake))}${field('freeBed', 'Naar bed', timeIn('freeBed', d.freeBed))}</div>`,
  activity: (d) => `
    <label>Hoe actief ben je nu?</label>
    <div class="chips" role="group">${Object.entries(X.L.activity).map(([k, l]) => `<label class="chip" style="width:100%;border-radius:14px"><input type="radio" name="activityLevel" value="${k}" ${d.activityLevel === k ? 'checked' : ''}><span><b>${l}</b><br><small>${X.L.activityInfo[k]}</small></span></label>`).join('')}</div>
    ${field('movementGoal', 'Beweegdoel op termijn (minuten per dag)', numIn('movementGoal', d.movementGoal, 'min="10" max="120"'), 'de app bouwt hier rustig naartoe')}
    <div style="margin-top:14px">${toggle('limitation', 'Ik heb een blessure of beperking waardoor ik voorzichtig moet bewegen', d.limitation)}</div>`,
  food: (d) => `
    <label>Allergieën en intoleranties</label>${chips('allergens', Object.entries(X.L.allergen), d.allergens)}
    <label>Eetwijze</label>${chips('diets', Object.entries(X.L.diet), d.diets)}
    <div class="card soft" style="margin-top:12px">${toggle('simpleKitchen', '<b>Gewoon en vertrouwd</b><br><small>Alleen recepten met alledaagse ingrediënten: aardappels, groente, vlees of vis, brood met kaas of ei. Geen roggebrood, quinoa, chiazaad, tofu, hummus, wraps en dergelijke.</small>', d.simpleKitchen)}</div>
    <div class="grid2">${field('baseOntbijt', 'Mijn ontbijt is altijd met', select('baseOntbijt', [['', 'Wisselend'], ...Object.entries(X.BASES.ontbijt).map(([k, [l]]) => [k, l])], d.baseOntbijt || ''))}
    ${field('baseLunch', 'Mijn lunch is altijd met', select('baseLunch', [['', 'Wisselend'], ...Object.entries(X.BASES.lunch).map(([k, [l]]) => [k, l])], d.baseLunch || ''))}</div>
    <details style="margin-top:10px"><summary>Producten die ik niet lust (${d.dislikedIngredients.length})</summary>
      ${chips('dislikedIngredients', INGREDIENTS.filter((i) => !i.staple).sort((a, b) => a.name.localeCompare(b.name, 'nl')).map((i) => [i.id, i.name]), d.dislikedIngredients)}</details>
    <div class="grid2">${field('maxCookMinutes', 'Max. kooktijd doordeweeks', select('maxCookMinutes', [[15, '15 min'], [20, '20 min'], [30, '30 min'], [45, '45 min'], [60, '60 min']], d.maxCookMinutes, 'int'))}
    ${field('persons', 'Boodschappen voor', select('persons', [1, 2, 3, 4, 5, 6].map((n) => [n, n === 1 ? '1 persoon' : `${n} personen`]), d.persons, 'int'))}</div>`,
  health: (d) => `
    <p class="muted">Deze vragen zorgen dat de app geen advies geeft dat voor jou niet veilig is. Je antwoorden blijven op dit apparaat.</p>
    <div class="card soft">${toggle('pregnant', 'Ik ben zwanger of geef borstvoeding', d.pregnant)}</div>
    <div class="card soft">${toggle('eatingDisorder', 'Ik heb (gehad) te maken met een eetstoornis of eetprobleem', d.eatingDisorder)}</div>
    <div class="card soft">${toggle('condition', 'Ik heb een aandoening die mijn voeding beïnvloedt (bijv. diabetes, nier- of hartziekte)', d.condition)}</div>
    <div class="card soft">${toggle('medication', 'Ik gebruik medicatie die invloed heeft op gewicht of bloedsuiker', d.medication)}</div>
    <div class="card soft">${toggle('fluidRestriction', 'Ik heb van mijn arts een vochtbeperking gekregen', d.fluidRestriction)}</div>`,
  goal: (d) => `
    <div class="grid2">${field('targetWeightKg', 'Streefgewicht (kg)', numIn('targetWeightKg', d.targetWeightKg, 'step="0.1" min="35" max="300"'))}
    ${field('targetDate', 'Streefdatum', `<input type="date" id="f-targetDate" name="targetDate" value="${esc(d.targetDate || '')}">`, 'optioneel')}</div>
    <div class="grid2">${field('weighWeekday', 'Weegdag', select('weighWeekday', Object.entries(WD_LONG), d.weighWeekday, 'int'))}
    ${field('prepWeekday', 'Voorbereidingsdag', select('prepWeekday', Object.entries(WD_LONG), d.prepWeekday, 'int'))}</div>
    <p class="muted" style="margin-top:10px">Eén keer per week wegen, op dezelfde dag en op dezelfde manier, geeft het eerlijkste beeld.</p>`,
};

// ---------- Intake ----------
const OB = [
  ['Welkom', null], ['Over jou', 'personal'], ['Je dagritme', 'rhythm'], ['Beweging', 'activity'],
  ['Eten', 'food'], ['Gezondheid', 'health'], ['Je doel', 'goal'], ['Jouw voorstel', null],
];
function onboarding() {
  const o = ui.ob; o.d ||= defaults();
  const [title, sec] = OB[o.step];
  const ind = `<div class="steps-ind" aria-label="Stap ${o.step + 1} van ${OB.length}">${OB.map((_, i) => `<i class="${i <= o.step ? 'on' : ''}"></i>`).join('')}</div>`;
  if (o.step === 0) {
    return `<section class="hero"><h1>Iedere dag beter</h1><p>Rustig en haalbaar werken aan gezonder eten, drinken, bewegen en slapen. Met een dagplanning, een weekmenu en een boodschappenlijst.</p></section>
    <div class="card"><h3>Zo werkt het</h3><p>Je beantwoordt een paar vragen (ongeveer 3 minuten). Daarna krijg je een voorstel dat je kunt accepteren of aanpassen.</p>
    <p><b>Privacy:</b> alles blijft in deze browser op dit apparaat. Geen account, geen cloud, geen tracking.</p>
    <p class="muted">Deze app geeft algemene leefstijlbegeleiding en vervangt geen advies van een arts of diëtist.</p></div>
    ${St.storageOK ? '' : '<div class="card warn">Deze browser staat opslaan niet toe (bijvoorbeeld in privémodus). Je gegevens worden dan niet bewaard.</div>'}
    <button class="primary wide" data-a="ob-next">Beginnen</button>
    <p class="muted" style="margin-top:14px">Heb je een back-up? <button class="ghost" data-a="sheet" data-s="import">Back-up terugzetten</button></p>`;
  }
  if (o.step === OB.length - 1) return ind + proposal();
  return `${ind}<h1>${title}</h1><form id="ob-form" data-f="ob">${sections[sec](o.d)}
    ${o.err.length ? `<div class="card warn">${o.err.map((e) => `<p class="err">${esc(e)}</p>`).join('')}</div>` : ''}
    <div class="row" style="margin-top:20px"><button type="button" data-a="ob-back">Terug</button><button class="primary grow" type="submit">Volgende</button></div></form>`;
}
function obValidate(step, d) {
  const e = [];
  const a = d.birthDate ? X.age(d.birthDate) : NaN;
  if (step === 1) {
    e.push(...X.validate({ age: a, heightCm: d.heightCm, weightKg: d.startWeightKg, targetWeightKg: d.startWeightKg }));
    if (!d.name.trim()) e.push('Vul een naam in.');
  }
  if (step === 2) {
    if (d.workType !== 'geen' && !d.workdays.length) e.push('Kies minstens één werkdag, of kies "Ik werk niet".');
    if (d.workType !== 'geen' && d.workEnd <= d.workStart) e.push('Je werk moet eindigen na het begin.');
    if ([d.wake, d.bed, d.freeWake, d.freeBed].some((v) => v == null)) e.push('Vul je opstaan- en bedtijden in.');
    if (!(d.lunchDuration >= 0 && d.lunchDuration <= 120)) e.push('Vul een lunchpauze tussen 0 en 120 minuten in.');
  }
  if (step === 3 && !(d.movementGoal >= 10 && d.movementGoal <= 120)) e.push('Kies een beweegdoel tussen 10 en 120 minuten.');
  if (step === 6) {
    if (!(d.targetWeightKg >= 35 && d.targetWeightKg <= 300)) e.push('Vul een streefgewicht tussen 35 en 300 kg in.');
    if (d.targetDate && d.targetDate <= X.dayKey(new Date())) e.push('Kies een streefdatum in de toekomst, of laat het veld leeg.');
  }
  return e;
}
function proposal() {
  const d = ui.ob.d;
  const p = X.makePlan(X.planInput(d, d.startWeightKg));
  ui.ob.plan = p;
  const mode = { gradualLoss: 'Rustig afvallen', maintenance: 'Gezond eten op onderhoudsniveau', referral: 'Eerst overleggen met je huisarts of diëtist' }[p.mode];
  return `<h1>Jouw voorstel</h1>
  <div class="card"><span class="pill ok">${mode}</span>
    <div class="grid2" style="margin-top:12px"><div><small>Dagrichtlijn</small><div class="big">${p.calorieTarget}</div><small>kcal per dag</small></div>
    <div><small>Drinken</small><div class="big">${X.fmt.num(p.water / 1000, 2)}</div><small>liter per dag</small></div>
    <div><small>Eiwit</small><div class="big">${p.protein} g</div></div>
    <div><small>Bewegen om te starten</small><div class="big">${X.dailyMovement(d.activityLevel, d.movementGoal, 1, 0)} min</div></div></div>
    ${p.mode === 'gradualLoss' ? `<p style="margin-top:12px">Verwacht tempo: ongeveer <b>${X.fmt.num(p.perWeek, 2)} kg per week</b>. Streefgewicht haalbaar rond <b>${X.fmt.date(X.fromKey(p.realisticDate))}</b>.</p>` : ''}
  </div>
  ${p.referral.length ? `<div class="card warn"><h3>Advies: overleg eerst</h3><ul>${p.referral.map((r) => `<li>${esc(r)}</li>`).join('')}</ul></div>` : ''}
  ${p.warning ? `<div class="card warn">${esc(p.warning)}</div>` : ''}
  ${p.messages.map((m) => `<div class="card soft">${esc(m)}</div>`).join('')}
  <details class="card"><summary>Hoe is dit berekend?</summary><ol class="steps">${p.steps.map((s) => `<li>${esc(s)}</li>`).join('')}</ol>
  <p class="muted">Voedingswaarden van recepten zijn schattingen op basis van gemiddelde productwaarden.</p></details>
  <form data-f="ob-accept" class="card"><h3>Aanpassen?</h3>
    <div class="grid2">${field('calorieTarget', 'Dagrichtlijn (kcal)', numIn('calorieTarget', p.calorieTarget, `min="${p.mode === 'gradualLoss' ? p.floor : 1200}" max="4000" step="10"`), p.mode === 'gradualLoss' ? `min. ${p.floor}` : '')}
    ${field('waterTargetMl', 'Drinkdoel (ml)', numIn('waterTargetMl', p.water, 'min="1000" max="3500" step="50"'))}</div>
    ${ui.ob.err.length ? ui.ob.err.map((e) => `<p class="err">${esc(e)}</p>`).join('') : ''}
    <div class="row" style="margin-top:16px"><button type="button" data-a="ob-back">Gegevens wijzigen</button><button class="primary grow" type="submit">Voorstel accepteren</button></div></form>`;
}

// ---------- Vandaag ----------
function greeting() {
  const h = new Date().getHours();
  return h < 12 ? `Goedemorgen ${P().name} ☀️` : h < 18 ? `Goedemiddag ${P().name}` : `Goedenavond ${P().name}`;
}
function dayArc(key) {
  const acts = St.activities(key); if (!acts.length) return '';
  const wake = acts[0].minutes; const bed = St.S.days[key].bed;
  const now = X.nowMinutes(new Date()); const f = (m) => Math.min(1, Math.max(0, (m - wake) / (bed - wake)));
  const cx = 160; const cy = 128; const r = 116;
  const pt = (fr) => [cx - r * Math.cos(Math.PI * fr), cy - r * Math.sin(Math.PI * fr)];
  const [nx, ny] = pt(f(now));
  const arc = (fr) => { const [x, y] = pt(fr); return `M${cx - r} ${cy} A${r} ${r} 0 0 1 ${x.toFixed(1)} ${y.toFixed(1)}`; };
  return `<svg class="arc" viewBox="0 0 320 146" role="img" aria-label="Je dag van ${X.fmt.time(wake)} tot ${X.fmt.time(bed)}">
    <path d="${arc(1)}" stroke="currentColor" stroke-opacity=".25" stroke-width="10" fill="none" stroke-linecap="round"/>
    ${f(now) > 0 ? `<path d="${arc(f(now))}" stroke="currentColor" stroke-opacity=".7" stroke-width="10" fill="none" stroke-linecap="round"/>` : ''}
    ${acts.map((a) => { const [x, y] = pt(f(a.minutes)); return `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="3.2" fill="currentColor" fill-opacity="${a.status === 'afgerond' ? 1 : 0.35}"/>`; }).join('')}
    <circle cx="${nx.toFixed(1)}" cy="${ny.toFixed(1)}" r="13" fill="#ffd36b"/><circle cx="${nx.toFixed(1)}" cy="${ny.toFixed(1)}" r="19" fill="#ffd36b" fill-opacity=".3"/>
    <text x="${cx - r}" y="144" fill="currentColor" font-size="13" text-anchor="middle">${X.fmt.time(wake)}</text>
    <text x="${cx + r}" y="144" fill="currentColor" font-size="13" text-anchor="middle">${X.fmt.time(bed)}</text>
    <text x="${cx}" y="112" fill="currentColor" font-size="30" font-weight="700" text-anchor="middle">${X.fmt.time(now)}</text>
  </svg>`;
}
function today() {
  const key = St.todayKey(); const stats = St.dayStats(key);
  const { current, next } = St.nowAndNext();
  const focus = current || next;
  const fact = St.factOfToday();
  const nextWeek = X.weekKey(X.addDays(new Date(), 7));
  const banners = [];
  const ms = Object.entries(S().milestones).filter(([, k]) => k === key);
  ms.forEach(([k]) => banners.push(`<div class="card soft"><b>${icon('star')} ${esc(X.MILESTONES[k][0])}</b><p>${esc(X.MILESTONES[k][1])}</p></div>`));
  if (X.daysBetween(X.fromKey(P().programStart || key), new Date()) < 14) banners.push(`<button class="card guide-btn" data-a="sheet" data-s="gids"><span class="mi-icon" aria-hidden="true">📋</span><span class="grow"><b>Spelregels en startplan</b><br><small>Alles op één plek: hoe je begint, wat je doet en tips.</small></span><span class="chev" aria-hidden="true">›</span></button>`);
  const bad = St.conflictingMeals().length;
  if (bad) banners.push(`<div class="card warn"><b>${bad === 1 ? '1 geplande maaltijd past' : `${bad} geplande maaltijden passen`} niet meer bij je voorkeuren</b><p>Bijvoorbeeld door een gewijzigde instelling of een nieuwe versie van de app.</p><button class="small primary" data-a="fix-conflicts">Nu vervangen</button></div>`);
  if (St.phaseAdvanceSuggested()) banners.push(`<div class="card soft"><b>Klaar voor de volgende fase?</b><p>Je volgt je planning goed. Je kunt door naar fase ${P().phase + 1}: ${esc(X.phase(P().phase + 1).name)}. Alleen als jij dat wilt.</p><button class="small" data-a="tab" data-v="gewoontes">Bekijken</button></div>`);
  if (S().menus[nextWeek] && !S().menus[nextWeek].approved) banners.push(`<div class="card soft"><b>Weekmenu voor volgende week staat klaar</b><p>Bekijk het concept en keur het goed; dan maakt de app je boodschappenlijst.</p><button class="small" data-a="goto-week" data-v="1">Bekijken</button></div>`);
  const acts = St.activities(key); const nowM = X.nowMinutes(new Date());
  return `<section class="hero"><p style="margin:0">${esc(X.fmt.dayTitle(new Date()))}</p><h1>${esc(greeting())}</h1><p>${esc(St.motivationText())}</p>${dayArc(key)}</section>
  ${banners.join('')}
  <div class="card"><h3>Wat moet ik nu doen?</h3>${focus ? `
    <p style="font-size:19px;font-weight:600;margin:4px 0">${esc(focus.title)}</p>
    <p class="muted">${current ? 'Nu' : `Straks om ${X.fmt.time(focus.minutes)}`} · ${esc(focus.detail)}</p>
    <button class="primary wide" data-a="done" data-id="${esc(focus.id)}">${icon('check')} Afgerond</button>
    <div class="later-row"><button data-a="later" data-id="${esc(focus.id)}" data-v="15">Over 15 min</button><button data-a="later" data-id="${esc(focus.id)}" data-v="30">Over 30 min</button><button class="ghost" data-a="sheet" data-s="activity" data-id="${esc(focus.id)}">Meer</button></div>`
    : '<p>Alles voor vandaag staat erop. Rustig aan doen en op tijd naar bed.</p>'}</div>
  ${eatToday(acts)}
  ${cravingCard(acts, nowM)}
  <div class="card"><div class="row">
    ${ring(stats.completed, stats.planned)}
    <div class="grow"><b>${stats.completed} van ${stats.planned} onderdelen</b>
      <p class="muted" style="margin:2px 0 8px">Drinken ${X.fmt.liters(stats.water)} van ${X.fmt.liters(stats.waterTarget)} · Bewegen ${stats.movement} van ${stats.movementTarget} min</p>
      <div class="bar" style="--c:var(--blue)"><i style="width:${Math.min(100, (stats.water / stats.waterTarget) * 100)}%"></i></div>
      <div class="bar" style="margin-top:6px"><i style="width:${Math.min(100, (stats.movement / Math.max(1, stats.movementTarget)) * 100)}%"></i></div></div></div>
    <div class="row between" style="margin-top:14px"><b>Gedronken?</b><button class="ghost small" data-a="sheet" data-s="water">Overzicht</button></div>
    <div class="drinks"><button data-a="water" data-v="150"><span aria-hidden="true">💧</span>+150 ml</button><button data-a="water" data-v="250"><span aria-hidden="true">💧💧</span>+250 ml</button><button data-a="water" data-v="500"><span aria-hidden="true">💧💧💧</span>+500 ml</button><button data-a="sheet" data-s="water"><span aria-hidden="true">✏️</span>Anders</button></div></div>
  ${fact ? factCard(fact, 'Weetje van vandaag') : ''}
  ${dayList(acts, nowM)}`;
}
function dayList(acts, nowM) {
  const done = acts.filter((a) => a.status === 'afgerond' || a.status === 'overgeslagen');
  const shown = ui.showDone ? acts : acts.filter((a) => !done.includes(a));
  return `<div class="row between"><h2>Je dag</h2>${done.length ? `<button class="ghost small" data-a="show-done">${ui.showDone ? 'Verberg afgeronde' : `Toon afgeronde (${done.length})`}</button>` : ''}</div>
  <div class="card">${shown.length ? `<ul class="tl">${shown.map((a) => tlRow(a, nowM)).join('')}</ul>` : '<p>Alles van vandaag is afgerond. Knap gedaan!</p>'}</div>`;
}
function cravingCard(acts, nowM) {
  const dinner = acts.find((a) => a.cat === 'avondeten'); if (!dinner || nowM < dinner.minutes - 30) return '';
  return `<button class="card guide-btn craving-btn" data-a="sheet" data-s="trek"><span class="mi-icon" aria-hidden="true">🌙</span><span class="grow"><b>Ik heb trek</b><br><small>Zin om te snoepen of jezelf vol te eten? Tik hier, dan helpt de app je erdoorheen.</small></span><span class="chev" aria-hidden="true">›</span></button>`;
}
/** Alles wat je vandaag eet, met tijden en aantallen, in één blok. */
function eatToday(acts) {
  const rows = acts.filter((a) => a.mealId).map((a) => ({ a, m: St.findMeal(a.mealId) })).filter((x) => x.m && X.REC[x.m.recipeId]);
  if (!rows.length) return '';
  const kcal = rows.reduce((s, { m }) => s + X.kcal(X.REC[m.recipeId]) * m.portion, 0);
  return `<div class="card eat"><div class="row between"><h3>Vandaag eet je</h3><small>≈ ${Math.round(kcal)} kcal</small></div>
  <ul class="eat-list">${rows.map(({ a, m }) => { const r = X.REC[m.recipeId]; return `<li class="${m.completed ? 'done' : ''}">
    <span class="eat-t">${X.fmt.time(a.minutes)}</span><span class="eat-e" aria-hidden="true">${SLOT_EMOJI[m.slot] || ''}</span>
    <button class="eat-b" data-a="sheet" data-s="recipe" data-id="${esc(r.id)}" data-meal="${esc(m.id)}"><b>${esc(r.name)}</b>
    <span>${r.items.map((i) => esc(X.shortQuantity(i.ing, i.g * m.portion))).join(' · ')}</span></button>
    <button class="tick eat-tick" data-a="meal-done" data-id="${esc(m.id)}" data-v="${m.completed ? 0 : 1}" aria-label="${m.completed ? 'Markeer als niet gegeten' : 'Markeer als gegeten'}: ${esc(r.name)}">${m.completed ? icon('check') : ''}</button></li>`; }).join('')}</ul></div>`;
}
function ring(done, total) {
  const f = total ? done / total : 0; const c = 2 * Math.PI * 34;
  return `<svg class="ring" viewBox="0 0 84 84" role="img" aria-label="${Math.round(f * 100)} procent afgerond"><circle cx="42" cy="42" r="34" fill="none" stroke="var(--soft)" stroke-width="10"/>
  ${f > 0 ? `<circle cx="42" cy="42" r="34" fill="none" stroke="var(--green)" stroke-width="10" stroke-linecap="round" stroke-dasharray="${(f * c).toFixed(1)} ${c.toFixed(1)}" transform="rotate(-90 42 42)"/>` : ''}
  <text x="42" y="48" text-anchor="middle" font-size="18" font-weight="700" fill="currentColor">${Math.round(f * 100)}%</text></svg>`;
}
function tlRow(a, nowM) {
  const cls = a.status === 'afgerond' ? 'done' : a.status === 'overgeslagen' ? 'skip' : '';
  const past = a.minutes < nowM && a.dayKey === St.todayKey() ? ' past' : '';
  return `<li class="${cls}${past}"><span class="t">${X.fmt.time(a.minutes)}</span>
    <button class="tick" data-a="toggle" data-id="${esc(a.id)}" aria-label="${a.status === 'afgerond' ? 'Markeer als niet gedaan' : 'Markeer als afgerond'}: ${esc(a.title)}">${a.status === 'afgerond' ? icon('check') : ''}</button>
    <button class="what" data-a="sheet" data-s="activity" data-id="${esc(a.id)}"><span class="row" style="gap:8px;flex-wrap:nowrap"><i class="cat" style="--c:${CAT_COLOR[a.cat]}" aria-hidden="true">${CAT_EMOJI[a.cat] || '•'}</i><span>${esc(a.title)}${a.status === 'uitgesteld' ? ' <span class="pill later">Uitgesteld</span>' : a.status === 'overgeslagen' ? ' <span class="pill">Overgeslagen</span>' : ''}</span></span></button></li>`;
}
function factCard(f, title) {
  const fav = S().favorites.includes(f.id);
  return `<div class="card"><small>${esc(title)} · ${esc(X.L.factCat[f.category])}</small><h3 style="margin-top:4px">${esc(f.title)}</h3><p>${esc(f.text)}</p>
  <p><b>Tip:</b> ${esc(f.tip)}</p><div class="row between"><small>Bron: <a href="${esc(f.url)}" target="_blank" rel="noopener">${esc(f.source)}</a>${f.verifiedOn ? '' : ' · bronpagina nog niet handmatig gecontroleerd'}</small>
  <button class="ghost small" data-a="fav" data-id="${esc(f.id)}" aria-pressed="${fav}">${fav ? 'Favoriet ★' : 'Bewaar ☆'}</button></div></div>`;
}

// ---------- Mijn menu ----------
const MENU_TABS = [['vandaag', 'Vandaag'], ['week', 'Weekmenu'], ['boodschappen', 'Boodschappen'], ['voorraad', 'Voorraad'], ['recepten', 'Recepten']];
const seg = (act, list, cur) => `<div class="seg" role="group">${list.map(([k, l]) => `<button data-a="${act}" data-v="${k}" aria-pressed="${k === cur}">${l}</button>`).join('')}</div>`;
const qty = (ing, g) => { const mt = X.measureText(ing.id, g); const base = X.gramsText(ing, g); return mt ? `<span class="qty"><b>${esc(mt)}</b><small>${base}</small></span>` : `<span class="qty"><b>${base}</b></span>`; };
const portionText = (p) => (p === 1 ? '1 portie' : `${X.fmt.num(p, 2)} porties`);
function menuView() {
  const body = { vandaag: menuToday, week: menuWeek, boodschappen: shopping, voorraad: pantry, recepten: recipes }[ui.menuTab]();
  return `<h1>Mijn menu</h1>${seg('menutab', MENU_TABS, ui.menuTab)}${body}`;
}
function mealCard(m) {
  const r = X.REC[m.recipeId]; const k = Math.round(X.kcal(r) * m.portion);
  return `<div class="card meal"><div><span class="slot"><span aria-hidden="true">${SLOT_EMOJI[m.slot] || ''}</span> ${X.L.slot[m.slot]}</span><h3>${esc(r.name)}</h3><small>${portionText(m.portion)} · ≈ ${k} kcal · ${r.minutes} min</small>
  <ul class="ingr" aria-label="Wat je eet">${r.items.map((i) => `<li>${esc(X.shortQuantity(i.ing, i.g * m.portion))}</li>`).join('')}</ul></div>
  ${m.completed ? '<span class="pill ok">Gegeten</span>' : ''}
  <div class="acts">${m.completed ? '' : `<button class="small primary" data-a="meal-done" data-id="${esc(m.id)}" data-v="1">${icon('check')} Gegeten</button>`}<button class="small" data-a="sheet" data-s="recipe" data-id="${esc(r.id)}" data-meal="${esc(m.id)}">Recept</button>
  ${m.completed ? `<button class="small" data-a="meal-done" data-id="${esc(m.id)}" data-v="0">Ongedaan maken</button>` : `<button class="small" data-a="replace" data-id="${esc(m.id)}">Iets anders</button>`}</div></div>`;
}
function menuToday() {
  const meals = St.mealsOn(St.todayKey());
  const n = X.dayNutrition(meals);
  return `<p class="muted" style="margin-top:12px">Vandaag ≈ ${Math.round(n.kcal)} kcal · ${Math.round(n.protein)} g eiwit · ${Math.round(n.fiber)} g vezels (schatting). Je dagrichtlijn is ${P().calorieTarget} kcal.</p>
  ${meals.map(mealCard).join('') || '<div class="card">Er is nog geen menu voor vandaag.</div>'}
  <button class="wide" data-a="menutab" data-v="week">Weekmenu bekijken</button>`;
}
function weekKeyFor(offset) { return X.weekKey(X.addDays(new Date(), 7 * offset)); }
function menuWeek() {
  const wk = weekKeyFor(ui.week); const m = S().menus[wk];
  const head = `<div style="margin-top:12px">${seg('week', [[0, 'Deze week'], [1, 'Volgende week']], String(ui.week))}</div>`;
  if (!m) return `${head}<div class="card"><p>Er is nog geen menu voor de week van ${X.fmt.date(X.fromKey(wk))}.</p><button class="primary" data-a="gen-week" data-v="${wk}">Concept maken</button></div>`;
  const days = [...Array(7)].map((_, i) => X.dayKey(X.addDays(X.fromKey(wk), i)));
  return `${head}
  <div class="card ${m.approved ? '' : 'warn'}"><div class="row between"><div><b>${m.approved ? 'Goedgekeurd' : 'Concept'}</b><br><small>Week van ${X.fmt.date(X.fromKey(wk))}</small></div>
  <div class="row">${m.approved ? '' : `<button class="primary small" data-a="approve" data-v="${wk}">Goedkeuren</button>`}<button class="small" data-a="regen" data-v="${wk}">Vernieuwen</button></div></div>
  ${m.approved ? '<small>Je goedgekeurde menu verandert niet vanzelf. Vervangen of vernieuwen gebeurt alleen als jij dat kiest.</small>' : ''}</div>
  ${m.warnings.map((w) => `<div class="card warn">${esc(w)}</div>`).join('')}
  ${days.map((key) => {
    const meals = St.mealsOn(key); const k = Math.round(X.dayNutrition(meals).kcal);
    return `<div class="card"><div class="row between"><h3>${esc(X.fmt.dayTitle(X.fromKey(key)))}</h3><small>≈ ${k} kcal</small></div>
    <ul class="list">${meals.map((x) => `<li><button class="what ghost" style="color:inherit;text-align:left;justify-content:flex-start;padding:0" data-a="sheet" data-s="recipe" data-id="${esc(x.recipeId)}" data-meal="${esc(x.id)}"><span><small>${X.L.slot[x.slot]}</small><br>${esc(X.REC[x.recipeId].name)}</span></button>${x.completed ? '<span class="pill ok">Gegeten</span>' : `<small>${portionText(x.portion)}</small>`}</li>`).join('')}</ul></div>`;
  }).join('')}`;
}
function shopping() {
  const wk = weekKeyFor(ui.week); const m = S().menus[wk];
  const head = `<div style="margin-top:12px">${seg('week', [[0, 'Deze week'], [1, 'Volgende week']], String(ui.week))}</div>`;
  if (!m || !m.approved) return `${head}<div class="card">Keur eerst het weekmenu goed; daarna maakt de app de boodschappenlijst. <button class="small" data-a="menutab" data-v="week">Naar weekmenu</button></div>`;
  const items = (S().shopping[wk] || []).filter((i) => !i.removed);
  const removed = (S().shopping[wk] || []).filter((i) => i.removed).length;
  const done = items.filter((i) => i.checked).length;
  return `${head}<div class="card"><div class="row between"><b>${done} van ${items.length} in je mandje</b><small>Voor ${P().persons} ${P().persons === 1 ? 'persoon' : 'personen'}</small></div>
  <div class="bar" style="margin:8px 0 12px"><i style="width:${items.length ? (done / items.length) * 100 : 0}%"></i></div>
  <div class="row"><button class="small" data-a="copy-list" data-v="${wk}">Kopiëren</button>${navigator.share ? `<button class="small" data-a="share-list" data-v="${wk}">Delen</button>` : ''}<button class="small" data-a="sheet" data-s="add-item" data-v="${wk}">Product toevoegen</button>${removed ? `<button class="small ghost" data-a="restore" data-v="${wk}">${removed} verwijderd terugzetten</button>` : ''}</div>
  <small>Gangbare producten die je bij Albert Heijn kunt vinden. Hoeveelheden zijn afgerond; prijzen staan er bewust niet bij.</small></div>
  ${X.SHOP_ORDER.map((c) => {
    const list = items.filter((i) => i.category === c); if (!list.length) return '';
    return `<h2>${X.L.shop[c]}</h2><div class="card"><ul class="list">${list.map((i) => `<li><label class="check ${i.checked ? 'on' : ''}"><input type="checkbox" data-a="tick-item" data-v="${wk}" data-id="${esc(i.id)}" ${i.checked ? 'checked' : ''}><span><span>${esc(i.name)}</span><br><small>${esc(i.amount || '')}${i.note ? ` · ${esc(i.note)}` : ''}</small></span></label>
    <button class="ghost small" data-a="rm-item" data-v="${wk}" data-id="${esc(i.id)}" aria-label="Verwijder ${esc(i.name)}">${icon('x')}</button></li>`).join('')}</ul></div>`;
  }).join('')}`;
}
function pantry() {
  const entries = Object.entries(S().pantry).filter(([id]) => X.ING[id]).sort((a, b) => X.ING[a[0]].name.localeCompare(X.ING[b[0]].name, 'nl'));
  return `<h2>Wat heb ik nog in huis?</h2><p class="muted">Wat hier staat, haalt de app van je boodschappenlijst af. Weet je de hoeveelheid niet, laat het veld dan leeg.</p>
  <form class="card" data-f="pantry-add"><div class="grid2">${field('ing', 'Product', select('ing', INGREDIENTS.slice().sort((a, b) => a.name.localeCompare(b.name, 'nl')).map((i) => [i.id, i.name]), ''))}
  ${field('grams', 'Hoeveelheid (g of ml)', numIn('grams', '', 'min="0" max="10000" placeholder="onbekend"'))}</div><button class="primary" style="margin-top:12px" type="submit">Toevoegen</button></form>
  <div class="card">${entries.length ? `<ul class="list">${entries.map(([id, g]) => `<li><span class="grow">${esc(X.ING[id].name)}<br><small>${g == null ? 'hoeveelheid onbekend' : `${g} ${X.unit(X.ING[id])}`}</small></span><button class="ghost small" data-a="rm-pantry" data-id="${esc(id)}" aria-label="Verwijder">${icon('x')}</button></li>`).join('')}</ul>` : '<p class="muted">Je voorraad is nog leeg.</p>'}</div>`;
}
function recipes() {
  return `<div class="card"><label for="q">Zoeken</label><input id="q" type="search" value="${esc(ui.q)}" placeholder="Bijv. linzen, zalm, havermout" data-in="q">
  <div style="margin-top:10px">${seg('slot', [['alle', 'Alle'], ...Object.entries(X.L.slot).map(([k, l]) => [k, l === 'Tussendoortje' ? 'Tussendoor' : l])], ui.slot)}</div></div><div id="recipe-list">${recipeList()}</div>`;
}
function recipeList() {
  const q = ui.q.trim().toLowerCase();
  const list = Object.values(X.REC).filter((r) => (ui.slot === 'alle' || r.slot === ui.slot) && (!q || r.name.toLowerCase().includes(q) || r.items.some((i) => X.ING[i.ing].name.toLowerCase().includes(q))));
  return `<p class="muted">${list.length} recepten</p><div class="card"><ul class="list">${list.map((r) => {
    const ok = X.isAllowed(r, St.prefs());
    return `<li><button class="what ghost" style="color:inherit;justify-content:flex-start;text-align:left;padding:0;flex:1" data-a="sheet" data-s="recipe" data-id="${r.id}"><span>${esc(r.name)}<br><small>${X.L.slot[r.slot]} · ≈ ${Math.round(X.kcal(r))} kcal · ${r.minutes} min${ok ? '' : ' · past niet bij je voorkeuren'}</small></span></button></li>`;
  }).join('')}</ul></div>`;
}

// ---------- Voortgang ----------
function progress() {
  const w = [...S().weights].sort((a, b) => a.dayKey.localeCompare(b.dayKey));
  const weekly = X.weeklyAverages(w); const tr = X.trend(weekly);
  const cur = St.currentWeight(); const start = +P().startWeightKg; const target = +P().targetWeightKg;
  const plan = St.plan();
  const sug = X.adjustmentSuggestion(weekly, P().calorieTarget, plan.floor, P().planMode);
  const days = St.lastDays(7, true);
  const mt = St.movementTarget();
  const sleepKeys = days.filter((k) => S().sleep[k]);
  const sleepAvg = sleepKeys.length ? sleepKeys.reduce((s, k) => { const x = S().sleep[k]; return s + ((x.wake - x.bed + 1440) % 1440); }, 0) / sleepKeys.length : null;
  const ms = Object.keys(X.MILESTONES);
  return `<h1>Voortgang</h1>
  <div class="card"><div class="row between"><div><small>Nu</small><div class="big">${X.fmt.kg(cur)}</div></div>
  <div><small>Sinds start</small><div class="big" style="color:var(--green)">${Math.abs(cur - start) < 0.05 ? '' : cur < start ? '−' : '+'}${X.fmt.num(Math.abs(cur - start))} kg</div></div><div><small>Doel</small><div class="big">${X.fmt.kg(target)}</div></div></div>
  ${weightChart(w, weekly, target)}
  <p>${esc(X.trendMessage(tr))}</p>
  ${sug ? `<div class="card soft"><b>Voorstel</b><p>${esc(sug.reason)}</p><p>Nieuw dagdoel: <b>${sug.target} kcal</b>. Er verandert niets zonder jouw akkoord.</p><div class="row"><button class="primary small" data-a="adopt-target" data-v="${sug.target}">Overnemen</button><button class="small" data-a="noop">Nu niet</button></div></div>` : ''}
  <form data-f="weight" class="row" style="margin-top:8px"><input name="kg" data-t="num" type="text" inputmode="decimal" autocomplete="off" placeholder="Gewicht in kg" aria-label="Gewicht in kg" class="grow" style="width:auto"><button class="primary" type="submit">Opslaan</button></form>
  <details><summary>Alle metingen (${w.length})</summary><ul class="list">${w.slice().reverse().map((e) => `<li><span>${esc(X.fmt.date(X.fromKey(e.dayKey)))}</span><span class="row"><b>${X.fmt.kg(e.kg)}</b><button class="ghost small" data-a="rm-weight" data-id="${e.id}" aria-label="Verwijder meting">${icon('x')}</button></span></li>`).join('')}</ul></details></div>
  <h2>Drinken deze week</h2><div class="card">${weekBars(days, (k) => St.fluidTotal(k), P().waterTargetMl, (v) => X.fmt.num(v / 1000, 1))}<small>Doel ${X.fmt.liters(P().waterTargetMl)} per dag (totaal vocht).</small></div>
  <h2>Bewegen deze week</h2><div class="card">${weekBars(days, (k) => St.movementOn(k), mt, (v) => v, 'var(--green)')}<small>Doel nu ${mt} minuten per dag, rustig opbouwend naar ${P().movementGoal}.</small>
  <form data-f="move" class="grid2" style="margin-top:12px">${numIn('minutes', '', 'min="1" max="600" placeholder="Minuten" aria-label="Minuten bewogen"')}${select('type', Object.entries(X.L.move), 'wandelen')}<button class="primary" type="submit" style="grid-column:1/-1">Beweging toevoegen</button></form></div>
  <h2>Slaap</h2><form class="card" data-f="sleep"><p class="muted">Afgelopen nacht${sleepAvg != null ? ` · gemiddeld ${X.fmt.duration(Math.round(sleepAvg))} deze week` : ''}</p>
  <div class="grid2">${field('bed', 'Naar bed', timeIn('bed', S().sleep[St.todayKey()]?.bed ?? P().bed))}${field('wake', 'Opgestaan', timeIn('wake', S().sleep[St.todayKey()]?.wake ?? P().wake))}</div>
  <label>Hoe heb je geslapen?</label>${chips('quality', [[1, 'Slecht'], [2, 'Matig'], [3, 'Goed'], [4, 'Heel goed']], S().sleep[St.todayKey()]?.quality ?? 3, 'radio', '')}
  <button class="primary" style="margin-top:12px" type="submit">Opslaan</button></form>
  <h2>Mijlpalen</h2><div class="card"><ul class="list">${ms.map((k) => `<li><span>${S().milestones[k] ? icon('star') : ''} <b style="${S().milestones[k] ? '' : 'color:var(--muted);font-weight:500'}">${esc(X.MILESTONES[k][0])}</b><br><small>${esc(X.MILESTONES[k][1])}</small></span><small>${S().milestones[k] ? esc(X.fmt.date(X.fromKey(S().milestones[k]))) : ''}</small></li>`).join('')}</ul></div>`;
}
function weekBars(days, value, target, label, color = 'var(--blue)') {
  const vals = days.map(value); const max = Math.max(target, ...vals, 1);
  return `<div class="bars" role="img" aria-label="Laatste 7 dagen">${days.map((k, i) => `<div><small>${vals[i] ? label(vals[i]) : ''}</small><span class="${vals[i] >= target ? 'hit' : ''}" style="--c:${color};height:${Math.max(2, (vals[i] / max) * 80)}px"></span><span style="background:none;height:auto">${X.fmt.short(X.fromKey(k))}</span></div>`).join('')}</div>`;
}
function weightChart(w, weekly, target) {
  if (w.length < 2) return '<p class="muted" style="margin-top:10px">Na je volgende weegmoment verschijnt hier een grafiek.</p>';
  const W = 600; const H = 200; const pad = 34;
  const t0 = X.fromKey(w[0].dayKey).getTime(); const t1 = Math.max(X.fromKey(w.at(-1).dayKey).getTime(), t0 + 86400000);
  const ys = w.map((e) => e.kg).concat(target); const lo = Math.floor(Math.min(...ys) - 1); const hi = Math.ceil(Math.max(...ys) + 1);
  const x = (k) => pad + ((X.fromKey(k).getTime() - t0) / (t1 - t0)) * (W - pad - 10);
  const y = (v) => 10 + ((hi - v) / (hi - lo)) * (H - 40);
  const line = weekly.map((wk, i) => `${i ? 'L' : 'M'}${x(X.dayKey(X.addDays(X.fromKey(wk.week), 3))).toFixed(1)} ${y(wk.avg).toFixed(1)}`).join(' ');
  return `<svg class="chart" viewBox="0 0 ${W} ${H}" preserveAspectRatio="none" role="img" aria-label="Gewichtsverloop">
  <line x1="${pad}" x2="${W - 10}" y1="${y(target)}" y2="${y(target)}" stroke="var(--orange)" stroke-dasharray="6 6" vector-effect="non-scaling-stroke"/>
  <text x="${W - 12}" y="${y(target) - 6}" text-anchor="end" font-size="13" fill="var(--orange)">doel</text>
  <text x="2" y="${y(hi) + 12}" font-size="13" fill="var(--muted)">${hi}</text><text x="2" y="${y(lo)}" font-size="13" fill="var(--muted)">${lo}</text>
  ${weekly.length > 1 ? `<path d="${line}" stroke="var(--green)" stroke-width="3" fill="none" vector-effect="non-scaling-stroke"/>` : ''}
  ${w.map((e) => `<circle cx="${x(e.dayKey).toFixed(1)}" cy="${y(e.kg).toFixed(1)}" r="4" fill="var(--green)" fill-opacity=".45"/>`).join('')}</svg>
  <small>Punten: metingen · lijn: weekgemiddelde · stippellijn: streefgewicht</small>`;
}

// ---------- Gewoontes ----------
function habits() {
  const p = P(); const ph = X.phase(p.phase); const key = St.todayKey();
  const list = X.habitsForPhase(p.phase); const focus = X.focusHabit(p.phase, key);
  const days = St.lastDays(7, true); const stats = Object.fromEntries(days.map((k) => [k, St.dayStats(k)]));
  const refl = S().reflections[key]; const ins = St.reflectionInsights();
  const nRefl = Object.keys(S().reflections).length;
  const seen = FACTS.filter((f) => S().factsShown[f.id]).sort((a, b) => S().factsShown[b.id].localeCompare(S().factsShown[a.id]));
  const factList = (ui.factView === 'favorieten' ? FACTS.filter((f) => S().favorites.includes(f.id)) : seen).filter((f) => ui.factCat === 'alle' || f.category === ui.factCat);
  return `<h1>Gewoontes</h1>
  <div class="card"><small>Fase ${p.phase} van 5 · ${St.daysInPhase()} dagen</small><h3 style="font-size:22px;margin-top:4px">${esc(ph.name)}</h3><p>${esc(ph.text)}</p>
  <div class="chips">${ph.focus.map((f) => `<span class="pill">${esc(f)}</span>`).join('')}</div>
  ${St.phaseAdvanceSuggested() ? `<div class="card soft" style="margin-bottom:0"><b>Je bent klaar voor fase ${p.phase + 1}: ${esc(X.phase(p.phase + 1).name)}</b><p>Je volgde de afgelopen week ${Math.round(St.adherence7() * 100)}% van je planning. Doorgaan is jouw keuze; blijven mag ook.</p><button class="primary small" data-a="phase" data-v="${p.phase + 1}">Naar fase ${p.phase + 1}</button></div>` : ''}</div>
  <h2>Vandaag</h2><div class="card"><ul class="list">${list.map((h) => `<li><span>${X.HABITS[h].done(stats[key]) ? icon('check') : '<span class="todo" aria-label="nog niet"></span>'} ${esc(X.HABITS[h].title)}</span>${h === focus ? '<span class="pill ok">Focus vandaag</span>' : ''}</li>`).join('')}</ul></div>
  <h2>Afgelopen week</h2><div class="card scroll"><div class="hgrid"><span></span>${days.map((k) => `<small style="text-align:center">${X.fmt.short(X.fromKey(k))}</small>`).join('')}
  ${list.map((h) => `<span>${esc(X.HABITS[h].title)}</span>${days.map((k) => `<b class="${X.HABITS[h].done(stats[k]) ? 'on' : ''}" title="${k}"></b>`).join('')}`).join('')}</div></div>
  <h2>Avondreflectie</h2>${refl ? `<div class="card"><p><b>${X.L.rating[refl.rating]}</b> · je voelde je ${X.L.mood[refl.mood].toLowerCase()}</p>${refl.note ? `<p>${esc(refl.note)}</p>` : ''}<button class="small" data-a="sheet" data-s="reflection">Aanpassen</button></div>` : `<div class="card"><p>Drie korte vragen over je dag. Kost ongeveer een minuut.</p><button class="primary" data-a="sheet" data-s="reflection">Reflectie invullen</button></div>`}
  <div class="card soft"><h3>Inzichten</h3>${ins.length ? ins.map((i) => `<p>${esc(i)}</p>`).join('') : `<p class="muted">Na minimaal 10 reflecties zoekt de app voorzichtig naar patronen. Je hebt er nu ${nRefl}.</p>`}</div>
  <h2>Weetjes</h2>${seg('factview', [['gezien', 'Eerder gezien'], ['favorieten', 'Favorieten']], ui.factView)}
  <div style="margin-top:8px">${select('factcat', [['alle', 'Alle onderwerpen'], ...Object.entries(X.L.factCat)], ui.factCat)}</div>
  ${factList.map((f) => factCard(f, S().factsShown[f.id] ? X.fmt.date(X.fromKey(S().factsShown[f.id])) : 'Favoriet')).join('') || '<p class="muted" style="margin-top:12px">Nog niets in deze lijst.</p>'}
  <p class="muted">Elke dag komt er één weetje bij. De bibliotheek bevat ${FACTS.length} weetjes uit betrouwbare bronnen.</p>`;
}

// ---------- Spelregels: alles op één plek ----------
function guide() {
  const p = P(); const key = St.todayKey(); const st = St.dayStats(key);
  const plan = X.makePlan(X.planInput(p, St.currentWeight()));
  const kcal = p.calorieTarget || plan.calorieTarget; const water = X.fmt.num((p.waterTargetMl || plan.water) / 1000, 2);
  const move = st.movementTarget || X.dailyMovement(p.activityLevel, p.movementGoal, 1, 0);
  const weigh = WD_LONG[p.weighWeekday] || 'maandag'; const prep = WD_LONG[p.prepWeekday] || 'zondag';
  const sec = (emo, title, items) => `<section class="g-sec"><h3><span aria-hidden="true">${emo}</span> ${title}</h3><ul>${items.map((i) => `<li>${i}</li>`).join('')}</ul></section>`;
  return `<p class="muted">Alles wat je moet weten op één plek. De getallen zijn die van jouw plan.</p>
  <div class="g-goals">
    <div><b>${kcal}</b><small>kcal per dag</small></div><div><b>${water} l</b><small>drinken</small></div>
    <div><b>${move} min</b><small>bewegen</small></div><div><b>${plan.protein} g</b><small>eiwit</small></div>
  </div>
  ${sec('🚀', 'Zo begin je (week 1)', [
    '<b>Vandaag:</b> zet de app op je beginscherm (Safari › Deel › Zet op beginscherm) en open hem elke ochtend.',
    '<b>Elke dag:</b> kijk naar "Wat moet ik nu doen?" en tik op <i>Afgerond</i>. Lukt iets nu niet, tik dan op <i>Over 15 min</i>.',
    '<b>Na elk glas</b> tik je op de drinkknop. Dan hoef je niet te tellen.',
    '<b>Eerste weegdag (' + weigh + '):</b> weeg je en vul het in onder Voortgang. Daarna één keer per week.',
    '<b>Voorbereidingsdag (' + prep + '):</b> bekijk het weekmenu van volgende week, keur het goed en doe de boodschappen met de lijst.',
    '<b>Week 1 is alleen het fundament:</b> drie maaltijden op vaste tijden en genoeg drinken. Meer hoeft nog niet.',
  ])}
  ${sec('🍽️', 'Eten', [
    'Drie maaltijden op vaste tijden. <b>Niet overslaan</b>, ook niet als je wilt inhalen.',
    'Eet wat in het schema staat, in de aangegeven hoeveelheid (sneetjes, lepels, stuks).',
    'Elke dag <b>2 porties fruit</b> en zo veel mogelijk groente: richtlijn 250 gram.',
    'Trek tussendoor? Eerst een glas water, dan het tussendoortje uit het schema.',
    'Geen zin in een maaltijd? Tik op <i>Andere maaltijd</i>. Lust je iets niet, tik dan op <i>Dit lust ik niet</i>.',
    'Iets anders gegeten? Niet compenseren met minder eten. De volgende maaltijd gaat gewoon volgens plan.',
    'Frisdrank, sap, snoep en alcohol: zo min mogelijk. Daar zitten veel calorieën in die niet vullen.',
  ])}
  ${sec('💧', 'Drinken', ['Doel: <b>' + water + ' liter</b> per dag.', 'Water, thee en koffie zonder suiker tellen mee.', 'Begin de dag met een glas water.'])}
  ${sec('🚶', 'Bewegen', ['Nu <b>' + move + ' minuten</b> per dag. De app bouwt dat rustig op naar ' + p.movementGoal + ' minuten.', 'Wandelen telt gewoon mee, ook naar de winkel of de hond uitlaten.', 'Zit je lang? Sta elk uur even op.'])}
  ${sec('😴', 'Slapen', ['Elke dag rond dezelfde tijd naar bed en op.', 'Een half uur voor het slapen geen scherm meer.', 'Slecht geslapen? Dan is trek de volgende dag normaal. Houd je gewoon aan het schema.'])}
  ${sec('⚖️', 'Wegen', ['<b>Eén keer per week</b>, op ' + weigh + '.', 'Weeg je \'s ochtends, na het toilet en voor het ontbijt, op dezelfde weegschaal.', 'Je gewicht schommelt per dag 1 tot 2 kilo door vocht. Dat zegt niets. Kijk naar de lijn over weken.',
    plan.mode === 'gradualLoss' ? 'Verwacht tempo: ongeveer <b>' + X.fmt.num(plan.perWeek, 2) + ' kg per week</b>. Langzaam afvallen houd je beter vol.' : 'Je plan is gericht op gezond eten op onderhoudsniveau.'])}
  ${sec('🌙', 'Trek in de avond', ['Eet overdag genoeg en sla geen maaltijd over. Wie overdag te weinig eet, krijgt \'s avonds juist trek.', 'Je hebt elke dag een <b>gepland avondtussendoortje</b>. Eet dat rustig op; daarna is de keuken dicht.', 'Haal geen snoep, chips en koek in huis. Wat er niet is, kun je ook niet pakken. De boodschappenlijst helpt daarbij.', 'Poets na je avondtussendoortje je tanden. Dat is een duidelijk signaal: klaar met eten.', 'Trek? Tik op Vandaag op <b>"Ik heb trek"</b>. Drink water, wacht 10 minuten en kies dan.', 'Vaak eetbuien met het gevoel dat je de controle verliest? Bespreek het met je huisarts. Daar is goede hulp voor.'])}
  ${sec('🧭', 'Moeilijke dag?', ['Eén dag maakt geen verschil. De weken samen wel.', 'Pak het bij de volgende maaltijd gewoon weer op.', 'Vul \'s avonds de reflectie in: wat ging goed, wat kan morgen anders?'])}
  ${sec('🪜', 'Fases', X.PHASES.map((f) => `<b>${f.id}. ${esc(f.name)}</b>${f.id === p.phase ? ' <span class="pill ok">nu</span>' : ''}: ${esc(f.text)}`).concat(['Volg je de planning een paar weken voor 70% of meer, dan stelt de app de volgende fase voor. Jij beslist.']))}
  ${sec('📱', 'Waar vind je wat?', ['<b>Vandaag:</b> wat je nu doet, je eten van vandaag en je dagplanning.', '<b>Mijn menu:</b> weekmenu, boodschappenlijst, voorraad en recepten.', '<b>Voortgang:</b> gewicht, drinken, bewegen en slaap.', '<b>Gewoontes:</b> je fase en wat je deze week volhoudt.', '<b>Meer:</b> instellingen, herinneringen en back-up.'])}
  ${sec('🩺', 'Let op', ['Voel je je niet goed, ben je duizelig of twijfel je over medicijnen? Neem contact op met je huisarts.', 'Je gegevens staan alleen op deze telefoon. Maak elke week of twee een back-up via Meer › Back-up en privacy.'])}
  <button class="primary wide no-print" style="margin-top:12px" data-a="print">Afdrukken of bewaren als PDF</button>`;
}

// ---------- Meer ----------
function more() {
  const items = [['gids', 'Spelregels en startplan', '📋'], ['profile', 'Over jou en je ritme', '🙂'], ['food', 'Eten en voorkeuren', '🥗'], ['plan', 'Plan, doelen en fase', '🎯'], ['reminders', 'Herinneringen', '🔔'], ['look', 'Weergave', '🎨'], ['privacy', 'Back-up en privacy', '🔒'], ['about', 'Over deze app en bronnen', 'ℹ️']];
  return `<h1>Meer</h1><div class="card"><ul class="list">${items.map(([s, l, e]) => `<li><button class="menu-item" data-a="sheet" data-s="${s}"><span class="mi-icon" aria-hidden="true">${e}</span><span class="grow">${l}</span><span class="chev" aria-hidden="true">›</span></button></li>`).join('')}</ul></div>
  <p class="muted">Je gegevens staan alleen in deze browser op dit apparaat. Maak af en toe een back-up via "Back-up en privacy".</p>`;
}

// ---------- Sheets ----------
function sheetHTML(s) {
  const wrap = (title, body) => `<div role="dialog" aria-modal="true" aria-label="${esc(title)}"><div class="grab" aria-hidden="true"></div><div class="bar-top"><h3 style="margin:0">${esc(title)}</h3><button class="ghost" data-a="close" aria-label="Sluiten">${icon('x')}</button></div>${body}</div>`;
  const p = P();
  switch (s.type) {
    case 'confirm': return wrap(s.title, `<p>${esc(s.text)}</p>${s.input ? `<input id="confirm-input" aria-label="Bevestiging" autocomplete="off">` : ''}<div class="row" style="margin-top:16px"><button data-a="close">Annuleren</button><button class="${s.danger ? 'accent' : 'primary'} grow" data-a="confirm-ok">${esc(s.ok)}</button></div>`);
    case 'activity': {
      const a = St.findActivity(s.id); if (!a) return wrap('Activiteit', '<p>Niet gevonden.</p>');
      const meal = a.mealId ? St.findMeal(a.mealId) : null;
      return wrap(a.title, `<p><b>${X.fmt.time(a.minutes)}</b>${a.minutes !== a.planned ? ` <small>(gepland ${X.fmt.time(a.planned)})</small>` : ''} · <span class="pill ${a.status === 'afgerond' ? 'ok' : a.status === 'uitgesteld' ? 'later' : ''}">${X.L.status[a.status]}</span></p><p>${esc(a.detail)}</p>
      <div class="row">${a.status === 'afgerond' ? `<button class="grow" data-a="status" data-id="${esc(a.id)}" data-v="gepland">Toch niet gedaan</button>` : `<button class="primary grow" data-a="status" data-id="${esc(a.id)}" data-v="afgerond">${icon('check')} Afgerond</button>`}</div>
      ${a.status !== 'afgerond' && a.cat !== 'slapen' ? `<label>Uitstellen</label><div class="grid3"><button data-a="later" data-id="${esc(a.id)}" data-v="15">15 min</button><button data-a="later" data-id="${esc(a.id)}" data-v="30">30 min</button><button data-a="later" data-id="${esc(a.id)}" data-v="60">1 uur</button></div>
      <button class="ghost" style="margin-top:8px" data-a="status" data-id="${esc(a.id)}" data-v="overgeslagen">Vandaag overslaan</button>` : ''}
      <div class="card soft">${toggle('reminder', 'Herinnering voor dit moment', a.reminder).replace('<input', `<input data-a="reminder" data-id="${esc(a.id)}"`)}</div>
      ${meal ? `<button class="wide" data-a="sheet" data-s="recipe" data-id="${esc(meal.recipeId)}" data-meal="${esc(meal.id)}">Bekijk recept</button>` : ''}
      ${a.cat === 'wegen' ? '<button class="wide" data-a="tab" data-v="voortgang">Gewicht invullen</button>' : ''}
      ${a.cat === 'reflectie' ? '<button class="wide" data-a="sheet" data-s="reflection">Reflectie invullen</button>' : ''}
      ${a.cat === 'weekvoorbereiding' ? '<button class="wide" data-a="goto-week" data-v="1">Weekmenu volgende week</button>' : ''}`);
    }
    case 'recipe': {
      const r = X.REC[s.id]; const info = X.recipeInfo(r);
      const meal = s.meal ? St.findMeal(s.meal) : null; const portion = meal?.portion ?? 1; const persons = p.persons || 1;
      const n = info.n; const f = portion;
      return wrap(r.name, `<p>${info.labels.map((l) => `<span class="pill">${l}</span>`).join(' ')} <span class="pill">${r.minutes} min</span></p>
      ${meal ? `<p class="muted">${esc(X.fmt.dayTitle(X.fromKey(meal.dayKey)))} · ${portionText(portion)} per persoon</p>` : ''}
      <h3>Ingrediënten${persons > 1 ? ` voor ${persons} personen` : ''}</h3><ul class="list">${r.items.map((i) => { const ing = X.ING[i.ing]; const g = i.g * portion * persons; return `<li><span>${esc(ing.name)}</span>${qty(ing, g)}</li>`; }).join('')}</ul>
      ${info.allergens.size ? `<p class="muted">Bevat: ${[...info.allergens].map((a) => X.L.allergen[a].toLowerCase()).join(', ')}</p>` : ''}
      <h3>Bereiding</h3><ol class="steps">${r.steps.map((st) => `<li>${esc(st)}</li>`).join('')}</ol>
      ${meal && !meal.completed ? `<div class="row"><button class="small" data-a="replace" data-id="${esc(meal.id)}">Andere maaltijd</button><button class="small" data-a="dislike" data-id="${esc(meal.id)}">Dit lust ik niet</button><button class="small primary" data-a="meal-done" data-id="${esc(meal.id)}" data-v="1">Gegeten</button></div>` : ''}
      <h3>Voedingswaarde</h3>
      <div class="card"><table><tbody>${[['Energie', `${Math.round(n.kcal * f)} kcal`], ['Eiwit', `${X.fmt.num(n.protein * f)} g`], ['Koolhydraten', `${X.fmt.num(n.carbs * f)} g`], ['Vet', `${X.fmt.num(n.fat * f)} g`], ['Vezels', `${X.fmt.num(n.fiber * f)} g`]].map(([k, v]) => `<tr><td>${k}</td><td>${v}</td></tr>`).join('')}</tbody></table>
      <small>Schatting per persoon, berekend uit gemiddelde productwaarden per 100 g. Merken kunnen afwijken.</small></div>`);
    }
    case 'water': {
      const key = St.todayKey(); const list = St.waterOn(key).slice().reverse();
      const water = list.filter((w) => w.kind === 'water').reduce((a, w) => a + w.ml, 0); const total = St.fluidTotal(key);
      return wrap('Drinken', `<div class="row">${ring(Math.min(total, p.waterTargetMl), p.waterTargetMl)}<div><b>${X.fmt.liters(total)} van ${X.fmt.liters(p.waterTargetMl)}</b><br><small>waarvan ${X.fmt.liters(water)} water</small></div></div>
      <form data-f="water" class="card"><div class="grid2">${field('ml', 'Hoeveel (ml)', numIn('ml', '', 'min="1" max="2000" step="10"'))}${field('kind', 'Wat', select('kind', [['water', 'Water'], ['overig', 'Thee, koffie of ander vocht']], 'water'))}</div><button class="primary wide" style="margin-top:12px" type="submit">Toevoegen</button></form>
      <h3>Vandaag</h3><ul class="list">${list.map((w) => `<li><span>${new Date(w.at).toTimeString().slice(0, 5)} · ${w.kind === 'water' ? 'Water' : 'Ander vocht'}</span><span class="row"><b>${w.ml} ml</b><button class="ghost small" data-a="rm-water" data-id="${w.id}" aria-label="Verwijder">${icon('x')}</button></span></li>`).join('') || '<li class="muted">Nog niets geregistreerd.</li>'}</ul>
      <h3 style="margin-top:16px">Deze week</h3>${weekBars(St.lastDays(7, true), (k) => St.fluidTotal(k), p.waterTargetMl, (v) => X.fmt.num(v / 1000, 1))}`);
    }
    case 'reflection': {
      const r = S().reflections[St.todayKey()] || {};
      return wrap('Avondreflectie', `<form data-f="reflection"><label>Hoe ging je dag?</label>${chips('rating', Object.entries(X.L.rating), r.rating || '', 'radio', '')}
      <label>Hoe voelde je je?</label>${chips('mood', Object.entries(X.L.mood), r.mood || '', 'radio', '')}
      ${field('note', 'Wat ging goed, of wat neem je mee naar morgen?', `<textarea id="f-note" name="note" maxlength="500">${esc(r.note || '')}</textarea>`, 'optioneel')}
      <p class="err" id="refl-err"></p><button class="primary wide" type="submit">Opslaan</button></form>`);
    }
    case 'add-item': return wrap('Product toevoegen', `<form data-f="add-item" data-v="${esc(s.v)}">${field('name', 'Product', '<input id="f-name" name="name" required maxlength="60">')}${field('amount', 'Hoeveelheid', '<input id="f-amount" name="amount" maxlength="40" placeholder="bijv. 1 pak">', 'optioneel')}${field('category', 'Afdeling', select('category', Object.entries(X.L.shop), 'overig'))}<button class="primary wide" style="margin-top:14px" type="submit">Toevoegen</button></form>`);
    case 'profile': return wrap('Over jou en je ritme', `<form data-f="settings" data-v="profile">${sections.personal(p)}<h3 style="margin-top:20px">Ritme</h3>${sections.rhythm(p)}<h3 style="margin-top:20px">Beweging</h3>${sections.activity(p)}<p class="err">${esc(ui.err)}</p><button class="primary wide" type="submit">Opslaan</button></form>`);
    case 'food': return wrap('Eten en voorkeuren', `<form data-f="settings" data-v="food">${sections.food(p)}
      ${(p.dislikedRecipes || []).length ? `<details><summary>Recepten die je niet lust (${p.dislikedRecipes.length})</summary>${chips('dislikedRecipes', p.dislikedRecipes.filter((id) => X.REC[id]).map((id) => [id, X.REC[id].name]), p.dislikedRecipes)}<small>Vink uit om een recept weer toe te staan.</small></details>` : ''}
      <button class="primary wide" style="margin-top:16px" type="submit">Opslaan</button></form>`);
    case 'plan': {
      const pl = St.plan();
      return wrap('Plan, doelen en fase', `<div class="card"><p>Huidig dagdoel: <b>${p.calorieTarget} kcal</b> · drinkdoel <b>${p.waterTargetMl} ml</b></p>
      <p>Opnieuw berekend met je huidige gewicht (${X.fmt.kg(St.currentWeight())}): <b>${pl.calorieTarget} kcal</b>.</p>
      ${pl.calorieTarget !== p.calorieTarget ? `<p class="muted">De app past dit niet vanzelf aan. Overnemen verandert de porties in je komende menu's.</p><button class="primary small" data-a="adopt-target" data-v="${pl.calorieTarget}">${pl.calorieTarget} kcal overnemen</button>` : ''}
      ${pl.referral.length ? `<p class="err">${esc(pl.messages[0])}</p>` : ''}</div>
      <form data-f="settings" data-v="plan">${sections.goal(p)}
      ${field('waterTargetMl', 'Drinkdoel (ml per dag)', numIn('waterTargetMl', p.waterTargetMl, 'min="1000" max="3500" step="50"'))}
      <h3 style="margin-top:18px">Gezondheid</h3>${sections.health(p)}
      ${field('phase', 'Leefstijlfase', select('phase', X.PHASES.map((x) => [x.id, `${x.id}. ${x.name}`]), p.phase, 'int'), 'je kunt altijd terug of vooruit')}
      <div style="margin-top:12px">${toggle('reflectionEnabled', 'Avondreflectie in mijn dagplanning', p.reflectionEnabled !== false)}</div>
      <p class="err">${esc(ui.err)}</p><button class="primary wide" style="margin-top:14px" type="submit">Opslaan</button></form>`);
    }
    case 'reminders': {
      const perm = 'Notification' in window ? Notification.permission : 'unsupported';
      const standalone = matchMedia('(display-mode: standalone)').matches || navigator.standalone;
      return wrap('Herinneringen', `<div class="card soft"><b>Eerlijk over meldingen</b><p>Een webapp kan op de iPhone geen meldingen inplannen als hij gesloten is; dat kan alleen een App Store-app of een webapp met een server, en die gebruiken we bewust niet. Daarom zijn er twee manieren:</p></div>
      <div class="card"><h3>1. In je iPhone-agenda (werkt altijd)</h3><p>Zet je planning voor de komende 7 dagen als afspraken met een melding in je agenda. Doe dit opnieuw als je planning verandert.</p>
      <button class="primary" data-a="ics">Agendabestand maken</button><p class="muted" style="margin-top:8px">Open het bestand en kies "Voeg alles toe". Tip: maak in de Agenda-app eerst een aparte agenda "Iedere dag beter", dan kun je oude afspraken in één keer verwijderen.</p></div>
      <div class="card"><h3>2. Terwijl de app open is</h3>${toggle('reminders', 'Meldingen tonen op het geplande moment', p.reminders)}
      <p class="muted" style="margin-top:8px">${perm === 'granted' ? 'Meldingen zijn toegestaan.' : perm === 'denied' ? 'Meldingen zijn geweigerd; je ziet ze alleen binnen de app. Wijzigen kan in de iPhone-instellingen.' : perm === 'unsupported' ? (standalone ? 'Deze browser ondersteunt geen meldingen; je ziet herinneringen binnen de app.' : 'Zet de app eerst op je beginscherm (Deel › Zet op beginscherm) om meldingen te kunnen toestaan.') : ''}</p>
      ${perm === 'default' ? '<button data-a="ask-notify">Meldingen toestaan</button>' : ''}</div>`);
    }
    case 'look': return wrap('Weergave', `<label>Thema</label>${chips('theme', [['systeem', 'Volg iPhone'], ['licht', 'Licht'], ['donker', 'Donker']], p.theme || 'systeem', 'radio', '')}`);
    case 'privacy': return wrap('Back-up en privacy', `<div class="card soft"><p>Alles staat alleen in deze browser op dit apparaat: geen account, geen server, geen tracking. Wis je de websitegegevens van Safari, of gebruik je de app maanden niet, dan kan iOS de gegevens verwijderen. <b>Maak daarom regelmatig een back-up.</b></p></div>
      <div class="card"><h3>Back-up maken</h3><p>Bewaar het bestand bijvoorbeeld in Bestanden › Op mijn iPhone.</p><div class="row"><button class="primary" data-a="export">Back-up downloaden</button><button data-a="export-copy">Kopiëren</button></div></div>
      <div class="card"><h3>Back-up terugzetten</h3><button data-a="sheet" data-s="import">Bestand kiezen</button></div>
      <div class="card"><h3>Alles verwijderen</h3><p>Wist al je gegevens uit deze app. Dit kan niet ongedaan worden gemaakt.</p><button class="danger" data-a="delete-all">Alle gegevens verwijderen</button></div>`);
    case 'import': return wrap('Back-up terugzetten', `<p>Kies een back-upbestand (.json) van iedere dag beter. Je huidige gegevens worden vervangen.</p><input type="file" accept="application/json,.json" id="import-file" aria-label="Back-upbestand"><p class="err" id="import-err"></p>`);
    case 'gids': return wrap('Spelregels en startplan', guide());
    case 'trek': {
      const key = St.todayKey(); const eve = St.mealsOn(key).find((m) => m.evening); const evR = eve && X.REC[eve.recipeId];
      const cs = St.cravingStats(7);
      return wrap('Ik heb trek', `<p>Goed dat je even stopt. Trek komt in golven en zakt meestal binnen 10 tot 20 minuten weer.</p>
      <div class="g-sec"><h3><span aria-hidden="true">1️⃣</span> Even pauze</h3><p>Drink een groot glas water of zet thee. Start daarna de timer en wacht 10 minuten.</p>
        <div class="timer"><span id="trek-timer" aria-live="polite">10:00</span><button class="primary" data-a="trek-timer">Start 10 minuten</button></div></div>
      <div class="g-sec"><h3><span aria-hidden="true">2️⃣</span> Honger of zin?</h3>
        <p><b>Echte honger</b> komt langzaam op en alles is goed. ${evR && !eve.completed ? `Eet dan je avondtussendoortje: <b>${esc(evR.name.toLowerCase())}</b>. Dat is ervoor bedoeld.` : 'Neem dan een stuk fruit, een kom magere kwark of een gekookt ei.'}</p>
        <p><b>Zin</b> komt plotseling, en je wilt iets specifieks (chips, snoep, koek). Zoek dan afleiding:</p>
        <ul><li>Maak een korte wandeling, ook al is het maar een rondje om het huis.</li><li>Poets je tanden: de keuken is dicht.</li><li>Neem een douche of ga even iets anders doen in een andere kamer.</li><li>Bel of app iemand.</li></ul></div>
      <div class="g-sec"><h3><span aria-hidden="true">3️⃣</span> Toch gegeten?</h3><p>Geen ramp en geen reden om op te geven. Niet compenseren: morgen gewoon ontbijten volgens plan. Eén avond maakt het verschil niet.</p></div>
      <div class="row" style="margin-top:12px"><button class="primary grow" data-a="craving" data-v="over">De trek is over 💪</button><button class="grow" data-a="craving" data-v="gegeten">Ik heb toch gegeten</button></div>
      ${cs.over || cs.gegeten ? `<p class="muted" style="margin-top:10px">Afgelopen 7 dagen: ${cs.over}× trek doorstaan${cs.gegeten ? `, ${cs.gegeten}× toch gegeten` : ''}.</p>` : ''}
      <p class="muted" style="margin-top:10px">Heb je vaak eetbuien waarbij je het gevoel hebt de controle te verliezen? Dan is dat geen kwestie van wilskracht. Bespreek het met je huisarts; die kan je verwijzen naar een diëtist of psycholoog die je hierbij helpt.</p>`);
    }
    case 'about': return wrap('Over deze app', `<p><b>Iedere dag beter</b> helpt je met structuur: eten, drinken, bewegen, slapen en kleine gewoontes. Volledig offline en zonder account.</p>
      <div class="card"><h3>Berekeningen</h3><p>Ruststofwisseling volgens Mifflin-St Jeor, met een activiteitsfactor. Een voorzichtig tekort van maximaal 500 kcal en 20%, nooit onder je ruststofwisseling of 1200/1500 kcal. Bij zwangerschap, eetproblemen, relevante aandoeningen of medicatie verwijst de app naar je huisarts of diëtist.</p></div>
      <div class="card"><h3>Voedingswaarden</h3><p>Indicatieve gemiddelden per 100 gram, gebaseerd op NEVO- en etiketwaarden, afgerond. Alle receptwaarden zijn berekende schattingen. <a href="https://nevo-online.rivm.nl" target="_blank" rel="noopener">NEVO-online (RIVM)</a></p></div>
      <div class="card"><h3>Weetjes</h3><p>${FACTS.length} weetjes op basis van het Voedingscentrum, de Gezondheidsraad, Thuisarts.nl en de WHO. De bronpagina's zijn nog niet allemaal handmatig nagekeken; dat staat bij elk weetje vermeld.</p></div>
      <p class="muted">Deze app geeft algemene leefstijlbegeleiding en vervangt geen advies van een arts of diëtist.</p>`);
    default: return wrap('', '');
  }
}

// ---------- Renderen ----------
function render() {
  const main = $('#main'); const tabs = $('#tabs');
  document.documentElement.dataset.theme = { licht: 'light', donker: 'dark' }[P()?.theme] || '';
  if (!P()?.onboarded) {
    tabs.hidden = true; main.innerHTML = onboarding();
  } else {
    tabs.hidden = false;
    tabs.innerHTML = TABS.map(([k, l, ic]) => `<button data-a="tab" data-v="${k}" ${ui.tab === k ? 'aria-current="page"' : ''}>${icon(ic)}${l}</button>`).join('');
    main.innerHTML = { vandaag: today, menu: menuView, voortgang: progress, gewoontes: habits, meer: more }[ui.tab]();
  }
  main.querySelectorAll('form').forEach((f) => { f.noValidate = true; });
  renderSheet();
}
function renderSheet() {
  const el = $('#sheet');
  if (!ui.sheet) { el.hidden = true; el.innerHTML = ''; document.body.style.overflow = ''; return; }
  const keep = el.firstElementChild?.scrollTop || 0;
  el.innerHTML = sheetHTML(ui.sheet); el.hidden = false; document.body.style.overflow = 'hidden';
  el.querySelectorAll('form').forEach((f) => { f.noValidate = true; });
  if (el.firstElementChild) el.firstElementChild.scrollTop = keep;
}
function openSheet(s) { ui.sheet = s; ui.err = ''; renderSheet(); $('#sheet button, #sheet input')?.focus({ preventScroll: true }); }
function closeSheet() { ui.sheet = null; ui.confirm = null; renderSheet(); }
function ask(title, text, ok, fn, opts = {}) { ui.confirm = fn; openSheet({ type: 'confirm', title, text, ok, ...opts }); }
const rerender = () => { const y = scrollY; render(); scrollTo(0, y); };

// ---------- Acties ----------
function download(name, text, type) {
  const url = URL.createObjectURL(new Blob([text], { type }));
  const a = Object.assign(document.createElement('a'), { href: url, download: name });
  document.body.append(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 4000);
}
async function copy(text, msg) {
  try { await navigator.clipboard.writeText(text); toast(msg); } catch { toast('Kopiëren lukte niet in deze browser.'); }
}
const actions = {
  'ob-next': () => { ui.ob.step++; ui.ob.err = []; render(); scrollTo(0, 0); },
  'ob-back': () => { ui.ob.step = Math.max(0, ui.ob.step - 1); ui.ob.err = []; render(); scrollTo(0, 0); },
  tab: (d) => { ui.tab = d.v; history.replaceState(null, '', `#${d.v}`); closeSheet(); render(); scrollTo(0, 0); },
  print: () => window.print(),
  'show-done': () => { ui.showDone = !ui.showDone; rerender(); },
  'trek-timer': (d, el) => {
    clearInterval(ui.trekT); let left = 600; const out = document.getElementById('trek-timer'); if (el) { el.disabled = true; el.textContent = 'Loopt…'; }
    ui.trekT = setInterval(() => {
      left--; const o = document.getElementById('trek-timer'); if (!o) { clearInterval(ui.trekT); return; }
      o.textContent = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}`;
      if (left <= 0) { clearInterval(ui.trekT); o.textContent = 'Klaar! Hoe is de trek nu?'; }
    }, 1000);
    if (out) out.textContent = '10:00';
  },
  craving: (d) => { St.logCraving(d.v); clearInterval(ui.trekT); closeSheet(); toast(d.v === 'over' ? 'Knap gedaan. Dat telt!' : 'Geen ramp. Morgen gewoon verder volgens plan.'); rerender(); },
  'fix-conflicts': () => { St.replaceConflicting(); toast('Maaltijden vervangen'); rerender(); },
  menutab: (d) => { ui.menuTab = d.v; rerender(); },
  week: (d) => { ui.week = +d.v; rerender(); },
  'goto-week': (d) => { ui.tab = 'menu'; ui.menuTab = 'week'; ui.week = +d.v; history.replaceState(null, '', '#menu'); closeSheet(); render(); scrollTo(0, 0); },
  slot: (d) => { ui.slot = d.v; rerender(); },
  factview: (d) => { ui.factView = d.v; rerender(); },
  sheet: (d) => openSheet({ type: d.s, id: d.id, meal: d.meal, v: d.v }),
  close: () => closeSheet(),
  noop: () => toast('Prima, er verandert niets.'),
  'confirm-ok': () => {
    const inp = $('#confirm-input');
    if (ui.sheet.input && inp?.value.trim().toUpperCase() !== ui.sheet.input) { inp.focus(); toast(`Typ ${ui.sheet.input} om te bevestigen.`); return; }
    const fn = ui.confirm; closeSheet(); fn?.(); render();
  },
  done: (d) => { St.setStatus(d.id, 'afgerond'); toast('Afgerond. Goed bezig!'); rerender(); },
  toggle: (d) => { const a = St.findActivity(d.id); St.setStatus(d.id, a.status === 'afgerond' ? 'gepland' : 'afgerond'); rerender(); },
  status: (d) => { St.setStatus(d.id, d.v); closeSheet(); rerender(); },
  later: (d) => { const ok = St.postpone(d.id, +d.v); toast(ok ? `Uitgesteld tot ${X.fmt.time(St.findActivity(d.id).minutes)}` : 'Dat past niet meer vóór bedtijd. Je kunt het ook overslaan.'); if (ok) closeSheet(); rerender(); },
  reminder: (d) => { St.toggleReminder(d.id); },
  water: (d) => { St.addWater(+d.v); toast(`+${d.v} ml`); rerender(); },
  'rm-water': (d) => { St.removeWater(d.id); renderSheet(); render(); },
  fav: (d) => { St.toggleFavorite(d.id); rerender(); },
  'meal-done': (d) => { St.setMealCompleted(d.id, d.v === '1'); if (ui.sheet) closeSheet(); toast(d.v === '1' ? 'Eet smakelijk!' : 'Teruggezet'); rerender(); },
  replace: (d) => { const r = St.replaceMeal(d.id, false); toast(r ? `Nieuw: ${r.name}` : 'Geen ander passend recept gevonden.'); if (ui.sheet) closeSheet(); rerender(); },
  dislike: (d) => {
    const m = St.findMeal(d.id);
    ask('Dit lust ik niet', `"${X.REC[m.recipeId].name}" komt dan niet meer in je menu en wordt ook later deze week vervangen.`, 'Vervangen', () => {
      const r = St.replaceMeal(d.id, true); toast(r ? `Vervangen door ${r.name}` : 'Geen ander passend recept gevonden.');
    });
  },
  'gen-week': (d) => { St.generateMenu(d.v, false); St.save(); rerender(); },
  approve: (d) => { St.approveMenu(d.v); toast('Weekmenu goedgekeurd. Je boodschappenlijst staat klaar.'); rerender(); },
  regen: (d) => {
    const go = () => { St.generateMenu(d.v, S().menus[d.v]?.approved); St.save(); toast('Nieuw weekmenu gemaakt'); };
    if (S().menus[d.v]?.approved) ask('Weekmenu vernieuwen?', 'Je goedgekeurde menu wordt vervangen. Dagen die voorbij zijn en maaltijden die je al hebt gegeten blijven staan. Je boodschappenlijst wordt bijgewerkt.', 'Vernieuwen', go);
    else { go(); rerender(); }
  },
  'tick-item': (d) => { St.toggleItem(d.v, d.id); rerender(); },
  'rm-item': (d) => { St.removeItem(d.v, d.id); rerender(); },
  restore: (d) => { St.restoreItems(d.v); rerender(); },
  'copy-list': (d) => copy(X.shareText(S().shopping[d.v].filter((i) => !i.removed)), 'Lijst gekopieerd'),
  'share-list': async (d) => { try { await navigator.share({ title: 'Boodschappenlijst', text: X.shareText(S().shopping[d.v].filter((i) => !i.removed)) }); } catch { /* geannuleerd */ } },
  'rm-pantry': (d) => { St.removePantry(d.id); rerender(); },
  'rm-weight': (d) => ask('Meting verwijderen?', 'Deze gewichtsmeting wordt verwijderd.', 'Verwijderen', () => St.removeWeight(d.id)),
  'adopt-target': (d) => ask('Nieuw dagdoel overnemen?', `Je dagrichtlijn wordt ${d.v} kcal. De porties in je komende menu's en je boodschappenlijst worden aangepast.`, 'Overnemen', () => { St.rescalePortions(+d.v); toast('Dagdoel aangepast'); }),
  phase: (d) => ask(`Naar fase ${d.v}?`, `${X.phase(+d.v).name}: ${X.phase(+d.v).text}`, 'Ja, graag', () => { St.setPhase(+d.v); toast(`Welkom in fase ${d.v}`); }),
  ics: () => { download('iedere-dag-beter-planning.ics', St.icsForDays(7), 'text/calendar'); toast('Agendabestand gemaakt'); },
  'ask-notify': async () => { try { await Notification.requestPermission(); } catch { /* niets */ } renderSheet(); },
  export: () => download(`iedere-dag-beter-backup-${St.todayKey()}.json`, St.exportJSON(), 'application/json'),
  'export-copy': () => copy(St.exportJSON(), 'Back-up gekopieerd. Plak hem in een notitie of bestand.'),
  'delete-all': () => ask('Alles verwijderen?', 'Al je gegevens worden van dit apparaat gewist. Dit kan niet ongedaan worden gemaakt. Typ VERWIJDER om te bevestigen.', 'Definitief verwijderen', () => { St.deleteAll(); ui.ob = { step: 0, d: null, err: [] }; ui.tab = 'vandaag'; toast('Alle gegevens zijn verwijderd'); }, { danger: true, input: 'VERWIJDER' }),
};

const forms = {
  ob: (f) => {
    const vals = readFields(f); Object.assign(ui.ob.d, vals);
    ui.ob.err = obValidate(ui.ob.step, ui.ob.d);
    if (!ui.ob.err.length) ui.ob.step++;
    render(); scrollTo(0, 0);
  },
  'ob-accept': (f) => {
    const v = readFields(f); const p = ui.ob.plan; const min = p.mode === 'gradualLoss' ? p.floor : 1200;
    ui.ob.err = [];
    if (!(v.calorieTarget >= min && v.calorieTarget <= 4000)) ui.ob.err.push(`Kies een dagrichtlijn tussen ${min} en 4000 kcal.`);
    if (!(v.waterTargetMl >= 1000 && v.waterTargetMl <= 3500)) ui.ob.err.push('Kies een drinkdoel tussen 1000 en 3500 ml.');
    if (ui.ob.err.length) { render(); return; }
    St.completeOnboarding({ ...ui.ob.d, waterTargetMl: v.waterTargetMl }, { ...p, calorieTarget: Math.round(v.calorieTarget / 10) * 10 });
    ui.tab = 'vandaag'; render(); scrollTo(0, 0);
  },
  weight: (f) => { const v = readFields(f); const e = St.addWeight(v.kg); toast(e || 'Gewicht opgeslagen'); rerender(); },
  move: (f) => { const v = readFields(f); const e = St.addMovement(v.minutes, v.type); toast(e || 'Beweging toegevoegd'); rerender(); },
  sleep: (f) => { const v = readFields(f); St.setSleep(St.todayKey(), v.bed, v.wake, +v.quality || 3); toast('Slaap opgeslagen'); rerender(); },
  water: (f) => { const v = readFields(f); const e = St.addWater(v.ml, v.kind); toast(e || `+${v.ml} ml`); if (!e) { renderSheet(); render(); } },
  reflection: (f) => { const v = readFields(f); const e = St.saveReflection(St.todayKey(), v.rating, v.mood, v.note || ''); if (e) { $('#refl-err').textContent = e; return; } closeSheet(); toast('Dank je. Slaap lekker straks.'); rerender(); },
  'add-item': (f) => { const v = readFields(f); if (!v.name.trim()) return; St.addManualItem(f.dataset.v, v.name.trim(), v.amount.trim(), v.category); closeSheet(); rerender(); },
  'pantry-add': (f) => { const v = readFields(f); St.setPantry(v.ing, v.grams == null || Number.isNaN(v.grams) ? null : Math.max(0, v.grams)); toast('Toegevoegd aan je voorraad'); rerender(); },
  settings: (f) => {
    const v = readFields(f); const kind = f.dataset.v; const p = P();
    const next = { ...p, ...v };
    ui.err = '';
    if (kind === 'profile') {
      const errs = X.validate({ age: X.age(next.birthDate), heightCm: next.heightCm, weightKg: next.startWeightKg, targetWeightKg: next.targetWeightKg });
      if (!next.name.trim()) errs.push('Vul een naam in.');
      errs.push(...obValidate(2, next), ...obValidate(3, next));
      if (errs.length) { ui.err = errs.join(' '); renderSheet(); return; }
    }
    if (kind === 'plan') {
      if (!(next.targetWeightKg >= 35 && next.targetWeightKg <= 300)) { ui.err = 'Vul een streefgewicht tussen 35 en 300 kg in.'; renderSheet(); return; }
      if (!(next.waterTargetMl >= 1000 && next.waterTargetMl <= 3500)) { ui.err = 'Kies een drinkdoel tussen 1000 en 3500 ml.'; renderSheet(); return; }
      if (next.phase !== p.phase) next.phaseStart = St.todayKey();
      next.planMode = X.makePlan(X.planInput(next, St.currentWeight())).mode;
    }
    Object.assign(p, next);
    St.profileChanged();
    closeSheet();
    if (kind === 'food' && St.conflictingMeals().length) {
      ask('Menu past niet meer bij je voorkeuren', `${St.conflictingMeals().length} geplande maaltijd(en) passen niet bij je nieuwe voorkeuren. Wil je die laten vervangen?`, 'Vervangen', () => { St.replaceConflicting(); toast('Maaltijden vervangen'); });
    } else toast('Opgeslagen');
    render();
  },
};

document.addEventListener('click', (e) => {
  const el = e.target.closest('[data-a]');
  if (e.target.id === 'sheet') { closeSheet(); return; }
  if (!el || el.tagName === 'INPUT') return;
  e.preventDefault();
  actions[el.dataset.a]?.(el.dataset, el);
});
document.addEventListener('change', (e) => {
  const el = e.target;
  if (el.dataset.a && el.tagName === 'INPUT') { actions[el.dataset.a]?.(el.dataset); return; }
  if (el.id === 'f-factcat') { ui.factCat = el.value; rerender(); }
  if (el.name === 'theme' && ui.sheet?.type === 'look') { P().theme = el.value; St.save(); render(); }
  if (el.name === 'reminders' && ui.sheet?.type === 'reminders') { P().reminders = el.checked; St.save(); }
  if (el.id === 'import-file' && el.files[0]) {
    el.files[0].text().then((t) => {
      const err = St.importJSON(t);
      if (err) { $('#import-err').textContent = err; return; }
      closeSheet(); ui.tab = 'vandaag'; toast('Back-up teruggezet'); render();
    });
  }
});
document.addEventListener('input', (e) => {
  if (e.target.dataset.in === 'q') { ui.q = e.target.value; $('#recipe-list').innerHTML = recipeList(); }
});
document.addEventListener('submit', (e) => {
  const f = e.target.closest('[data-f]'); if (!f) return;
  e.preventDefault(); forms[f.dataset.f]?.(f);
});
document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && ui.sheet) closeSheet(); });
addEventListener('hashchange', () => { const t = location.hash.slice(1); if (TABS.some((x) => x[0] === t) && t !== ui.tab) { if (ui.sheet) closeSheet(); ui.tab = t; render(); } });

// ---------- Klok, nieuwe dag en herinneringen ----------
let lastKey = X.dayKey(new Date()); let lastMin = -1;
async function notify(a) {
  toast(`${X.fmt.time(a.minutes)} · ${a.title}`);
  if (!('Notification' in window) || Notification.permission !== 'granted') return;
  const opts = { body: a.detail, tag: a.id, icon: 'icons/icon-192.png', badge: 'icons/icon-192.png' };
  try { const reg = await navigator.serviceWorker?.getRegistration(); if (reg) await reg.showNotification(a.title, opts); else new Notification(a.title, opts); } catch { /* niets */ }
}
function tick() {
  if (!P()?.onboarded) return;
  const now = new Date(); const key = X.dayKey(now);
  if (key !== lastKey) { lastKey = key; St.ensureDays(); St.save(); }
  St.dueReminders(now).forEach(notify);
  const m = X.nowMinutes(now);
  const busy = ui.sheet || ['INPUT', 'SELECT', 'TEXTAREA'].includes(document.activeElement?.tagName);
  if (m !== lastMin && ui.tab === 'vandaag' && !busy) { lastMin = m; rerender(); }
}
document.addEventListener('visibilitychange', () => { if (!document.hidden) { if (P()?.onboarded) { St.ensureDays(); St.save(); } tick(); } });

// ---------- Start ----------
if (P()?.onboarded) { St.ensureDays(); St.evaluateMilestones(); St.save(); }
render();
setInterval(tick, 30000);
if ('serviceWorker' in navigator && location.protocol !== 'file:') navigator.serviceWorker.register('sw.js').catch(() => {});
try { navigator.storage?.persist?.(); } catch { /* niets */ }
