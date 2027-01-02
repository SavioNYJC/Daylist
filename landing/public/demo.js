// Working miniatures of the app's screens, shown inside the phone.
const $ = (view) => document.querySelector(`.view[data-view="${view}"]`);
const status = document.querySelector('[role="status"]');
const clock = (min) => String(Math.floor(min / 60) % 24).padStart(2, '0') + String(Math.floor(min % 60)).padStart(2, '0');
const span = (e) => `${clock(e.start)} – ${clock(e.end)}`;
const ic = (glyph, color) => `<i class="ic" data-i="${glyph}"${color ? ` data-c="${color}"` : ''} aria-hidden="true"></i>`;
// Colours are set from script because the site's security policy blocks style="".
const paint = (root) => root.querySelectorAll('[data-c]').forEach((i) => { i.style.color = i.dataset.c; });

/** The app's header: round buttons, then the small line above the title. */
const bar = (title, { small = '', action = '', art = '' } = {}) => `<div class="bar${art && ' blue'}">${art}
  <span class="round">${ic('\ue15e')}</span>${action && `<span class="round action">${action}</span>`}<small>${small}</small><b>${title}</b></div>`;

const CHECK = '\ue156';
let events = [
  { name: 'Morning run', glyph: '\ue1e1', color: '#16867d', start: 450, end: 495, done: true, place: 'Riverside path', notes: 'Easy pace, 5 km.' },
  { name: 'Coffee with Sam', glyph: '\ue38d', color: '#b36a1e', start: 540, end: 585, done: true, place: 'Corner café', notes: 'Bring back the book.' },
  { name: 'Design lecture', glyph: '\ue559', color: '#7253af', start: 600, end: 705, done: false, place: 'Room 2.14', notes: 'Hand in the sketches.' },
  { name: 'Study', glyph: '\ue0ef', color: '#7253af', start: 780, end: 870, done: false, place: 'Central Library, Level 3', notes: 'Finish chapter 4, then the practice questions.' },
  { name: 'Groceries', glyph: '\ue395', color: '#37844f', start: 1020, end: 1065, done: false, place: 'Market Street', notes: 'Pasta, basil, tomatoes.' },
  { name: 'Dinner', glyph: '\ue1d0', color: '#b36a1e', start: 1140, end: 1230, done: false, place: 'Home', notes: 'Maya is bringing dessert.' },
];
const study = events[3];
let minute = 0;
/** How far through [e] the page's clock is, from 0 to 1. */
const progress = (e) => Math.min(1, Math.max(0, (minute - e.start) / (e.end - e.start)));

/* ---- playlist: tick events off, or reorder them ---- */
const list = $('list');
list.innerHTML = `${bar("Today's playlist", { small: '27 December', action: ic('\ue21a') })}
  <ul class="list" role="list"></ul><div class="done-bar"><span></span><div></div></div>
  <div class="dock" aria-hidden="true"><div class="playing"><span><b></b><span></span></span>
  ${ic('\ue5be')}<span class="go">${ic('\ue4cb')}</span>${ic('\ue5bd')}<div></div></div></div>`;
const ul = list.querySelector('ul');
for (const [n, e] of events.entries()) {
  const row = document.createElement('li');
  row.className = 'row';
  row.style.setProperty('--n', n);
  row.innerHTML = `<button type="button" class="mark">${ic(e.glyph)}<span><b>${e.name}</b><span class="when"></span></span></button>
    <button type="button" class="handle" aria-label="Move ${e.name}. Drag, or press the up and down keys."></button>`;
  e.row = row;
  row.querySelector('.mark').onclick = () => toggle(e);
  const handle = row.querySelector('.handle');
  handle.onpointerdown = (down) => drag(down, e);
  handle.onkeydown = (key) => {
    const by = { ArrowUp: -1, ArrowDown: 1 }[key.key];
    if (!by) return;
    key.preventDefault(); // the page would scroll away
    const from = events.indexOf(e);
    move(from, from + by);
    settle(e);
  };
  ul.append(row);
}

function renderList() {
  events.forEach((e, i) => {
    const mark = e.row.querySelector('.mark');
    const icon = mark.querySelector('.ic');
    e.row.style.setProperty('--i', i);
    e.row.classList.toggle('done', e.done);
    mark.setAttribute('aria-pressed', e.done);
    icon.dataset.i = e.done ? CHECK : e.glyph;
    icon.style.color = e.done ? '#37844f' : e.color;
    e.row.querySelector('.when').textContent = span(e);
  });
  const part = events.filter((e) => e.done).length / events.length;
  list.querySelector('.done-bar span').textContent = `${Math.round(part * 100)}%`;
  list.querySelector('.done-bar div').style.setProperty('--f', part);
  renderDock();
}

/** The card under the playlist: the event on now, or else the next one. */
function renderDock() {
  const e = events.find((each) => minute < each.end) ?? events.at(-1);
  const dock = list.querySelector('.playing');
  dock.querySelector('b').textContent = e.name;
  dock.querySelector('b + span').textContent = span(e);
  dock.querySelector('div').style.setProperty('--f', progress(e));
}

function toggle(e) {
  e.done = !e.done;
  const mark = e.row.querySelector('.mark');
  mark.classList.remove('pop');
  void mark.offsetWidth; // restart the animation
  mark.classList.add('pop');
  renderList();
  renderNow();
}

/** Same rule as the app: events run back to back from the first start time. */
export function reorder(items, from, to) {
  const next = [...items];
  next.splice(to, 0, ...next.splice(from, 1));
  let start = Math.min(...items.map((e) => e.start));
  for (const e of next) {
    const length = e.end - e.start;
    e.start = start;
    e.end = start += length;
  }
  return next;
}

function move(from, to) {
  if (to < 0 || to >= events.length || from === to) return;
  events = reorder(events, from, to);
  renderList();
}

/** Puts the page order back in step with what's shown, for screen readers. */
function settle(moved) {
  // Move the others around the moved row, so it keeps keyboard focus.
  const at = events.indexOf(moved);
  events.slice(0, at).forEach((e) => moved.row.before(e.row));
  events.slice(at + 1).reverse().forEach((e) => moved.row.after(e.row));
  status.textContent = `${moved.name} is now ${at + 1} of ${events.length}, ${span(moved)}`;
  renderNow();
}

function drag(down, e) {
  if (down.button) return;
  down.preventDefault();
  const handle = down.currentTarget;
  const step = e.row.offsetHeight * (100 / 92);
  const from = events.indexOf(e);
  handle.setPointerCapture(down.pointerId);
  e.row.classList.add('held');
  // Where the finger is and which slot the row is in, both from the start point.
  handle.onpointermove = (m) => {
    const dy = Math.max(-from * step, Math.min((events.length - 1 - from) * step, m.clientY - down.clientY));
    move(events.indexOf(e), from + Math.round(dy / step));
    e.row.style.setProperty('--dy', `${dy - (events.indexOf(e) - from) * step}px`);
  };
  handle.onlostpointercapture = () => {
    handle.onpointermove = handle.onlostpointercapture = null;
    e.row.classList.remove('held');
    e.row.style.removeProperty('--dy');
    settle(e);
  };
}

export function setEditing(on) {
  list.classList.toggle('editing', on);
  for (const e of events) e.row.querySelector('.mark').disabled = on;
}

/* ---- now playing: follows the page's clock ---- */
const now = $('now');
now.innerHTML = `${bar('Now Playing', { action: ic('\ue21a', '#b36a1e') })}<div class="now">
  <h3></h3><p class="place">${ic('\ue3ab')}<span></span></p><div class="art">${ic('')}</div>
  <div class="span"><span></span><div><i></i></div><span></span></div>
  <div class="keys"><button type="button" data-by="-1" aria-label="Previous event">${ic('\ue5be', '#7253af')}</button>
  <button type="button" class="finish">${ic('\ue15a')}<span></span></button>
  <button type="button" data-by="1" aria-label="Next event">${ic('\ue5bd', '#167d95')}</button></div>
  <div class="notes-card"><b>Notes</b><p></p></div></div>`;
paint(now);
const card = now.querySelector('.now');
let current = study;

function renderNow() {
  const q = (s) => card.querySelector(s);
  const art = q('.art .ic');
  q('h3').textContent = current.name;
  q('.place span').textContent = current.place;
  q('.notes-card p').textContent = current.notes;
  art.dataset.i = current.glyph;
  art.style.color = current.color;
  q('.span span:first-child').textContent = clock(current.start);
  q('.span span:last-child').textContent = clock(current.end);
  q('.finish span').textContent = current.done ? 'Undo' : 'Mark as done';
  setMinute(minute);
}

/** Moves the event's progress bar to the given minute of the day. */
export function setMinute(min) {
  minute = min;
  const part = progress(current);
  card.querySelector('.span div').style.setProperty('--f', part);
  // Like the app, the time above the bar only shows while the event is on.
  card.querySelector('.span i').textContent = part > 0 && part < 1 ? clock(min) : '';
  renderDock();
}

for (const b of card.querySelectorAll('[data-by]')) {
  b.onclick = () => {
    const by = Number(b.dataset.by);
    current = events[(events.indexOf(current) + by + events.length) % events.length];
    card.style.setProperty('--dir', by);
    card.classList.remove('swap');
    void card.offsetWidth; // restart the animation
    card.classList.add('swap');
    renderNow();
    status.textContent = `${current.name}, ${span(current)}`;
  };
}
card.querySelector('.finish').onclick = () => toggle(current);

/* ---- blend: two people's days ---- */
const run = ['Morning run', '\ue1e1', '#16867d'];
const days = [
  ['Sun', 27, [[...run, 450, 495], ['Coffee', '\ue38d', '#b36a1e', 540, 585], ['Study', '\ue0ef', '#7253af', 780, 870], ['Dinner', '\ue1d0', '#b36a1e', 1140, 1230]],
    [['Yoga', '\ue56f', '#7253af', 480, 540], ['Work shift', '\ue6f2', '#3f67c8', 600, 810], ['Groceries', '\ue395', '#37844f', 1020, 1065], ['Dinner', '\ue1d0', '#b36a1e', 1140, 1230]]],
  ['Mon', 28, [['Lecture', '\ue559', '#7253af', 540, 660], ['Gym', '\ue28d', '#37844f', 1020, 1080], ['Call home', '\ue4a2', '#3f67c8', 1200, 1230]],
    [['Train', '\ue675', '#167d95', 480, 525], ['Work shift', '\ue6f2', '#3f67c8', 540, 1020], ['Football', '\ue5f2', '#37844f', 1110, 1200]]],
  ['Tue', 29, [['Lunch', '\ue3c2', '#b36a1e', 660, 750], ['Laundry', '\ue167', '#16867d', 840, 900], ['Movie', '\ue40d', '#7253af', 1200, 1320]],
    [['Dog walk', '\ue4a1', '#37844f', 540, 600], ['Lunch', '\ue3c2', '#b36a1e', 660, 750], ['Movie', '\ue40d', '#7253af', 1200, 1320]]],
];
const blend = $('blend');
blend.innerHTML = `${bar('You + Maya', { action: ic('\ue1bb', '#ba1a1a'), art: ic('\ue380') + ic('\ue415') })}<div class="days">${days
  .map(([d, n]) => `<button type="button">${d}<b>${n}</b></button>`).join('')}</div>
  <div class="date"><b></b><span></span></div><div class="pair"></div>`;
paint(blend);
const chips = [...blend.querySelectorAll('.days button')];

function showDay(at) {
  chips.forEach((c, i) => c.setAttribute('aria-pressed', i === at));
  blend.querySelector('.date b').textContent = { Sun: 'Sunday', Mon: 'Monday', Tue: 'Tuesday' }[days[at][0]];
  blend.querySelector('.date span').textContent = `December ${days[at][1]}`;
  const side = (title, items, from) => `<div><h3>${title}</h3>${items.map(([name, glyph, color, start, end], n) =>
    `<div class="card" data-from="${from}" data-n="${n}">${ic(glyph, color)}<b>${name}</b>${span({ start, end })}</div>`).join('')}</div>`;
  const pair = blend.querySelector('.pair');
  pair.innerHTML = side('Your day', days[at][2], '-110%') + side("Maya's day", days[at][3], '110%');
  for (const c of pair.querySelectorAll('.card')) {
    c.style.setProperty('--from', c.dataset.from);
    c.style.setProperty('--n', c.dataset.n);
  }
  paint(pair);
}
chips.forEach((c, i) => { c.onclick = () => showDay(i); });

/* ---- icon belts ---- */
const belts = [
  [['Gym', '\ue28d', '#37844f'], ['Flight home', '\ue297', '#3f67c8'], ['Vet visit', '\ue4a1', '#37844f'], ['Band practice', '\ue415', '#b0447b'], ['Lunch', '\ue3c2', '#b36a1e'], ['Football', '\ue5f2', '#37844f'], ['Podcast', '\ue2ff', '#7253af'], ['Movie night', '\ue40d', '#7253af'], ['Morning run', '\ue1e1', '#16867d']],
  [['Lecture', '\ue559', '#7253af'], ['Train to town', '\ue675', '#167d95'], ['Team meeting', '\ue2ee', '#16867d'], ['Check-up', '\ue3d8', '#c65353'], ['Yoga', '\ue56f', '#7253af'], ['Clean the kitchen', '\ue167', '#16867d'], ['Deep work', '\ue367', '#3f67c8'], ['Bike ride', '\ue1d2', '#37844f'], ['Call home', '\ue4a2', '#3f67c8']],
];
document.querySelectorAll('.belt').forEach((belt, i) => {
  belt.innerHTML = belts[i].map(([name, glyph, color]) => `<span>${ic(glyph, color)}${name}</span>`).join('');
  paint(belt);
});

renderList();
renderNow();
showDay(0);
