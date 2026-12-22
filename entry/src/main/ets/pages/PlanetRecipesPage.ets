import { common } from '@kit.AbilityKit';
import { LengthMetrics, SymbolGlyphModifier, curves } from '@kit.ArkUI';
import { pasteboard } from '@kit.BasicServicesKit';
import { FloatingTopTabOption, TOP_TAB_AVOID_HEIGHT } from '../components/FloatingTopTabMotion';
import { HOME_FLOATING_SIDE_MARGIN, HOME_STANDALONE_ACTION_SIZE } from '../components/HomeShellStyle';
import { IconCircleButton } from '../components/IconCircleButton';
import { ListDataSource } from '../components/ListDataSource';
import { MaterialCard, MaterialSheetPanel } from '../components/MaterialCard';
import { PressableButton } from '../components/PressableButton';
import { SelectChip } from '../components/SelectChip';
import { StandaloneBlueActionButton } from '../components/StandaloneFloatingTabBar';
import { EmptyState, ErrorState, LoadingState } from '../components/StateViews';
import { TOOL_CONTENT_MAX_WIDTH, ToolScaffold } from '../components/ToolScaffold';
import { GUIDE_SEARCH_BOTTOM_INSET, GuideSearchLayout } from '../components/GuideSearchLayout';
import { trResource } from '../components/UiLanguage';
import {
  PlanetRecipe, PlanetRecipeApplianceTab, PlanetRecipeDataset, PlanetRecipeFilter, PlanetRecipeIngredient,
  PlanetRecipeQualityFilter, PlanetRecipeRarity, PlanetRecipeTierFilter,
  collectRecipeCategories, filterPlanetRecipes, findRelatedRecipesByIngredient,
  formatRecipeCopyText, formatRecipeEffect, formatRecipeSource, recipeApplianceTab
} from '../models/PlanetRecipeModels';
import { PlanetRecipesRouteParam } from '../models/ToolRoutes';
import {
  CATALOG_GROUPS, CATALOG_QUALITIES, CatalogRecipeIngredient, PlanetCatalogItem, catalogRecipeText, catalogSizeText,
  filterCatalog, formatCatalogCopyText, relatedCatalog
} from '../models/PlanetCatalogModels';
import { PlanetCatalogRepository } from '../repositories/PlanetCatalogRepository';
import { PlanetRecipeRepository } from '../repositories/PlanetRecipeRepository';
import { AppSettingsStore } from '../storage/AppSettingsStore';
import { HwColor, HwRadius, HwSpace, TITLE_BAR_HEIGHT, withAlpha } from '../utils/DesignTokens';
import { Logger } from '../utils/Logger';
import { SmartGripController } from '../utils/SmartGripController';
import { emptyMaterial, SheetMaterialThickness } from '../utils/SystemMaterial';

const APPLIANCES: FloatingTopTabOption[] = [
  new FloatingTopTabOption('all', '全部'), new FloatingTopTabOption('煮锅', '煮锅'),
  new FloatingTopTabOption('榨汁机', '榨汁机'), new FloatingTopTabOption('烤箱', '烤箱')
];
const QUALITIES: PlanetRecipeQualityFilter[] = ['all', '普通', '蓝', '紫', '金'];
const TIERS: PlanetRecipeTierFilter[] = ['all', '简单', '招牌', '宴客', '秘制', '生日限定', '奇迹盛宴'];
const POPULAR_INGREDIENTS: string[] = [
  '海鲜', '鱼类', '虾类', '龙虾', '小麦', '稻米', '番茄', '蘑菇', '草莓', '甜瓜', '竹笋'
];
const POPULAR_EFFECTS: string[] = ['钓鱼之力', '快速翻土', '大力敲伐', '大力播洒', '轻盈潜行', '快乐传递', '神秘的味道'];
const RECIPE_FLAVORS: string[] = ['甜味', '咸味', '禾夏风味', '塔法风味', '诺森风味'];
const COOKING_TIMES: string[] = ['10秒', '20秒', '30秒'];
const SEMIBOLD_WEIGHT: number = 600;
const DETAIL_SHEET_RADIUS: number = 32;
const CHIP_WRAP_SPACE: FlexSpaceOptions = { main: LengthMetrics.vp(HwSpace.xs), cross: LengthMetrics.vp(HwSpace.xs) };

const RECIPE_MATERIAL_KEY: string = 'planetRecipeMaterialThickness';
const DEFAULT_RECIPE_MATERIAL: SheetMaterialThickness = SheetMaterialThickness.THICK;

interface RecipeMaterialOption {
  label: string;
  thickness: SheetMaterialThickness;
}

const RECIPE_MATERIAL_OPTIONS: RecipeMaterialOption[] = [
  { label: 'Ultra Thin', thickness: SheetMaterialThickness.ULTRA_THIN },
  { label: 'Thin', thickness: SheetMaterialThickness.THIN },
  { label: 'Regular', thickness: SheetMaterialThickness.REGULAR },
  { label: 'Thick', thickness: SheetMaterialThickness.THICK },
  { label: 'Ultra Thick', thickness: SheetMaterialThickness.ULTRA_THICK }
];

function loadRecipeMaterialThickness(): SheetMaterialThickness {
  try {
    const saved: number = AppSettingsStore.getNumber(RECIPE_MATERIAL_KEY, DEFAULT_RECIPE_MATERIAL);
    const option = RECIPE_MATERIAL_OPTIONS.find((item: RecipeMaterialOption): boolean => item.thickness === saved);
    return option?.thickness ?? DEFAULT_RECIPE_MATERIAL;
  } catch (error) {
    Logger.warn(`Planet recipe material preference read failed: ${error}`);
    return DEFAULT_RECIPE_MATERIAL;
  }
}

@Builder
export function PlanetRecipesBuilder(name: string, param: Object) {
  PlanetRecipesPage({ param: param as PlanetRecipesRouteParam })
}

@Component
export struct PlanetRecipesPage {
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  @StorageProp('primaryInk') bodyInk: string = '#1A1A1A';
  catalog: boolean = false;
  @State private expandedCatalog: boolean = false;
  @State private catalogQuality: string = '全部品质';
  @State private setsOnly: boolean = false;
  @State private catalogTag: string = '';
  @State private relatedSet: PlanetRecipe[] = [];
  @State private group: string = 'all';
  @State private tabs: FloatingTopTabOption[] = APPLIANCES;
  @Consume('pageInfos') pageInfos: NavPathStack;
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  @StorageProp('accentColor') accentColor: string = '';
  @StorageProp('isDarkMode') isDarkMode: boolean = false;
  @StorageProp('floatingTopTabBar') floatingTopTabBarEnabled: boolean = true;
  @StorageProp('statusBarHeight') statusBarHeight: number = 0;
  @StorageProp('navigationBarHeight') navigationBarHeight: number = 0;
  @StorageProp('appForeground') @Watch('onAppForegroundChanged') appForeground: boolean = false;

  param: PlanetRecipesRouteParam = new PlanetRecipesRouteParam();
  @State private loading: boolean = true;
  @State private loadFailed: boolean = false;
  @State private appliance: PlanetRecipeApplianceTab = 'all';
  @State private categories: string[] = [];
  @State private category: string = 'all';
  @State private quality: PlanetRecipeQualityFilter = 'all';
  @State private tier: PlanetRecipeTierFilter = 'all';
  @State private onlyWithEffect: boolean = false;
  @State private keyword: string = '';
  @State private resultCount: number = 0;
  @State private searchOpen: boolean = false;
  @State private searchButtonOnRight: boolean = true;
  @State private detailOpen: boolean = false;
  @StorageProp('settingsRevision') @Watch('reloadMaterial') settingsRevision: number = 0;
  @State private detailMaterialThickness: SheetMaterialThickness = DEFAULT_RECIPE_MATERIAL;
  @State private detailMaterialMenuOpen: boolean = false;
  @State private selectedRecipe: PlanetRecipe | null = null;
  @State private relatedRecipes: PlanetRecipe[] = [];

  private handledInitialRecipe: boolean = false;
  private alive: boolean = false;
  private pageVisible: boolean = false;
  private pendingSearchRecipe: PlanetRecipe | null = null;
  private exactIngredient: string = '';
  private recipes: PlanetRecipe[] = [];
  private searchDebounceTimer: number = -1;
  private listSource: ListDataSource<PlanetRecipe> = new ListDataSource<PlanetRecipe>();
  private listScroller: Scroller = new Scroller();
  private searchScroller: Scroller = new Scroller();
  private smartGrip: SmartGripController = new SmartGripController();

  aboutToAppear(): void {
    this.alive = true;
    this.appliance = recipeApplianceTab(this.param?.focusAppliance ?? '');
    this.keyword = this.param?.keyword ?? '';
    this.reloadMaterial();
    this.load();
  }

  aboutToDisappear(): void {
    this.alive = false;
    this.pageVisible = false;
    this.clearSearchDebounce();
    this.smartGrip.stop();
  }

  private clearSearchDebounce(): void {
    if (this.searchDebounceTimer >= 0) {
      clearTimeout(this.searchDebounceTimer);
      this.searchDebounceTimer = -1;
    }
  }

  private scheduleRefreshResults(immediate: boolean = false): void {
    this.clearSearchDebounce();
    if (immediate) {
      this.refreshResults();
      return;
    }
    this.searchDebounceTimer = setTimeout((): void => {
      this.searchDebounceTimer = -1;
      if (this.alive) {
        this.refreshResults();
      }
    }, 120);
  }

  private async load(): Promise<void> {
    this.loading = true;
    this.loadFailed = false;
    try {
      const context: common.Context | undefined = this.getUIContext().getHostContext();
      const dataset: PlanetRecipeDataset = this.catalog ? await PlanetCatalogRepository.load(context) : await PlanetRecipeRepository.load(context);
      if (this.alive) {
        this.recipes = dataset.recipes;
        if (this.catalog) {
          this.tabs = [new FloatingTopTabOption('all', '全部')].concat(CATALOG_GROUPS.map(group => new FloatingTopTabOption(group, group)));
          const initial = this.recipes.find(row => row.id === this.param.recipeId);
          this.expandedCatalog = !!initial && initial.catalogItem?.scope !== '公测';
        }
        this.categories = this.availableCategories();
        this.refreshResults();
      }
    } catch (error) {
      Logger.warn(`Planet recipe resource read failed: ${error}`);
      if (this.alive) {
        this.loadFailed = true;
      }
    } finally {
      if (this.alive) {
        this.loading = false;
        this.openInitialRecipe();
        this.syncSmartGripSubscription();
      }
    }
  }

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private onAppForegroundChanged(): void {
    this.syncSmartGripSubscription();
  }

  private syncSmartGripSubscription(): void {
    if (!this.appForeground || !this.pageVisible || this.searchOpen || this.loading || this.loadFailed) {
      this.smartGrip.stop();
      return;
    }
    this.smartGrip.start((targetRight: boolean): void => {
      if (this.searchButtonOnRight !== targetRight) {
        this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 170, 17) }, (): void => {
          this.searchButtonOnRight = targetRight;
        });
      }
    });
  }

  private openSearch(): void {
    this.searchOpen = true;
    this.syncSmartGripSubscription();
  }

  private closeSearch(): void {
    if (this.searchDebounceTimer >= 0) {
      this.scheduleRefreshResults(true);
    }
    this.getUIContext().getFocusController().clearFocus();
    this.searchOpen = false;
  }

  private onSearchDisappeared(): void {
    this.searchOpen = false;
    if (this.searchDebounceTimer >= 0) {
      this.scheduleRefreshResults(true);
    }
    this.listScroller.scrollToIndex(0);
    const recipe: PlanetRecipe | null = this.pendingSearchRecipe;
    this.pendingSearchRecipe = null;
    if (recipe !== null && this.alive && this.pageVisible) {
      this.openDetail(recipe);
    }
    this.syncSmartGripSubscription();
  }

  private handleBack(): void {

    if (this.detailMaterialMenuOpen) {
      this.detailMaterialMenuOpen = false;
    } else if (this.detailOpen) {
      this.detailOpen = false;
    } else if (this.searchOpen) {
      this.closeSearch();
    } else {
      this.pageInfos.pop();
    }
  }

  private scopedRows(): PlanetRecipe[] {
    return this.recipes.filter(row => (this.group === 'all' || row.group === this.group) &&
      (this.expandedCatalog || row.catalogItem?.scope === '公测'));
  }

  private availableCategories(): string[] {
    return this.catalog ? Array.from(new Set(this.scopedRows().map(row => row.category).filter(label => label.length > 0))) :
      collectRecipeCategories(this.recipes, this.appliance);
  }

  private refreshResults(): void {
    this.clearSearchDebounce();
    const filter: PlanetRecipeFilter = {
      appliance: this.appliance, category: this.category, quality: this.quality, tier: this.tier,
      onlyWithEffect: this.onlyWithEffect, keyword: this.keyword, ingredientName: this.exactIngredient
    };
    const results = this.catalog ? filterCatalog(this.recipes, {
      group: this.group, category: this.category, quality: this.catalogQuality, setsOnly: this.setsOnly,
      expanded: this.expandedCatalog, keyword: this.keyword, tag: this.catalogTag
    }) : filterPlanetRecipes(this.recipes, filter);
    this.listSource.setAll(results);
    this.resultCount = results.length;
    if (this.searchOpen) {
      this.searchScroller.scrollToIndex(0);
    } else {
      this.listScroller.scrollToIndex(0);
    }
  }

  private hasFilters(): boolean {
    return this.expandedCatalog || this.setsOnly || !!this.catalogTag || this.catalogQuality !== '全部品质' || this.group !== 'all' || this.appliance !== 'all' || this.category !== 'all' || this.quality !== 'all' || this.tier !== 'all'
      || this.onlyWithEffect || this.keyword.trim().length > 0;
  }

  private chooseAppliance(key: string): void {
    this.group = key;
    this.appliance = this.catalog ? 'all' : recipeApplianceTab(key);
    this.categories = this.availableCategories();
    if (!this.categories.includes(this.category)) {
      this.category = 'all';
    }
    this.refreshResults();
  }

  private clearFilters(ingredientName: string = ''): void {
    this.expandedCatalog = false;
    this.setsOnly = false;
    this.catalogTag = '';
    this.catalogQuality = '全部品质';
    this.group = 'all';
    this.appliance = 'all';
    this.categories = this.availableCategories();
    this.category = 'all';
    this.quality = 'all';
    this.tier = 'all';
    this.onlyWithEffect = false;
    this.keyword = ingredientName;
    this.exactIngredient = ingredientName;
    this.refreshResults();
  }

  private updateKeyword(value: string, immediate: boolean = false): void {
    if (this.keyword !== value) {
      this.keyword = value;
      this.exactIngredient = '';
      this.scheduleRefreshResults(immediate || !this.searchOpen || value.trim().length === 0);
    }
  }

  private lookUpIngredient(name: string): void {
    this.detailOpen = false;
    this.clearFilters(name);
  }

  private lookupTag(tag: string, expanded: boolean): void {
    if (this.searchOpen && this.searchDebounceTimer >= 0) { return; }
    this.detailOpen = false;
    if (this.searchOpen) { this.closeSearch(); }
    this.group = 'all'; this.category = 'all'; this.catalogQuality = '全部品质'; this.setsOnly = false;
    this.expandedCatalog = expanded; this.catalogTag = tag; this.keyword = '';
    this.categories = this.availableCategories();
    this.refreshResults();
  }

  private setCatalogScope(expanded: boolean): void {
    this.expandedCatalog = expanded;
    this.categories = this.availableCategories();
    if (!this.categories.includes(this.category)) { this.category = 'all'; }
    this.refreshResults();
  }

  private openInitialRecipe(): void {
    if (this.handledInitialRecipe || this.loading || !this.pageVisible || !this.param?.recipeId) { return; }
    const target = this.recipes.find(row => row.id === this.param.recipeId);
    if (target) {
      this.handledInitialRecipe = true;
      this.openDetail(target);
    }
  }

  private openDetail(recipe: PlanetRecipe): void {
    if (this.searchOpen) {
      if (this.searchDebounceTimer >= 0) { return; }
      this.pendingSearchRecipe = recipe;
      this.closeSearch();
      return;
    }
    if (recipe.catalogItem) {
      this.relatedSet = relatedCatalog(this.recipes, recipe.catalogItem, true, this.expandedCatalog);
      this.relatedRecipes = relatedCatalog(this.recipes, recipe.catalogItem, false, this.expandedCatalog);
      this.selectedRecipe = recipe; this.detailOpen = true;
      return;
    }
    const related: PlanetRecipe[] = [];
    const seen: Set<string> = new Set<string>();
    for (const ingredient of recipe.ingredients) {
      const matches: PlanetRecipe[] = findRelatedRecipesByIngredient(this.recipes, ingredient.name, recipe.id, 4);
      for (const match of matches) {
        if (!seen.has(match.id) && related.length < 4) {
          seen.add(match.id);
          related.push(match);
        }
      }
    }
    this.relatedRecipes = related;
    this.selectedRecipe = recipe;
    this.detailOpen = true;
  }

  private async copyRecipe(recipe: PlanetRecipe): Promise<void> {
    try {
      const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN,
        this.catalog ? formatCatalogCopyText(recipe) : formatRecipeCopyText(recipe));
      await pasteboard.getSystemPasteboard().setData(data);
    } catch (error) {
      Logger.warn(`Planet recipe copy failed: ${error}`);
      this.toast('复制失败，请重试');
      return;
    }
    this.toast(this.catalog ? '已复制条目' : '已复制配方');
  }

  private toast(message: string): void {
    if (this.alive) {
      try {
        this.getUIContext().getPromptAction().showToast({ message: trResource(message, this.appLocale) });
      } catch (error) {
        Logger.warn(`Planet recipe toast failed: ${error}`);
      }
    }
  }

  private tierLabel(recipe: PlanetRecipe): string {
    if (recipe.tier === '秘制' && recipe.neighbor) {
      return trResource(`秘制·${recipe.neighbor}`, this.appLocale);
    }
    return trResource(recipe.tier, this.appLocale);
  }

  private rarityInk(rarity: PlanetRecipeRarity): string {
    if (rarity === '蓝') {
      return this.isDarkMode ? '#9DDBED' : '#17647D';
    }
    if (rarity === '紫') {
      return this.isDarkMode ? '#CDB6FF' : '#6A3DE8';
    }
    if (rarity === '金') {
      return this.isDarkMode ? '#FFD080' : '#B36B00';
    }
    return this.bodyInk;
  }

  private rarityFill(rarity: PlanetRecipeRarity): string {
    if (rarity === '蓝') {
      return withAlpha(this.isDarkMode ? '#74CCE6' : '#2182A0', this.isDarkMode ? 0.20 : 0.12);
    }
    if (rarity === '紫') {
      return this.isDarkMode ? withAlpha('#B794FF', 0.20) : withAlpha('#7B4DFF', 0.12);
    }
    if (rarity === '金') {
      return this.isDarkMode ? withAlpha('#FFB74D', 0.20) : withAlpha('#D98A00', 0.14);
    }
    return withAlpha(this.bodyInk, 0.06);
  }

  private cardMeta(recipe: PlanetRecipe): string {
    const labels: string[] = [];
    if (recipe.catalogItem) { labels.push(recipe.catalogItem.scope, recipe.catalogItem.group); }
    if (recipe.appliance !== '无') {
      labels.push(trResource(recipe.appliance, this.appLocale));
    }
    if (recipe.category.length > 0) {
      labels.push(trResource(recipe.category, this.appLocale));
    }
    if (recipe.unlockLevel > 0) {
      labels.push(`Lv.${recipe.unlockLevel}`);
    }
    if (recipe.cookingSeconds) {
      labels.push(`${recipe.cookingSeconds}秒`);
    }
    return labels.join(' · ');
  }

  private qualityFilterLabel(key: PlanetRecipeQualityFilter): string {
    if (key === 'all') { return '全部品质'; }
    return key === '普通' ? key : key + '品';
  }

  @Builder
  private pill(label: string, ink: string, fill: string) {
    Text(trResource(label, this.appLocale))
      .fontSize(12)
      .fontWeight(FontWeight.Medium)
      .fontColor(ink)
      .padding({ left: HwSpace.sm, right: HwSpace.sm, top: 4, bottom: 4 })
      .borderRadius(HwRadius.pill)
      .backgroundColor(fill)
  }

  @Builder
  private plainPill(label: string) {
    this.pill(label, this.bodyInk, this.rarityFill('普通'))
  }

  @Builder
  private catalogQualityPill(label: string) {
    this.pill(label, this.rarityInk(this.catalogRarity(label)), this.rarityFill(this.catalogRarity(label)))
  }

  private catalogRarity(label: string): PlanetRecipeRarity {
    if (label === '蓝品') { return '蓝'; }
    if (label === '紫品') { return '紫'; }
    if (label === '金品' || label === '奇迹') { return '金'; }
    return '普通';
  }

  @Builder
  private qualityPill(recipe: PlanetRecipe) {
    if (recipe.quality === '蓝' || recipe.quality === '紫' || recipe.quality === '金') {
      this.pill(trResource(recipe.quality, this.appLocale),
        this.rarityInk(recipe.quality), this.rarityFill(recipe.quality))
    } else {
      this.plainPill(trResource(recipe.quality, this.appLocale))
    }
  }

  @Builder
  private recipeCard(recipe: PlanetRecipe) {
    MaterialCard({
      cardRadius: HwRadius.card, cardPadding: HwSpace.md, cardAlignItems: ItemAlign.Start,
      cardMaterialEnabled: false, cardFocusable: true,
      cardOnClick: (): void => this.openDetail(recipe)
    }) {
      Column({ space: HwSpace.sm }) {
        Row({ space: HwSpace.sm }) {
          Row({ space: HwSpace.xs }) {
            Text(trResource(recipe.name, this.appLocale))
              .fontSize(16)
              .fontWeight(SEMIBOLD_WEIGHT)
              .fontColor(this.bodyInk)
              .flexShrink(1)
            if (recipe.catalogItem?.quality) {
              this.catalogQualityPill(recipe.catalogItem.quality)
            } else if (!this.catalog) {
              this.qualityPill(recipe)
            }
          }
          .layoutWeight(1)
          if (recipe.catalogItem?.number) {
            this.plainPill('#' + recipe.catalogItem.number)
          } else if (recipe.tier.length > 0) {
            this.plainPill(this.tierLabel(recipe))
          }
          if (recipe.stamina > 0) {
            this.plainPill(trResource(`${recipe.stamina} 力气`, this.appLocale))
          }
        }
        .width('100%')
        Flex({ wrap: FlexWrap.Wrap, space: CHIP_WRAP_SPACE }) {
          if (this.catalog) {
            ForEach(recipe.tags, (tag: string) => {
              SelectChip({
                label: tag, selected: this.catalogTag === tag, materialEnabled: false,
                chipHeight: 30, fontSize: 13, minWidth: 0,
                onSelect: (): void => this.lookupTag(tag, this.expandedCatalog)
              })
            }, (tag: string): string => `${tag}-${this.catalogTag === tag}-${this.accentColor}`)
          }
          ForEach(recipe.ingredients, (ingredient: PlanetRecipeIngredient) => {
            this.pill(ingredient.rarity === '普通' ? ingredient.name :
              `${ingredient.name} · ${trResource(ingredient.rarity, this.appLocale)}`,
              this.rarityInk(ingredient.rarity), this.rarityFill(ingredient.rarity))
          }, (ingredient: PlanetRecipeIngredient, index: number): string => `${index}-${ingredient.name}-${ingredient.rarity}`)
          if (recipe.ingredients.length === 0 && recipe.obtainSource.length > 0) {
            this.plainPill(trResource(recipe.obtainSource, this.appLocale))
          }
        }
        .width('100%')
        Row({ space: HwSpace.sm }) {
          Text(trResource(this.cardMeta(recipe), this.appLocale))
            .fontSize(12)
            .fontColor(this.mutedInk)
            .layoutWeight(1)
          if (recipe.catalogItem && recipe.catalogItem.sets.length > 0) {
            this.pill(recipe.catalogItem.sets.join(' · '), this.accent(), withAlpha(this.accent(), 0.12))
          } else if (recipe.effect.length > 0) {
            this.pill(recipe.effect, this.accent(), withAlpha(this.accent(), 0.12))
          }
        }
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  private filters() {
    Column({ space: HwSpace.xs }) {
      if (!this.floatingTopTabBarEnabled) {
        Scroll() {
          Row({ space: HwSpace.xs }) {
            ForEach(this.tabs, (tab: FloatingTopTabOption) => {
              SelectChip({
                label: tab.label, selected: (this.catalog ? this.group : this.appliance) === tab.key, materialEnabled: false,
                chipHeight: 30, fontSize: 13, minWidth: 0,
                onSelect: (): void => this.chooseAppliance(tab.key)
              })
            }, (tab: FloatingTopTabOption): string => `${tab.key}-${(this.catalog ? this.group : this.appliance) === tab.key}-${this.accentColor}`)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .align(Alignment.Start)
        .scrollBar(BarState.Off)
        .width('100%')
        .height(32)
      }

      Scroll() {
        Row({ space: HwSpace.xs }) {
          SelectChip({
            label: '全部', selected: this.category === 'all', materialEnabled: false,
            chipHeight: 30, fontSize: 13, minWidth: 0,
            onSelect: (): void => {
              this.category = 'all';
              this.refreshResults();
            }
          })
          ForEach(this.categories, (category: string) => {
            SelectChip({
              label: category, selected: this.category === category, materialEnabled: false,
              chipHeight: 30, fontSize: 13, minWidth: 0,
              onSelect: (): void => {
                this.category = category;
                this.refreshResults();
              }
            })
          }, (category: string): string => `${category}-${this.category === category}-${this.accentColor}`)
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .align(Alignment.Start)
      .scrollBar(BarState.Off)
      .width('100%')
      .height(32)

      Row({ space: HwSpace.xs }) {
        Scroll() {
          Row({ space: HwSpace.xs }) {
            if (this.keyword.trim().length > 0) {
              SelectChip({
                label: this.keyword.trim(), selected: true, materialEnabled: false,
                chipHeight: 30, fontSize: 13, minWidth: 0,
                onSelect: (): void => this.updateKeyword('', true)
              })
            }
            if (this.catalog) {
              SelectChip({
                label: '仅公测', selected: !this.expandedCatalog, materialEnabled: false,
                chipHeight: 30, fontSize: 13, minWidth: 0,
                onSelect: (): void => this.setCatalogScope(false)
              })
              SelectChip({
                label: '含三测与扩展', selected: this.expandedCatalog, materialEnabled: false,
                chipHeight: 30, fontSize: 13, minWidth: 0,
                onSelect: (): void => this.setCatalogScope(true)
              })
              ForEach(CATALOG_QUALITIES, (label: string) => {
                SelectChip({
                  label: label, selected: this.catalogQuality === label, materialEnabled: false,
                  chipHeight: 30, fontSize: 13, minWidth: 0,
                  onSelect: (): void => { this.catalogQuality = label; this.refreshResults(); }
                })
              }, (label: string): string => `${label}-${this.catalogQuality === label}-${this.accentColor}`)
              SelectChip({
                label: '仅看套装', selected: this.setsOnly, materialEnabled: false,
                chipHeight: 30, fontSize: 13, minWidth: 0,
                onSelect: (): void => { this.setsOnly = !this.setsOnly; this.refreshResults(); }
              })
              if (this.catalogTag) {
                SelectChip({
                  label: this.catalogTag + ' ×', selected: true, materialEnabled: false,
                  chipHeight: 30, fontSize: 13, minWidth: 0,
                  onSelect: (): void => { this.catalogTag = ''; this.refreshResults(); }
                })
              }
            } else {
              ForEach(QUALITIES, (quality: PlanetRecipeQualityFilter) => {
                SelectChip({
                  label: this.qualityFilterLabel(quality), selected: this.quality === quality, materialEnabled: false,
                  chipHeight: 30, fontSize: 13, minWidth: 0,
                  onSelect: (): void => {
                    this.quality = quality;
                    this.refreshResults();
                  }
                })
              }, (quality: PlanetRecipeQualityFilter): string =>
                `${quality}-${this.quality === quality}-${this.accentColor}`)
              Blank().width(HwSpace.xs)
              SelectChip({
                label: '仅看特效', selected: this.onlyWithEffect, materialEnabled: false,
                chipHeight: 30, fontSize: 13, minWidth: 0,
                onSelect: (): void => {
                  this.onlyWithEffect = !this.onlyWithEffect;
                  this.refreshResults();
                }
              })
              Blank().width(HwSpace.xs)
              ForEach(TIERS, (tier: PlanetRecipeTierFilter) => {
                SelectChip({
                  label: tier === 'all' ? '全部档位' : tier, selected: this.tier === tier, materialEnabled: false,
                  chipHeight: 30, fontSize: 13, minWidth: 0,
                  onSelect: (): void => {
                    this.tier = tier;
                    this.refreshResults();
                  }
                })
              }, (tier: PlanetRecipeTierFilter): string => `${tier}-${this.tier === tier}-${this.accentColor}`)
            }
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .align(Alignment.Start)
        .scrollBar(BarState.Off)
        .layoutWeight(1)
        .height(32)
        if (this.catalog || this.hasFilters()) {
          Text(trResource(`共 ${this.resultCount} ${this.catalog ? '条' : '道'}`, this.appLocale))
            .fontSize(12)
            .fontColor(this.mutedInk)
          SelectChip({
            label: '重置', selected: false, materialEnabled: false,
            chipHeight: 30, fontSize: 13, minWidth: 0,
            onSelect: (): void => this.clearFilters()
          })
        }
      }
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: TITLE_BAR_HEIGHT + this.statusBarHeight + (this.floatingTopTabBarEnabled ? TOP_TAB_AVOID_HEIGHT : 0) })
  }

  @Builder
  private emptyResults() {
    Column({ space: HwSpace.sm }) {
      EmptyState({ symbol: this.catalog ? $r('sys.symbol.square_grid_2x2') : $r('sys.symbol.magnifyingglass'), title: this.catalog ? (this.recipes.length === 0 ? '暂无图鉴条目' : '没有匹配条目') : '没有匹配菜谱' })
      if (this.hasFilters()) {
        PressableButton({ label: '清除筛选', fullWidth: false, emphasized: false,
          onAction: (): void => this.clearFilters() })
      }
    }
    .width('100%')
  }

  @Builder
  private mainList() {
    List({ scroller: this.listScroller, space: HwSpace.sm }) {
      ListItem() {
        this.filters()
      }
      if (this.loading) {
        ListItem() {
          LoadingState()
        }
      } else if (this.loadFailed) {
        ListItem() {
          ErrorState({ message: this.catalog ? '无法读取条目' : '无法读取菜谱', onRetry: (): void => { this.load(); } })
        }
      } else if (this.resultCount === 0) {
        ListItem() {
          this.emptyResults()
        }
      } else {
        LazyForEach(this.listSource, (recipe: PlanetRecipe) => {
          ListItem() {
            this.recipeCard(recipe)
          }
        }, (recipe: PlanetRecipe): string => recipe.id)
      }
      ListItem() {
        Column().width('100%').height(this.navigationBarHeight + 88)
      }
    }
    .width('100%')
    .height('100%')
    .constraintSize({ maxWidth: TOOL_CONTENT_MAX_WIDTH })
    .padding({ left: HwSpace.lg, right: HwSpace.lg })
    .scrollBar(BarState.Off)
    .cachedCount(3)
  }

  @Builder
  private ingredientAction(name: string, rarity: PlanetRecipeRarity) {
    Row({ space: HwSpace.xs }) {
      Text(trResource(name, this.appLocale))
        .fontSize(13)
        .fontColor(this.rarityInk(rarity))
      if (rarity !== '普通') {
        Text(trResource(`${rarity}品`, this.appLocale))
          .fontSize(12)
          .fontColor(this.rarityInk(rarity))
      }
      SymbolGlyph($r('sys.symbol.magnifyingglass'))
        .fontSize(12)
        .fontColor([this.rarityInk(rarity)])
        .accessibilityLevel('no')
    }
    .padding({ left: HwSpace.sm, right: HwSpace.sm, top: HwSpace.xs, bottom: HwSpace.xs })
    .backgroundColor(this.rarityFill(rarity))
    .borderRadius(HwRadius.pill)
    .accessibilityText(trResource(`查找使用${name}的菜谱`, this.appLocale))
    .onClick((): void => this.lookUpIngredient(name))
  }

  @Builder
  private ingredientSlot(ingredient: PlanetRecipeIngredient) {
    Row({ space: HwSpace.xs }) {
      ForEach(ingredient.name.split('/'), (name: string, index: number) => {
        if (index > 0) {
          Text(trResource('或', this.appLocale)).fontSize(12).fontColor(this.mutedInk)
        }
        this.ingredientAction(name, ingredient.rarity)
      }, (name: string): string => name)
    }
  }

  @Builder
  private detailInfo(label: string, value: string) {
    Row({ space: HwSpace.sm }) {
      Text(trResource(label, this.appLocale)).fontSize(13).fontColor(this.mutedInk)
      Text(trResource(value, this.appLocale)).fontSize(14).fontColor(this.bodyInk)
        .layoutWeight(1).textAlign(TextAlign.End)
    }
    .width('100%')
  }

  private reloadMaterial(): void {
    if (this.alive) { this.detailMaterialThickness = loadRecipeMaterialThickness(); }
  }

  private async saveMaterial(thickness: SheetMaterialThickness): Promise<void> {
    this.detailMaterialMenuOpen = false;
    try {
      await AppSettingsStore.saveNumber(RECIPE_MATERIAL_KEY, thickness);
      if (this.alive) { this.detailMaterialThickness = thickness; }
    } catch (_) {
      if (!this.alive) { return; }
      try {
        this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
      } catch (_) {
        Logger.warn('详情材质设置保存失败');
      }
    }
  }

  private detailMaterialOptions(selected: SheetMaterialThickness): MenuElement[] {
    return RECIPE_MATERIAL_OPTIONS.map((option: RecipeMaterialOption): MenuElement => {
      return {
        value: option.label,
        symbolIcon: option.thickness === selected ? new SymbolGlyphModifier($r('sys.symbol.checkmark')) : undefined,
        action: (): void => {
          this.saveMaterial(option.thickness);
        }
      };
    });
  }

  @Builder
  private detailHeader(recipe: PlanetRecipe) {
    Row({ space: HwSpace.sm }) {
      Text(trResource(recipe.name, this.appLocale))
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.bodyInk)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
      Stack() {
        IconCircleButton({
          symbol: $r('sys.symbol.square_on_square_fill'), buttonSize: 44, iconSize: 18,
          accessibilityLabel: '沉浸光感', onAction: (): void => { this.detailMaterialMenuOpen = true; }
        })
      }
      .bindMenu(this.detailMaterialMenuOpen, this.detailMaterialOptions(this.detailMaterialThickness), {
        placement: Placement.BottomRight,
        onDisappear: (): void => { this.detailMaterialMenuOpen = false; }
      })
      IconCircleButton({
        symbol: $r('sys.symbol.xmark'), buttonSize: 44, iconSize: 18,
        accessibilityLabel: '关闭', onAction: (): void => { this.detailOpen = false; }
      })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: HwSpace.md, bottom: HwSpace.sm })
  }

  @Builder
  private catalogDetails(item: PlanetCatalogItem) {
    Column({ space: HwSpace.sm }) {
      if (item.nameEn) { this.detailInfo('英文名', item.nameEn) }
      if (item.scientificName) { this.detailInfo('学名', item.scientificName) }
      this.detailInfo('收录范围', item.scope)
      this.detailInfo('分类', item.group + ' · ' + item.category)
      if (item.collection !== item.category) { this.detailInfo('分组', item.collection) }
      if (item.number || item.sourceId === undefined) { this.detailInfo('编号', item.number || '未标注') }
      if (item.sourceId !== undefined && item.number !== String(item.sourceId)) { this.detailInfo('ID', String(item.sourceId)) }
      this.detailInfo('品质', item.quality || '未标注')
      if (item.sizeRange) { this.detailInfo('尺寸', catalogSizeText(item)) }
      if (item.footprint) { this.detailInfo('占地尺寸', item.footprint) }
      if (item.colors && item.colors.length > 0) { this.detailInfo('颜色', item.colors.join('、')) }
      if (item.materials && item.materials.length > 0) { this.detailInfo('材质', item.materials.join('、')) }
      if (item.availability) { this.detailInfo('常驻/限时', item.availability) }
      if (item.activity) { this.detailInfo('相关活动', item.activity) }
      if (item.neighbor) { this.detailInfo('相关友邻', item.neighbor) }
      if (item.dyeable) { this.detailInfo('染色', '可染色') }
      if (item.codexStatus) { this.detailInfo('万象收藏', item.codexStatus) }
      if (item.collectionPoints !== undefined) { this.detailInfo('收藏积分', String(item.collectionPoints)) }
      if (item.obtainSource) { this.detailInfo('获取途径', item.obtainSource) }
      if (item.group === '家具') {
        Column({ space: HwSpace.xs }) {
          Text('制作方式').fontSize(13).fontColor(this.mutedInk)
          if (item.recipe && item.recipe.length > 0) {
            Text(item.craftStation && item.craftStation.length > 0 ? item.craftStation : '手工图桌')
              .fontSize(14).fontColor(this.bodyInk).width('100%')
            Flex({ wrap: FlexWrap.Wrap, space: CHIP_WRAP_SPACE }) {
              ForEach(item.recipe, (ingredient: CatalogRecipeIngredient) => {
                this.pill(`${ingredient.name} ×${ingredient.qty}`, this.bodyInk, this.rarityFill('普通'))
              }, (ingredient: CatalogRecipeIngredient, index: number): string => `${item.id}-${index}-${ingredient.name}`)
            }
            .width('100%')
            if (item.recipeCard) { this.detailInfo('创想卡', item.recipeCard) }
            if (item.recipeCardSource) { this.detailInfo('创想卡来源', item.recipeCardSource) }
          } else {
            Text(catalogRecipeText(item)).fontSize(14).fontColor(this.bodyInk).width('100%')
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      if (item.description) {
        Column({ space: HwSpace.xs }) {
          Text('描述').fontSize(13).fontColor(this.mutedInk)
          Text(trResource(item.description, this.appLocale)).fontSize(14).fontColor(this.bodyInk)
            .lineHeight(21).width('100%')
        }.width('100%').alignItems(HorizontalAlign.Start)
      }
      if (item.stamina !== undefined) { this.detailInfo('恢复力气', String(item.stamina)) }
      if (item.buyPrice !== undefined) { this.detailInfo('购买价', String(item.buyPrice)) }
      if (item.sellPrice !== undefined) { this.detailInfo('售价', String(item.sellPrice)) }
      if (item.sets.length) { this.detailInfo('套装', item.sets.join('、')) }
      Flex({ wrap: FlexWrap.Wrap, space: CHIP_WRAP_SPACE }) {
        ForEach(item.tags, (tag: string) => {
          SelectChip({
            label: tag, selected: false, materialEnabled: false,
            chipHeight: 30, fontSize: 13, minWidth: 0,
            onSelect: (): void => this.lookupTag(tag, this.expandedCatalog)
          })
        }, (tag: string): string => tag)
      }
    }.width('100%').padding(HwSpace.md).borderRadius(HwRadius.card)
    .backgroundColor(withAlpha(this.bodyInk, 0.06))
  }

  @Builder
  private detailContent(recipe: PlanetRecipe) {
    Column({ space: HwSpace.lg }) {
      if (recipe.catalogItem) {
        this.catalogDetails(recipe.catalogItem)
      } else {
        if (recipe.aliases.length > 0) {
          Text(trResource(`别名：${recipe.aliases.join('、')}`, this.appLocale))
            .fontSize(13)
            .fontColor(this.mutedInk)
        }
        Flex({ wrap: FlexWrap.Wrap, space: CHIP_WRAP_SPACE }) {
          this.qualityPill(recipe)
          if (recipe.tier.length > 0) {
            this.plainPill(this.tierLabel(recipe))
          }
          if (recipe.category.length > 0 && recipe.category !== recipe.tier) {
            this.plainPill(trResource(recipe.category, this.appLocale))
          }
          if (recipe.appliance !== '无') {
            this.plainPill(trResource(recipe.appliance, this.appLocale))
          }
          if (recipe.unlockLevel > 0) {
            this.plainPill(`Lv.${recipe.unlockLevel}`)
          }
        }
        .width('100%')

        if (recipe.ingredients.length > 0) {
          Column({ space: HwSpace.sm }) {
            Text(trResource('食材', this.appLocale)).fontSize(15).fontWeight(SEMIBOLD_WEIGHT).fontColor(this.bodyInk)
            Flex({ wrap: FlexWrap.Wrap, space: CHIP_WRAP_SPACE }) {
              ForEach(recipe.ingredients, (ingredient: PlanetRecipeIngredient) => {
                this.ingredientSlot(ingredient)
              }, (ingredient: PlanetRecipeIngredient, index: number): string => `${recipe.id}-${index}-${ingredient.name}`)
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        Column({ space: HwSpace.sm }) {
          this.detailInfo(trResource('恢复力气', this.appLocale),
            recipe.stamina > 0 ? `${recipe.stamina}` : trResource('未标注', this.appLocale))
          this.detailInfo(trResource('特殊效果', this.appLocale),
            recipe.effect.length > 0 ? formatRecipeEffect(recipe) : trResource('无', this.appLocale))
          if (recipe.cookingSeconds) {
            this.detailInfo('烹饪时间', `${recipe.cookingSeconds}秒`)
          }
          if (recipe.seasoning) {
            this.detailInfo('调味', recipe.seasoning)
          }
          if (recipe.flavor) {
            this.detailInfo('星系风味', recipe.flavor)
          }
          if (recipe.sellPrice) {
            this.detailInfo('售价', `${recipe.sellPrice}`)
          }
          if (recipe.obtainSource.length > 0) {
            this.detailInfo('获取途径', formatRecipeSource(recipe))
          }
        }
        .width('100%')
        .padding(HwSpace.md)
        .borderRadius(HwRadius.card)
        .backgroundColor(withAlpha(this.bodyInk, 0.06))
      }
      if (this.relatedSet.length) { this.relatedLinks('同套装', this.relatedSet) }
      if (this.relatedRecipes.length) {
        this.relatedLinks(this.catalog ? '同分组' : '相关菜谱', this.relatedRecipes)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ bottom: HwSpace.md })
  }

  @Builder
  private relatedLinks(label: string, rows: PlanetRecipe[]) {
    Column({ space: HwSpace.sm }) {
      Text(trResource(label, this.appLocale))
        .fontSize(15).fontWeight(SEMIBOLD_WEIGHT).fontColor(this.bodyInk)
      Flex({ wrap: FlexWrap.Wrap, space: CHIP_WRAP_SPACE }) {
        ForEach(rows, (related: PlanetRecipe) => {
          Button(trResource(related.name, this.appLocale), { type: ButtonType.Capsule })
            .height(30)
            .padding({ left: HwSpace.md, right: HwSpace.md })
            .fontSize(13)
            .fontColor(this.bodyInk)
            .backgroundColor(withAlpha(this.bodyInk, 0.06))
            .onClick((): void => this.openDetail(related))
        }, (related: PlanetRecipe): string => related.id)
      }
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private detailSheet() {
    MaterialSheetPanel({ panelRadius: DETAIL_SHEET_RADIUS, panelMaterialThickness: this.detailMaterialThickness }) {

      ForEach(this.selectedRecipe === null ? [] : [this.selectedRecipe], (recipe: PlanetRecipe) => {
        Column() {
          this.detailHeader(recipe)
          Scroll() {
            this.detailContent(recipe)
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.TopStart)
          .scrollBar(BarState.Off)
          Column() {
            PressableButton({ label: this.catalog ? '复制条目' : '复制配方', onAction: (): void => { this.copyRecipe(recipe); } })
          }
          .width('100%')
          .padding({ top: HwSpace.sm, bottom: HwSpace.lg })
        }
        .width('100%')
        .height('100%')
        .padding({ left: HwSpace.xl, right: HwSpace.xl })
      }, (recipe: PlanetRecipe): string => recipe.id)
    }
  }

  @Builder
  private suggestions(title: string, words: string[]) {
    Column({ space: HwSpace.sm }) {
      Text(trResource(title, this.appLocale))
        .fontSize(15)
        .fontWeight(SEMIBOLD_WEIGHT)
        .fontColor(this.bodyInk)
      Flex({ wrap: FlexWrap.Wrap, space: CHIP_WRAP_SPACE }) {
        ForEach(words, (word: string) => {
          SelectChip({
            label: word, selected: false, materialEnabled: false,
            chipHeight: 30, fontSize: 13, minWidth: 0,
            onSelect: (): void => {
              this.updateKeyword(word, true);
              this.getUIContext().getFocusController().clearFocus();
            }
          })
        }, (word: string): string => `${word}-${this.accentColor}`)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private searchResults() {
    List({ scroller: this.searchScroller, space: HwSpace.sm }) {
      if (this.keyword.trim().length === 0) {
        ListItem() {
          Column({ space: HwSpace.lg }) {
            if (this.catalog) {
              this.suggestions('分类', CATALOG_GROUPS)
            } else {
              this.suggestions(trResource('热门食材', this.appLocale), POPULAR_INGREDIENTS)
              this.suggestions(trResource('特殊效果', this.appLocale), POPULAR_EFFECTS)
              this.suggestions('调味与风味', RECIPE_FLAVORS)
              this.suggestions('烹饪时间', COOKING_TIMES)
            }
          }
          .width('100%')
          .padding({ top: HwSpace.md })
        }
      } else if (this.resultCount === 0) {
        ListItem() {
          this.emptyResults()
        }
      } else {
        LazyForEach(this.listSource, (recipe: PlanetRecipe) => {
          ListItem() {
            this.recipeCard(recipe)
          }
        }, (recipe: PlanetRecipe): string => `search-${recipe.id}`)
      }
      ListItem() {
        Column().width('100%').height(GUIDE_SEARCH_BOTTOM_INSET)
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: HwSpace.lg, right: HwSpace.lg })
    .scrollBar(BarState.Off)
    .cachedCount(3)
  }

  @Builder
  private searchSheet() {
    GuideSearchLayout({
      title: this.catalog ? '搜索条目' : '搜索菜谱', subtitle: `共 ${this.resultCount} ${this.catalog ? '条' : '道'}`,
      placeholder: this.catalog ? '中英文名、学名、分组、套装或标签' : '菜名、食材、特效或风味', keyword: this.keyword, clearable: true,
      leadingSymbol: $r('sys.symbol.arrow_counterclockwise'), leadingLabel: '清除筛选',
      leadingActive: this.hasFilters(),
      onClose: (): void => this.closeSearch(),
      onLeadingAction: (): void => this.clearFilters(),
      onKeywordChange: (value: string): void => this.updateKeyword(value),
      onSubmit: (): void => {
        this.scheduleRefreshResults(true);
        this.getUIContext().getFocusController().clearFocus();
      },
      body: (): void => { this.searchResults() }
    })
  }

  @Builder
  private floatingSearch() {
    Flex({ direction: this.searchButtonOnRight ? FlexDirection.RowReverse : FlexDirection.Row }) {
      StandaloneBlueActionButton({
        buttonSize: HOME_STANDALONE_ACTION_SIZE, iconSize: 24,
        symbol: $r('sys.symbol.magnifyingglass'), accessibilityLabel: this.catalog ? '搜索条目' : '搜索菜谱',
        onAction: (): void => this.openSearch()
      })
      .flexShrink(0)
    }
    .width('100%')
    .padding({ left: HOME_FLOATING_SIDE_MARGIN, right: HOME_FLOATING_SIDE_MARGIN,
      bottom: this.navigationBarHeight + 16 })
    .hitTestBehavior(HitTestMode.None)
  }

  build() {
    ToolScaffold({
      title: this.catalog ? '星谷图鉴' : '菜谱图鉴', customScroller: this.listScroller, customScrollFullWidth: true,
      floatingTabOptions: this.tabs,
      floatingTabSelectedKey: this.catalog ? this.group : this.appliance,
      onFloatingTabSelect: (key: string): void => this.chooseAppliance(key),
      onBackAction: (): void => this.handleBack(),
      onShownAction: (): void => {
        this.pageVisible = true;
        this.openInitialRecipe();
        this.syncSmartGripSubscription();
      },
      onHiddenAction: (): void => {
        this.pageVisible = false;
        this.smartGrip.stop();
      }
    }) {
      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          this.mainList()
        }
        .width('100%')
        .height('100%')
        .bindSheet($$this.searchOpen, this.searchSheet(), {
          height: SheetSize.LARGE,
          dragBar: false,
          showClose: false,
          keyboardAvoidMode: SheetKeyboardAvoidMode.RESIZE_ONLY,
          onDisappear: (): void => this.onSearchDisappeared()
        })
        if (!this.searchOpen && !this.loading && !this.loadFailed) {
          this.floatingSearch()
        }
      }
      .width('100%')
      .height('100%')
      .bindSheet($$this.detailOpen, this.detailSheet(), {
        height: SheetSize.MEDIUM,
        preferType: SheetType.BOTTOM,
        dragBar: false,
        showClose: false,
        backgroundColor: Color.Transparent,
        shadow: { radius: 0 },

        systemMaterial: emptyMaterial() ?? undefined,
        onDisappear: (): void => { this.detailMaterialMenuOpen = false; }
      })
    }
  }
}
