// 使用应用的解析、搜索和复制函数，离线核对 2026-12-11 烹饪表（修订 22503）。
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { join } from 'node:path';
import { root } from './source-files.mjs';

const read = file => readFileSync(join(root, 'entry/src/main', file), 'utf8');
const source = stripTypeScriptTypes(read('ets/models/PlanetRecipeModels.ets'));
const { parsePlanetRecipesJson, filterPlanetRecipes, formatRecipeCopyText, findRelatedRecipesByIngredient,
  collectRecipeCategories } = await import('data:text/javascript;base64,' + Buffer.from(source).toString('base64'));
const raw = read('resources/rawfile/data/planet-recipes.json');
const { recipes } = parsePlanetRecipesJson(raw);
const byName = new Map(recipes.map(row => [row.name, row]));
const select = (keyword, filters = {}) => filterPlanetRecipes(recipes, {
  appliance: 'all', category: 'all', tier: 'all', quality: 'all', onlyWithEffect: false, keyword, ...filters
});
const copy = name => formatRecipeCopyText(byName.get(name));

assert.equal(recipes.length, JSON.parse(raw).recipes.length);
assert.equal(recipes.length, 164);
assert.equal(byName.size, recipes.length);
assert.equal(new Set(recipes.map(row => row.id)).size, recipes.length);
assert.ok(!byName.has('神秘的茶'));
for (const row of recipes) {
  assert.ok(row.category && row.quality !== '未知' && row.stamina > 0 && row.sellPrice > 0, row.name);
  if (row.ingredients.length) {
    assert.ok(row.appliance !== '无' && row.tier && [10, 20, 30].includes(row.cookingSeconds), row.name);
    assert.ok(row.ingredients.length >= 2 && row.ingredients.length <= 4, row.name);
  } else {
    assert.ok(['奇迹盛宴', '神秘菜肴'].includes(row.category) && row.obtainSource && !row.cookingSeconds, row.name);
  }
  if (row.effectLimit) {
    assert.ok(row.effect && /^\d+(秒|次)$/.test(row.effectLimit), row.name);
  }
  for (const alias of row.aliases) {
    assert.ok(select(alias).includes(row), alias);
  }
}

const fixed = recipes.filter(row => row.ingredients.length);
assert.equal(fixed.length, 153);
assert.equal(select('秘方').length, 25);
assert.equal(select('', { tier: '秘制' }).length, 25);
assert.equal(select('', { tier: '生日限定', category: '甜点', quality: '紫' }).length, 3);
assert.equal(select('', { tier: '秘制', category: '生日限定', appliance: '烤箱' }).length, 3);
assert.ok(collectRecipeCategories(recipes, '烤箱').includes('生日限定'));
assert.equal(select('', { category: '奇迹盛宴', quality: '金' }).length, 8);
assert.equal(select('', { category: '神秘菜肴', quality: '普通' }).length, 3);
assert.equal(select('', { onlyWithEffect: true }).length, 102);
assert.deepEqual(select('大力播撒'), select('大力播洒'));
for (const word of ['禾夏风味', '塔法风味', '诺森风味', '甜味', '咸味', '10秒', '20秒', '30秒']) {
  const expected = recipes.filter(row => row.flavor === word || row.seasoning?.includes(word.replace('味', '')) ||
    row.cookingSeconds + '秒' === word);
  assert.ok(expected.length > 0, word);
  assert.deepEqual(select(word), expected, word);
}
assert.deepEqual(select('鹤玉 禾夏风味 甜味 30秒'), [byName.get('地三鲜')]);
assert.equal(byName.get('独角仙米面包').appliance, '煮锅');
assert.equal(byName.get('花香蜜瓜派').appliance, '烤箱');
assert.equal(byName.get('梦幻海贝海鲜烩').appliance, '烤箱');
assert.ok(collectRecipeCategories(recipes, '榨汁机').includes('神秘菜肴'));

// 同一槽的可选项均能反查，重复槽不能丢失，也不能把果实颜色当成品质。
for (const name of ['水果', '鲜花']) {
  const matches = select(name, { ingredientName: name });
  assert.ok(matches.includes(byName.get('天然沙拉')));
  assert.ok(matches.includes(byName.get('花果罐罐奶')));
  assert.ok(!matches.includes(byName.get('蓝莓桃包')));
}
assert.ok(findRelatedRecipesByIngredient(recipes, '鲜花', 'r076', recipes.length).includes(byName.get('天然沙拉')));
assert.deepEqual(select('牛奶', { ingredientName: '牛奶' }), select('奶', { ingredientName: '奶' }));
assert.deepEqual(select('金色荤菜'), select('金色素菜'));
assert.equal(select('金色荤菜').length, 3);
assert.match(copy('和煦花果茶'), /（水果或鲜花） \+ 鲜花/);
assert.match(copy('珍蟹腌笃鲜'), /竹笋 \+ 竹笋｜烹饪20秒/);
assert.match(copy('甜饼果茶'), /小麦 \+ 水果｜/);
assert.match(copy('蓝莓桃包'), /小麦\(紫\) \+ 蓝色水果｜/);
assert.match(copy('地三鲜'), /大力播洒 一阶 · 4次｜鹤玉 · 友邻事件/);
assert.match(copy('神秘的菜'), /神秘的味道 · 180秒/);
assert.match(copy('奇迹盛宴炸串碗'), /烹饪炸物时概率触发/);
console.log(`菜谱验证通过，共 ${recipes.length} 道，固定配方 ${fixed.length} 道，特殊产出 ${recipes.length - fixed.length} 道`);
