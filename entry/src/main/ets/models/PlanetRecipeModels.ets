import type { PlanetCatalogItem } from './PlanetCatalogModels';

export type PlanetRecipeApplianceTab = 'all' | '煮锅' | '榨汁机' | '烤箱';
export type PlanetRecipeAppliance = '煮锅' | '榨汁机' | '烤箱' | '无';
export type PlanetRecipeQuality = '基础' | '紫' | '金' | '未知';
export type PlanetRecipeTier = '简单' | '招牌' | '宴客' | '秘制' | '生日限定' | '奇迹盛宴';
export type PlanetRecipeRarity = '普通' | '蓝' | '紫' | '金';
export type PlanetRecipeQualityFilter = 'all' | '基础' | '紫' | '金';
export type PlanetRecipeTierFilter = 'all' | PlanetRecipeTier;

export const PLANET_RECIPE_CATEGORIES: string[] = [
  '炒菜', '炖菜', '烧烤', '汤羹', '甜点', '饮品', '炸物', '主食', '生日限定', '奇迹盛宴'
];

export interface PlanetRecipeIngredient {
  name: string;
  rarity: PlanetRecipeRarity;
}

export interface PlanetRecipe {
  group?: string;
  catalogItem?: PlanetCatalogItem;
  searchText?: string;
  id: string;
  name: string;
  aliases: string[];
  category: string;
  tier: PlanetRecipeTier | '';
  quality: PlanetRecipeQuality;
  appliance: PlanetRecipeAppliance;
  stamina: number;
  unlockLevel: number;
  effect: string;
  tags: string[];
  obtainSource: string;
  ingredients: PlanetRecipeIngredient[];
}

export interface PlanetRecipeDataset {
  version: string;
  recipes: PlanetRecipe[];
}

export interface PlanetRecipeFilter {
  appliance: PlanetRecipeApplianceTab;
  category: string;
  quality: PlanetRecipeQualityFilter;
  tier: PlanetRecipeTierFilter;
  onlyWithEffect: boolean;
  keyword: string;
  ingredientName?: string;
}

export function recipeApplianceTab(value: string): PlanetRecipeApplianceTab {
  if (value === '煮锅' || value === '榨汁机' || value === '烤箱') {
    return value;
  }
  return 'all';
}

function textValue(value: string | undefined): string {
  return typeof value === 'string' ? value.trim() : '';
}

function textList(values: string[] | undefined): string[] {
  return Array.isArray(values) ? values.filter((value: string): boolean => textValue(value).length > 0)
    .map((value: string): string => value.trim()) : [];
}

function normalizeTier(value: string): PlanetRecipeTier | '' {
  switch (value) {
    case '简单':
    case '招牌':
    case '宴客':
    case '秘制':
    case '生日限定':
    case '奇迹盛宴':
      return value;
    default:
      return '';
  }
}

function normalizeQuality(value: string): PlanetRecipeQuality {
  return value === '基础' || value === '紫' || value === '金' ? value : '未知';
}

function normalizeIngredients(values: PlanetRecipeIngredient[]): PlanetRecipeIngredient[] {
  const ingredients: PlanetRecipeIngredient[] = [];
  if (Array.isArray(values)) {
    for (const ingredient of values) {
      if (ingredient === null || typeof ingredient !== 'object') {
        continue;
      }
      const name: string = textValue(ingredient.name);
      if (name.length > 0) {
        const rarity: PlanetRecipeRarity = ingredient.rarity === '蓝' || ingredient.rarity === '紫' || ingredient.rarity === '金'
          ? ingredient.rarity : '普通';
        ingredients.push({ name: name, rarity: rarity });
      }
    }
  }
  return ingredients;
}

export function parsePlanetRecipesJson(raw: string): PlanetRecipeDataset {
  const recipes: PlanetRecipe[] = [];
  let data: PlanetRecipeDataset | null;
  try {
    data = JSON.parse(raw) as PlanetRecipeDataset | null;
  } catch (_) {
    return { version: '', recipes: recipes };
  }
  if (data === null || typeof data !== 'object' || !Array.isArray(data.recipes)) {
    return { version: '', recipes: recipes };
  }
  for (const item of data.recipes) {
    if (item === null || typeof item !== 'object') {
      continue;
    }
    const id: string = textValue(item.id);
    const name: string = textValue(item.name);
    if (id.length === 0 || name.length === 0) {
      continue;
    }
    const tab: PlanetRecipeApplianceTab = recipeApplianceTab(textValue(item.appliance));
    const category: string = textValue(item.category);
    recipes.push({
      id: id,
      name: name,
      aliases: textList(item.aliases),
      category: PLANET_RECIPE_CATEGORIES.includes(category) ? category : '',
      tier: normalizeTier(textValue(item.tier)),
      quality: normalizeQuality(textValue(item.quality)),
      appliance: tab === 'all' ? '无' : tab,
      stamina: Number.isInteger(item.stamina) && item.stamina > 0 ? item.stamina : -1,
      unlockLevel: Number.isInteger(item.unlockLevel) && item.unlockLevel > 0 ? item.unlockLevel : 0,
      effect: textValue(item.effect),
      tags: textList(item.tags),
      obtainSource: textValue(item.obtainSource),
      ingredients: normalizeIngredients(item.ingredients)
    });
  }
  return { version: textValue(data.version), recipes: recipes };
}

function normalizedSearch(value: string): string {
  return value.trim().toLowerCase();
}

function ingredientKey(name: string): string {
  return normalizedSearch(name).replace(/(水果|海鲜|鲜花|谷物|蔬菜)类/g, '$1').replace(/牛奶/g, '奶');
}

function hasIngredient(recipe: PlanetRecipe, key: string): boolean {
  return recipe.ingredients.some((item: PlanetRecipeIngredient): boolean => ingredientKey(item.name) === key);
}

function matchesKeywords(recipe: PlanetRecipe, words: string[]): boolean {
  if (words.length === 0) {
    return true;
  }
  const fields: string[] = [
    recipe.name, recipe.effect, recipe.category, recipe.tier, recipe.appliance, recipe.obtainSource
  ];
  const searchable: string[] = fields.concat(recipe.aliases, recipe.tags,
    recipe.ingredients.map((item: PlanetRecipeIngredient): string => item.name))
    .map((field: string): string => normalizedSearch(field));
  return words.every((word: string): boolean =>
    searchable.some((field: string): boolean => field.includes(word)) || hasIngredient(recipe, ingredientKey(word)));
}

export function filterPlanetRecipes(recipes: PlanetRecipe[], filter: PlanetRecipeFilter): PlanetRecipe[] {
  const keyword: string = normalizedSearch(filter.keyword);
  const words: string[] = keyword.length > 0 ? keyword.split(/\s+/) : [];
  const ingredientName: string = ingredientKey(filter.ingredientName ?? '');
  return recipes.filter((recipe: PlanetRecipe): boolean =>
    (filter.appliance === 'all' || recipe.appliance === filter.appliance) &&
    (filter.category === 'all' || recipe.category === filter.category) &&
    (filter.quality === 'all' || recipe.quality === filter.quality) &&
    (filter.tier === 'all' || recipe.tier === filter.tier) &&
    (!filter.onlyWithEffect || recipe.effect.length > 0) &&
    (ingredientName.length === 0 || hasIngredient(recipe, ingredientName)) &&
    matchesKeywords(recipe, words));
}

export function collectRecipeCategories(recipes: PlanetRecipe[], appliance: string): string[] {
  const available: Set<string> = new Set<string>();
  for (const recipe of recipes) {
    if (appliance === 'all' || recipe.appliance === appliance) {
      available.add(recipe.category);
    }
  }
  return PLANET_RECIPE_CATEGORIES.filter((category: string): boolean => available.has(category));
}

export function formatRecipeCopyText(recipe: PlanetRecipe): string {
  const name: string = recipe.appliance === '无' ? recipe.name : `${recipe.name}（${recipe.appliance}）`;
  const formula: string = recipe.ingredients.length === 0 ? recipe.obtainSource :
    recipe.ingredients.map((item: PlanetRecipeIngredient): string =>
      item.rarity === '普通' ? item.name : `${item.name}(${item.rarity})`).join(' + ');
  const details: string[] = [];
  if (formula.length > 0) {
    details.push(formula);
  }
  if (recipe.stamina > 0) {
    details.push(`${recipe.stamina}力气`);
  }
  if (recipe.effect.length > 0) {
    details.push(recipe.effect);
  }
  return details.length === 0 ? name : `${name}：${details.join('｜')}`;
}

export function findRelatedRecipesByIngredient(recipes: PlanetRecipe[], ingredientName: string,
  excludeId: string, limit: number): PlanetRecipe[] {
  const name: string = ingredientKey(ingredientName);
  if (name.length === 0 || !Number.isInteger(limit) || limit <= 0) {
    return [];
  }
  const related: PlanetRecipe[] = [];
  for (const recipe of recipes) {
    if (recipe.id !== excludeId && hasIngredient(recipe, name)) {
      related.push(recipe);
      if (related.length === limit) {
        break;
      }
    }
  }
  return related;
}
