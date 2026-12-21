// 公测 1.0.0 种植、采集与家具资料按物品 ID 检索和跳转。同组果王共用编号，采摘物没有独立收藏编号。
// 果实形态、食材颜色与采集类别用标签表示，品质筛选只看物品品质。未记录的字段不补零。
import type { PlanetRecipe, PlanetRecipeDataset } from './PlanetRecipeModels';

export interface CatalogSize { min: number; max: number; unit: string; }
export interface CatalogRecipeIngredient {
  id?: number;
  name: string;
  qty: number;
}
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
  buyPrice?: number;
  stamina?: number;
  sellPrice?: number;
  footprint?: string;
  colors?: string[];
  materials?: string[];
  dyeable?: boolean;
  availability?: string;
  activity?: string;
  neighbor?: string;
  codexStatus?: string;
  recipe?: CatalogRecipeIngredient[];
  craftStation?: string;
  recipeCard?: string;
  recipeCardSource?: string;
  tags: string[];
  sets: string[];
}

interface CatalogDocument { version: string; items: PlanetCatalogItem[]; }
export const CATALOG_GROUPS: string[] = ['昆虫','鱼类','种植','采集','家具','服饰','杂物'];
export const CATALOG_QUALITIES: string[] = ['全部品质','普通','蓝品','紫品','金品','奇迹'];

export function parsePlanetCatalog(raw: string): PlanetRecipeDataset {
  const document = JSON.parse(raw) as CatalogDocument;
  if (!document.version || !Array.isArray(document.items)) { throw new Error('Invalid catalog'); }
  const recipes = document.items.map((item: PlanetCatalogItem): PlanetRecipe => {
    const recipeText: string[] = [];
    for (const ingredient of item.recipe ?? []) {
      recipeText.push(ingredient.name, ingredient.name + ' ×' + ingredient.qty);
    }
    const text = [item.name, item.nameEn, item.scientificName, item.group, item.category, item.collection,
      item.number, String(item.sourceId ?? ''), item.quality, item.scope, item.obtainSource ?? '',
      item.description ?? '', item.footprint ?? '', item.availability ?? '', item.activity ?? '',
      item.neighbor ?? '', item.codexStatus ?? '', item.craftStation ?? '', item.recipeCard ?? '', item.recipeCardSource ?? '',
      item.dyeable ? '可染色' : '', catalogRecipeText(item)]
      .concat(item.colors ?? [], item.materials ?? [], recipeText, item.tags, item.sets).join(' ').toLowerCase();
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
export function catalogMatchesKeyword(row: PlanetRecipe, word: string): boolean {
  if (word === '可制作' || word === '不可制作') {
    const item = row.catalogItem;
    return item?.group === '家具' && ((item.recipe?.length ?? 0) > 0) === (word === '可制作');
  }
  return !word || (row.searchText ?? '').includes(word);
}

export function filterCatalog(rows: PlanetRecipe[], filter: CatalogFilter): PlanetRecipe[] {
  const word = filter.keyword.trim().toLowerCase();
  return rows.filter(row => {
    const item = row.catalogItem;
    return item !== undefined && (filter.expanded || item.scope === '公测') &&
      (filter.group === 'all' || item.group === filter.group) && (filter.category === 'all' || item.category === filter.category) &&
      (filter.quality === '全部品质' || item.quality === filter.quality) && (!filter.setsOnly || item.sets.length > 0) &&
      (!filter.tag || item.tags.includes(filter.tag)) && catalogMatchesKeyword(row, word);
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
export function catalogRecipeText(item: PlanetCatalogItem): string {
  const recipe: CatalogRecipeIngredient[] = item.recipe ?? [];
  if (recipe.length === 0) {
    return item.group === '家具' ? '不可制作' : '';
  }
  const station: string = item.craftStation && item.craftStation.length > 0 ? item.craftStation : '手工图桌';
  return station + '：' + recipe.map((ingredient: CatalogRecipeIngredient): string =>
    ingredient.name + ' ×' + ingredient.qty).join('、');
}
export function formatCatalogCopyText(row: PlanetRecipe): string {
  const item = row.catalogItem;
  if (!item) { return row.name; }
  const colors: string[] = item.colors ?? [];
  const materials: string[] = item.materials ?? [];
  const hasRecipe: boolean = (item.recipe ?? []).length > 0;
  const recipe: string = item.group === '家具' ? catalogRecipeText(item) : (hasRecipe ? catalogRecipeText(item) : '');
  return [item.name, item.nameEn, item.scientificName, item.scope, item.group, item.category,
    item.collection !== item.category ? item.collection : '',
    item.number ? '编号 ' + item.number : '', item.sourceId === undefined ? '' : 'ID ' + item.sourceId,
    item.quality, catalogSizeText(item), item.footprint ? '占地尺寸 ' + item.footprint : '',
    colors.length > 0 ? '颜色 ' + colors.join('、') : '',
    materials.length > 0 ? '材质 ' + materials.join('、') : '',
    item.availability ? '常驻/限时 ' + item.availability : '',
    item.activity ? '活动 ' + item.activity : '', item.neighbor ? '相关友邻 ' + item.neighbor : '',
    item.dyeable ? '可染色' : '',
    item.codexStatus ? '万象收藏 ' + item.codexStatus : '',
    recipe ? '制作方式 ' + recipe : '', item.recipeCard ?? '', item.recipeCardSource ? '创想卡来源 ' + item.recipeCardSource : '',
    item.collectionPoints === undefined ? '' : '收藏积分 ' + item.collectionPoints,
    item.obtainSource ?? '', item.description ?? '', item.stamina === undefined ? '' : item.stamina + '力气',
    item.buyPrice === undefined ? '' : '购买价 ' + item.buyPrice,
    item.sellPrice === undefined ? '' : '售价 ' + item.sellPrice, item.sets.join('、'), item.tags.join('、')]
    .filter(value => value.length > 0).join('｜');
}
