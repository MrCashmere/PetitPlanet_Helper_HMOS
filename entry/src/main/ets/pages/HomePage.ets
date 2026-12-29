import { HdsNavigation, HdsNavigationTitleMode, ScrollEffectType, hdsMaterial } from '@kit.UIDesignKit';
import { curves, LengthMetrics } from '@kit.ArkUI';
import { StarValleyHeroCanvas } from '../components/StarValleyHeroCanvas';
import { StarValleyEmblemCanvas } from '../components/StarValleyEmblems';
import { ExpressiveBentoCard, ExpressiveWaveDivider, ExpressiveWavyRing } from '../components/ExpressiveDecor';
import { StandaloneBlueActionButton, StandaloneFloatingTabBar, HOME_STANDALONE_LENS_OVERFLOW_Y } from '../components/StandaloneFloatingTabBar';
import { homeTopOffset, homeBottomOffset } from '../components/HomeShellStyle';
import { ListDataSource } from '../components/ListDataSource';
import { GuideSearchLayout } from '../components/GuideSearchLayout';
import { EmptyState } from '../components/StateViews';
import { PlanetCodesPane } from '../components/PlanetCodesPane';
import { ThemeSettingsPane } from '../components/ThemeSettingsPane';
import { SelectChip } from '../components/SelectChip';
import { PLANET_CODES } from '../models/PlanetCodes';
import { PLANET_FLOWERS } from '../models/PlanetFlowers';
import { PLANET_NEIGHBORS } from '../models/PlanetNeighbors';
import { catalogMatchesKeyword } from '../models/PlanetCatalogModels';
import { PlanetRecipe, filterPlanetRecipes } from '../models/PlanetRecipeModels';
import { PlanetRecipesRouteParam } from '../models/ToolRoutes';
import { PlanetRecipeRepository } from '../repositories/PlanetRecipeRepository';
import { PlanetCatalogRepository } from '../repositories/PlanetCatalogRepository';
import { PlanetGiftStore } from '../storage/PlanetGiftStore';
import { PlanetCodeStore } from '../storage/PlanetCodeStore';
import { Logger } from '../utils/Logger';
import { markPageEnter } from '../utils/PageEnter';
import { NO_PRESS_TINT_THEME } from '../utils/SystemMaterial';
import { SmartGripController } from '../utils/SmartGripController';
import { TITLE_BAR_HEIGHT, withAlpha } from '../utils/DesignTokens';

const TITLES: string[] = ['菜谱图鉴','花卉 & 杂交','友邻喜好','已知兑换码','星谷图鉴'];
const ROUTES: string[] = ['planetRecipes','planetFlowers','planetNeighbors','planetCodes','planetCatalog'];
const TABS: string[] = ['谷地','兑换码','我'];
const DOMAINS: string[] = ['全部','菜谱','图鉴','花卉','友邻','兑换码'];
const HIT_LABELS: string[] = ['菜谱','花卉','友邻','兑换码','图鉴'];
interface Hit { kind: number; name: string; key: string; detail?: string; }

@Entry
@Component
struct HomePage {
  @Provide('pageInfos') pageInfos: NavPathStack = new NavPathStack();
  @StorageProp('statusBarHeight') top: number = 0;
  @StorageProp('navigationBarHeight') bottom: number = 0;
  @StorageProp('appForeground') @Watch('syncGrip') foreground: boolean = false;
  @StorageProp('giftRevision') @Watch('refreshGifts') giftRevision: number = 0;
  @StorageProp('usedCodes') used: string[] = [];
  @StorageProp('codeNowMs') codeNowMs: number = Date.now();
  @StorageProp('pageBackground') bg: string = '#DCEAF8';
  @StorageProp('primaryInk') ink: string = '#1A1A1A';
  @StorageProp('accentColor') accent: string = '#0A59F7';
  @State tab: number = 0;
  @State wide: boolean = false;
  @State right: boolean = true;
  @State @Watch('syncGrip') visible: boolean = true;
  @State @Watch('syncGrip') searching: boolean = false;
  @State recipes: PlanetRecipe[] = [];
  @State catalogCount: number = 0;
  @State marked: number = 0;
  @State scrollPosition: number = 0;
  @State entered: boolean = false;
  @State @Watch('onTermChanged') term: string = '';
  @State @Watch('refreshHits') domain: string = '全部';
  private hitDebounceTimer: number = -1;
  private alive: boolean = false;
  private recipesFailed: boolean = false;
  private catalogFailed: boolean = false;
  private recipesLoading: boolean = false;
  private catalogLoading: boolean = false;
  private catalogRows: PlanetRecipe[] = [];
  private duplicateNames: Set<string> = new Set<string>();
  private hitSource: ListDataSource<Hit> = new ListDataSource<Hit>();
  @State hitCount: number = 0;
  @State catalogGroups: number = 0;
  private pending: Hit | null = null;
  private scrollers: Scroller[] = [new Scroller(),new Scroller(),new Scroller()];
  private grip = new SmartGripController();
  private total: number = PLANET_NEIGHBORS.reduce((sum,person) => sum+person.markable().length,0);
  private crosses: number = PLANET_FLOWERS.reduce((sum,flower) => sum+flower.crosses.length,0);
  private regions: string = '国服 '+PLANET_CODES.filter(row => row.region==='国服').length+' · 国际 '+
    PLANET_CODES.filter(row => row.region==='国际服').length;

  aboutToAppear(): void {
    this.alive = true;
    markPageEnter();
    this.loadRecipes();
    this.loadCatalog();
    this.refreshGifts(); AppStorage.setOrCreate('usedCodes',PlanetCodeStore.used()); this.syncGrip();
  }
  aboutToDisappear(): void { this.alive = false; this.visible=false; this.clearHitDebounce(); this.grip.stop(); }
  private clearHitDebounce(): void {
    if (this.hitDebounceTimer >= 0) {
      clearTimeout(this.hitDebounceTimer);
      this.hitDebounceTimer = -1;
    }
  }
  private scheduleRefreshHits(immediate: boolean = false): void {
    if (immediate) {
      this.refreshHits();
      return;
    }
    this.clearHitDebounce();
    this.hitDebounceTimer = setTimeout((): void => {
      this.hitDebounceTimer = -1;
      if (this.alive) {
        this.refreshHits();
      }
    }, 120);
  }
  private onTermChanged(): void {
    this.scheduleRefreshHits(this.term.trim().length === 0);
  }
  private loadRecipes(): void {
    if (this.recipesLoading) { return; }
    this.recipesLoading = true;
    this.recipesFailed = false;
    PlanetRecipeRepository.load().then((data) => {
      if (!this.alive) { return; }
      this.recipes = data.recipes;
      this.recipesFailed = false;
      this.refreshHits();
    }).catch(() => {
      if (!this.alive) { return; }
      this.recipesFailed = true;
      Logger.warn('首页菜谱读取失败');
    }).finally(() => {
      this.recipesLoading = false;
    });
  }
  private loadCatalog(): void {
    if (this.catalogLoading) { return; }
    this.catalogLoading = true;
    this.catalogFailed = false;
    PlanetCatalogRepository.load().then((data) => {
      if (!this.alive) { return; }
      this.catalogRows = data.recipes;
      const names = new Set<string>();
      this.duplicateNames = new Set<string>();
      for (const row of data.recipes) {
        if (names.has(row.name)) { this.duplicateNames.add(row.name); }
        names.add(row.name);
      }
      const live = data.recipes.filter(row => row.catalogItem?.scope === '公测');
      this.catalogCount = live.length;
      this.catalogGroups = new Set(live.map(row => row.group)).size;
      this.catalogFailed = false;
      this.refreshHits();
    }).catch(() => {
      if (!this.alive) { return; }
      this.catalogFailed = true;
      Logger.warn('首页图鉴读取失败');
    }).finally(() => {
      this.catalogLoading = false;
    });
  }
  private refreshGifts(): void {
    this.marked=PLANET_NEIGHBORS.reduce((sum,person) => sum+PlanetGiftStore.read(person).length,0);
  }
  private syncGrip(): void {
    if (this.visible && this.foreground && !this.searching) {
      this.grip.start(right => {
        this.getUIContext().animateTo({curve:curves.interpolatingSpring(0,1,170,17)},() => {this.right=right;});
      });
    } else { this.grip.stop(); }
  }
  private open(kind: number, keyword: string = '', appliance: string = '', recipeId: string = ''): void {
    if (kind===0) {
      this.pageInfos.pushPathByName(ROUTES[kind],new PlanetRecipesRouteParam(appliance,keyword,recipeId));
    } else { this.pageInfos.pushPathByName(ROUTES[kind],keyword); }
  }
  private select(tab: number): void {
    if (this.tab===tab) { this.scrollers[tab].scrollEdge(Edge.Top); }
    this.tab=tab;
  }
  private retryFailedLoads(): void {
    if (this.recipesFailed) { this.loadRecipes(); }
    if (this.catalogFailed) { this.loadCatalog(); }
  }
  private search(): void { this.retryFailedLoads(); this.term=''; this.domain='全部'; this.searching=true; }
  private refreshHits(): void {
    this.clearHitDebounce();
    const hits = this.hits(); this.hitSource.setAll(hits); this.hitCount = hits.length;
  }
  private hits(): Hit[] {
    const results: Hit[]=[]; const q=this.term.trim().toLowerCase();
    if (!q) { return results; }
    if (this.domain==='全部' || this.domain==='菜谱') {
      const recipes=filterPlanetRecipes(this.recipes,{appliance:'all',category:'all',quality:'all',tier:'all',onlyWithEffect:false,keyword:q});
      recipes.forEach(row => results.push({kind:0,name:row.name,key:row.id,detail:row.tier || row.category}));
    }
    if (this.domain==='全部' || this.domain==='图鉴') {
      for (const row of this.catalogRows) {
        if (catalogMatchesKeyword(row, q)) {
          const scope = row.catalogItem?.scope ?? '';
          const detail = this.duplicateNames.has(row.name) && scope ? row.group + ' · ' + scope : row.group;
          results.push({kind:4,name:row.name,key:row.id,detail:detail});
        }
      }
    }
    if (this.domain==='全部' || this.domain==='花卉') {
      for (const flower of PLANET_FLOWERS) {
        if (flower.name.includes(q) || flower.region.includes(q)) { results.push({kind:1,name:flower.name,key:flower.name}); }
        else {
          for (const cross of flower.recipesFor(q)) {
            const name=flower.fullName(cross.result);
            results.push({kind:1,name:name,key:name});
          }
        }
      }
    }
    if (this.domain==='全部' || this.domain==='友邻') {
      PLANET_NEIGHBORS.filter(p => p.matches(q)).forEach(p => results.push({kind:2,name:p.name,key:p.name}));
    }
    if (this.domain==='全部' || this.domain==='兑换码') {
      PLANET_CODES.filter(row => [row.code,row.reward,row.tag,row.region,row.expiry].join(' ').toLowerCase().includes(q))
        .forEach(row => results.push({kind:3,name:row.code,key:row.code}));
    }
    return results;
  }
  @Builder
  private searchBody() {
    Column({space:10}) {
      Scroll() {
        Row({space:5}) {
          ForEach(DOMAINS,(word:string) => {
            SelectChip({label:word,selected:this.domain===word,materialEnabled:false,
              onSelect:() => {this.domain=word;}})
          })
        }
      }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
      List() {
        LazyForEach(this.hitSource,(hit:Hit) => {
          ListItem() {
            Row({space:12}) {
              Text(hit.name).fontSize(16).fontColor(this.ink).layoutWeight(1)
              Text(hit.detail ? hit.detail+' · '+HIT_LABELS[hit.kind] : HIT_LABELS[hit.kind]).fontSize(12).fontColor(this.ink)
            }.width('100%').padding(12).constraintSize({minHeight:48})
            .hoverEffect(HoverEffect.None).onClick(() => { if (this.hitDebounceTimer >= 0) { return; } this.pending=hit; this.searching=false; })
          }
        },(hit:Hit) => hit.kind+'-'+hit.key)
        if (this.term.trim().length && !this.hitCount) { ListItem() { EmptyState({title:'没有匹配结果'}) } }
      }.layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding({left:12,right:12})
  }
  @Builder
  private sheet() {
    GuideSearchLayout({title:'搜索谷地',placeholder:'菜谱、图鉴、花卉、友邻或兑换码',keyword:this.term,clearable:true,
      leadingSymbol:$r('sys.symbol.arrow_counterclockwise'),leadingLabel:'清除筛选',leadingActive:this.domain!=='全部'||this.term.length>0,
      onLeadingAction:() => {this.domain='全部'; this.term='';},
      onSubmit:() => this.refreshHits(),onClose:() => {this.searching=false;},onKeywordChange:(term:string) => {this.term=term;},
      body:() => {this.searchBody()}})
  }
  @Builder
  private recipeCard() {
    ExpressiveBentoCard({single:true,ordinal:1,onOpen:() => this.open(0)}) {
      Column({space:12}) {
        Row({space:14}) {
          StarValleyEmblemCanvas({kind:0,active:this.visible&&!this.searching})
          Column({space:4}) {
            Text(TITLES[0]).fontSize(19).fontWeight(FontWeight.Bold).fontColor(this.ink)
            Text('共 '+this.recipes.length+' 道菜谱').fontSize(13).fontColor(this.ink).opacity(0.72)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(16).fontColor([this.ink])
            .padding(8).backgroundColor(withAlpha(this.accent,0.12)).borderRadius(20)
        }.width('100%')
        Row({space:8}) {
          ForEach(['煮锅','榨汁机','烤箱'],(name:string) => {
            SelectChip({label:name,materialEnabled:false,onSelect:() => this.open(0,'',name)})
          })
        }
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
  }
  private summary(kind: number): string {
    if (kind===1) { return PLANET_FLOWERS.length+' 品种 · '+this.crosses+' 配方'; }
    if (kind===2) { return '已解锁 '+this.marked+' / '+this.total; }
    if (kind===3) {
      const unused = PLANET_CODES.filter(row => !row.isExpired(this.codeNowMs) && !this.used.includes(row.code));
      return '未标记 '+unused.length+' 条';
    }
    return this.catalogGroups+' 大分类';
  }
  @Builder
  private smallCard(kind: number) {
    Column() {
      ExpressiveBentoCard({ordinal:kind+1,onOpen:() => this.open(kind)}) {
        Column({space:5}) {
          Row({space:2}) {
            StarValleyEmblemCanvas({kind:kind,emblemSize:52,active:this.visible&&!this.searching})
            Blank()
            if (kind===1) {
              Row({space:2}) {
                ForEach(['#EA93AD','#F2CA70','#C9ACD9','#A2CBBD'],(color:string) => { Row().width(7).height(7).borderRadius(4).backgroundColor(color) })
              }
            } else if (kind===2) {
              ExpressiveWavyRing({progress:this.total?this.marked/this.total:0})
            } else {
              Text(kind===3?this.regions:this.catalogCount+' 条')
                .fontSize(10).fontColor(this.ink).textAlign(TextAlign.Center)
                .padding(4).borderRadius(9).backgroundColor(withAlpha(this.accent,0.12)).flexShrink(1)
            }
          }.width('100%').alignItems(VerticalAlign.Top)
          Blank()
          Text(TITLES[kind]).fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.ink)
          Text(this.summary(kind)).fontSize(12).fontColor(this.ink).opacity(0.72)
        }.alignItems(HorizontalAlign.Start).width('100%').constraintSize({minHeight:kind<3?128:120})
      }
    }.layoutWeight(1)
  }
  @Builder
  private dashboard() {
    Scroll(this.scrollers[0]) {
      Column({space:14}) {
        StarValleyHeroCanvas({active:this.visible&&!this.searching,scrollY:this.scrollPosition,counts:'菜谱 '+this.recipes.length+
          ' · 花卉 '+PLANET_FLOWERS.length+' · 友邻 '+this.marked+'/'+this.total+' · 图鉴 '+this.catalogCount})
          .opacity(this.entered?1:0).translate({y:this.entered?0:16}).scale({x:this.entered?1:0.95,y:this.entered?1:0.95})
          .onAppear(() => {this.getUIContext().animateTo({curve:curves.interpolatingSpring(0,1,240,22)},() => {this.entered=true;});})
        ExpressiveWaveDivider()
        this.recipeCard()
        Row({space:12}) { this.smallCard(1); this.smallCard(2) }.width('100%')
        Row({space:12}) { this.smallCard(3); this.smallCard(4) }.width('100%')
      }.padding({left:16,right:16,top:homeTopOffset(this.wide,this.top),bottom:homeBottomOffset(this.wide,this.bottom)})
      .width('100%')
    }.width('100%').height('100%').scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
    .onDidScroll(() => {this.scrollPosition=Math.min(180,Math.max(0,this.scrollers[0].currentOffset().yOffset));})
  }
  @Builder
  private rail() {
    Column({space:12}) {
      ForEach(TABS,(label:string,i:number) => {
        Button(label,{stateEffect:false,buttonStyle:this.tab===i?ButtonStyleMode.EMPHASIZED:ButtonStyleMode.TEXTUAL})
          .hoverEffect(HoverEffect.None).onClick(() => this.select(i))
      })
      StandaloneBlueActionButton({onAction:() => this.search()})
    }.width(96).padding({top:this.top+24})
  }
  @Builder
  private dock() {
    Flex({direction:this.right?FlexDirection.Row:FlexDirection.RowReverse,alignItems:ItemAlign.Center,space:{main:LengthMetrics.vp(12)}}) {
      StandaloneFloatingTabBar({activeTab:this.tab,sourceId:'valley-content',buttonOnRight:this.right,
        onActivateTab:(tab:number) => this.select(tab)}).layoutWeight(1)
      StandaloneBlueActionButton({onAction:() => this.search()})
    }.width('100%').clip(false).hitTestBehavior(HitTestMode.Transparent)
    .padding({left:16,right:16,bottom:Math.max(0,12+this.bottom-HOME_STANDALONE_LENS_OVERFLOW_Y)})
  }
  build() {
    HdsNavigation(this.pageInfos) {
      Row() {
        if (this.wide) { this.rail() }
        Stack({alignContent:Alignment.Bottom}) {
          Column() {
            if (this.tab===0) {
              WithTheme({ theme: NO_PRESS_TINT_THEME }) { this.dashboard() }
            }
            else if (this.tab===1) {
              PlanetCodesPane({collapsedTopInset: this.wide ? -1 : TITLE_BAR_HEIGHT + this.top,scroller:this.scrollers[1],topInset:homeTopOffset(this.wide,this.top),bottomInset:homeBottomOffset(this.wide,this.bottom)})
            } else {
              ThemeSettingsPane({onOpenAbout: () => this.pageInfos.pushPathByName('about', null),
                scroller:this.scrollers[2],topInset:homeTopOffset(this.wide,this.top),bottomInset:homeBottomOffset(this.wide,this.bottom)})
            }
          }.width('100%').height('100%').backgroundColor(this.bg).id('valley-content')
          if (!this.wide) { this.dock() }
        }.layoutWeight(1).height('100%').constraintSize({maxWidth:1080})
      }.width('100%').height('100%').justifyContent(FlexAlign.Center).alignItems(VerticalAlign.Top)
      .bindSheet($$this.searching,this.sheet(),{height:SheetSize.LARGE,dragBar:false,showClose:false,
        keyboardAvoidMode:SheetKeyboardAvoidMode.RESIZE_ONLY,onDisappear:() => {
          const hit=this.pending; this.pending=null; if (hit) {
            if (hit.kind === 0) { this.open(0, hit.name, '', hit.key); }
            else { this.open(hit.kind, hit.key); }
          }
        }})
    }.width('100%').height('100%').mode(NavigationMode.Stack).backgroundColor(this.bg)
    .titleBar({avoidLayoutSafeArea:true,style:{scrollEffectOpts:{enableScrollEffect:true,scrollEffectType:ScrollEffectType.GRADIENT_BLUR},
      systemMaterialEffect:{materialType:hdsMaterial.MaterialType.ADAPTIVE,materialLevel:hdsMaterial.MaterialLevel.ADAPTIVE}},
      content:{title:{mainTitle:this.tab===0?$r('app.string.app_name'):TABS[this.tab]}}})
    .titleMode(HdsNavigationTitleMode.FREE).hideBackButton(true).hideTitleBar(this.wide).hideToolBar(true,true)
    .bindToScrollable([this.scrollers[this.tab]])
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.BOTTOM])
    .onNavBarStateChange((shown:boolean) => { this.visible=shown; if (shown) { this.retryFailedLoads(); } })
    .onAreaChange((_old,area) => {this.wide=Number(area.width)>=600;})
  }
}
