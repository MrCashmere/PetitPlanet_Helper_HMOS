import { curves } from '@kit.ArkUI';
import { AboutCelestialCanvas, AboutConstellationFooter, AboutFlowerMark } from '../components/AboutCelestialCanvas';
import { ExpressiveWaveDivider } from '../components/ExpressiveDecor';
import { MaterialCard } from '../components/MaterialCard';
import { ToolScaffold } from '../components/ToolScaffold';
import { PLANET_CODES } from '../models/PlanetCodes';
import { PLANET_FLOWERS } from '../models/PlanetFlowers';
import { PLANET_NEIGHBORS } from '../models/PlanetNeighbors';
import { PlanetCatalogRepository } from '../repositories/PlanetCatalogRepository';
import { PlanetRecipeRepository } from '../repositories/PlanetRecipeRepository';
import { PlanetCodeStore } from '../storage/PlanetCodeStore';
import { PlanetGiftStore } from '../storage/PlanetGiftStore';
import { ExpressiveTokens, mixHex } from '../utils/DesignTokens';
import { Logger } from '../utils/Logger';

@Builder
export function AboutBuilder() {
  AboutPage()
}

@Component
struct AboutStatCard {
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop ordinal: number = 0;
  @Prop color: string = '#0A59F7';
  @StorageProp('accentColor') accent: string = '#0A59F7';
  @StorageProp('primaryInk') ink: string = '#1A1A1A';
  @StorageProp('secondaryInk') muted: string = '#526170';
  @StorageProp('isDarkMode') dark: boolean = false;
  @State private entered: boolean = false;

  build() {
    Column({ space: 5 }) {
      Row({ space: 6 }) {
        AboutFlowerMark({ ink: this.color, fill: mixHex(this.dark ? '#273443' : '#FFFFFF', this.color, 0.34) })
        Text(this.label).fontSize(13).fontColor(this.muted)
      }
      Text(this.value).fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.ink)
    }.width('100%').alignItems(HorizontalAlign.Start).padding(14).borderRadius(22)
    .backgroundColor(new ExpressiveTokens(this.accent, this.dark).cardSurface)
    .border({ width: 1, color: new ExpressiveTokens(this.accent, this.dark).outlineSoft })
    .opacity(this.entered ? 1 : 0).translate({ y: this.entered ? 0 : 12 })
    .scale({ x: this.entered ? 1 : 0.96, y: this.entered ? 1 : 0.96 })
    .onVisibleAreaChange([0], (shown: boolean) => {
      if (shown && !this.entered) {
        this.getUIContext().animateTo({ delay: this.ordinal * 45, curve: curves.interpolatingSpring(0, 1, 240, 22) },
          () => { this.entered = true; });
      }
    })
  }
}

@Component
struct AboutPage {
  @StorageProp('primaryInk') ink: string = '#1A1A1A';
  @StorageProp('secondaryInk') muted: string = '#526170';
  @StorageProp('selfBundleName') bundleName: string = '';
  @StorageProp('selfVersionName') versionName: string = '';
  @StorageProp('selfVersionCode') versionCode: number = 0;
  @StorageProp('giftRevision') @Watch('refreshGifts') giftRevision: number = 0;
  @StorageProp('usedCodes') usedCodes: string[] = [];
  @State private active: boolean = false;
  @State private recipes: number = -1;
  @State private catalog: number = -1;
  @State private marked: number = 0;
  private readonly flowers: number = PLANET_FLOWERS.reduce((sum, row) => sum + row.crosses.length, 0);
  private readonly gifts: number = PLANET_NEIGHBORS.reduce((sum, row) => sum + row.markable().length, 0);
  private alive: boolean = false;

  aboutToAppear(): void {
    this.alive = true;
    this.refreshGifts();
    AppStorage.setOrCreate('usedCodes', PlanetCodeStore.used());
    PlanetRecipeRepository.load().then(data => {
      if (this.alive) { this.recipes = data.recipes.length; }
    }).catch((e: Error) => { Logger.warn('菜谱计数读取失败 ' + e.message); });
    PlanetCatalogRepository.load().then(data => {
      if (this.alive) { this.catalog = data.recipes.length; }
    }).catch((e: Error) => { Logger.warn('图鉴计数读取失败 ' + e.message); });
  }

  aboutToDisappear(): void { this.active = false; this.alive = false; }

  private refreshGifts(): void {
    this.marked = PLANET_NEIGHBORS.reduce((sum, row) => sum + PlanetGiftStore.read(row).length, 0);
  }

  @Builder
  private info(label: string, value: ResourceStr) {
    Row({ space: 12 }) {
      Text(label).fontSize(13).fontColor(this.muted)
      Text(value).fontSize(14).fontColor(this.ink).layoutWeight(1).textAlign(TextAlign.End)
    }.width('100%')
  }

  build() {
    ToolScaffold({ title: '关于', onShownAction: () => { this.active = true; },
      onHiddenAction: () => { this.active = false; } }) {
      Column({ space: 14 }) {
        AboutCelestialCanvas({ active: this.active,
          version: this.versionName ? 'v' + this.versionName + ' · ' + this.versionCode : '' })
        ExpressiveWaveDivider()
        Column({ space: 10 }) {
          Row({ space: 10 }) {
            AboutStatCard({ label: '菜谱图鉴', value: this.recipes < 0 ? '—' : this.recipes + ' 道',
              ordinal: 0, color: '#C38845' }).layoutWeight(1)
            AboutStatCard({ label: '万象图鉴', value: this.catalog < 0 ? '—' : this.catalog + ' 条',
              ordinal: 1, color: '#8972BF' }).layoutWeight(1)
          }.width('100%')
          Row({ space: 10 }) {
            AboutStatCard({ label: '花卉杂交', value: this.flowers + ' 组',
              ordinal: 2, color: '#5A9A77' }).layoutWeight(1)
            AboutStatCard({ label: '已知兑换码', value: PLANET_CODES.length + ' 条',
              ordinal: 3, color: '#BC728D' }).layoutWeight(1)
          }.width('100%')
        }.width('100%')
        MaterialCard({ cardRadius: 24, cardPadding: 16, cardMaterialEnabled: false }) {
          Column({ space: 12 }) {
            this.info('应用名称', $r('app.string.app_name'))
            this.info('包名', this.bundleName || '—')
            this.info('版本', this.versionName ? this.versionName + ' (' + this.versionCode + ')' : '—')
            this.info('运行方式', '本机离线')
            this.info('本机记录', '友邻已解锁 ' + this.marked + '/' + this.gifts +
              ' · 兑换码已用 ' + this.usedCodes.length + '/' + PLANET_CODES.length)
          }.width('100%')
        }
        MaterialCard({ cardRadius: 24, cardPadding: 16, cardMaterialEnabled: false }) {
          Column({ space: 6 }) {
            Text('独立声明').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.ink)
            Text('本应用「星谷小帮手」为个人独立开发的纯离线辅助工具。')
              .fontSize(13).lineHeight(20).fontColor(this.muted)
            Text('本应用与上海米哈游网络科技股份有限公司及其关联公司无任何关联。')
              .fontSize(13).lineHeight(20).fontColor(this.muted)
            Text('本应用并非官方出品，未获得其授权、赞助或背书。')
              .fontSize(13).lineHeight(20).fontColor(this.muted)
            Text('应用内所有离线资料仅供个人查阅整理，不代表任何官方立场。')
              .fontSize(13).lineHeight(20).fontColor(this.muted)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }
        AboutConstellationFooter({ active: this.active })
      }.width('100%')
    }
  }
}
