/**
 * 2026-12-11 烹饪表（修订 22503）把秘方也列入常规表，另列奇迹盛宴和神秘菜肴。
 * 食材数组按投料槽保存。相同的槽需要重复投料，槽内的 / 表示任选一种，共用该槽的品质要求。
 * 普通槽不限制品质。「蓝色水果」是颜色分类，不是蓝品要求。效果的次数或时长与烹饪耗时分开。
 */
import type { PlanetCatalogItem } from './PlanetCatalogModels';

export type PlanetRecipeApplianceTab = 'all' | '煮锅' | '榨汁机' | '烤箱';
export type PlanetRecipeAppliance = '煮锅' | '榨汁机' | '烤箱' | '无';
export type PlanetRecipeTier = '简单' | '招牌' | '宴客' | '秘制' | '生日限定' | '奇迹盛宴';
export type PlanetRecipeRarity = '普通' | '蓝' | '紫' | '金';
export type PlanetRecipeQuality = PlanetRecipeRarity | '未知';
export type PlanetRecipeQualityFilter = 'all' | PlanetRecipeRarity;
export type PlanetRecipeTierFilter = 'all' | PlanetRecipeTier;

export const PLANET_RECIPE_CATEGORIES: string[] = [
  '炒菜', '炖菜', '烧烤', '汤羹', '甜点', '饮品', '炸物', '主食', '生日限定', '奇迹盛宴', '神秘菜肴'
];

export interface PlanetRecipeIngredient {
  name: string;
  rarity: PlanetRecipeRarity;
}

export interface PlanetRecipe {
  group?: string;
  catalogItem?: PlanetCatalogItem;
  searchText?: string;
  ingredientKeys?: string[];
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
  effectLimit?: string;
  cookingSeconds?: number;
  seasoning?: string;
  flavor?: string;
  sellPrice?: number;
  tags: string[];
  obtainSource: string;
  neighbor?: string;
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
  if (value === '基础') {
    return '蓝';
  }
  return value === '普通' || value === '蓝' || value === '紫' || value === '金' ? value : '未知';
}

function positiveInteger(value: number | undefined): number | undefined {
  return value !== undefined && Number.isInteger(value) && value > 0 ? value : undefined;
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
    const recipe: PlanetRecipe = {
      id: id,
      name: name,
      aliases: textList(item.aliases),
      category: PLANET_RECIPE_CATEGORIES.includes(category) ? category : '',
      tier: normalizeTier(textValue(item.tier)),
      quality: normalizeQuality(textValue(item.quality)),
      appliance: tab === 'all' ? '无' : tab,
      stamina: positiveInteger(item.stamina) ?? -1,
      unlockLevel: positiveInteger(item.unlockLevel) ?? 0,
      effect: textValue(item.effect),
      effectLimit: textValue(item.effectLimit),
      cookingSeconds: positiveInteger(item.cookingSeconds),
      seasoning: textValue(item.seasoning),
      flavor: textValue(item.flavor),
      sellPrice: positiveInteger(item.sellPrice),
      tags: textList(item.tags),
      obtainSource: textValue(item.obtainSource),
      neighbor: textValue(item.neighbor),
      ingredients: normalizeIngredients(item.ingredients)
    };
    recipe.ingredientKeys = collectIngredientKeys(recipe.ingredients);
    recipe.searchText = recipeSearchText(recipe);
    recipes.push(recipe);
  }
  return { version: textValue(data.version), recipes: recipes };
}

function normalizedSearch(value: string): string {
  return value.trim().toLowerCase().replace(/大力播撒/g, '大力播洒').replace(/秘方/g, '秘制');
}

function ingredientKey(name: string): string {
  return normalizedSearch(name).replace(/(水果|海鲜|鲜花|谷物|蔬菜|鱼|虾|蟹)类/g, '$1').replace(/牛奶/g, '奶');
}

function collectIngredientKeys(ingredients: PlanetRecipeIngredient[]): string[] {
  const keys: string[] = [];
  for (const item of ingredients) {
    for (const name of item.name.split('/')) {
      const key: string = ingredientKey(name);
      if (key.length > 0 && !keys.includes(key)) {
        keys.push(key);
      }
    }
  }
  return keys;
}

function hasIngredientKey(recipe: PlanetRecipe, key: string): boolean {
  const keys: string[] = recipe.ingredientKeys ?? collectIngredientKeys(recipe.ingredients);
  return keys.includes(key);
}

function recipeSearchText(recipe: PlanetRecipe): string {
  const fields: string[] = [
    recipe.name, recipe.effect, recipe.category, recipe.tier, recipe.appliance, recipe.obtainSource,
    recipe.neighbor ?? '', recipe.flavor ?? '', recipe.seasoning ?? '', recipe.quality + '品',
    recipe.cookingSeconds ? `烹饪${recipe.cookingSeconds}秒` : ''
  ];
  if (recipe.seasoning) {
    fields.push(...recipe.seasoning.split('、').map((taste: string): string => taste + '味'));
  }
  for (const ingredient of recipe.ingredients) {
    fields.push(ingredient.name);
    if (ingredient.rarity !== '普通') {
      for (const name of ingredient.name.split('/')) {
        fields.push(ingredient.rarity + '色' + name);
      }
    }
  }
  return normalizedSearch(fields.concat(recipe.aliases, recipe.tags).join(' '));
}

function matchesKeywords(recipe: PlanetRecipe, words: string[], wordKeys: string[]): boolean {
  if (words.length === 0) {
    return true;
  }
  const searchable: string = recipe.searchText ?? recipeSearchText(recipe);
  for (let i: number = 0; i < words.length; i++) {
    if (!searchable.includes(words[i]) && !hasIngredientKey(recipe, wordKeys[i])) {
      return false;
    }
  }
  return true;
}

export function filterPlanetRecipes(recipes: PlanetRecipe[], filter: PlanetRecipeFilter): PlanetRecipe[] {
  const keyword: string = normalizedSearch(filter.keyword);
  const words: string[] = keyword.length > 0 ? keyword.split(/\s+/) : [];
  const wordKeys: string[] = words.map((word: string): string => ingredientKey(word));
  const ingredientName: string = ingredientKey(filter.ingredientName ?? '');
  return recipes.filter((recipe: PlanetRecipe): boolean =>
    (filter.appliance === 'all' || recipe.appliance === filter.appliance) &&
    (filter.category === 'all' || recipe.category === filter.category ||
      (filter.category === '生日限定' && recipe.tags.includes('生日限定'))) &&
    (filter.quality === 'all' || recipe.quality === filter.quality) &&
    (filter.tier === 'all' || recipe.tier === filter.tier ||
      (filter.tier === '生日限定' && recipe.tags.includes('生日限定'))) &&
    (!filter.onlyWithEffect || recipe.effect.length > 0) &&
    (ingredientName.length === 0 || hasIngredientKey(recipe, ingredientName)) &&
    matchesKeywords(recipe, words, wordKeys));
}

export function collectRecipeCategories(recipes: PlanetRecipe[], appliance: string): string[] {
  const available: Set<string> = new Set<string>();
  for (const recipe of recipes) {
    if (appliance === 'all' || recipe.appliance === appliance) {
      available.add(recipe.category);
      if (recipe.tags.includes('生日限定')) {
        available.add('生日限定');
      }
    }
  }
  return PLANET_RECIPE_CATEGORIES.filter((category: string): boolean => available.has(category));
}

export function formatRecipeEffect(recipe: PlanetRecipe): string {
  return recipe.effect && recipe.effectLimit ? `${recipe.effect} · ${recipe.effectLimit}` : recipe.effect;
}

export function formatRecipeSource(recipe: PlanetRecipe): string {
  return recipe.neighbor ? `${recipe.neighbor} · ${recipe.obtainSource}` : recipe.obtainSource;
}

export function formatRecipeCopyText(recipe: PlanetRecipe): string {
  const name: string = recipe.appliance === '无' ? recipe.name : `${recipe.name}（${recipe.appliance}）`;
  const formula: string = recipe.ingredients.length === 0 ? recipe.obtainSource :
    recipe.ingredients.map((item: PlanetRecipeIngredient): string => {
      const choices: string[] = item.name.split('/').map((name: string): string =>
        item.rarity === '普通' ? name : `${name}(${item.rarity})`);
      return choices.length > 1 ? `（${choices.join('或')}）` : choices[0];
    }).join(' + ');
  const details: string[] = [];
  if (formula.length > 0) {
    details.push(formula);
  }
  if (recipe.cookingSeconds) {
    details.push(`烹饪${recipe.cookingSeconds}秒`);
  }
  if (recipe.stamina > 0) {
    details.push(`${recipe.stamina}力气`);
  }
  if (recipe.effect.length > 0) {
    details.push(formatRecipeEffect(recipe));
  }
  if (recipe.tier === '秘制' && recipe.ingredients.length > 0 && recipe.obtainSource) {
    details.push(formatRecipeSource(recipe));
  }
  return details.length === 0 ? name : `${name}：${details.join('｜')}`;
}

export function findRelatedRecipesByIngredient(recipes: PlanetRecipe[], ingredientName: string,
  excludeId: string, limit: number): PlanetRecipe[] {
  const keys: string[] = ingredientName.split('/').map(ingredientKey);
  if (ingredientName.trim().length === 0 || !Number.isInteger(limit) || limit <= 0) {
    return [];
  }
  const related: PlanetRecipe[] = [];
  for (const recipe of recipes) {
    if (recipe.id !== excludeId && keys.some((key: string): boolean => hasIngredientKey(recipe, key))) {
      related.push(recipe);
      if (related.length === limit) {
        break;
      }
    }
  }
  return related;
}
