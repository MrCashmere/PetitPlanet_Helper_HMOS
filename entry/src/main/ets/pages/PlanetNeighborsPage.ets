import { MaterialCard } from '../components/MaterialCard';
import { PlanetGuideEmpty, PlanetGuideLayout } from '../components/PlanetGuideLayout';
import { PlanetNeighbor, PLANET_NEIGHBORS } from '../models/PlanetNeighbors';
import { PlanetGiftStore } from '../storage/PlanetGiftStore';
import { trResource } from '../components/UiLanguage';
import { HwColor, PRIMARY_INK_KEY, onAccentColor, withAlpha } from '../utils/DesignTokens';

@Builder
export function PlanetNeighborsBuilder(name: string, param: Object) {
  PlanetNeighborsPage({ initialQuery: typeof param === 'string' ? param : '' })
}

@Component
struct PlanetNeighborCard {
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  person: PlanetNeighbor = PLANET_NEIGHBORS[0];
  @Prop query: string = '';
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  @StorageProp('isDarkMode') dark: boolean = false;
  @StorageProp(PRIMARY_INK_KEY) primaryInk: string = '#1A1A1A';
  @StorageProp('accentColor') accentColor: string = '';
  @State private marked: string[] = [];
  @State private expanded: boolean = false;

  aboutToAppear(): void {
    this.restore();
    this.expanded = this.query.trim().length > 0;
  }

  private accent(): string {
    return this.accentColor || HwColor.primary;
  }

  private restore(): void {
    this.marked = PlanetGiftStore.read(this.person);
  }

  private toggleItem(item: string): void {
    this.marked = PlanetGiftStore.setMarked(this.person, item, !this.marked.includes(item));
  }

  private highlight(item: string): boolean {
    return this.query.trim().length > 0 && item.includes(this.query.trim());
  }

  @Builder
  private options(title: string, items: string[]) {
    if (items.length > 0) {
      Text(trResource(title, this.appLocale)).fontSize(14).fontWeight(FontWeight.Bold)
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(items, (item: string) => {
          Button({ type: ButtonType.Normal, stateEffect: false }) {
            Text(item).fontSize(15).fontWeight(this.marked.includes(item) || this.highlight(item)
              ? FontWeight.Bold : FontWeight.Regular)
              .fontColor(this.marked.includes(item) ? onAccentColor(this.accent()) : this.primaryInk)
              .padding({ left: 12, right: 12 })
          }
          .constraintSize({ minHeight: 48, minWidth: 48 }).borderRadius(14)
          .margin({ right: 6, bottom: 6 })
          .backgroundColor(this.marked.includes(item) ? this.accent() : Color.Transparent)
          .hoverEffect(HoverEffect.None)
          .border({ width: 1, color: this.marked.includes(item) ? this.accent() :
            withAlpha(this.mutedInk, 0.5), radius: 14 })
          .accessibilityText(this.person.name + '，' + title + '，' + item +
            (this.marked.includes(item) ? '，已解锁' : '，未解锁'))
          .onClick((): void => this.toggleItem(item))
        }, (item: string): string => item + this.marked.includes(item).toString())
      }.width('100%')
    }
  }

  build() {
    MaterialCard({ cardPadding: 16, cardMaterialEnabled: false }) {
      Column({ space: 8 }) {
        Button({ type: ButtonType.Normal, buttonStyle: ButtonStyleMode.TEXTUAL, stateEffect: false }) {
          Row({ space: 8 }) {
            Column({ space: 3 }) {
              Text(this.person.name).fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.primaryInk)
              Text(this.person.region).fontSize(14).fontColor(this.primaryInk)
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Text('已解锁 ' + this.marked.length + '/' + this.person.markable().length).fontSize(14)
              .fontColor(this.accent())
            SymbolGlyph(this.expanded ? $r('sys.symbol.chevron_up') : $r('sys.symbol.chevron_down')).fontSize(14)
              .fontColor([this.primaryInk])
          }.width('100%')
        }.width('100%').padding(0).constraintSize({ minHeight: 48 })
        .backgroundColor(Color.Transparent)
        .hoverEffect(HoverEffect.None)
        .accessibilityText(this.person.name + '，已解锁 ' + this.marked.length + '/' +
          this.person.markable().length + (this.expanded ? '，收起' : '，展开'))
        .onClick((): void => { this.expanded = !this.expanded; })
        if (this.expanded) {
          Divider()
          this.options('喜爱礼物', this.person.gifts)
          this.options('好感词条', this.person.tags)
          Text('⊘ ' + trResource('反感 · 退回', this.appLocale)).fontSize(14).fontWeight(FontWeight.Bold)
            .fontColor(this.dark ? '#FFB8A9' : '#893B2E')
          Text(this.person.rejected.join('、')).fontSize(15)
        }
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
  }
}

@Component
struct PlanetNeighborsPage {
  initialQuery: string = '';
  aboutToAppear(): void { this.query = this.initialQuery; }

  @State private region: string = '全部';
  @State private query: string = '';

  private results(): PlanetNeighbor[] {
    return PLANET_NEIGHBORS.filter((person: PlanetNeighbor): boolean =>
      (this.region === '全部' || this.region === person.region) && person.matches(this.query));
  }

  build() {
    PlanetGuideLayout({ guideTitle: '友邻喜好', searchTitle: '搜索友邻', hint: '友邻、礼物或词条',
      regions: ['全部', '初始', '禾夏', '塔法', '沐雪季'], region: $region, query: $query,
      findResults: (term: string): string[] => PLANET_NEIGHBORS.filter((person: PlanetNeighbor): boolean =>
        person.matches(term)).map((person: PlanetNeighbor): string => person.name),
      onSearchSelect: (term: string): void => { this.region = '全部'; this.query = term; } }) {
      ForEach(this.results(), (person: PlanetNeighbor) => {
        PlanetNeighborCard({ person: person, query: this.query })
      }, (person: PlanetNeighbor): string => person.name + this.query.trim())
      if (this.results().length === 0) {
        PlanetGuideEmpty({ onClear: (): void => { this.query = ''; this.region = '全部'; } })
      }
    }
  }
}
