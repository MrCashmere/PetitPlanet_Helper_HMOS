import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { root } from './source-files.mjs';
import { catalogQualities, harvests } from './planet-harvests.mjs';
import { gathering } from './planet-gathering.mjs';
import { betaFurniture, furniture } from './planet-furniture.mjs';

const args = process.argv.slice(2);
const input = args.find(arg => arg !== '--check');
const reviewedArchive = /_纯数据复核版_(\d{4}-\d{2}-\d{2})\.zip$/;
function latestArchive() {
  const candidates = fs.readdirSync(root).filter(name => reviewedArchive.test(name));
  const latestDate = candidates.map(name => name.match(reviewedArchive)[1]).sort().at(-1);
  const latest = candidates.filter(name => name.match(reviewedArchive)[1] === latestDate);
  assert.equal(latest.length, 1, '请指定唯一的最新复核版压缩包');
  return path.join(root, latest[0]);
}
const archive = input ? path.resolve(input) : latestArchive();
const readMember = member => execFileSync('unzip', ['-p', archive, member], { maxBuffer: 16 * 1024 * 1024 });
const manifest = JSON.parse(readMember('manifest.json'));
const categories = [['insects','昆虫',96],['fish','鱼类',139],['furniture','家具',953],['clothing','服饰',686],['misc','杂物',16]];
const items = [];
const sets = [];
const unique = values => [...new Set(values.filter(Boolean))];

function furnitureReviews() {
  const member = 'review/furniture.json';
  if (input && !reviewedArchive.test(path.basename(archive))) {
    const members = execFileSync('unzip', ['-Z1', archive], { encoding: 'utf8' }).trimEnd().split('\n');
    if (!members.includes(member)) return [];
  }
  const first = JSON.parse(readMember(member));
  const directory = path.dirname(archive);
  const secondRound = /家具复核增量_(\d{4}-\d{2}-\d{2})_第二轮\.json$/;
  const rounds = fs.readdirSync(directory).map(name => ({ name, date: name.match(secondRound)?.[1] }))
    .filter(file => file.date && file.date >= first.asOf)
    .sort((a, b) => a.date.localeCompare(b.date) || a.name.localeCompare(b.name));
  return [first, ...rounds.map(file => JSON.parse(fs.readFileSync(path.join(directory, file.name), 'utf8')))];
}

// 按版本核对家具，再按物品 ID 归入同一张卡。只出现在待查清单里的 ID 不产生标签。
function furnitureLabels(data, reviews) {
  const live = new Map(data.live.map(row => [row.id, row.name]));
  const beta = new Map(data.beta.map(row => [row.id, row.name]));
  const labels = new Map();
  for (const review of reviews) {
    assert(review.category === '家具' && Array.isArray(review.confirmedUpdates), '无效的家具增量');
    for (const { version, id, name, observations } of review.confirmedUpdates) {
      assert(version === 'live' || version === 'beta', '未知家具版本');
      assert(Number.isSafeInteger(id) && (version === 'live' ? live : beta).get(id) === name && name,
        '家具版本、编号与名称不匹配：' + id);
      assert(Array.isArray(observations) && observations.length > 0, '家具缺少确认属性：' + id);
      const scope = version === 'live' ? '公测' : '三测';
      const facts = labels.get(id) ?? new Map();
      if (live.has(id) && live.get(id) !== name) facts.set(scope + '名', scope + '名：' + name);
      for (const observation of observations) {
        if (observation.subject === '创想卡') {
          assert(typeof observation.name === 'string' && /^创想卡：[^\s：/]+$/u.test(observation.name) &&
            Number.isSafeInteger(observation.id) && observation.id > 0, '创想卡缺少名称或编号：' + id);
          facts.set(scope + '创想卡' + observation.id, scope + observation.name + '（' + observation.id + '）');
        } else {
          assert.equal(observation.subject, '万象收藏条目', '未识别的家具属性：' + id);
          if (observation.status?.includes('未解锁') && observation.display === '灰色图标，带问号') {
            facts.set(scope + '未解锁', scope + '收藏 · 未解锁灰色问号');
          } else if (observation.status?.includes('已在玩家存档中解锁') && observation.display === '彩色图标，带「新」标记') {
            facts.set(scope + '已解锁', scope + '收藏 · 解锁后彩色「新」标记');
          } else {
            throw new Error('未识别的收藏图标状态：' + id);
          }
        }
      }
      labels.set(id, facts);
    }
  }
  return labels;
}

const reviews = furnitureReviews();
for (const [key, group, count] of categories) {
  const bytes = readMember(key + '.json');
  assert.equal(createHash('sha256').update(bytes).digest('hex'), manifest.categories[key].sha256);
  const data = JSON.parse(bytes);
  assert.equal(data.live.length, count);
  const labels = key === 'furniture' ? furnitureLabels(data, reviews) : new Map();
  const memberships = new Map();
  for (const [field, scope] of [['sets','公测'], ['betaSets','三测']]) {
    for (const set of data[field] ?? []) {
      sets.push({ id: set.id, name: set.name, scope, memberIds: set.memberIds.map(id => key + '-' + id) });
      for (const id of set.memberIds) memberships.set(id, unique([...(memberships.get(id) ?? []), set.name]));
    }
  }
  const beta = new Map(data.beta.map(row => [row.id, row]));
  const seen = new Set();
  const add = (row, scope) => {
    assert(row.id != null || (scope === '任务生物' && row.name), '条目缺少标识');
    const identity = row.id ?? 'task-' + row.name;
    assert(!seen.has(identity), '重复条目 ' + key + '-' + identity);
    seen.add(identity);
    const types = (row.type ?? '').split(',').filter(Boolean);
    const category = key === 'insects' ? row.group ?? row.category : key === 'fish' ? row.type :
      key === 'clothing' ? types[0] ?? row.category : row.category ?? group;
    const tags = unique([row.group, row.subcategory, row.category, ...types, ...Object.values(row.attributes ?? {}).flat(),
      ...(labels.get(row.id)?.values() ?? [])]);
    const quality = catalogQualities[row.qualityCode] ?? '';
    items.push({
      id: key + '-' + identity, sourceId: row.id ?? undefined, group, category, scope, name: row.name,
      nameEn: row.nameEn ?? '', scientificName: row.scientificName ?? '',
      number: String(row.displayNumber ?? row.number ?? row.id ?? ''), quality, qualityCode: row.qualityCode,
      sizeRange: row.sizeRange, collection: row.group ?? row.subcategory ?? category,
      tags, attributes: row.attributes, sets: unique([row.set, ...(memberships.get(row.id) ?? [])])
    });
  };
  for (const row of data.live) add({ ...beta.get(row.id), ...row }, '公测');
  for (const row of data.beta) if (!seen.has(row.id)) add(row, '三测');
  for (const row of data.extended ?? []) add(row, '扩展');
  for (const row of data.taskRecords ?? []) add(row, '任务生物');
}
const furnitureById = new Map(furniture.map(row => [row.id, row]));
const betaFurnitureById = new Map(betaFurniture.map(row => [row.id, row]));
for (let index = 0; index < items.length; index++) {
  const row = items[index];
  if (row.group !== '家具') { continue; }
  const curated = furnitureById.get(row.id) ?? betaFurnitureById.get(row.id);
  if (!curated) { throw new Error('家具条目不在 BWiki 核对数据中：' + row.id); }
  items[index] = {
    ...curated,
    tags: unique([...row.tags, ...curated.tags]),
    sets: unique([...row.sets, ...curated.sets])
  };
}
const existingFurnitureIds = new Set(items.filter(row => row.group === '家具').map(row => row.id));
for (const row of [...furniture, ...betaFurniture]) {
  if (!existingFurnitureIds.has(row.id)) { items.push(row); }
}
const gatheringBySourceId = new Map(gathering.map(row => [row.sourceId, row]));
for (const row of items) {
  if (row.group !== '杂物' || row.sourceId === undefined) { continue; }
  const info = gatheringBySourceId.get(row.sourceId);
  if (!info) { continue; }
  if (info.description) { row.description = info.description; }
  if (info.quality) { row.quality = info.quality; row.qualityCode = info.qualityCode; }
  if (info.obtainSource) { row.obtainSource = info.obtainSource; }
  if (info.sellPrice !== undefined) { row.sellPrice = info.sellPrice; }
  row.tags = unique([...row.tags, ...info.tags]);
}
items.push(...harvests, ...gathering);
const keys = new Set(items.map(row => row.id));
assert.equal(keys.size, items.length);
assert(sets.every(set => set.memberIds.every(id => keys.has(id))), '套装成员缺失');
const output = JSON.stringify({ version: '1.0.0', items, sets }) + '\n';
const target = path.join(root, 'entry/src/main/resources/rawfile/data/planet-catalog.json');
if (args.includes('--check')) assert.equal(fs.readFileSync(target, 'utf8') === output, true, '图鉴需重新生成');
else fs.writeFileSync(target, output);
console.log(['公测','三测','扩展','任务生物'].map(scope => scope + ' ' + items.filter(row => row.scope === scope).length).join('，') +
  '，合计 ' + items.length + '，版本套装记录 ' + sets.length);
console.log('采集条目 ' + gathering.length + '，其中基础材料 ' +
  gathering.filter(row => row.tags.includes('基础材料')).length);
console.log('家具条目 ' + furniture.length + '（公测 ' + furniture.filter(row => row.scope === '公测').length +
  '，扩展 ' + furniture.filter(row => row.scope === '扩展').length + '），三测独有 ' + betaFurniture.length +
  '，可制作 ' + furniture.filter(row => row.recipe?.length).length);
console.log('家具确认条数（按轮） ' + reviews.map(review => review.confirmedUpdates.length).join(' / '));
