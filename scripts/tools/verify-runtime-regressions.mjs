import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { runInNewContext } from 'node:vm';
import { setImmediate } from 'node:timers/promises';

function source(name) {
  return readFileSync(new URL('../../entry/src/main/ets/' + name + '.ets', import.meta.url), 'utf8');
}

function block(text, start, end) {
  const from = text.indexOf(start);
  const to = text.indexOf(end, from + 1);
  assert.ok(from >= 0 && to > from, '找不到待测代码 ' + start);
  return text.slice(from, to);
}

function evaluate(text, context) {
  return runInNewContext(stripTypeScriptTypes(text), context);
}

const gifts = source('pages/PlanetNeighborsPage');
const models = stripTypeScriptTypes(source('models/NeighborGiftModels'));
const { compareNeighborGiftRecords } = await import('data:text/javascript;base64,' + Buffer.from(models).toString('base64'));
const pending = [];
const store = {
  create: () => new Promise((resolve, reject) => pending.push({ resolve, reject }))
};
const page = evaluate(
  block(gifts, 'function neighborGiftErrorText', 'function giftSourceTagBackground') +
  'class Page {\n' +
  block(gifts, '  private isNeighborExpanded(', '  private async refreshHistory(') +
  block(gifts, '  private openEditor(', '  private showToast(') +
  '}\nnew Page()', { NeighborGiftHistoryStore: store, compareNeighborGiftRecords, Haptic: { light() {} } });
const person = { id: 'A' };
const other = { id: 'B' };
const rowSource = evaluate(source('components/ListDataSource').replace('export class', 'class') +
  '\nnew ListDataSource()', { DataOperationType: { RELOAD: 'reload', CHANGE: 'change', DELETE: 'delete', ADD: 'add', MOVE: 'move' } });
let rows;
const operations = [];
rowSource.registerDataChangeListener({ onDatasetChange(changes) {
  rows = rowSource.snapshot();
  operations.push(...changes.map(change => change.type));
} });
Object.assign(page, {
  alive: true, editorSession: 0, editorOpen: false, editorSaving: false,
  historyReady: true, historyError: '', query: '礼物', deletingId: '',
  expandedByNeighbor: new Map(), results: () => [person, other],
  rowSource
});
let reads = 0;
const records = Array.from({ length: 1000 }, (_, i) => ({
  get neighborId() { reads++; return 'A'; },
  id: String(i), catalogRef: null, sentOn: '2026-01-01', giftName: '礼物', createdAtMs: 1000 - i
}));
page.rebuildHistoryGroups(records);
page.rebuildRows();
assert.equal(reads, records.length);
assert.equal(rows.length, 1002);
assert.equal(new Set(rows.map(row => row.key)).size, rows.length);
assert.equal(rows[1000].record, records[999]);
page.toggleNeighborExpanded(person);
assert.equal(rows.length, 2);
page.toggleNeighborExpanded(person);
assert.equal(reads, 1000, '展开和收起无需重新扫描归属');
const middle = rows[500];
operations.length = 0;
page.removeLocal('0', 'A');
assert.deepEqual(operations, ['delete', 'change', 'change']);
assert.equal(rows[499], middle);
assert.equal(rows[0].historyCount, 999);
assert.equal(rows[1].record.id, '1');
assert.ok(rows[1].firstRecord && !rows[1].lastRecord);
operations.length = 0;
page.upsertLocal(records[0]);
assert.deepEqual(operations, ['change', 'add', 'change']);
assert.equal(rows[1].record.id, '0');
assert.equal(rows[500], middle);
const stable = rows[600];
operations.length = 0;
page.upsertLocal({ ...records[499], giftName: '修改名称' });
assert.deepEqual(operations, ['change']);
assert.equal(rows[500].record.giftName, '修改名称');
assert.equal(rows[600], stable);
operations.length = 0;
page.upsertLocal({ ...records[499], sentOn: '2026-01-02' });
assert.deepEqual(operations, ['move', 'change', 'change']);
assert.equal(rows[1].record.id, '499');
assert.ok(rows[1].firstRecord && !rows[2].firstRecord);
page.upsertLocal({ ...records[499], sentOn: '2025-01-01' });
assert.ok(rows[1].firstRecord && rows[1000].lastRecord && !rows[999].lastRecord);
assert.equal(rows[1000].record.id, '499');
page.upsertLocal(records[499]);
assert.equal(rows[500].record.id, '499');
assert.ok(rows[1000].lastRecord && !rows[500].lastRecord);
assert.equal(rows[600], stable);
assert.ok(!operations.includes('reload'));
assert.equal(rows[1001].person, other);


page.openEditor(person, null);
const save = () => page.saveEditor(page.editorSession, page.editorNeighbor.id, null, '2026-01-02', '礼物', null);
const first = save();
await save();
assert.equal(pending.length, 1, '同一编辑器重复保存被阻止');
page.openEditor(other, null);
assert.equal(page.editorNeighbor, person);
page.editorOpen = false;
page.openEditor(other, null);
const second = save();
pending[0].resolve({ ...records[0], id: 'saved', neighborId: 'A' });
await first;
assert.ok(page.editorOpen && page.editorSaving && page.editorNeighbor === other);
assert.equal(page.historyByNeighbor.get('A').length, 1001);
pending[1].reject(new Error('写入失败'));
await assert.rejects(second, /写入失败/);
assert.ok(page.editorOpen && !page.editorSaving);
const retry = save();
pending[2].resolve({ ...records[0], id: 'retried', neighborId: 'B' });
await retry;
assert.ok(!page.editorOpen && !page.editorSaving);

let restores = 0;
Object.assign(page, { undoing: false, undoVisible: false, showToast() {} });
store.delete = async id => {
  if (id === '1') throw Error('写入失败');
  return records[0];
};
operations.length = 0;
await page.deleteGift(records[0]);
await page.deleteGift(records[1]);
assert.deepEqual(operations, ['change', 'delete', 'change', 'change', 'change', 'change']);
assert.ok(!rows[1].deleting && rows[1].firstRecord);
assert.ok(page.undoVisible && page.undoRecord.id === '0');
store.restore = async snapshot => {
  if (++restores === 1) throw Error('写入失败');
  return snapshot;
};
await page.restoreUndo();
assert.ok(page.undoVisible && !page.undoing && page.undoRecord.id === '0');
await Promise.all([page.restoreUndo(), page.restoreUndo()]);
assert.equal(restores, 2);
assert.ok(!page.undoVisible && page.undoRecord === null);
assert.equal(page.historyByNeighbor.get('A').filter(row => row.id === '0').length, 1);

// 末行、单行及异步删除期间折叠都不得破坏下一组的位置。
const secondGroup = { ...records[0], id: 'second', neighborId: 'B' };
page.rebuildHistoryGroups([records[0], records[1], records[2], secondGroup]);
page.rebuildRows();
page.removeLocal('1', 'A');
assert.ok(rows[1].firstRecord && rows[2].lastRecord);
page.removeLocal('2', 'A');
assert.ok(rows[1].firstRecord && rows[1].lastRecord && rows[2].person === other);
store.delete = async () => secondGroup;
const deleting = page.deleteGift(secondGroup);
assert.ok(rows[3].deleting);
page.toggleNeighborExpanded(other);
await deleting;
assert.equal(rows[2].historyCount, 0);
page.removeLocal('0', 'A');
assert.equal(rows.length, 2);
assert.ok(rows.every(row => !row.hasConnectedRecords && row.historyCount === 0));
page.upsertLocal(secondGroup);
assert.equal(rows.length, 2, '折叠时只更新标题');
assert.equal(rows[1].historyCount, 1);
page.toggleNeighborExpanded(other);
page.upsertLocal(records[0]);
assert.equal(rows.length, 4);
assert.ok(rows[1].firstRecord && rows[1].lastRecord);
assert.equal(rows[3].record.id, 'second');


// Exercise the real history model and writes with a local Preferences substitute.
const historySource = source('storage/NeighborGiftHistoryStore');
function historyFixture(raw) {
  const prefs = {
    hasSync: () => raw !== undefined,
    getSync: () => raw,
    putSync: (_, value) => { raw = value; },
    flush: async () => {}
  };
  const history = evaluate(models.replaceAll('export ', '') + '\n' +
    historySource.slice(historySource.indexOf('const STORE_NAME')).replace('export class', 'class') +
    '\nNeighborGiftHistoryStore', {
    getAppContext: () => ({}), preferences: { getPreferencesSync: () => prefs },
    util: { generateRandomUUID: () => 'gift-id' }, AppStorage: { get: () => 0, setOrCreate() {} }
  });
  return { history, saved: () => raw };
}
const good = historyFixture();
const original = '　 苹果  ';
const added = await good.history.create('A', '2024-02-29', original, null);
assert.equal(added.giftName, original);
const edited = '  Ａpple　';
await good.history.update(added.id, added.sentOn, edited, null);
assert.equal((await historyFixture(good.saved()).history.listAll())[0].giftName, edited);
await assert.rejects(good.history.update(added.id, added.sentOn, '　 ', null));
for (const raw of ['{schemaVersion:1,records:[]}', '{"schemaVersion":1,"records":[]} {}']) {
  const bad = historyFixture(raw);
  await assert.rejects(bad.history.listAll());
  await assert.rejects(bad.history.create('A', '2024-02-29', '苹果', null));
  assert.equal(bad.saved(), raw);
}

let tick, starts = 0, stops = 0, frames = 0;
const clock = evaluate(source('components/ValleyCanvas').split('@Component')[0] + '\ncanvasClock', {
  setInterval: callback => { tick = callback; return ++starts; },
  clearInterval: () => { stops++; }
});
const callbacks = Array.from({ length: 8 }, () => () => { frames++; });
callbacks.forEach(cb => clock.subscribe(cb));
assert.equal(starts, 1);
tick();
assert.equal(frames, 8);
callbacks.slice(1).forEach(cb => clock.unsubscribe(cb));
assert.equal(stops, 0);
tick();
assert.equal(frames, 9);
clock.unsubscribe(callbacks[0]);
assert.equal(stops, 1);

let attempts = 0, refreshes = 0;
const home = source('pages/HomePage');
const timers = new Map();
let serial = 0;
const homePage = evaluate('class Home {\n' +
  block(home, '  private clearHitDebounce()', '  private refreshGifts()') +
  block(home, '  private retryFailedLoads()', '  private search()') +
  block(home, '  private hits()', '  @Builder') +
  '}\nnew Home()', {
    Logger: { warn() {} },
    PlanetRecipeRepository: {
      async load() {
        if (++attempts === 1) throw new Error('不可用');
        return { recipes: [1] };
      }
    },
    catalogMatchesKeyword: (row, term) => row.name.includes(term),
    PlanetCatalogRepository: { async load() {
      const items = JSON.parse(readFileSync(new URL('../../entry/src/main/resources/rawfile/data/planet-catalog.json', import.meta.url))).items;
      return { recipes: items.map(item => ({ ...item, catalogItem: item })) };
    } },
    setTimeout(cb) { timers.set(++serial, cb); return serial; },
    clearTimeout(id) { timers.delete(id); }
  });
Object.assign(homePage, { alive: true, hitDebounceTimer: -1, refreshHits() { refreshes++; } });
homePage.loadRecipes();
homePage.loadRecipes();
homePage.loadCatalog();
await setImmediate();
assert.equal(attempts, 1);
assert.ok(homePage.recipesFailed && !homePage.catalogFailed);
homePage.retryFailedLoads();
await setImmediate();
assert.ok(!homePage.recipesFailed && homePage.recipes.length === 1);
assert.equal(refreshes, 2);
Object.assign(homePage, { term: '星愿庆生冠', domain: '图鉴' });
assert.deepEqual(new Set(homePage.hits().map(hit => hit.detail)), new Set(['服饰 · 公测', '服饰 · 扩展']));
const unique = homePage.catalogRows.find(row => !homePage.duplicateNames.has(row.name));
homePage.term = unique.name;
assert.equal(homePage.hits().find(hit => hit.key === unique.id).detail, unique.group);
for (const term of ['可', '可制', '可制作']) {
  homePage.term = term;
  homePage.onTermChanged();
}
assert.equal(timers.size, 1);
timers.values().next().value();
assert.equal(refreshes, 3);

const settings = evaluate(source('storage/AppSettingsStore').replace(/^import .*$/gm, '').replace('export class', 'class') +
  '\nAppSettingsStore', { Logger: { warn() {} }, setTimeout: () => 1 });
let saved = '["existing"]';
settings.prefs = {
  hasSync: () => true, getSync() { throw new Error('读取失败'); },
  putSync(key, value) { saved = value; }
};
assert.equal(settings.getStringArray('marks', []).length, 0);
settings.setStringArray('marks', []);
assert.equal(saved, '["existing"]');
settings.prefs.getSync = () => saved;
assert.equal(settings.getStringArray('marks', [])[0], 'existing');
settings.setStringArray('marks', ['updated']);
assert.equal(saved, '["updated"]');
console.log('运行逻辑回归通过，1000 条送礼记录归属读取 1000 次，8 个画布共用 1 个时钟，保存、重试、防抖与读失败保护通过');

const recipes = source('pages/PlanetRecipesPage');
const search = evaluate('class Search {\n' +
  block(recipes, '  private clearSearchDebounce(', '  private async load(') +
  block(recipes, '  private updateKeyword(', '  private lookUpIngredient(') +
  block(recipes, '  private lookupTag(', '  private setCatalogScope(') +
  '}\nnew Search()', { setTimeout(callback) { timers.set(++serial, callback); return serial; }, clearTimeout(id) { timers.delete(id); } });
Object.assign(search, {
  searchOpen: true, alive: true, keyword: '苹果', catalogTag: '', searchDebounceTimer: -1,
  closeSearch() { this.searchOpen = false; }, availableCategories() { return []; }, refreshResults() {}
});
search.updateKeyword('鲨鱼');
search.lookupTag('座椅', false);
assert.ok(search.searchOpen && search.keyword === '鲨鱼' && search.catalogTag === '');
timers.get(search.searchDebounceTimer)();
search.lookupTag('鱼类', false);
assert.ok(!search.searchOpen && search.keyword === '' && search.catalogTag === '鱼类');
console.log('图鉴防抖期间旧标签不可选，刷新后可正常跳转');

{
  // 直接执行页面筛选和复制方法，分别控制页面时间与点击时间。
  const pane = source('components/PlanetCodesPane');
  const model = source('models/PlanetCodes').replace(/\bexport /g, '');
  const catalog = evaluate(model + '\nPLANET_CODES', {});
  let now = Date.parse('2026-12-31T15:58:59.999Z');
  const used = ['XBGD1204', 'PTPL1204', 'XBGDtapHP'];
  const env = {
    PLANET_CODES: catalog, PlanetCodeStore: { marking: () => false },
    Date: { now: () => now }
  };
  const codes = evaluate('class Pane {\n' + block(pane, '  private selectedFilter()', '  private async copy(') +
    '}\nnew Pane()', env);
  const dashboard = evaluate('class Home {\n' + block(home, '  private summary(', '  @Builder') +
    '}\nnew Home()', env);
  Object.assign(codes, { used, focus: '', region: '全部', marksReady: true });
  const rows = (filter, ms = now) => {
    Object.assign(codes, { filter, codeNowMs: ms });
    return [...codes.rows()].map(row => row.code);
  };
  let last = 0;
  for (const [utc, total] of [
    ['2026-12-31T15:59:00Z', 3], ['2027-01-03T02:00:00Z', 5], ['2027-01-05T15:59:00Z', 7],
    ['2027-02-14T15:59:00Z', 8], ['2027-02-24T15:59:00Z', 14]
  ]) {
    now = Date.parse(utc);
    assert.equal(rows('已过期', now - 1).length, last);
    const expired = rows('已过期');
    assert.equal(expired.length, total);
    assert.deepEqual([...codes.unused()], []);
    const active = rows('未过期');
    assert.equal(new Set([...active, ...expired]).size, 34);
    assert.equal(active.length, 34 - total);
    const unused = active.filter(code => !used.includes(code));
    assert.deepEqual([...codes.unused()], unused);
    assert.deepEqual(rows('未标记'), unused);
    assert.equal(rows('效期未确认').length, 20);
    assert.equal(rows('限时礼包').length, 14 - total);
    Object.assign(dashboard, { used, codeNowMs: now });
    assert.equal(dashboard.summary(3), '未标记 ' + unused.length + ' 条');
    last = total;
  }
  now = Date.parse('2027-01-03T02:00:00Z');
  codes.region = '国服';
  codes.used = [];
  assert.ok(rows('未过期', now - 1).includes('XBGD1204'));
  assert.ok(!codes.unused().includes('XBGD1204'), '点击复制时重新读时钟，避免上一帧的已过期码被复制');
  assert.ok(codes.unused().includes('XBGD1204CC'));
  assert.deepEqual(rows('已过期'), ['XBGD1204', 'ABP43HSNWSGE']);
  codes.focus = 'XBGD1204';
  assert.deepEqual(rows('未过期'), ['XBGD1204'], '搜索可定位到已过期记录');
  assert.equal(codes.selectedFilter(), '已过期');
  assert.deepEqual([...codes.unused()], []);
  assert.deepEqual(used, ['XBGD1204', 'PTPL1204', 'XBGDtapHP']);

  const ability = source('entryability/EntryAbility');
  const storage = new Map();
  const scheduled = new Map();
  let id = 0;
  const app = evaluate('class Ability {\n' + block(ability, '  onDestroy()', '\n}') + '\n}\nnew Ability()', {
    Date: { now: () => now }, AppSettingsStore: { stopRetry() {}, flushPending() {} },
    AppStorage: { setOrCreate(key, value) { storage.set(key, value); } },
    setTimeout(cb, delay) { scheduled.set(++id, { cb, delay }); return id; },
    clearTimeout(key) { scheduled.delete(key); }
  });
  now--;
  app.onForeground();
  app.onForeground();
  assert.equal(scheduled.size, 1);
  assert.equal(scheduled.get(id).delay, 1);
  now++;
  scheduled.get(id).cb();
  assert.equal(storage.get('codeNowMs'), now);
  assert.equal(scheduled.get(id).delay, 60000);
  app.onBackground();
  assert.equal(scheduled.size, 0);
  now += 3600000;
  app.onForeground();
  assert.equal(storage.get('codeNowMs'), now);
  app.onDestroy();
  assert.equal(scheduled.size, 0);
  console.log('兑换码 5 个北京时间截止点、34 条分类、搜索定位、首页计数、跨期复制和前后台刷新通过');
}
