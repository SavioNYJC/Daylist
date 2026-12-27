import { setEditing, setMinute } from './demo.js';

const $ = (s) => document.querySelector(s);
const $$ = (s) => [...document.querySelectorAll(s)];
const clamp = (n, lo = 0, hi = 1) => Math.min(hi, Math.max(lo, n));
const still = matchMedia('(prefers-reduced-motion: reduce)');
const narrow = matchMedia('(max-width: 760px)');

// Each stop is a section of the page and a time of day.
const stops = $$('[data-stop]').map((el) => ({
  el,
  inner: el.querySelector('.inner'),
  minute: Number(el.dataset.time.slice(0, 2)) * 60 + Number(el.dataset.time.slice(2)),
}));
const skies = $$('.sky div');
const views = $$('.view');
const [sun, moon, phone, device, doodles, glass] = ['.sun', '.moon', '.phone', '.device', '.doodles', '.glass'].map($);
const belts = $$('.belt');
const player = $('.player');
const playButton = $('.play');
let active = -1;

/** Places the sun or moon on an arc over the phone; [t] runs from rise to set. */
function orbit(el, t) {
  const angle = t * Math.PI;
  // Stays in the phone's column, clear of the text beside it.
  const reach = Math.min(device.offsetWidth * 0.62, phone.clientWidth / 2 + 30 - el.offsetWidth / 2);
  const x = -Math.cos(angle) * reach;
  const y = (0.35 - Math.sin(angle)) * Math.min(device.offsetHeight, phone.clientHeight) * 0.5;
  el.style.transform = `translate(${x}px, ${y}px)`;
  el.style.opacity = clamp(Math.min(t + 0.1, 1.1 - t) * 8);
}

function activate(i) {
  active = i;
  const { view, title } = stops[i].el.dataset;
  $('.title').textContent = title;
  player.classList.toggle('away', i === 0);
  $('[data-go="1"]').disabled = i === stops.length - 1;
  if (!view) return; // past the phone: it keeps its last screen
  setEditing('edit' in stops[i].el.dataset);
  for (const v of views) {
    const on = v.dataset.view === view;
    v.classList.toggle('on', on);
    v.inert = !on;
  }
}

function update() {
  const vh = innerHeight;
  // Read everything first, then write, so the browser lays out once a frame.
  const rects = stops.map((s) => s.el.getBoundingClientRect());
  // How far each stop is from centre stage, in screens (0 = in place).
  const offs = rects.map((r) => r.top / vh);
  const end = document.documentElement.scrollHeight - vh;

  let near = 0;
  offs.forEach((o, i) => { if (Math.abs(o) < Math.abs(offs[near])) near = i; });
  if (scrollY >= end - 2) near = stops.length - 1;
  if (near !== active) activate(near);

  // Time of day: eased so it lingers at each stop and hurries in between.
  const at = clamp(offs.findLastIndex((o) => o <= 0.001), 0, stops.length - 1);
  const gap = at < stops.length - 1 ? -offs[at] / (offs[at + 1] - offs[at]) : 0;
  const ease = gap * gap * (3 - 2 * gap);
  const minute = stops[at].minute + ease * ((stops[at + 1] ?? stops[at]).minute - stops[at].minute);
  $('.time').textContent = String(Math.floor(minute / 60)).padStart(2, '0') + String(Math.floor(minute % 60)).padStart(2, '0');
  $('.scrub div').style.transform = `scaleX(${clamp(scrollY / end)})`;
  setMinute(minute);
  skies.forEach((s, i) => { s.style.opacity = i <= at ? 1 : i === at + 1 ? ease : 0; });
  orbit(sun, (minute - 360) / 750);
  orbit(moon, (minute - 1170) / 720);

  stops.forEach(({ inner }, i) => {
    if (!inner) return;
    // On phones the text passes behind the phone, so it must be gone sooner.
    const away = Math.abs(offs[i]);
    const shown = clamp(1.15 - away * (narrow.matches ? 6 : 1.7));
    inner.style.opacity = shown;
    // Faded-out links must not be clickable or focusable.
    inner.style.visibility = shown ? '' : 'hidden';
    inner.style.transform = still.matches ? '' : `scale(${1 - Math.min(away, 1) * 0.18})`;
  });

  const gone = clamp(-offs[0]);
  doodles.style.opacity = clamp(1 - gone * 1.6);
  if (still.matches) return;
  doodles.style.transform = `translateY(${-gone * vh * 0.7}px) scale(${1 - gone * 0.25})`;
  const slide = offs[offs.length - 2];
  belts.forEach((b, i) => {
    const room = b.offsetWidth - innerWidth;
    b.style.transform = `translateX(${-room * clamp(i ? 0.5 + slide / 2 : 0.5 - slide / 2)}px)`;
  });
  // The hourglass is turned over as the day runs out.
  glass.style.transform = `rotate(${180 * clamp(1 - offs[offs.length - 1] * 1.4)}deg)`;
}

let queued = false;
function queue() {
  if (queued) return;
  queued = true;
  requestAnimationFrame(() => { queued = false; update(); });
}
addEventListener('scroll', queue, { passive: true });
addEventListener('resize', queue);
still.addEventListener('change', () => location.reload());

/* ---- player ---- */
let timer = 0;
function go(i) {
  stops[clamp(i, 0, stops.length - 1)].el.scrollIntoView();
}
function setPlaying(on) {
  clearInterval(timer);
  timer = 0;
  if (on) {
    const next = () => (active < stops.length - 1 ? go(active + 1) : setPlaying(false));
    if (active === stops.length - 1) go(0);
    else next();
    timer = setInterval(next, 7000);
  }
  playButton.setAttribute('aria-label', on ? 'Pause the tour' : 'Play the tour');
  playButton.firstElementChild.dataset.i = on ? '\ue47c' : '\ue4cb';
}
playButton.onclick = () => setPlaying(!timer);
$('.hero .button').onclick = (e) => { e.preventDefault(); setPlaying(true); };
for (const b of $$('[data-go]')) b.onclick = () => { setPlaying(false); go(active + Number(b.dataset.go)); };
// Scrolling, or touching the demo, takes over from the tour.
for (const type of ['wheel', 'touchmove', 'keydown']) {
  addEventListener(type, (e) => { if (timer && !player.contains(e.target)) setPlaying(false); }, { passive: true });
}
phone.addEventListener('pointerdown', () => { if (timer) setPlaying(false); });
document.addEventListener('visibilitychange', () => { if (document.hidden && timer) setPlaying(false); });

/* ---- the phone leans towards the pointer, and lies flat while in use ---- */
if (matchMedia('(hover: hover) and (pointer: fine)').matches && !still.matches) {
  addEventListener('pointermove', (e) => {
    const x = e.clientX / innerWidth - 0.5;
    const y = e.clientY / innerHeight - 0.5;
    device.style.transform = device.contains(e.target) ? '' : `rotateY(${x * 14}deg) rotateX(${-y * 8}deg)`;
  }, { passive: true });
}

player.hidden = false;
update();
