// 直接验证随包图鉴与应用查询逻辑，不依赖初次导入用的本地压缩包。
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { join } from 'node:path';
import { root } from './source-files.mjs';
import { harvests } from './planet-harvests.mjs';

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
assert.equal(select({ group: 'all' }).length, 2136);
assert.equal(select({ group: 'all', expanded: true }).length, 2344);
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
console.log(`图鉴验证通过，共 ${rows.length} 条，种植产物 ${plants.length} 条，田地作物 ${crops.length} 条`);
