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
const { CATALOG_GROUPS, parsePlanetCatalog, filterCatalog, relatedCatalog, formatCatalogCopyText, catalogRecipeText } =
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
assert.equal(select({ group: 'all' }).length, 2350);
assert.equal(select({ group: 'all', expanded: true }).length, 2573);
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

const furn = (filter = {}) => select({ group: '家具', ...filter });
const furniture = furn();
const furnitureExpanded = furn({ expanded: true });
for (const expanded of [false, true]) {
  const all = furn({ expanded });
  for (const keyword of ['可制作', '不可制作']) {
    const expected = all.filter(row => Boolean(row.catalogItem.recipe?.length) === (keyword === '可制作'));
    assert.deepEqual(select({ group: 'all', expanded, keyword: ' ' + keyword + ' ' }).map(row => row.id),
      expected.map(row => row.id), keyword + '须按配方判定，且仅返回家具');
    assert.deepEqual(furn({ expanded, keyword, setsOnly: true }).map(row => row.id),
      expected.filter(row => row.catalogItem.sets.length).map(row => row.id));
  }
}
assert.equal(furniture.length, 996);
assert.equal(furnitureExpanded.length, 1030);
assert.equal(furniture.filter(row => row.catalogItem.scope === '扩展').length, 0);
assert.equal(furnitureExpanded.filter(row => row.catalogItem.scope === '扩展').length, 16);
assert.equal(furnitureExpanded.filter(row => row.catalogItem.scope === '三测').length, 18);
for (const [category, count] of Object.entries({
  起居: 229, 装饰物: 337, 功能家具: 134, 硬装: 110, 绿植: 71, 户外布设: 77, 其他: 38
})) {
  assert.equal(furn({ category }).length, count, category);
}
for (const [quality, count] of Object.entries({ 普通: 142, 蓝品: 523, 紫品: 311, 金品: 12, 奇迹: 4 })) {
  assert.equal(furn({ quality }).length, count, quality);
}
assert.equal(furn({ quality: '全部品质' }).filter(row => row.catalogItem.quality === '').length, 4);
assert.equal(furn({ tag: '手工图桌制作' }).length, 294);
assert.equal(furn({ expanded: true, tag: '手工图桌制作' }).length, 306);
assert.equal(furn({ tag: '可染色' }).length, 102);
assert.equal(furn({ tag: '限时' }).length, 78);
assert.equal(furn({ tag: '万象收藏未收录' }).length, 0);
assert.equal(furn({ expanded: true, tag: '万象收藏未收录' }).length, 16);
assert.equal(select({ group: 'all', setsOnly: true }).length, 682);
assert.equal(select({ group: 'all', expanded: true, setsOnly: true }).length, 734);
const furnitureSets = new Set(furniture.flatMap(row => row.catalogItem.sets));
assert.equal(furnitureSets.size, 43);
assert.equal(furn({ expanded: true }).filter(row => row.catalogItem.sets.includes('星礼之夜')).length, 12);

const craftable = furnitureExpanded.filter(row => row.catalogItem.scope !== '三测' &&
  (row.catalogItem.recipe ?? []).length > 0);
assert.equal(craftable.length, 295);
assert.equal(furnitureExpanded.filter(row => row.catalogItem.recipeCard).length, 292);
assert.ok(craftable.every(row => row.catalogItem.craftStation === '手工图桌' &&
  row.catalogItem.recipe.every(ingredient => ingredient.name.length > 0 && ingredient.qty > 0)));
assert.equal(furnitureExpanded.filter(row => row.catalogItem.dyeable).length, 102);
assert.equal(furnitureExpanded.filter(row => row.catalogItem.availability === '限时').length, 78);
assert.equal(furnitureExpanded.filter(row => row.catalogItem.codexStatus === '未收录').length, 16);
for (const name of ['双色矮牵牛盆栽', '温暖拥抱雪人', '矮牵牛盆栽', '缤纷矮牵牛箱']) {
  assert.ok(furniture.some(row => row.name === name), name);
}

const diyBench = furn({ keyword: '手工图桌' }).find(row => row.name === '手工图桌');
const benchItem = diyBench.catalogItem;
assert.equal(benchItem.sourceId, 1101);
assert.equal(benchItem.quality, '普通');
assert.equal(benchItem.footprint, '2×1');
assert.deepEqual(benchItem.colors, ['棕色']);
assert.deepEqual(benchItem.materials, ['金属', '木制']);
assert.equal(benchItem.availability, '常驻');
assert.equal(benchItem.codexStatus, '已收录');
assert.equal(furn({ keyword: '鹤玉' }).some(row => row.name === '不知寒梅案几'), true);
assert.equal(furn({ keyword: '不知寒梅案几' }).find(row => row.name === '不知寒梅案几').catalogItem.neighbor, '鹤玉');
assert.deepEqual(benchItem.recipe, [{ id: 30104, name: '碎木', qty: 5 }]);
assert.equal(benchItem.craftStation, '手工图桌');
assert.equal(benchItem.recipeCard, '创想卡：手工图桌');
assert.equal(benchItem.recipeCardSource, '完成相关备忘事项');
assert.equal(catalogRecipeText(benchItem), '手工图桌：碎木 ×5');
assert.match(formatCatalogCopyText(diyBench),
  /手工图桌｜DIY Bench｜公测｜家具｜其他｜制作台｜编号 1101｜ID 1101｜普通｜占地尺寸 2×1｜颜色 棕色｜材质 金属、木制｜常驻\/限时 常驻｜万象收藏 已收录｜制作方式 手工图桌：碎木 ×5｜创想卡：手工图桌｜创想卡来源 完成相关备忘事项/);
assert.ok(furn({ keyword: '碎木' }).some(row => row.name === '手工图桌'));
assert.ok(furn({ keyword: '金属 木制' }).some(row => row.name === '手工图桌'));

const butterfly = furn({ expanded: true, keyword: '红裙伪珍蛱蝶' }).find(row => row.name === '鹤顶粉蝶挂画');
assert.ok(butterfly);
assert.equal(butterfly.catalogItem.scope, '扩展');
assert.equal(butterfly.catalogItem.codexStatus, '未收录');
assert.ok(butterfly.catalogItem.tags.includes('万象收藏未收录'));
assert.deepEqual(butterfly.catalogItem.recipe.map(({ name, qty }) => ({ name, qty })),
  [{ name: '红裙伪珍蛱蝶', qty: 1 }, { name: '寒松木', qty: 5 }]);
assert.ok(furn({ expanded: true, keyword: '寒松木' }).some(row => row.name === '鹤顶粉蝶挂画'));
assert.ok(formatCatalogCopyText(butterfly).includes('制作方式 手工图桌：红裙伪珍蛱蝶 ×1、寒松木 ×5'));

const starSofa = furn({ keyword: '星礼雪盖沙发' }).find(row => row.name === '星礼雪盖沙发');
assert.ok(starSofa);
assert.equal(starSofa.catalogItem.availability, '限时');
assert.equal(starSofa.catalogItem.activity, '叮铃！星礼节来临');
assert.deepEqual(starSofa.catalogItem.sets, ['星礼之夜']);
assert.equal(catalogRecipeText(starSofa.catalogItem), '不可制作');
assert.ok(furn({ keyword: '不可制作' }).some(row => row.name === '星礼雪盖沙发'));
assert.equal(furn({ keyword: '不可制作' }).some(row => row.name === '手工图桌'), false);
assert.ok(formatCatalogCopyText(starSofa).includes('活动 叮铃！星礼节来临｜万象收藏 已收录｜制作方式 不可制作'));

const greenPath = furn({ keyword: '绿色棋格路' }).find(row => row.name === '绿色棋格路');
assert.ok(greenPath);
assert.equal(greenPath.catalogItem.buyPrice, 1000);
assert.equal(greenPath.catalogItem.category, '其他');

const misc = select({ group: '杂物' });
assert.equal(misc.length, 16);
assert.equal(select({ group: '杂物', tag: '基础材料' }).length, 16);
const ginkgoWood = select({ group: '杂物', keyword: '银杏木' })[0].catalogItem;
assert.equal(ginkgoWood.quality, '蓝品');
assert.equal(ginkgoWood.sellPrice, 5);
assert.ok(ginkgoWood.obtainSource && ginkgoWood.description);
console.log(`图鉴验证通过，共 ${rows.length} 条，种植产物 ${plants.length} 条，采集条目 ${gathered.length} 条，家具 ${furniture.length} 条（可制作 ${furn({ keyword: '可制作' }).length} 条）`);
