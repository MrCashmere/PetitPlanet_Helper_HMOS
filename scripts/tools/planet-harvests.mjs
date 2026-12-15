// 1.0.0 修订 1780800；逐字段依据和筛选表修订号见 HARVEST-SOURCES.md。
// 每组果王共用收藏编号，跳转键必须用物品 ID。采摘物不借用植株的编号或积分。
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const data = JSON.parse(readFileSync(new URL('../data/planet-harvests.json', import.meta.url), 'utf8'));
assert.equal(data.version, '1.0.0');

export const catalogQualities = ['普通', '蓝品', '紫品', '金品'];
export const harvests = data.groups.flatMap(({ category, collection, tags, obtainSource, items }) =>
  items.map(item => {
    const quality = catalogQualities[item.qualityCode];
    assert(Number.isSafeInteger(item.sourceId) && item.sourceId > 0 && item.name && quality, collection);
    return {
      id: 'plant-' + item.sourceId, group: '种植', category, collection, scope: '公测',
      ...item, scientificName: '', quality, obtainSource: item.obtainSource ?? obtainSource,
      tags: [...item.tags, ...tags], sets: []
    };
  }));
assert.equal(harvests.length, 246);
assert.equal(new Set(harvests.map(item => item.id)).size, harvests.length);
