// 直接验证随包图鉴与应用查询逻辑，不依赖初次导入用的本地压缩包。
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { join } from 'node:path';
import { root } from './source-files.mjs';
import { harvests } from './planet-harvests.mjs';
import { gathering } from './planet-gathering.mjs';

const read = file => readFileSync(join(root, 'entry/src/main', file), 'utf8');
const model = stripTypeScriptTypes(read('ets/models/PlanetCatalogModels.ets'));
const { CATALOG_GROUPS, parsePlanetCatalog, filterCatalog, relatedCatalog, formatCatalogCopyText } =
  await import('data:text/javascript;base64,' + Buffer.from(model).toString('base64'));
const { recipes: rows } = parsePlanetCatalog(read('resources/rawfile/data/planet-catalog.json'));
const select = (filter = {}) => filterCatalog(rows, {
  expanded: false, group: '种植', category: 'all', quality: '全部品质', setsOnly: false, keyword: '', tag: '', ...filter
});
const plants = select();
const byName = new Map(plants.map(row => [row.name, row]));
assert.deepEqual(plants.map(row => row.catalogItem), harvests, '种植资料与随包图鉴不一致');
assert.equal(byName.size, 246);
assert.equal(new Set(rows.map(row => row.id)).size, rows.length);
assert.deepEqual(new Set(CATALOG_GROUPS), new Set(rows.map(row => row.group)));
assert.equal(select({ group: 'all' }).length, 2307);
assert.equal(select({ group: 'all', expanded: true }).length, 2515);
assert.equal(select({ setsOnly: true }).length, 0);
for (const [category, count] of Object.entries({ 蔬菜: 73, 水果: 59, 谷物: 27, 鲜花: 87 })) {
  assert.equal(select({ category }).length, count, category);
}
for (const [tag, count] of Object.entries({
  蔬菜作物: 72, 水果作物: 54, 谷类作物: 27, 树生水果: 5, 野外蔬菜: 1, 梦幻果王: 17, 焕彩果王: 68, 杂交花: 48,
  红色蔬菜: 20, 黄色蔬菜: 19, 绿色蔬菜: 17, 紫色蔬菜: 14, 红色水果: 17, 黄色水果: 16, 绿色水果: 13, 蓝色水果: 8
})) {
  assert.equal(select({ tag }).length, count, tag);
}

// 作物和鲜花分别编号。相同收藏编号只计一次积分，仍可按独立物品 ID 查价。
const slots = new Map();
for (const { catalogItem: item, searchText } of plants) {
  assert.ok(item.nameEn && item.obtainSource && item.sellPrice > 0, item.name);
  assert.equal(new Set(item.tags).size, item.tags.length, item.name);
  assert.equal(item.quality, ['普通', '蓝品', '紫品', '金品'][item.qualityCode]);
  assert.ok(searchText.includes(item.nameEn.toLowerCase()) && searchText.includes(item.obtainSource.toLowerCase()), item.name);
  if (item.number) {
    assert.match(item.number, /^\d{3}$/);
    const flower = item.category === '鲜花';
    assert.equal(item.collectionPoints, (flower ? [5, 10, 20, 40] : [5, 10, 15, 30])[item.qualityCode], item.name);
    const key = (flower ? '花' : '作物') + item.number;
    if (slots.has(key)) assert.equal(slots.get(key), item.collectionPoints, item.name);
    slots.set(key, item.collectionPoints);
    if (flower) {
      assert.equal(item.sellPrice, [2, 12, 48, 240][item.qualityCode], item.name);
      assert.equal(item.stamina, undefined, item.name);
    }
  } else {
    assert.ok(['树生水果', '野外蔬菜'].includes(item.collection));
    assert.equal(item.sellPrice, 2);
    assert.equal(item.stamina, item.collection === '树生水果' ? 15 : undefined);
    assert.equal(item.collectionPoints, undefined);
    assert.doesNotMatch(formatCatalogCopyText(byName.get(item.name)), /编号|收藏积分/);
  }
}
assert.equal(slots.size, 85 + 87);
assert.equal([...slots.values()].reduce((sum, points) => sum + points, 0), 2310);

// 每组按物品 ID 保留九种形态，其中五个果王共用一个图鉴编号。
const crops = plants.filter(row => row.category !== '鲜花' && row.catalogItem.number);
const families = Object.groupBy(crops, row => row.catalogItem.collection);
assert.equal(Object.keys(families).length, 17);
for (const [name, family] of Object.entries(families)) {
  assert.equal(family.length, 9, name);
  assert.equal(new Set(family.map(row => row.catalogItem.number)).size, 5, name);
  const kings = family.filter(row => row.catalogItem.quality === '金品');
  assert.equal(kings.length, 5);
  assert.equal(new Set(kings.map(row => row.catalogItem.number)).size, 1);
  const fast = ['辣椒', '大蒜', '火龙果', '小麦', '水稻'].includes(name);
  const prices = family.map(row => row.catalogItem.sellPrice).sort((a, b) => a - b);
  assert.deepEqual(prices, fast ? [6, 12, 25, 25, 150, 225, 225, 225, 270] :
    [12, 24, 50, 50, 300, 450, 450, 450, 540], name);
  for (const { catalogItem: item } of family) {
    assert.ok(item.tags.includes(fast ? '1天成熟' : '2天成熟'), item.name);
    assert.ok(item.tags.includes(fast ? '收获1茬' : '收获3茬'), item.name);
    const edible = item.category === '水果' || name === '番茄';
    assert.equal(item.stamina, edible ? [15, 15, 35, 120][item.qualityCode] : undefined, item.name);
  }
  assert.deepEqual(relatedCatalog(rows, byName.get(name).catalogItem, false, false), family.filter(row => row.name !== name));
}
assert.deepEqual(select({ category: '蔬菜', keyword: '番茄种子', tag: '红色蔬菜', quality: '蓝品' }), [byName.get('番茄')]);
assert.match(formatCatalogCopyText(byName.get('番茄')), /编号 002｜ID 30220｜蓝品｜收藏积分 10｜番茄种子 · 格连商店购买｜15力气｜售价 24/);
assert.doesNotMatch(formatCatalogCopyText(byName.get('小麦')), /力气/);
assert.deepEqual(select({ keyword: '稻米' }), families['水稻']);
assert.deepEqual(select({ keyword: '雪莓屿' }), families['蓝莓']);
assert.deepEqual(select({ keyword: 'cActUs FruIT' }), [byName.get('仙人掌果')]);
assert.ok(select({ tag: '蓝色水果' }).includes(byName.get('蓝莓')));
assert.ok(!select({ tag: '蓝色水果' }).includes(byName.get('奇异蓝莓')));
assert.deepEqual(select({ keyword: '竹夜屿' }), [byName.get('竹笋')]);

const gather = (filter = {}) => select({ group: '采集', ...filter });
const gathered = gather();
const gatherByName = new Map(gathered.map(row => [row.name, row]));
assert.deepEqual(gathered.map(row => row.catalogItem), gathering, '采集资料与随包图鉴不一致');
assert.equal(gathered.length, 171);
assert.equal(gatherByName.size, 171);
assert.equal(gather({ expanded: true }).length, 171);
for (const [category, count] of Object.entries({
  木材: 13, '木材、树木': 1, 矿产: 20, 海滩材料: 3, 其他采集材料: 4, 野果与蘑菇: 11, 野草: 11, 灌木: 30, 树木: 78
})) {
  assert.equal(gather({ category }).length, count, category);
}
for (const [tag, count] of Object.entries({
  基础材料: 21, DIY素材: 22, 万象收藏: 39, 矿石矿: 10, 树枝: 3, 食物: 5, 蘑菇: 6, 草: 11,
  沙滩生物: 3, 宝石基石: 1, 禾夏: 5, 塔法: 3, 沐雪季: 2
})) {
  assert.equal(gather({ tag }).length, count, tag);
}
for (const { catalogItem: item, searchText } of gathered) {
  assert.ok(item.nameEn && item.sourceId > 0, item.name);
  assert.equal(item.scope, '公测', item.name);
  assert.equal(new Set(item.tags).size, item.tags.length, item.name);
  assert.equal(item.quality, item.qualityCode === undefined ? '' : ['普通', '蓝品', '紫品', '金品'][item.qualityCode], item.name);
  assert.ok(searchText.includes(item.name.toLowerCase()) && searchText.includes(item.nameEn.toLowerCase()), item.name);
  if (item.obtainSource) { assert.ok(searchText.includes(item.obtainSource.toLowerCase()), item.name); }
  if (item.description) { assert.ok(searchText.includes(item.description.toLowerCase()), item.name); }
  if (item.sellPrice !== undefined) { assert.ok(item.sellPrice > 0, item.name); }
}
const coldPine = gatherByName.get('寒松木').catalogItem;
assert.equal(coldPine.quality, '普通');
assert.equal(coldPine.sellPrice, 2);
assert.match(coldPine.obtainSource, /迎客松/);
assert.match(coldPine.description, /木质金黄.*松脂/);
assert.ok(['基础材料', 'DIY素材', '禾夏', '雪泉屿', '松泉屿'].every(tag => coldPine.tags.includes(tag)));
assert.match(formatCatalogCopyText(gatherByName.get('寒松木')), /采集｜木材｜ID 30115｜普通｜砍伐迎客松可能获得/);
assert.deepEqual(gather({ keyword: '木质金黄' }), [gatherByName.get('寒松木')]);
assert.deepEqual(gather({ keyword: 'Gingko' }), [gatherByName.get('银杏树苗')]);
assert.deepEqual(gather({ keyword: '热贝尔' }), [gatherByName.get('未知石料')]);
assert.equal(gatherByName.get('未知石料').catalogItem.quality, '普通');
assert.equal(gatherByName.get('未知石料').catalogItem.sellPrice, 3);
assert.equal(gatherByName.get('雪晶').catalogItem.quality, '蓝品');
assert.equal(gatherByName.get('雪晶').catalogItem.sellPrice, 10);
assert.equal(gatherByName.get('纯净雪花').catalogItem.quality, '紫品');
assert.equal(gatherByName.get('纯净雪花').catalogItem.sellPrice, 50);
assert.equal(gatherByName.get('竹子').catalogItem.category, '木材、树木');
assert.match(gatherByName.get('竹子').catalogItem.obtainSource, /竹子伐木获得.*铲子挖取获得.*种植获得/);
assert.deepEqual(gather({ category: '矿产', quality: '紫品' }), [gatherByName.get('流金石')]);
assert.deepEqual(gather({ tag: '基础材料', category: '木材', quality: '蓝品' }).map(row => row.name).sort(),
  ['仙人掌纤维', '原木', '杉木', '热木', '猴面包木', '银杏木', '龙血树木'].sort());
assert.ok(relatedCatalog(rows, gatherByName.get('石英').catalogItem, false, false)
  .every(row => row.catalogItem.category === '矿产'));

const misc = select({ group: '杂物' });
assert.equal(misc.length, 16);
assert.equal(select({ group: '杂物', tag: '基础材料' }).length, 16);
const ginkgoWood = select({ group: '杂物', keyword: '银杏木' })[0].catalogItem;
assert.equal(ginkgoWood.quality, '蓝品');
assert.equal(ginkgoWood.sellPrice, 5);
assert.ok(ginkgoWood.obtainSource && ginkgoWood.description);
console.log(`图鉴验证通过，共 ${rows.length} 条，种植产物 ${plants.length} 条，采集条目 ${gathered.length} 条`);
