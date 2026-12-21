// 公测 1.0.0 种植与采集资料按物品 ID 检索和跳转。同组果王共用编号，采摘物没有独立收藏编号。
// 果实形态、食材颜色与采集类别用标签表示，品质筛选只看物品品质。未记录的字段不补零。
import type { PlanetRecipe, PlanetRecipeDataset } from './PlanetRecipeModels';

export interface CatalogSize { min: number; max: number; unit: string; }
export interface PlanetCatalogItem {
  id: string;
  sourceId?: number;
  name: string;
  nameEn: string;
  scientificName: string;
  group: string;
  category: string;
  collection: string;
  scope: string;
  number: string;
  quality: string;
  qualityCode?: number;
  sizeRange?: CatalogSize;
  description?: string;
  collectionPoints?: number;
  obtainSource?: string;
  stamina?: number;
  sellPrice?: number;
  tags: string[];
  sets: string[];
}

interface CatalogDocument { version: string; items: PlanetCatalogItem[]; }
export const CATALOG_GROUPS: string[] = ['昆虫','鱼类','种植','采集','家具','服饰','杂物'];
export const CATALOG_QUALITIES: string[] = ['全部品质','普通','蓝品','紫品','金品'];

export function parsePlanetCatalog(raw: string): PlanetRecipeDataset {
  const document = JSON.parse(raw) as CatalogDocument;
  if (!document.version || !Array.isArray(document.items)) { throw new Error('Invalid catalog'); }
  const recipes = document.items.map((item: PlanetCatalogItem): PlanetRecipe => {
    const text = [item.name, item.nameEn, item.scientificName, item.group, item.category, item.collection,
      item.number, String(item.sourceId ?? ''), item.quality, item.scope, item.obtainSource ?? '',
      item.description ?? '']
      .concat(item.tags, item.sets).join(' ').toLowerCase();
    return { id: item.id, name: item.name, group: item.group, category: item.category, tags: item.tags,
      catalogItem: item, searchText: text, aliases: [], ingredients: [], tier: '', quality: '未知',
      appliance: '无', effect: '', obtainSource: '', stamina: 0, unlockLevel: 0 };
  });
  return { version: document.version, recipes: recipes };
}

export interface CatalogFilter {
  expanded: boolean;
  group: string;
  category: string;
  quality: string;
  setsOnly: boolean;
  keyword: string;
  tag: string;
}
export function filterCatalog(rows: PlanetRecipe[], filter: CatalogFilter): PlanetRecipe[] {
  const word = filter.keyword.trim().toLowerCase();
  return rows.filter(row => {
    const item = row.catalogItem;
    return item !== undefined && (filter.expanded || item.scope === '公测') &&
      (filter.group === 'all' || item.group === filter.group) && (filter.category === 'all' || item.category === filter.category) &&
      (filter.quality === '全部品质' || item.quality === filter.quality) && (!filter.setsOnly || item.sets.length > 0) &&
      (!filter.tag || item.tags.includes(filter.tag)) && (!word || (row.searchText ?? '').includes(word));
  });
}

export function relatedCatalog(rows: PlanetRecipe[], selected: PlanetCatalogItem, bySet: boolean,
  expanded: boolean): PlanetRecipe[] {
  const matches: PlanetRecipe[] = [];
  for (const row of rows) {
    const item = row.catalogItem;
    if (!item || item.id === selected.id || item.group !== selected.group || (!expanded && item.scope !== '公测')) { continue; }
    if (bySet ? item.sets.some(name => selected.sets.includes(name)) : item.collection === selected.collection) {
      matches.push(row);
      if (!bySet && matches.length === 8) { break; }
    }
  }
  return matches;
}
export function catalogSizeText(item: PlanetCatalogItem): string {
  const size = item.sizeRange;
  return size ? size.min + '–' + size.max + ' ' + size.unit : '';
}
export function formatCatalogCopyText(row: PlanetRecipe): string {
  const item = row.catalogItem;
  if (!item) { return row.name; }
  return [item.name, item.nameEn, item.scientificName, item.scope, item.group, item.category,
    item.collection !== item.category ? item.collection : '',
    item.number ? '编号 ' + item.number : '', item.sourceId === undefined ? '' : 'ID ' + item.sourceId,
    item.quality, catalogSizeText(item), item.collectionPoints === undefined ? '' : '收藏积分 ' + item.collectionPoints,
    item.obtainSource ?? '', item.description ?? '', item.stamina === undefined ? '' : item.stamina + '力气',
    item.sellPrice === undefined ? '' : '售价 ' + item.sellPrice, item.sets.join('、'), item.tags.join('、')]
    .filter(value => value.length > 0).join('｜');
}
