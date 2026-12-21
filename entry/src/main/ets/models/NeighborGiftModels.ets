/**
 * 友邻送礼记录的数据结构、日期处理、排序规则与本地搜索索引。
 * 日期使用本地日历日，搜索返回完整结果；同名条目不会自动推断绑定。
 */
import type { PlanetRecipe, PlanetRecipeDataset } from './PlanetRecipeModels';

export type NeighborGiftSource = 'catalog' | 'recipe';

export interface NeighborGiftCatalogRef {
  source: NeighborGiftSource;
  id: string;
}

export interface NeighborGiftRecord {
  id: string;
  neighborId: string;
  sentOn: string;
  giftName: string;
  catalogRef: NeighborGiftCatalogRef | null;
  createdAtMs: number;
}

export interface NeighborGiftDocument {
  schemaVersion: number;
  records: NeighborGiftRecord[];
}

export interface GiftSearchCandidate {
  key: string;
  source: NeighborGiftSource;
  id: string;
  name: string;
  badge: string;
  category: string;
  detail: string;
  sourceLabel: string;
}

interface GiftSearchEntry {
  candidate: GiftSearchCandidate;
  normalizedName: string;
  englishTerms: string[];
  aliasTerms: string[];
}

interface RankedGiftMatch {
  entry: GiftSearchEntry;
  rank: number;
}

function padNumber(value: number, width: number): string {
  return value.toString().padStart(width, '0');
}

function isLeapYear(year: number): boolean {
  return year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
}

function daysInMonth(year: number, month: number): number {
  if (month === 2) {
    return isLeapYear(year) ? 29 : 28;
  }
  if (month === 4 || month === 6 || month === 9 || month === 11) {
    return 30;
  }
  return 31;
}

export function isValidGiftDateKey(value: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    return false;
  }
  const year: number = Number(value.substring(0, 4));
  const month: number = Number(value.substring(5, 7));
  const day: number = Number(value.substring(8, 10));
  return year >= 1 && month >= 1 && month <= 12 && day >= 1 && day <= daysInMonth(year, month);
}

export function localGiftDateKey(date: Date): string {
  return padNumber(date.getFullYear(), 4) + '-' + padNumber(date.getMonth() + 1, 2) + '-' +
    padNumber(date.getDate(), 2);
}

export function todayGiftDateKey(): string {
  return localGiftDateKey(new Date());
}

export function shiftGiftDateKey(value: string, dayOffset: number): string {
  if (!isValidGiftDateKey(value)) {
    return '';
  }
  const year: number = Number(value.substring(0, 4));
  const month: number = Number(value.substring(5, 7));
  const day: number = Number(value.substring(8, 10));
  const date: Date = new Date(0);
  date.setUTCHours(0, 0, 0, 0);
  date.setUTCFullYear(year, month - 1, day + dayOffset);
  return padNumber(date.getUTCFullYear(), 4) + '-' + padNumber(date.getUTCMonth() + 1, 2) + '-' +
    padNumber(date.getUTCDate(), 2);
}

export function giftDateForPicker(value: string): Date | null {
  if (!isValidGiftDateKey(value)) {
    return null;
  }
  const date: Date = new Date(0);
  date.setHours(12, 0, 0, 0);
  date.setFullYear(Number(value.substring(0, 4)), Number(value.substring(5, 7)) - 1,
    Number(value.substring(8, 10)));
  return date;
}

export function formatGiftDateDisplay(value: string): string {
  if (!isValidGiftDateKey(value)) {
    return '';
  }
  return value.substring(0, 4) + '年' + value.substring(5, 7) + '月' + value.substring(8, 10) + '日';
}

export function normalizeGiftSearch(value: string): string {
  try {
    return value.normalize('NFKC').trim().toLowerCase();
  } catch (_) {
    return value.trim().toLowerCase();
  }
}

export function giftSourceLabel(source: NeighborGiftSource | null): string {
  if (source === 'catalog') {
    return '图鉴';
  }
  if (source === 'recipe') {
    return '菜谱';
  }
  return '手填';
}

export function neighborGiftDraftError(sentOn: string, giftName: string,
  today: string = todayGiftDateKey()): string {
  if (giftName.trim().length === 0) {
    return '请输入礼物名称';
  }
  if (!isValidGiftDateKey(sentOn)) {
    return '日期无效';
  }
  if (sentOn > today) {
    return '日期不能晚于今天';
  }
  return '';
}

export function cloneGiftCatalogRef(ref: NeighborGiftCatalogRef | null): NeighborGiftCatalogRef | null {
  if (ref === null) {
    return null;
  }
  return { source: ref.source, id: ref.id };
}

export function cloneNeighborGiftRecord(record: NeighborGiftRecord): NeighborGiftRecord {
  return {
    id: record.id,
    neighborId: record.neighborId,
    sentOn: record.sentOn,
    giftName: record.giftName,
    catalogRef: cloneGiftCatalogRef(record.catalogRef),
    createdAtMs: record.createdAtMs
  };
}

function validCatalogRef(ref: NeighborGiftCatalogRef | null): boolean {
  if (ref === null) {
    return true;
  }
  if (typeof ref !== 'object') {
    return false;
  }
  return (ref.source === 'catalog' || ref.source === 'recipe') &&
    typeof ref.id === 'string' && ref.id.trim().length > 0;
}

export function isValidNeighborGiftRecord(record: NeighborGiftRecord): boolean {
  if (record === null || typeof record !== 'object') {
    return false;
  }
  return typeof record.id === 'string' && record.id.trim().length > 0 &&
    typeof record.neighborId === 'string' && record.neighborId.trim().length > 0 &&
    typeof record.sentOn === 'string' && isValidGiftDateKey(record.sentOn) &&
    typeof record.giftName === 'string' && record.giftName.trim().length > 0 &&
    validCatalogRef(record.catalogRef) &&
    typeof record.createdAtMs === 'number' && Number.isInteger(record.createdAtMs) &&
    record.createdAtMs >= 0 && record.createdAtMs <= Number.MAX_SAFE_INTEGER;
}

export function parseNeighborGiftDocument(raw: string): NeighborGiftDocument {
  if (raw.length === 0) {
    return { schemaVersion: 1, records: [] };
  }
  let parsed: NeighborGiftDocument;
  try {
    parsed = JSON.parse(raw) as NeighborGiftDocument;
  } catch (_) {
    throw new Error('数据格式无效');
  }
  if (parsed === null || typeof parsed !== 'object') {
    throw new Error('数据格式无效');
  }
  if (typeof parsed.schemaVersion !== 'number' || !Number.isInteger(parsed.schemaVersion)) {
    throw new Error('数据格式无效');
  }
  if (parsed.schemaVersion !== 1) {
    throw new Error(parsed.schemaVersion > 1 ? '数据版本较新' : '数据格式无效');
  }
  if (!Array.isArray(parsed.records)) {
    throw new Error('数据已损坏');
  }
  const records: NeighborGiftRecord[] = [];
  const ids: Set<string> = new Set<string>();
  for (const item of parsed.records) {
    if (!isValidNeighborGiftRecord(item) || ids.has(item.id)) {
      throw new Error('数据已损坏');
    }
    ids.add(item.id);
    records.push(cloneNeighborGiftRecord(item));
  }
  return { schemaVersion: 1, records: records };
}

export function encodeNeighborGiftDocument(document: NeighborGiftDocument): string {
  const records: NeighborGiftRecord[] = [];
  for (const record of document.records) {
    records.push(cloneNeighborGiftRecord(record));
  }
  return JSON.stringify({ schemaVersion: 1, records: records });
}

export function compareNeighborGiftRecords(left: NeighborGiftRecord, right: NeighborGiftRecord): number {
  if (left.sentOn !== right.sentOn) {
    return left.sentOn > right.sentOn ? -1 : 1;
  }
  if (left.createdAtMs !== right.createdAtMs) {
    return right.createdAtMs > left.createdAtMs ? 1 : -1;
  }
  if (left.id === right.id) {
    return 0;
  }
  return left.id < right.id ? -1 : 1;
}

export function sortNeighborGiftRecords(records: NeighborGiftRecord[]): NeighborGiftRecord[] {
  const sorted: NeighborGiftRecord[] = records.slice();
  sorted.sort(compareNeighborGiftRecords);
  return sorted;
}

function normalizedTerms(values: string[]): string[] {
  const terms: string[] = [];
  for (const value of values) {
    const normalized: string = normalizeGiftSearch(value);
    if (normalized.length > 0 && terms.indexOf(normalized) < 0) {
      terms.push(normalized);
    }
  }
  return terms;
}

function displayTerms(values: string[]): string {
  const parts: string[] = [];
  for (const value of values) {
    const trimmed: string = value.trim();
    if (trimmed.length > 0) {
      parts.push(trimmed);
    }
  }
  return parts.join('、');
}

function compareCodeUnits(left: string, right: string): number {
  if (left === right) {
    return 0;
  }
  return left < right ? -1 : 1;
}

export class NeighborGiftSearchIndex {
  private entries: GiftSearchEntry[] = [];
  private seen: Set<string> = new Set<string>();

  constructor(catalogRows: PlanetRecipe[], recipeRows: PlanetRecipe[]) {
    for (const row of catalogRows) {
      const item = row.catalogItem;
      if (item === undefined || item.name.trim().length === 0) {
        continue;
      }
      const source: NeighborGiftSource = 'catalog';
      const key: string = source + ':' + item.id;
      if (this.seen.has(key)) {
        continue;
      }
      const primaryDetail: string = item.nameEn.trim().length > 0 ? item.nameEn.trim() :
        item.scientificName.trim();
      const categoryParts: string[] = [];
      if (item.group.trim().length > 0) {
        categoryParts.push(item.group.trim());
      }
      if (item.category.trim().length > 0) {
        categoryParts.push(item.category.trim());
      }
      this.add({
        key: key,
        source: source,
        id: item.id,
        name: item.name.trim(),
        badge: item.scope.trim().length > 0 ? item.scope.trim() : item.group.trim(),
        category: categoryParts.join(' · '),
        detail: primaryDetail,
        sourceLabel: giftSourceLabel(source)
      }, [item.nameEn, item.scientificName], []);
    }
    for (const recipe of recipeRows) {
      if (recipe.name.trim().length === 0) {
        continue;
      }
      const source: NeighborGiftSource = 'recipe';
      const key: string = source + ':' + recipe.id;
      if (this.seen.has(key)) {
        continue;
      }
      const primaryDetail: string = displayTerms(recipe.aliases).length > 0 ?
        displayTerms(recipe.aliases) : (recipe.neighbor ?? '').trim();
      this.add({
        key: key,
        source: source,
        id: recipe.id,
        name: recipe.name.trim(),
        badge: recipe.tier.trim().length > 0 ? recipe.tier.trim() : recipe.category.trim(),
        category: recipe.category.trim(),
        detail: primaryDetail,
        sourceLabel: giftSourceLabel(source)
      }, [], recipe.aliases);
    }
  }

  private add(candidate: GiftSearchCandidate, english: string[], aliases: string[]): void {
    this.seen.add(candidate.key);
    this.entries.push({
      candidate: candidate,
      normalizedName: normalizeGiftSearch(candidate.name),
      englishTerms: normalizedTerms(english),
      aliasTerms: normalizedTerms(aliases)
    });
  }

  private rank(entry: GiftSearchEntry, query: string): number {
    if (entry.normalizedName === query) {
      return 0;
    }
    if (entry.normalizedName.startsWith(query)) {
      return 1;
    }
    if (entry.normalizedName.includes(query)) {
      return 2;
    }
    for (const term of entry.englishTerms) {
      if (term.includes(query)) {
        return 3;
      }
    }
    for (const term of entry.aliasTerms) {
      if (term.includes(query)) {
        return 3;
      }
    }
    return -1;
  }

  search(query: string): GiftSearchCandidate[] {
    const normalized: string = normalizeGiftSearch(query);
    if (normalized.length === 0) {
      return [];
    }
    const matches: RankedGiftMatch[] = [];
    for (const entry of this.entries) {
      const rank: number = this.rank(entry, normalized);
      if (rank >= 0) {
        matches.push({ entry: entry, rank: rank });
      }
    }
    matches.sort((left: RankedGiftMatch, right: RankedGiftMatch): number => {
      if (left.rank !== right.rank) {
        return left.rank - right.rank;
      }
      if (left.entry.candidate.name.length !== right.entry.candidate.name.length) {
        return left.entry.candidate.name.length - right.entry.candidate.name.length;
      }
      const byName: number = compareCodeUnits(left.entry.normalizedName, right.entry.normalizedName);
      if (byName !== 0) {
        return byName;
      }
      return compareCodeUnits(left.entry.candidate.key, right.entry.candidate.key);
    });
    const results: GiftSearchCandidate[] = [];
    for (const match of matches) {
      results.push(match.entry.candidate);
    }
    return results;
  }

  exactNameMatches(name: string): GiftSearchCandidate[] {
    const normalized: string = normalizeGiftSearch(name);
    if (normalized.length === 0) {
      return [];
    }
    const matches: GiftSearchCandidate[] = [];
    for (const entry of this.entries) {
      if (entry.normalizedName === normalized) {
        matches.push(entry.candidate);
      }
    }
    matches.sort((left: GiftSearchCandidate, right: GiftSearchCandidate): number =>
      compareCodeUnits(left.key, right.key));
    return matches;
  }
}

export class NeighborGiftSearchIndexCache {
  private lastCatalogRows: PlanetRecipe[] | null = null;
  private lastRecipeRows: PlanetRecipe[] | null = null;
  private lastCatalogVersion: string = '';
  private lastRecipeVersion: string = '';
  private index: NeighborGiftSearchIndex | null = null;

  get(catalog: PlanetRecipeDataset, recipes: PlanetRecipeDataset): NeighborGiftSearchIndex {
    if (this.index !== null && this.lastCatalogRows === catalog.recipes &&
      this.lastRecipeRows === recipes.recipes && this.lastCatalogVersion === catalog.version &&
      this.lastRecipeVersion === recipes.version) {
      return this.index;
    }
    this.index = new NeighborGiftSearchIndex(catalog.recipes, recipes.recipes);
    this.lastCatalogRows = catalog.recipes;
    this.lastRecipeRows = recipes.recipes;
    this.lastCatalogVersion = catalog.version;
    this.lastRecipeVersion = recipes.version;
    return this.index;
  }
}

export const NEIGHBOR_GIFT_SEARCH_CACHE: NeighborGiftSearchIndexCache =
  new NeighborGiftSearchIndexCache();
