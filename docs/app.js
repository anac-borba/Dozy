const $ = (id) => document.getElementById(id);
const KEY = 'dozy';
const PACK = 14;
const HOLD = 900;
const WEEKDAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const isSample = new URLSearchParams(location.search).has('sample');
const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');

const pad = (value) => String(value).padStart(2, '0');
const keyOf = (date) => `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
const dateOf = (key) => {
  const [year, month, day] = key.split('-').map(Number);
  return new Date(year, month - 1, day);
};
const shift = (key, days) => {
  const date = dateOf(key);
  date.setDate(date.getDate() + days);
  return keyOf(date);
};
const distance = (from, to) => Math.round((dateOf(to) - dateOf(from)) / 86400000);
const mondayIndex = (key) => (dateOf(key).getDay() + 6) % 7;
const part = (date, options) => date.toLocaleDateString('en-US', options);
const dayText = (key, month = 'long') => {
  const date = dateOf(key);
  return `${part(date, { weekday: 'short' })} ${date.getDate()} ${part(date, { month })}`;
};
const timeText = (iso) => new Date(iso).toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' }).toLowerCase();

let state = isSample ? sampleState() : load() || newState();
let todayKey = keyOf(new Date());
let selected = null;
let selectedTimer;
let selectedDay = null;
let monthOffset = 0;
let progress = 0;
let frame;

function newState() {
  const today = keyOf(new Date());
  return {
    version: 1,
    start: today,
    packStart: shift(today, -mondayIndex(today)),
    taken: {},
    owner: '',
    medicine: '',
    strength: '',
    lot: '',
    expiry: '',
    stock: null,
    usedOn: null,
    sound: true,
  };
}

function sampleState() {
  const today = keyOf(new Date());
  const count = mondayIndex(today) + 7;
  const start = shift(today, -count);
  const taken = {};
  for (let i = 0; i < count; i += 1) {
    if (i !== 1) taken[shift(start, i)] = new Date(dateOf(shift(start, i)).setHours(8, (i * 7) % 23)).toISOString();
  }
  return { ...newState(), start, packStart: start, taken, owner: 'Alex', medicine: 'Exemplina', strength: '10 mg', lot: '2281A', expiry: '03/2028', stock: 18 };
}

function clean(raw) {
  const isKey = (key) => typeof key === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(key) && keyOf(dateOf(key)) === key;
  if (!raw || raw.version !== 1 || !isKey(raw.start) || !isKey(raw.packStart) || typeof raw.taken !== 'object' || !raw.taken) return null;
  const text = (value, length) => (typeof value === 'string' ? value.slice(0, length) : '');
  const entries = Object.entries(raw.taken).filter(([key, iso]) => isKey(key) && !Number.isNaN(Date.parse(iso)));
  return {
    version: 1,
    start: raw.start,
    packStart: shift(raw.packStart, -mondayIndex(raw.packStart)),
    taken: Object.fromEntries(entries),
    owner: text(raw.owner, 30),
    medicine: text(raw.medicine, 24),
    strength: text(raw.strength, 12),
    lot: text(raw.lot, 14),
    expiry: text(raw.expiry, 7),
    stock: Number.isInteger(raw.stock) && raw.stock >= 0 ? Math.min(raw.stock, 999) : null,
    usedOn: isKey(raw.usedOn) ? raw.usedOn : null,
    sound: raw.sound !== false,
  };
}

function read() {
  try {
    return clean(JSON.parse(localStorage.getItem(KEY)));
  } catch {
    return null;
  }
}

function load() {
  const saved = read();
  if (saved) return saved;
  try {
    const raw = localStorage.getItem(KEY);
    if (raw) localStorage.setItem(`${KEY}-unreadable`, raw);
  } catch {
    return null;
  }
  return null;
}

function syncTabs() {
  if (isSample) return;
  const saved = read();
  if (saved) state = saved;
}

function save() {
  if (isSample) return true;
  try {
    localStorage.setItem(KEY, JSON.stringify(state));
    return true;
  } catch {
    if (!$('ask').open) ask("Couldn't save", "This phone didn't let Dozy save. Your last change may be lost.", 'OK');
    return false;
  }
}

const todayIndex = () => distance(state.packStart, todayKey);
const isLate = (key) => (state.taken[key] || '').length === 10;
const isTaken = (key = todayKey) => key in state.taken;
const weekday = (index) => WEEKDAYS[index % 7];

function statusOf(key) {
  if (isTaken(key)) return 'taken';
  if (key === todayKey) return 'today';
  if (key > todayKey) return 'upcoming';
  return key < state.start ? 'untracked' : 'missed';
}

const slotStatus = (index) => statusOf(shift(state.packStart, index));

function streak() {
  let key = isTaken() ? todayKey : shift(todayKey, -1);
  let count = 0;
  while (isTaken(key)) {
    count += 1;
    key = shift(key, -1);
  }
  return count;
}

function longestStreak() {
  let longest = 0;
  let run = 0;
  let previous = null;
  for (const key of Object.keys(state.taken).sort()) {
    run = previous && shift(previous, 1) === key ? run + 1 : 1;
    longest = Math.max(longest, run);
    previous = key;
  }
  return longest;
}

function missedMessage(index) {
  const today = todayIndex();
  const name = weekday(index);
  const when = index === today - 1 ? 'Yesterday' : Math.floor(index / 7) < Math.floor(today / 7) ? `Last ${name}` : name;
  return [`${when} got missed.`, "Leave it. Don't take two."];
}

function todayMessage() {
  const today = todayIndex();
  const name = weekday(today);
  if (selected !== null && selected !== today) {
    const day = weekday(selected);
    const status = slotStatus(selected);
    if (status === 'missed') return missedMessage(selected);
    if (status === 'taken') return [`That's ${day} done.`, 'Nothing to do here.'];
    if (status === 'untracked') return ['That was before Dozy.', 'Nothing to catch up on.'];
    const next = Math.floor(selected / 7) > Math.floor(today / 7) ? 'next ' : '';
    return [`That's ${next}${day}'s.`, isTaken() ? "You've already had today's." : `Today is ${name}.`];
  }
  if (isTaken()) return [`That's ${name} done.`, 'Next one tomorrow.'];
  if (today > 0 && slotStatus(today - 1) === 'missed') return missedMessage(today - 1);
  return [`Time for ${name}'s pill.`, "One, and you're done."];
}

function setMessage(id, [headline, detail], animated = false) {
  const element = $(id);
  const [first, second] = element.children;
  if (element.dataset.text === headline + detail) return;
  const isFirst = !element.dataset.text;
  element.dataset.text = headline + detail;
  const apply = () => {
    first.textContent = element.dataset.text === headline + detail ? headline : first.textContent;
    second.textContent = element.dataset.text === headline + detail ? detail : second.textContent;
    element.classList.remove('changing');
  };
  if (!animated || isFirst || reducedMotion.matches) {
    apply();
  } else {
    element.classList.add('changing');
    setTimeout(apply, 150);
  }
}

const SVG = 'http://www.w3.org/2000/svg';
const slots = [];

function make(tag, className, parent, text) {
  const element = document.createElement(tag);
  if (className) element.className = className;
  if (text !== undefined) element.textContent = text;
  parent.append(element);
  return element;
}

function buildPack() {
  WEEKDAYS.forEach((name, row) => {
    make('div', 'day', $('pack'), name.slice(0, 3)).style.top = `${39 + row * 56}px`;
  });
  for (let index = 0; index < PACK; index += 1) {
    const slot = make('button', 'slot', $('pack'));
    slot.style.left = `${index < 7 ? 53 : 235}px`;
    slot.style.top = `${39 + (index % 7) * 56}px`;
    const torn = make('img', 'torn', slot);
    torn.src = `assets/Torn${index}.webp`;
    torn.alt = '';
    torn.draggable = false;
    make('div', 'pill', slot);
    const svg = document.createElementNS(SVG, 'svg');
    for (const className of ['ring', 'progress']) {
      const rect = document.createElementNS(SVG, 'rect');
      const attributes = { class: className, x: 3.5, y: 3.5, width: 93, height: 49, rx: 24.5, pathLength: 1 };
      Object.entries(attributes).forEach(([name, value]) => rect.setAttribute(name, value));
      svg.append(rect);
    }
    slot.append(svg);
    slot.addEventListener('pointerdown', (event) => {
      if (index === todayIndex()) startHold(event);
    });
    slot.addEventListener('click', (event) => {
      if (index === todayIndex() && !isTaken()) {
        if (event.detail === 0) pop();
        return;
      }
      selected = index;
      setMessage('today-message', todayMessage(), true);
      clearTimeout(selectedTimer);
      selectedTimer = setTimeout(() => {
        selected = null;
        setMessage('today-message', todayMessage(), true);
      }, 4000);
    });
    slots.push(slot);
  }
}

function setProgress(value) {
  progress = value;
  $('pack').style.setProperty('--p', value);
  document.querySelectorAll('.progress').forEach((ring) => {
    ring.style.strokeDasharray = `${value} 2`;
    ring.style.opacity = value ? 1 : 0;
  });
}

function startHold(event) {
  if (isTaken() || event.button > 0) return;
  cancelAnimationFrame(frame);
  sounds.crinkle();
  const start = performance.now();
  const tick = () => {
    const value = Math.min(1, (performance.now() - start) / HOLD);
    setProgress(value);
    if (value < 1) frame = requestAnimationFrame(tick);
    else pop();
  };
  tick();
}

function endHold() {
  sounds.hush();
  cancelAnimationFrame(frame);
  if (!progress) return;
  const from = progress;
  const start = performance.now();
  const tick = () => {
    const value = Math.min(1, (performance.now() - start) / 250);
    setProgress(from * (1 - value));
    if (value < 1) frame = requestAnimationFrame(tick);
  };
  tick();
}

function flight(from, to) {
  if (reducedMotion.matches) return () => {};
  const start = from.getBoundingClientRect();
  return () => {
    const end = to.getBoundingClientRect();
    const x = start.x - end.x;
    const y = start.y - end.y;
    to.animate(
      [
        { transform: `translate(${x}px, ${y}px)` },
        { transform: `translate(${x * 0.45}px, ${y * 0.5}px) rotate(-14deg) scale(1.12)`, offset: 0.45 },
        { transform: 'none' },
      ],
      { duration: 620, easing: 'cubic-bezier(.3,1.25,.5,1)' },
    );
  };
}

const todayPill = () => slots[todayIndex()].querySelector('.pill');

function pop() {
  syncTabs();
  refreshDay();
  if (isTaken()) return;
  const fly = flight(todayPill(), $('dock-pill'));
  sounds.hush();
  sounds.play('pop');
  setTimeout(() => sounds.play('land'), 380);
  if (navigator.vibrate) navigator.vibrate(30);
  selected = null;
  state.taken[todayKey] = new Date().toISOString();
  if (state.stock > 0) {
    state.stock -= 1;
    state.usedOn = todayKey;
  }
  setProgress(0);
  save();
  render();
  fly();
}

async function undo() {
  const key = todayKey;
  const agreed = await ask("Undo today's dose?", "Only undo if you haven't swallowed today's pill.", 'Keep as taken', "I haven't taken it. Undo");
  syncTabs();
  if (!agreed || key !== todayKey || !isTaken()) return;
  const fly = flight($('dock-pill'), todayPill());
  delete state.taken[key];
  if (state.usedOn === key && state.stock !== null) state.stock += 1;
  state.usedOn = null;
  save();
  render();
  fly();
}

const sounds = (() => {
  const Context = window.AudioContext || window.webkitAudioContext;
  const buffers = {};
  let context;
  let holding;
  if (Context) {
    context = new Context();
    for (const name of ['crinkle', 'pop', 'land']) {
      fetch(`assets/${name}.mp3`)
        .then((response) => response.arrayBuffer())
        .then((data) => context.decodeAudioData(data, (buffer) => { buffers[name] = buffer; }))
        .catch(() => {});
    }
    const wake = () => { if (context.state !== 'running') context.resume().catch(() => {}); };
    ['pointerdown', 'touchend', 'click'].forEach((name) => addEventListener(name, wake, true));
  }
  const play = (name) => {
    if (!state.sound || !buffers[name] || context.state !== 'running') return null;
    const source = context.createBufferSource();
    const gain = context.createGain();
    source.buffer = buffers[name];
    source.connect(gain);
    gain.connect(context.destination);
    source.start();
    return gain;
  };
  return {
    play,
    crinkle() { holding = play('crinkle'); },
    hush() {
      if (!holding) return;
      holding.gain.setValueAtTime(1, context.currentTime);
      holding.gain.linearRampToValueAtTime(0, context.currentTime + 0.08);
      holding = null;
    },
  };
})();

function renderToday() {
  const count = streak();
  $('avatar').textContent = (state.owner.trim()[0] || 'D').toUpperCase();
  $('date').textContent = dayText(todayKey);
  $('streak').textContent = count === 0 ? 'Start today' : count === 1 ? '1 day in a row' : `${count} days in a row`;
  setMessage('today-message', todayMessage(), true);
  const imprint = (state.strength.match(/^\d{1,3}/) || [''])[0];
  document.querySelectorAll('.pill').forEach((pill) => { pill.dataset.imprint = imprint; });
  slots.forEach((slot, index) => {
    const status = slotStatus(index);
    slot.className = `slot ${status}`;
    slot.setAttribute('aria-label', `${weekday(index)}, week ${index < 7 ? 1 : 2}: ${status === 'today' ? 'due today, press to take' : status}`);
  });
  $('pack-name').textContent = `${state.medicine} ${state.strength}`.trim() || 'Your medicine';
  $('pack-lot').textContent = state.lot && `LOT ${state.lot}`;
  $('pack-expiry').textContent = state.expiry && `EXP ${state.expiry}`;
  $('dock').classList.toggle('done', isTaken());
  $('take').disabled = isTaken();
  $('take').textContent = isTaken() ? `Taken at ${timeText(state.taken[todayKey])}` : 'Press and hold to pop it out';
}

function monthKeys() {
  const date = dateOf(todayKey);
  const year = date.getFullYear();
  const month = date.getMonth() + monthOffset;
  const days = new Date(year, month + 1, 0).getDate();
  return Array.from({ length: days }, (_, index) => keyOf(new Date(year, month, index + 1)));
}

function renderHistory() {
  const keys = monthKeys();
  const count = (status) => keys.filter((key) => statusOf(key) === status).length;
  const missed = count('missed');
  setMessage('history-message', [`${count('taken')} taken ${monthOffset ? 'that' : 'this'} month.`, missed ? `${missed} missed. It happens.` : 'None missed.']);
  $('month').textContent = part(dateOf(keys[0]), { month: 'long', year: 'numeric' });
  $('previous').disabled = keys[0] <= state.start;
  $('next').disabled = monthOffset >= 0;
  const grid = $('calendar');
  grid.replaceChildren();
  WEEKDAYS.forEach((name) => make('span', '', grid, name.slice(0, 3)));
  for (let index = 0; index < mondayIndex(keys[0]); index += 1) make('i', '', grid);
  keys.forEach((key) => {
    const status = statusOf(key);
    const cell = make('button', status, grid, Number(key.slice(8)));
    cell.setAttribute('aria-label', `${dayText(key)}, ${status}`);
    cell.setAttribute('aria-pressed', key === selectedDay);
    cell.addEventListener('click', () => {
      selectedDay = key;
      renderHistory();
    });
  });
  const labels = { taken: '', today: 'due today', upcoming: 'upcoming', missed: 'missed', untracked: 'not tracked' };
  $('detail').textContent = selectedDay
    ? `${dayText(selectedDay)}: ${isLate(selectedDay) ? 'taken, no time' : isTaken(selectedDay) ? `taken at ${timeText(state.taken[selectedDay])}` : labels[statusOf(selectedDay)]}`
    : 'Tap a day to see its time.';
  const canMark = selectedDay && statusOf(selectedDay) === 'missed';
  $('fix').hidden = !canMark && !(selectedDay && isLate(selectedDay));
  $('fix').textContent = canMark ? 'I took it' : 'Undo';
  $('current').textContent = streak();
  $('longest').textContent = longestStreak();
  $('total').textContent = Object.keys(state.taken).length;
}

function fixDay() {
  syncTabs();
  const key = selectedDay;
  if (!key) return;
  if (isLate(key)) {
    delete state.taken[key];
    if (state.stock !== null) state.stock = Math.min(999, state.stock + 1);
  } else if (statusOf(key) === 'missed') {
    state.taken[key] = key;
    if (state.stock > 0) state.stock -= 1;
  }
  save();
  render();
}

function isExpired() {
  const match = /^(\d{2})\/(\d{4})$/.exec(state.expiry);
  return Boolean(match) && new Date() >= new Date(Number(match[2]), Number(match[1]), 1);
}

function refillsMessage() {
  if (state.stock === null) return ['How many are left?', 'Add your box to start.'];
  if (state.stock === 0) return ["You're out of pills.", 'Time to restock.'];
  const last = shift(todayKey, isTaken() ? state.stock : state.stock - 1);
  return [state.stock <= 7 ? 'Running low.' : "You're stocked.", `Enough until ${dayText(last, 'short')}.`];
}

function renderRefills() {
  setMessage('refills-message', refillsMessage());
  $('stock-card').hidden = state.stock === null;
  $('stock').textContent = state.stock ?? '';
  $('less').disabled = !state.stock;
  $('lot').textContent = state.lot;
  $('expiry').textContent = state.expiry;
  $('lot-row').hidden = !state.lot;
  $('expiry-row').hidden = !state.expiry;
  $('expired').hidden = !isExpired();
  $('box-card').hidden = !state.lot && !state.expiry;
}

function renderYou() {
  const name = state.owner.trim();
  setMessage('you-message', [name ? `Hi, ${name}.` : 'Hi there.', 'All yours, only here.']);
  for (const id of ['owner', 'medicine', 'strength']) {
    if (document.activeElement !== $(id)) $(id).value = state[id];
  }
  $('sound').checked = state.sound;
  document.querySelectorAll('[data-theme-choice]').forEach((button) => button.setAttribute('aria-pressed', button.dataset.themeChoice === Theme.get()));
}

function render() {
  renderToday();
  renderHistory();
  renderRefills();
  renderYou();
}

function refreshDay() {
  todayKey = keyOf(new Date());
  const packs = Math.floor(todayIndex() / PACK);
  if (packs) {
    state.packStart = shift(state.packStart, packs * PACK);
    save();
  }
}

function checkDay() {
  if (document.hidden || todayKey === keyOf(new Date())) return;
  endHold();
  selected = null;
  selectedDay = null;
  monthOffset = 0;
  refreshDay();
  render();
}

function ask(title, text, no, yes) {
  $('ask-title').textContent = title;
  $('ask-text').textContent = text;
  $('ask-no').textContent = no;
  $('ask-yes').textContent = yes || '';
  $('ask-yes').hidden = !yes;
  return openDialog('ask').then((value) => value === 'yes');
}

function openDialog(id) {
  const dialog = $(id);
  dialog.returnValue = '';
  if (!dialog.open) dialog.showModal();
  return new Promise((resolve) => {
    dialog.addEventListener('close', () => resolve(dialog.returnValue), { once: true });
  });
}

async function shareFile(name, type, text) {
  const file = new File([text], name, { type });
  if (navigator.canShare && navigator.canShare({ files: [file] })) {
    try {
      await navigator.share({ files: [file] });
      return;
    } catch (error) {
      if (error.name === 'AbortError') return;
    }
  }
  const link = document.createElement('a');
  link.href = URL.createObjectURL(file);
  link.download = name;
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 60000);
}

function historyCsv() {
  const first = Object.keys(state.taken).concat(state.start).sort()[0];
  const days = Math.max(0, distance(first, todayKey));
  const rows = Array.from({ length: days + 1 }, (_, index) => {
    const key = shift(first, index);
    return `${key},${statusOf(key)},${isTaken(key) && !isLate(key) ? timeText(state.taken[key]) : ''}`;
  });
  return ['Date,Status,Time', ...rows].join('\n');
}

async function restore(file) {
  let restored = null;
  try {
    restored = clean(JSON.parse(await file.text()));
  } catch {
    restored = null;
  }
  if (!restored) {
    await ask("That's not a Dozy backup", 'Nothing was changed.', 'OK');
    return;
  }
  if (!(await ask('Restore this backup?', 'It replaces everything Dozy has on this phone.', 'Cancel', 'Replace'))) return;
  state = restored;
  refreshDay();
  save();
  render();
}

function showTab(tab) {
  document.querySelectorAll('main > section').forEach((section) => { section.hidden = section.id !== tab; });
  document.querySelectorAll('nav button').forEach((button) => {
    if (button.dataset.tab === tab) button.setAttribute('aria-current', 'page');
    else button.removeAttribute('aria-current');
  });
  scrollTo(0, 0);
}

function bind() {
  document.querySelectorAll('nav button').forEach((button) => button.addEventListener('click', () => showTab(button.dataset.tab)));
  $('take').addEventListener('pointerdown', startHold);
  $('take').addEventListener('click', (event) => { if (event.detail === 0) pop(); });
  ['pointerup', 'pointercancel', 'blur'].forEach((name) => addEventListener(name, endHold));
  addEventListener('contextmenu', (event) => { if (!event.target.closest('input, a')) event.preventDefault(); });
  $('undo').addEventListener('click', undo);
  $('previous').addEventListener('click', () => { monthOffset -= 1; selectedDay = null; renderHistory(); });
  $('next').addEventListener('click', () => { monthOffset += 1; selectedDay = null; renderHistory(); });
  $('fix').addEventListener('click', fixDay);
  document.querySelectorAll('[data-theme-choice]').forEach((button) => button.addEventListener('click', () => {
    Theme.set(button.dataset.themeChoice);
    renderYou();
  }));
  const step = (amount) => {
    syncTabs();
    state.stock = Math.min(999, Math.max(0, state.stock + amount));
    save();
    renderRefills();
  };
  $('less').addEventListener('click', () => step(-1));
  $('more').addEventListener('click', () => step(1));
  $('new-box').addEventListener('click', async () => {
    $('box-count').value = 30;
    $('box-lot').value = '';
    $('box-expiry').value = '';
    if ((await openDialog('box')) !== 'add') return;
    syncTabs();
    const count = Math.max(0, Math.round(Number($('box-count').value)) || 0);
    state.stock = Math.min(999, (state.stock || 0) + count);
    state.lot = $('box-lot').value.trim();
    state.expiry = $('box-expiry').value.trim();
    save();
    render();
  });
  $('box-expiry').addEventListener('input', (event) => {
    const digits = event.target.value.replace(/\D/g, '').slice(0, 6);
    event.target.value = digits.length > 2 ? `${digits.slice(0, 2)}/${digits.slice(2)}` : digits;
  });
  for (const id of ['owner', 'medicine', 'strength']) {
    $(id).addEventListener('input', () => {
      syncTabs();
      state[id] = $(id).value;
      save();
      render();
    });
  }
  $('sound').addEventListener('change', () => {
    state.sound = $('sound').checked;
    save();
  });
  $('export').addEventListener('click', () => shareFile('dozy-history.csv', 'text/csv', historyCsv()));
  $('backup').addEventListener('click', () => shareFile('dozy-backup.json', 'application/json', JSON.stringify(state)));
  $('restore').addEventListener('click', () => $('file').click());
  $('file').addEventListener('change', async () => {
    const [file] = $('file').files;
    if (file) await restore(file);
    $('file').value = '';
  });
  $('erase').addEventListener('click', async () => {
    if (!(await ask('Delete all data?', "Your history, stock and settings will be erased. This can't be undone.", 'Cancel', 'Delete everything'))) return;
    state = newState();
    save();
    render();
    showTab('today');
    start();
  });
  addEventListener('storage', (event) => {
    if (event.key !== KEY) return;
    syncTabs();
    refreshDay();
    render();
  });
  document.addEventListener('visibilitychange', checkDay);
  setInterval(checkDay, 20000);
}

async function start() {
  if (isSample || state.medicine) return;
  const isInstalled = navigator.standalone || matchMedia('(display-mode: standalone)').matches;
  if ('standalone' in navigator && !isInstalled) {
    await openDialog('install');
  }
  for (const id of ['owner', 'medicine', 'strength']) $(`setup-${id}`).value = state[id];
  await openDialog('setup');
  for (const id of ['owner', 'medicine', 'strength']) state[id] = $(`setup-${id}`).value.trim();
  save();
  render();
}

$('stay').addEventListener('click', () => $('install').close());
buildPack();
setProgress(0);
bind();
refreshDay();
render();
showTab('today');
start();
if (navigator.storage && navigator.storage.persist && !isSample) navigator.storage.persist().catch(() => {});
if ('serviceWorker' in navigator) navigator.serviceWorker.register('sw.js').catch(() => {});
