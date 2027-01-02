import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { createRequire } from 'node:module';
import { extname, join } from 'node:path';
import { after, before, test } from 'node:test';
import { chromium } from 'playwright-core';

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.webp': 'image/webp', '.png': 'image/png', '.woff2': 'font/woff2', '.mp3': 'audio/mpeg', '.webmanifest': 'application/manifest+json' };
const docs = new URL('../docs/', import.meta.url).pathname;
let server;
let browser;
let url;

before(async () => {
  server = createServer(async (request, response) => {
    const path = new URL(request.url, 'http://x').pathname.replace(/\/$/, '/index.html');
    try {
      const body = await readFile(join(docs, path));
      response.writeHead(200, { 'content-type': TYPES[extname(path)] ?? 'application/octet-stream' }).end(body);
    } catch {
      response.writeHead(404).end();
    }
  });
  await new Promise((resolve) => server.listen(0, resolve));
  url = `http://localhost:${server.address().port}/`;
  browser = await chromium.launch({ executablePath: process.env.CHROME_PATH ?? '/usr/bin/google-chrome' });
});
after(async () => {
  await browser.close();
  server.close();
});

const saved = (extra = {}) => ({ version: 1, start: '2026-12-20', packStart: '2026-12-14', taken: {}, owner: 'Ana', medicine: 'Exemplina', strength: '10 mg', lot: '', expiry: '', stock: 10, usedOn: null, sound: false, ...extra });
const stored = (page, key = 'dozy') => page.evaluate((name) => JSON.parse(localStorage.getItem(name)), key);

async function open({ state, at = '2026-12-25T09:00:00', ...options } = {}) {
  const context = await browser.newContext({ timezoneId: 'America/Sao_Paulo', serviceWorkers: 'block', bypassCSP: true, ...options });
  if (state !== undefined) {
    const first = await context.newPage();
    await first.route('**/app.js', (route) => route.fulfill({ body: '', contentType: 'text/javascript' }));
    await first.goto(url);
    await first.evaluate((text) => localStorage.setItem('dozy', text), typeof state === 'string' ? state : JSON.stringify(state));
    await first.close();
  }
  const errors = [];
  const tab = async () => {
    const page = await context.newPage();
    page.on('pageerror', (error) => errors.push(error.message));
    await page.clock.install({ time: new Date(`${at}-03:00`) });
    await page.goto(url);
    return page;
  };
  return { context, errors, tab, page: await tab() };
}

async function until(page, check) {
  let last;
  for (let i = 0; i < 40; i += 1) {
    last = await stored(page).catch(() => ({}));
    if (check(last)) return last;
    await new Promise((resolve) => setTimeout(resolve, 50));
  }
  return last;
}

const take = async (page) => {
  await page.locator('#take').hover();
  await page.mouse.down();
  await page.clock.runFor(1200);
  await page.mouse.up();
};

test('a held pill is saved, counted and can be undone', async () => {
  const { page, errors, context } = await open({ state: saved() });
  await take(page);
  assert.match(await page.textContent('#take'), /^Taken at 9:00\sam$/);
  let state = await stored(page);
  assert.deepEqual([Object.keys(state.taken), state.stock], [['2026-12-25'], 9]);
  await page.click('#undo');
  await page.click('#ask-yes');
  state = await until(page, ({ stock }) => stock === 10);
  assert.deepEqual([Object.keys(state.taken), state.stock], [[], 10]);
  assert.deepEqual(errors, []);
  await context.close();
});

test('letting go early does not take the pill', async () => {
  const { page, context } = await open({ state: saved() });
  await page.locator('#take').hover();
  await page.mouse.down();
  await page.clock.runFor(500);
  await page.mouse.up();
  await page.clock.runFor(2000);
  assert.deepEqual((await stored(page)).taken, {});
  await context.close();
});

test('a pill taken in one tab is taken in the other', async () => {
  const { page: first, tab, context } = await open({ state: saved() });
  const second = await tab();
  await take(first);
  await second.locator('#take', { hasText: 'Taken at' }).waitFor({ timeout: 3000 });
  await take(second).catch(() => {});
  assert.equal((await stored(second)).stock, 9);
  await second.click('nav [data-tab=refills]');
  await second.click('#more');
  const state = await stored(second);
  assert.deepEqual([Object.keys(state.taken), state.stock], [['2026-12-25'], 10]);
  await context.close();
});

test('data that cannot be read is kept, not erased', async () => {
  for (const text of ['{broken', JSON.stringify({ ...saved(), version: 2 })]) {
    const { page, context } = await open({ state: text });
    await page.fill('#setup-medicine', 'New');
    await page.click('#setup .primary');
    assert.equal((await until(page, (state) => state.medicine === 'New')).medicine, 'New');
    assert.equal(await page.evaluate(() => localStorage.getItem('dozy-unreadable')), text);
    await context.close();
  }
});

test('a new day and a new pack start on their own', async () => {
  const { page, context } = await open({ state: saved({ taken: { '2026-12-25': '2026-12-25T12:00:00.000Z' } }), at: '2026-12-25T23:59:30' });
  assert.match(await page.textContent('#take'), /Taken/);
  await page.clock.runFor(60000);
  assert.match(await page.textContent('#take'), /Press and hold/);
  assert.match(await page.textContent('#date'), /Sat 26/);
  await page.clock.setSystemTime(new Date('2026-12-28T09:00:00-03:00'));
  await page.clock.runFor(21000);
  assert.equal((await stored(page)).packStart, '2026-12-28');
  await context.close();
});

test('a backup restores everything, and any other file changes nothing', async () => {
  const { page, context } = await open({ state: saved() });
  await page.click('nav [data-tab=you]');
  const file = (text) => ({ name: 'backup.json', mimeType: 'application/json', buffer: Buffer.from(text) });
  for (const text of ['', '[]', 'null', '{"version":1}', JSON.stringify(saved({ start: '2026-02-31' }))]) {
    await page.setInputFiles('#file', file(text));
    await page.locator('#ask-title', { hasText: 'not a Dozy backup' }).waitFor();
    await page.click('#ask-no');
    await page.locator('#ask').waitFor({ state: 'hidden' });
  }
  assert.equal((await stored(page)).medicine, 'Exemplina');
  await page.setInputFiles('#file', file(JSON.stringify(saved({ medicine: 'Other', stock: -4, taken: { nope: 1, '2026-12-24': '2026-12-24T11:00:00Z' } }))));
  await page.click('#ask-yes');
  const state = await until(page, ({ medicine }) => medicine === 'Other');
  assert.deepEqual([state.medicine, state.stock, Object.keys(state.taken)], ['Other', null, ['2026-12-24']]);
  await context.close();
});

test('a full phone says so instead of pretending to save', async () => {
  const { page, context } = await open({ state: saved() });
  await page.evaluate(() => { Storage.prototype.setItem = () => { throw new DOMException('full', 'QuotaExceededError'); }; });
  await take(page);
  await page.locator('#ask-title', { hasText: "Couldn't save" }).waitFor();
  await context.close();
});

test('a forgotten day can be marked later and put back', async () => {
  const { page, context, errors } = await open({ state: saved() });
  await page.click('nav [data-tab=history]');
  await page.click('#calendar [aria-label^="Thu 24"]');
  await page.click('#fix');
  assert.equal(await page.textContent('#detail'), 'Thu 24 December: taken, no time');
  let state = await stored(page);
  assert.deepEqual([state.taken, state.stock], [{ '2026-12-24': '2026-12-24' }, 9]);
  await page.reload();
  await page.click('nav [data-tab=history]');
  await page.click('#calendar [aria-label^="Thu 24"]');
  await page.click('#fix');
  state = await stored(page);
  assert.deepEqual([state.taken, state.stock], [{}, 10]);
  await page.click('#calendar [aria-label^="Fri 25"]');
  assert.equal(await page.isVisible('#fix'), false);
  assert.deepEqual(errors, []);
  await context.close();
});

test('the appearance follows the phone until one is chosen', async () => {
  const { page, context } = await open({ state: saved(), colorScheme: 'dark' });
  const theme = () => page.evaluate(() => document.documentElement.dataset.theme);
  assert.equal(await theme(), 'dark');
  await page.click('nav [data-tab=you]');
  await page.click('[data-theme-choice=light]');
  await page.reload();
  assert.equal(await theme(), 'light');
  await context.close();
});

test('nothing on the page blurs what is behind it', async () => {
  const css = await readFile(join(docs, 'style.css'), 'utf8');
  assert.doesNotMatch(css, /blur\(/);
});

for (const colorScheme of ['light', 'dark']) test(`every screen passes axe on a phone, ${colorScheme}`, async () => {
  const axe = await readFile(createRequire(import.meta.url).resolve('axe-core/axe.min.js'), 'utf8');
  const { page, context } = await open({ state: saved({ lot: '1A', expiry: '01/2020', taken: { '2026-12-24': '2026-12-24T11:00:00Z' } }), viewport: { width: 390, height: 844 }, colorScheme });
  await page.evaluate(axe);
  const problems = [];
  for (const tab of ['today', 'history', 'refills', 'you']) {
    await page.click(`nav [data-tab=${tab}]`);
    if (tab === 'history') await page.click('#calendar .missed');
    const found = await page.evaluate(() => window.axe.run(document, { runOnly: ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa'] }));
    found.violations.forEach((v) => v.nodes.forEach((n) => problems.push(`${tab}: ${v.id} ${n.target}`)));
  }
  assert.deepEqual(problems, []);
  await context.close();
});
