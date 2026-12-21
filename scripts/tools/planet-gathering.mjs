// 公测 1.0.0 采集图鉴；逐字段依据与同名条目合并规则见 GATHERING-SOURCES.md。
// 同名条目按名称合并，保留代表物品 ID；类别、英文名、获取途径和描述取并集。
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const data = JSON.parse(readFileSync(new URL('../data/planet-gathering.json', import.meta.url), 'utf8'));
assert.equal(data.version, '1.0.0');

export const catalogQualities = ['普通', '蓝品', '紫品', '金品'];
export const gathering = data.groups.flatMap(({ category, items }) => {
  const categoryTags = category.split('、');
  return items.map(item => {
    const quality = item.qualityCode === undefined ? '' : catalogQualities[item.qualityCode];
    const tags = [...new Set([...categoryTags, ...(item.tags ?? [])])];
    assert(Number.isSafeInteger(item.sourceId) && item.sourceId > 0 && item.name && item.nameEn, category);
    assert(quality !== undefined, item.name);
    assert(tags.every(tag => typeof tag === 'string' && tag.length > 0), item.name);
    const row = {
      id: 'gather-' + item.sourceId, sourceId: item.sourceId, group: '采集', category, collection: category,
      scope: '公测', name: item.name, nameEn: item.nameEn, scientificName: '', number: '', quality,
      tags, sets: []
    };
    if (item.qualityCode !== undefined) { row.qualityCode = item.qualityCode; }
    if (item.description) { row.description = item.description; }
    if (item.obtainSource) { row.obtainSource = item.obtainSource; }
    if (item.sellPrice !== undefined) { row.sellPrice = item.sellPrice; }
    if (item.collectionPoints !== undefined) { row.collectionPoints = item.collectionPoints; }
    return row;
  });
});
assert.equal(gathering.length, 171);
assert.equal(new Set(gathering.map(item => item.id)).size, gathering.length);
assert.equal(gathering.filter(item => item.tags.includes('基础材料')).length, 21);
assert.equal(gathering.filter(item => item.tags.includes('万象收藏')).length, 39);
