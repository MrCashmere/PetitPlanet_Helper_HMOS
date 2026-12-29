import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { setImmediate } from 'node:timers/promises';
import { runInNewContext } from 'node:vm';

const sources = ['AppSettingsStore', 'PlanetCodeStore', 'PlanetGiftStore'].map(name =>
  readFileSync(new URL('../../entry/src/main/ets/storage/' + name + '.ets', import.meta.url), 'utf8')
    .replace(/^import .*$/gm, '').replace('export class', 'class')
).join('\n');
const script = stripTypeScriptTypes(sources) + '\n;({AppSettingsStore,PlanetCodeStore,PlanetGiftStore})';
const person = { name: '测试', markable: () => ['A', 'B', 'C'] };

function fixture(initial = '["A"]', openFailures = 0, catalog = ['A','B','C'].map(code => ({code}))) {
  const keys = ['svCodes.v1', 'svGift.v1.测试'];
  const disk = new Map(initial === null ? [] : keys.map(key => [key, initial]));
  const memory = new Map(disk);
  const ui = new Map([['usedCodes', initial === null ? [] : ['A']], ['giftRevision', 0]]);
  const timers = new Map();
  let nextTimer = 1;
  const control = { opens: 0, recovered: 0, fail: '', failPutKey: '', failDeleteKey: '', barrier: null, writes: 0, flushes: 0, flushHook: null };
  const prefs = {
    hasSync: key => memory.has(key),
    getSync(key, fallback) {
      if (control.fail === 'read') throw Error('read');
      return memory.has(key) ? memory.get(key) : fallback;
    },
    putSync(key, raw) {
      if (control.fail === 'put' || control.failPutKey === key) throw Error('put');
      control.writes++;
      memory.set(key, raw);
    },
    deleteSync(key) {
      if (control.fail === 'delete' || control.failDeleteKey === key) throw Error('delete');
      memory.delete(key);
    },
    async flush() {
      control.flushes++;
      if (control.flushHook) await control.flushHook();
      if (control.barrier) await control.barrier;
      if (control.fail === 'flush') throw Error('flush');
      disk.clear();
      memory.forEach((value, key) => disk.set(key, value));
    }
  };
  const stores = runInNewContext(script, {
    preferences: { getPreferencesSync() {
      if (++control.opens <= openFailures) throw Error('open');
      return prefs;
    } }, Logger: { warn() {} },
    AppStorage: { get: key => ui.get(key), setOrCreate: (key, val) => ui.set(key, val) },
    PLANET_CODES: catalog,
    setTimeout(cb) { const id = nextTimer++; timers.set(id, cb); return id; },
    clearTimeout(id) { timers.delete(id); }
  });
  stores.AppSettingsStore.init({}, () => control.recovered++);
  return { ...stores, control, ui, memory, disk, timers };
}

{
  const model = readFileSync(new URL('../../entry/src/main/ets/models/PlanetCodes.ets', import.meta.url), 'utf8');
  const catalog = runInNewContext(stripTypeScriptTypes(model.replace(/\bexport /g, '') + '\nPLANET_CODES'));
  const added = [
    'ABP43HSNWSGE', 'QB6TGE3Q4R4V', 'PEPXMAS1225', 'PTPLCOZYGIFT',
    '9ANAGW395R5Z', 'PTPL1204MIRALA', 'PTPL1204WINX', 'PTPL1204PLANET',
    'PTPL1204LOOPY', 'PTPL1204LIFESIM', 'PTPL1204GA', 'PTPL1204LIFE3'
  ];
  const all = [...catalog].map(row => row.code);
  assert.equal(new Set(all.map(code => code.toUpperCase())).size, 34);
  assert.deepEqual(all.filter(code => added.includes(code)), added);
  const previous = all.filter(code => !added.includes(code));
  const keys = previous.join('\n');
  assert.equal(createHash('sha256').update(keys).digest('hex'),
    'f8bf4eb759890b050f89d6ef53cf9a082edc8eff9668b17d1dc30c0bd6567429', '保留原有 22 个码值及顺序');
  const domestic = [...catalog].filter(row => row.region === '国服');
  assert.equal(domestic.length, 16);
  assert.equal(catalog.filter(row => row.region === '国际服').length, 18);
  assert.equal(catalog.filter(row => row.expiry === '效期未确认').length, 20);
  const gift = domestic.find(row => row.code === 'ABP43HSNWSGE');
  assert.equal(gift.reward, '露芽*60');
  assert.equal(gift.expiry, '至 2026.12.31 23:59（北京时间）');
  const upgrade = fixture(JSON.stringify(previous), 0, catalog);
  const used = [...upgrade.PlanetCodeStore.used()];
  assert.deepEqual(used, previous);
  assert.equal(upgrade.control.writes, 0);
  assert.deepEqual(all.filter(code => !used.includes(code)), added);
  await upgrade.PlanetCodeStore.toggle(gift.code, true);
  const reopened = fixture(upgrade.disk.get('svCodes.v1'), 0, catalog);
  assert.deepEqual([...reopened.PlanetCodeStore.used()], all.filter(code => used.includes(code) || code === gift.code));
  const preview = catalog.find(row => row.code === 'XBGD1204');
  assert.equal(preview.expiry, '至 2027.01.03 10:00（北京时间）');
  assert.equal(preview.reward, '奇物海哨*10');
  assert.equal(preview.region, '国服');
  assert.equal(catalog.find(row => row.code === 'PTPL1204').expiry, preview.expiry);
  assert.equal(catalog.find(row => row.code === 'XBGDGOGO').expiry, '至 2027.01.05 23:59（北京时间）');
  assert.equal(catalog.find(row => row.code === 'XBGD1204CC').expiry, '效期未确认');
  const saved = ['XBGD1204', 'XBGDtapHP', 'PTPL1204'];
  const { PlanetCodeStore, control } = fixture(JSON.stringify(saved), 0, catalog);
  assert.deepEqual([...PlanetCodeStore.used()], saved, '新版按原码值读回已用记录，不与同前缀码混淆');
  const expired = catalog.filter(row => row.isExpired(Date.UTC(2027, 0, 3, 2)));
  assert.deepEqual([...expired].filter(row => PlanetCodeStore.used().includes(row.code)).map(row => row.code),
    ['XBGD1204', 'PTPL1204'], '失效只改变归类，已使用记录仍可读回');
  assert.equal(control.writes, 0);
  assert.deepEqual([...await PlanetCodeStore.toggle('XBGD1204CC', true)], [saved[0], 'XBGD1204CC', ...saved.slice(1)]);
}

for (const target of ['codes', 'gifts']) {
  const { control, disk, memory, PlanetCodeStore: codes, PlanetGiftStore: gifts } = fixture();
  const key = target === 'codes' ? 'svCodes.v1' : 'svGift.v1.测试';
  const read = () => target === 'codes' ? codes.used() : gifts.read(person);
  const toggle = item => target === 'codes' ? codes.toggle(item) : gifts.toggle(person, item);
  assert.deepEqual([...read()], ['A']);
  control.fail = 'read';
  assert.deepEqual([...read()], ['A'], target + ' 重入读取失败保留上次确认值');
  await assert.rejects(toggle('B'));
  control.fail = '';
  const committed = await toggle('B');
  committed.length = 0;
  control.fail = 'read';
  assert.deepEqual([...read()], ['A', 'B'], target + ' 缓存独立于写入返回值');
  control.fail = 'flush';
  await assert.rejects(toggle('C'));
  control.fail = 'read';
  assert.deepEqual([...read()], ['A', 'B'], target + ' 落盘失败不可污染缓存');
  control.fail = '';
  memory.set(key, '[');
  assert.deepEqual([...read()], ['A', 'B']);
  await assert.rejects(toggle('C'));
  assert.equal(memory.get(key), '[');
  assert.deepEqual(JSON.parse(disk.get(key)), ['A', 'B']);
  memory.delete(key);
  assert.deepEqual([...read()], []);
  control.fail = 'read';
  memory.set(key, '["C"]');
  assert.deepEqual([...read()], [], target + ' 确认删除后不复活旧缓存');
  control.fail = '';
  assert.deepEqual([...read()], ['C']);
}

for (const fail of ['read', 'put', 'flush', 'invalid', 'wrongType', 'badEntry']) {
  const original = ({ invalid: '[', wrongType: 42, badEntry: '["A",42]' })[fail] ?? '["A"]';
  const { control, ui, disk, memory, PlanetCodeStore: codes, PlanetGiftStore: gifts } = fixture(original);
  control.fail = fail;
  await Promise.allSettled([codes.toggle('B'), gifts.setMarked(person, 'B', true)]);
  assert.deepEqual([...ui.get('usedCodes')], ['A'], fail);
  assert.equal(ui.get('giftRevision'), 0, fail);
  assert.deepEqual([...disk.values()], [original, original], fail);
  assert.deepEqual(memory, disk, fail);
  if (fail !== 'flush') assert.equal(control.writes, 0, fail);
  if (['read', 'put', 'flush'].includes(fail)) {
    control.fail = '';
    await codes.toggle('C');
    await gifts.setMarked(person, 'C', true);
    assert.deepEqual([...codes.used()], ['A', 'C']);
    assert.deepEqual([...gifts.read(person)], ['A', 'C']);
  }
}
{
  const { control, ui, memory, disk, PlanetCodeStore: codes, PlanetGiftStore: gifts } = fixture(null);
  control.fail = 'flush';
  await Promise.allSettled([codes.toggle('B'), gifts.setMarked(person, 'B', true)]);
  assert.equal(memory.size, 0);
  assert.equal(disk.size, 0);
  assert.equal(ui.get('giftRevision'), 0);
}
{
  const { control, ui, disk, PlanetCodeStore: codes, PlanetGiftStore: gifts } = fixture();
  let release;
  control.barrier = new Promise(resolve => { release = resolve; });
  const pending = [codes.toggle('B'), codes.toggle('C'), gifts.setMarked(person,'B',true), gifts.setMarked(person,'C',true)];
  await setImmediate();
  assert.deepEqual([...ui.get('usedCodes')], ['A']);
  assert.equal(ui.get('giftRevision'), 0);
  assert.deepEqual([...disk.values()], ['["A"]','["A"]']);
  release();
  await Promise.all(pending);
  assert.deepEqual([...ui.get('usedCodes')], ['A','B','C']);
  assert.equal(ui.get('giftRevision'), 2);
  assert.deepEqual([...gifts.read(person)], ['A','B','C']);
  assert.deepEqual([...disk.values()].map(value => JSON.parse(value)), [['A','B','C'],['A','B','C']]);
  await Promise.all([codes.toggle('A'), codes.toggle('A')]);
  assert.deepEqual([...codes.used()], ['A','B','C']);
  await Promise.all([gifts.toggle(person, 'B'), gifts.toggle(person, 'B')]);
  assert.deepEqual([...gifts.read(person)], ['A','B','C']);
  await Promise.all([gifts.toggle(person, 'B'), gifts.toggle(person, 'C')]);
  assert.deepEqual([...gifts.read(person)], ['A']);
}
for (const initial of ['["A"]', null]) {
  for (const target of ['codes', 'gifts']) {
    const { control, ui, memory, disk, AppSettingsStore: settings, PlanetCodeStore: codes, PlanetGiftStore: gifts } = fixture(initial);
    const key = target === 'codes' ? 'svCodes.v1' : 'svGift.v1.测试';
    const expected = initial === null ? [] : ['A'];
    let release;
    control.barrier = new Promise(resolve => { release = resolve; });
    const pending = target === 'codes' ? codes.toggle('B') : gifts.toggle(person, 'B');
    await setImmediate();
    assert.deepEqual(JSON.parse(memory.get(key)), expected.concat(['B']));
    assert.equal(settings.has(key), initial !== null);
    assert.deepEqual([...(target === 'codes' ? codes.used() : gifts.read(person))], expected);
    control.fail = 'flush';
    release();
    await assert.rejects(pending);
    assert.deepEqual([...(target === 'codes' ? codes.used() : gifts.read(person))], expected);
    assert.equal(settings.has(key), initial !== null);
    assert.deepEqual([...ui.get('usedCodes')], expected);
    assert.equal(ui.get('giftRevision'), 0);
    assert.deepEqual(memory, disk);
  }
}
{
  const { control, memory, disk, AppSettingsStore: settings, PlanetGiftStore: gifts } = fixture();
  let releasePlain;
  let flushCount = 0;
  control.flushHook = async () => {
    flushCount++;
    if (flushCount === 1) {
      await new Promise(resolve => { releasePlain = resolve; });
      return;
    }
    throw Error('mark flush failed');
  };
  settings.setString('accentKey', 'rose');
  settings.flushPending();
  await setImmediate();
  const markTask = gifts.toggle(person, 'B');
  await setImmediate();
  assert.equal(memory.get('svGift.v1.测试'), '["A"]');
  releasePlain();
  await assert.rejects(markTask);
  assert.equal(disk.get('accentKey'), 'rose');
  assert.equal(disk.get('svGift.v1.测试'), '["A"]');
  assert.equal(memory.get('svGift.v1.测试'), '["A"]');
}
for (const initial of ['["A"]', null]) {
  const { control, memory, disk, AppSettingsStore: settings, PlanetCodeStore: codes } = fixture(initial);
  const expected = initial === null ? [] : ['A'];
  control.flushHook = async () => {
    if (initial === null) control.failDeleteKey = 'svCodes.v1';
    else control.failPutKey = 'svCodes.v1';
    throw Error('flush failed');
  };
  await assert.rejects(codes.toggle('B'));
  assert.equal(memory.get('svCodes.v1'), JSON.stringify(expected.concat(['B'])));
  assert.equal(settings.has('svCodes.v1'), initial !== null);
  assert.deepEqual([...codes.used()], expected);
  control.flushHook = null;
  const flushesBefore = control.flushes;
  settings.setString('accentKey', 'rose');
  settings.flushPending();
  await setImmediate();
  assert.equal(control.flushes, flushesBefore);
  assert.equal(disk.has('accentKey'), false);
  assert.equal(disk.has('svCodes.v1'), initial !== null);
  if (initial !== null) assert.equal(disk.get('svCodes.v1'), '["A"]');
  await assert.rejects(codes.toggle('C'));
  assert.deepEqual([...codes.used()], expected);
  control.failPutKey = '';
  control.failDeleteKey = '';
  await codes.toggle('C');
  assert.deepEqual([...codes.used()], expected.concat(['C']));
  assert.deepEqual(JSON.parse(disk.get('svCodes.v1')), expected.concat(['C']));
  assert.equal(disk.get('accentKey'), 'rose');
  assert.deepEqual(memory, disk);
}
{
  const { control, disk, AppSettingsStore: settings, PlanetCodeStore: codes } = fixture();
  let release;
  let step = 0;
  control.flushHook = async () => {
    step++;
    if (step === 1) {
      await new Promise(resolve => { release = resolve; });
      throw Error('mark flush failed');
    }
  };
  const markTask = codes.toggle('B');
  await setImmediate();
  settings.setString('accentKey', 'rose');
  settings.flushPending();
  release();
  await assert.rejects(markTask);
  await setImmediate();
  assert.equal(disk.get('accentKey'), 'rose');
  assert.equal(disk.get('svCodes.v1'), '["A"]');
}
{
  const { control, disk, timers, AppSettingsStore: settings, PlanetCodeStore: codes } = fixture();
  settings.setString('accentKey', 'rose');
  assert.equal(timers.size, 1);
  control.fail = 'read';
  await assert.rejects(codes.toggle('B'));
  assert.equal(timers.size, 1);
  control.fail = '';
  const timerCb = timers.values().next().value;
  timers.clear();
  timerCb();
  await setImmediate();
  assert.equal(disk.get('accentKey'), 'rose');
}
{
  const { control, timers, AppSettingsStore: settings } = fixture();
  control.fail = 'flush';
  settings.setString('accentKey', 'rose');
  settings.flushPending();
  await setImmediate();
  assert.equal(control.flushes, 1);
  assert.equal(timers.size, 0);
}
console.log('标记持久化通过，覆盖普通/标记串行落盘、回滚失败隔离、待落盘恢复、独立在途重入读、损坏数据与并发连点');

// 直接驱动主题面板，验证瞬时读取失败、半次写入、回滚和重试。
{
  const { control, memory, disk, AppSettingsStore } = fixture(null);
  const list = 'accentCustomList';
  for (const target of [memory, disk]) {
    target.set(list, '["123456"]');
    target.set('accentKey', 'harmony');
  }
  const source = name => readFileSync(new URL('../../entry/src/main/ets/' + name + '.ets', import.meta.url), 'utf8');
  const pane = source('components/ThemeSettingsPane');
  const tokens = source('utils/DesignTokens');
  const normalize = tokens.slice(tokens.indexOf('export function normalizeAccentList'), tokens.indexOf('export function withAlpha')) +
    tokens.slice(tokens.indexOf('export function normalizeAccentHex'), tokens.indexOf('export function normalizeAccentKey'));
  let applied = '', errors = 0;
  const page = runInNewContext(stripTypeScriptTypes(normalize.replaceAll('export ', '') + 'class Pane {\n' +
    pane.slice(pane.indexOf('  aboutToAppear()'), pane.indexOf('  private preview(')) + 'preview(){} }\nnew Pane()'), {
    AppSettingsStore, AppStorage: { setOrCreate() {} },
    resolveAccentColor: (key, hex) => key === 'custom' ? hex : '#0A59F7',
    applyAppTheme: (_, color) => { applied = color; }
  });
  page.getUIContext = () => ({ getPromptAction: () => ({ showToast() { errors++; } }) });
  control.fail = 'read';
  page.aboutToAppear();
  control.fail = '';
  page.input = 'aabbcc';
  page.adding = true;
  await page.add();
  assert.equal(applied, '#AABBCC');
  assert.equal(disk.get(list), '["123456","AABBCC"]');
  assert.equal(disk.get('accentCustom'), applied);
  assert.equal(disk.get('accentKey'), 'custom');
  assert.equal(control.flushes, 1);
  page.adding = true;
  page.input = 'EEEEEE';
  for (const failure of ['read', 'put', 'flush']) {
    control.failPutKey = failure === 'put' ? list : '';
    control.fail = failure === 'put' ? '' : failure;
    await page.add();
    assert.deepEqual(memory, disk);
    assert.equal(applied, '#AABBCC');
    assert.ok(page.adding);
    assert.deepEqual([...page.custom], ['123456', 'AABBCC']);
  }
  assert.equal(errors, 3);
  control.fail = '';
  await page.add();
  assert.equal(applied, '#EEEEEE');
  page.remove('EEEEEE');
  await setImmediate();
  assert.equal(disk.get(list), '["123456","AABBCC"]');
  assert.equal(disk.get('accentKey'), 'harmony');
  assert.equal(applied, '#0A59F7');
  for (const target of [memory, disk]) target.set(list, 'broken');
  assert.equal(await page.choose('peach', '#E0627F'), true);
  assert.equal(disk.get('accentKey'), 'peach');
  assert.equal(disk.get(list), 'broken');
  assert.deepEqual([...page.custom], ['123456', 'AABBCC']);
  assert.equal(await page.choose('custom', '#ABCDEF'), false);
  assert.equal(disk.get(list), 'broken');
  control.fail = 'flush';
  assert.equal(await page.choose('sage', '#3FA77A'), false);
  assert.equal(disk.get('accentKey'), 'peach');
  assert.deepEqual(memory, disk);
}
{
  const { control, memory, disk, AppSettingsStore } = fixture(null);
  const key = 'planetRecipeMaterialThickness';
  memory.set(key, 2);
  disk.set(key, 2);
  let errors = 0;
  const src = readFileSync(new URL('../../entry/src/main/ets/pages/PlanetRecipesPage.ets', import.meta.url), 'utf8');
  const methods = src.slice(src.indexOf('  private reloadMaterial('), src.indexOf('  private detailMaterialOptions('));
  const page = runInNewContext(stripTypeScriptTypes('class Page {\n' + methods + '}\nnew Page()'), {
    AppSettingsStore, RECIPE_MATERIAL_KEY: key, loadRecipeMaterialThickness: () => AppSettingsStore.getNumber(key, 3)
  });
  page.getUIContext = () => ({ getPromptAction: () => ({ showToast() { errors++; } }) });
  page.alive = true;
  page.reloadMaterial();
  for (const failure of ['read', 'put', 'flush']) {
    control.fail = failure;
    await page.saveMaterial(1);
    assert.equal(page.detailMaterialThickness, 2);
    assert.equal(disk.get(key), 2);
    assert.deepEqual(memory, disk);
  }
  control.fail = 'read';
  page.reloadMaterial();
  assert.equal(page.detailMaterialThickness, 3);
  control.fail = '';
  let release;
  control.barrier = new Promise(resolve => { release = resolve; });
  const save = page.saveMaterial(1);
  await setImmediate();
  assert.equal(page.detailMaterialThickness, 3);
  assert.equal(AppSettingsStore.getNumber(key, 3), 2);
  release();
  await save;
  assert.equal(page.detailMaterialThickness, 1);
  assert.equal(disk.get(key), 1);
  assert.equal(errors, 3);
}
console.log('主题色和详情材质事务与失败重试通过');

{
  const { control, timers, PlanetCodeStore: codes } = fixture('["A"]', 1);
  await codes.toggle('B', true);
  assert.deepEqual([...codes.used()], ['A', 'B']);
  assert.equal(timers.size, 0);
  assert.equal(control.recovered, 1);
}
for (const failures of [1, 3, 6]) {
  const { AppSettingsStore: settings, control, timers, PlanetCodeStore: codes } = fixture('["A"]', failures);
  assert.equal(codes.used().length, 0);
  assert.equal(codes.ready(), false);
  assert.equal(control.opens, 1);
  while (timers.size) {
    assert.equal(timers.size, 1);
    const [id, cb] = timers.entries().next().value;
    timers.delete(id);
    cb();
    assert.ok(control.opens <= 6, '定时重试次数有上限');
  }
  assert.deepEqual([...codes.used()], ['A'], '定时或后续访问恢复存储');
  await setImmediate();
  assert.equal(codes.ready(), true);
  assert.equal(control.recovered, 1);
  assert.equal(control.opens, failures + 1);
  assert.deepEqual([...await settings.updateStringArray('svCodes.v1', () => null)], ['A']);
}
{
  const { AppSettingsStore: settings, timers } = fixture(null, 3);
  settings.stopRetry();
  assert.equal(timers.size, 0);
}

{
  const { control, ui, disk, PlanetCodeStore, PlanetGiftStore } = fixture();
  const source = name => readFileSync(new URL('../../entry/src/main/ets/' + name + '.ets', import.meta.url), 'utf8');
  const pane = source('components/PlanetCodesPane');
  const gifts = source('pages/PlanetNeighborsPage');
  const methods = (src, start, end) => src.slice(src.indexOf(start), src.indexOf(end, src.indexOf(start)));
  const context = {
    PlanetCodeStore, PlanetGiftStore, PLANET_CODES: ['A','B','C'].map(code => ({code, isExpired: () => false})),
    AppStorage: { setOrCreate: (k, v) => ui.set(k, v) }, setTimeout: () => 1, clearTimeout() {}
  };
  const make = body => runInNewContext(stripTypeScriptTypes('class Pane {\n' + body + '}\nnew Pane()'), { ...context });
  const codes = make(methods(pane, '  aboutToAppear()', '  private async copy(') +
    methods(pane, '  private toggleUsed(', '  @Builder'));
  Object.assign(codes, { initialCode: '', region: '全部', filter: '未过期', codeNowMs: Date.now() });
  Object.defineProperty(codes, 'used', { get: () => ui.get('usedCodes') });
  const card = make(methods(gifts, '  private restore(retry:', '  private highlight('));
  Object.assign(card, { person, alive: true });
  ui.set('usedCodes', []);
  control.fail = 'read';
  codes.aboutToAppear();
  card.restore();
  assert.deepEqual([...codes.unused()], []);
  assert.ok(!codes.marksReady && !card.marksReady);
  control.fail = '';
  codes.toggleUsed('A');
  card.toggleItem('A');
  await setImmediate();
  assert.deepEqual([...codes.unused()], ['B', 'C']);
  assert.deepEqual([...card.marked], ['A']);
  assert.equal(control.writes, 0, '未知标记首次点击只重读，不反向修改');
  for (let i = 0; i < 2; i++) {
    codes.toggleUsed('B');
    card.toggleItem('B');
  }
  await setImmediate();
  assert.equal(disk.get('svCodes.v1'), '["A","B"]');
  assert.equal(disk.get('svGift.v1.测试'), '["A","B"]');
  let release;
  control.barrier = new Promise(resolve => { release = resolve; });
  control.fail = 'flush';
  codes.toggleUsed('C');
  codes.toggleUsed('C');
  assert.deepEqual([...codes.unused()], [], '在途手动标记不能复制');
  await setImmediate();
  assert.deepEqual([...codes.unused()], []);
  release();
  await setImmediate();
  assert.deepEqual([...codes.unused()], ['C'], '写入失败放回可复制列表');
  control.fail = '';
  control.barrier = null;
  codes.toggleUsed('A');
  card.toggleItem('A');
  await setImmediate();
  assert.equal(disk.get('svCodes.v1'), '["B"]');
  assert.equal(disk.get('svGift.v1.测试'), '["B"]');
}
console.log('冷启动读取保护、明确标记、初始化重试及异常列表下预设切换通过');
