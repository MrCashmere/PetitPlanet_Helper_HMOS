// 公测 1.0.0 家具图鉴；逐字段依据与收录口径见 FURNITURE-SOURCES.md。
// BWiki 家具筛选的 1008 项与 4 项现有公测条目合并，未收录项保留为扩展范围。
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const data = JSON.parse(readFileSync(new URL('../data/planet-furniture.json', import.meta.url), 'utf8'));
assert.equal(data.version, '1.0.0');
assert.equal(data.asOf, '2026-12-21');
assert.equal(data.bwiki.filterRevision, 28399);
assert.equal(data.bwiki.craftRevision, 28746);
assert.equal(data.bwiki.filterRows, 1008);
assert.equal(data.bwiki.collected, 992);
assert.equal(data.bwiki.uncollected, 16);
assert.equal(data.bwiki.craftRows, 305);
assert.equal(data.bwiki.craftFurnitureRows, 292);

const validScopes = new Set(['公测', '扩展', '三测']);
const unique = values => [...new Set(values.filter(value => typeof value === 'string' && value.length > 0))];

function recipeRows(recipe) {
  return recipe.map(({ id, name, qty }) => {
    assert.equal(typeof name === 'string' && name.length > 0 && Number.isSafeInteger(qty) && qty > 0, true,
      '家具配方材料无效：' + name);
    return id === undefined ? { name, qty } : { id, name, qty };
  });
}

function catalogRow(item) {
  assert(Number.isSafeInteger(item.sourceId) && item.sourceId > 0 && item.name && item.nameEn, '家具缺少标识或名称');
  assert(validScopes.has(item.scope), '未知家具范围：' + item.name);
  assert(item.category && item.collection, '家具缺少分类：' + item.name);
  const hasRecipe = Array.isArray(item.recipe) && item.recipe.length > 0;
  const tags = unique([
    item.collection, item.category,
    ...(hasRecipe ? ['手工图桌制作'] : []),
    ...(item.dyeable ? ['可染色'] : []),
    ...(item.availability === '限时' ? ['限时'] : []),
    ...(item.codexStatus === '未收录' ? ['万象收藏未收录'] : [])
  ]);
  const row = {
    id: 'furniture-' + item.sourceId,
    sourceId: item.sourceId,
    group: '家具',
    category: item.category,
    collection: item.collection,
    scope: item.scope,
    name: item.name,
    nameEn: item.nameEn,
    scientificName: '',
    number: String(item.sourceId),
    quality: item.quality ?? '',
    tags,
    sets: item.set ? [item.set] : []
  };
  for (const key of ['description', 'obtainSource', 'buyPrice', 'sellPrice', 'footprint', 'availability', 'activity',
    'neighbor', 'codexStatus', 'craftStation', 'recipeCard', 'recipeCardSource']) {
    if (item[key] !== undefined && item[key] !== '') {
      row[key] = item[key];
    }
  }
  if (item.colors?.length) { row.colors = unique(item.colors); }
  if (item.materials?.length) { row.materials = unique(item.materials); }
  if (item.dyeable) { row.dyeable = true; }
  if (hasRecipe) {
    row.recipe = recipeRows(item.recipe);
    assert.equal(row.craftStation, '手工图桌', '家具配方缺少制作台：' + item.name);
  }
  return row;
}

export const furniture = data.items.map(catalogRow);
export const betaFurniture = data.betaItems.map(catalogRow);

assert.equal(furniture.length, 1012);
assert.equal(furniture.filter(row => row.scope === '公测').length, 996);
assert.equal(furniture.filter(row => row.scope === '扩展').length, 16);
assert.equal(betaFurniture.length, 18);
assert.equal(furniture.filter(row => row.recipe?.length).length, 295);
assert.equal(betaFurniture.filter(row => row.recipe?.length).length, 11);
assert.equal(furniture.filter(row => row.recipeCard).length, 292);
assert.equal(furniture.filter(row => row.dyeable).length, 102);
assert.equal(furniture.filter(row => row.availability === '限时').length, 78);
assert.equal(furniture.filter(row => row.codexStatus === '未收录').length, 16);
assert.equal(new Set(furniture.map(row => row.name)).size, furniture.length);
assert.equal(new Set(furniture.map(row => row.id)).size, furniture.length);
assert.equal(new Set(betaFurniture.map(row => row.id)).size, betaFurniture.length);
assert.equal(furniture.filter(row => row.sets.length > 0).length, 493);
assert.equal(new Set(furniture.flatMap(row => row.sets)).size, 43);
assert(furniture.every(row => !betaFurniture.some(other => other.id === row.id)), '公测与三测家具 ID 不得重复');
