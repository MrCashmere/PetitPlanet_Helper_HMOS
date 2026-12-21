import { PlanetGuideEmpty, PlanetGuideLayout, planetTabs } from '../components/PlanetGuideLayout';
import { MaterialCard } from '../components/MaterialCard';
import { FloatingTopTabBar } from '../components/FloatingTopTabBar';
import { trResource } from '../components/UiLanguage';
import { FlowerCross, FlowerParents, FlowerQuality, PlanetFlower, PLANET_FLOWERS, FLOWER_SWATCHES } from '../models/PlanetFlowers';
import { HwColor, HwRadius, HwSpace, withAlpha } from '../utils/DesignTokens';

@Builder
export function PlanetFlowersBuilder(name: string, param: Object) {
  PlanetFlowersPage({ initialQuery: typeof param === 'string' ? param : '' })
}

@Component
struct PlanetFlowersPage {
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  @StorageProp('isDarkMode') dark: boolean = false;
  @StorageProp('accentColor') accentColor: string = '';
  @State @Watch('clearSpecies') private region: string = '全部';
  @State private species: string = '全部';
  @State private query: string = '';

  initialQuery: string = '';
  aboutToAppear(): void { this.query = this.initialQuery; }

  private clearSpecies(): void {
    this.species = '全部';
  }

  private regional(): PlanetFlower[] {
    return PLANET_FLOWERS.filter((flower: PlanetFlower): boolean =>
      this.region === '全部' || flower.region === this.region);
  }

  private results(): PlanetFlower[] {
    return this.regional().filter((flower: PlanetFlower): boolean =>
      (this.species === '全部' || this.species === flower.name) &&
      flower.recipesFor(this.query).length > 0);
  }

  private searchResults(query: string): string[] {
    const labels: string[] = [];
    for (const flower of PLANET_FLOWERS) {
      if (flower.name.includes(query.trim())) {
        labels.push(flower.name);
      }
      if (query.trim().length > 0) {
        for (const cross of flower.recipesFor(query)) {
          labels.push(flower.fullName(cross.result));
        }
      }
    }
    return labels;
  }

  @Builder
  private parent(flower: PlanetFlower, color: string) {
    if (flower.crosses.some((cross: FlowerCross): boolean => cross.result === color)) {
      Button(flower.fullName(color), { buttonStyle: ButtonStyleMode.TEXTUAL })
        .fontColor(this.accentColor || HwColor.primary)
        .constraintSize({ minHeight: 48 }).padding({ left: 4, right: 4 })
        .accessibilityText('查看' + flower.fullName(color) + '的配方')
        .onClick((): void => {
          this.species = flower.name;
          this.query = flower.fullName(color);
        })
    } else {
      Text(flower.fullName(color)).fontSize(14)
    }
  }

  private qualityInk(quality: FlowerQuality): string {
    if (quality === '优质') {
      return this.dark ? '#9DDBED' : '#17647D';
    }
    if (quality === '珍稀') {
      return this.dark ? '#CDB6FF' : '#6A3DE8';
    }
    return this.dark ? '#FFD080' : '#855100';
  }

  @Builder
  private formula(flower: PlanetFlower, cross: FlowerCross) {
    Column({ space: 2 }) {
      Row({ space: 8 }) {
        Row().width(14).height(14).borderRadius(7).backgroundColor(FLOWER_SWATCHES[cross.result])
        Text(flower.fullName(cross.result)).fontSize(17).fontWeight(FontWeight.Medium).layoutWeight(1)
        Text(trResource(cross.quality, this.appLocale))
          .fontSize(12).fontWeight(FontWeight.Medium).fontColor(this.qualityInk(cross.quality))
          .padding({ left: HwSpace.sm, right: HwSpace.sm, top: 4, bottom: 4 })
          .borderRadius(HwRadius.pill)
          .backgroundColor(withAlpha(this.qualityInk(cross.quality), this.dark ? 0.20 : 0.12))
          .alignSelf(ItemAlign.Start)
      }.width('100%')
      ForEach(cross.parents, (pair: FlowerParents, index: number) => {
        Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
          if (index > 0) {
            Text(trResource('或', this.appLocale)).fontSize(14).margin({ right: 4 })
          }
          this.parent(flower, pair.first)
          if (pair.first === pair.second) {
            Text(' ↻ ' + trResource('自交', this.appLocale)).fontSize(14)
          } else {
            Text('  +  ').fontSize(14)
            this.parent(flower, pair.second)
          }
        }.constraintSize({ minHeight: 32 })
      }, (pair: FlowerParents): string => pair.first + '-' + pair.second)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private flowerCard(flower: PlanetFlower) {
    MaterialCard({ cardPadding: 16, cardMaterialEnabled: false }) {
      Column({ space: 8 }) {
        Row({ space: 8 }) {
          Text(flower.name).fontSize(20).fontWeight(FontWeight.Bold).layoutWeight(1)
          Text(flower.region).fontSize(14)
        }.width('100%')
        ForEach(flower.recipesFor(this.query),
          (item: FlowerCross) => {
            Divider()
            this.formula(flower, item)
          }, (item: FlowerCross): string => item.result)
        if (flower.source.length > 0) {
          Text(flower.source).fontSize(14)
            .fontColor(this.dark ? '#BAD9C1' : '#355F43')
        }
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  private guideContent() {
    FloatingTopTabBar({ options: planetTabs(['全部'].concat(this.regional().map((flower: PlanetFlower): string => flower.name))),
      selectedKey: this.species, onSelect: (key: string): void => { this.species = key; this.query = ''; } })
    ForEach(this.results(), (flower: PlanetFlower) => {
      this.flowerCard(flower)
    }, (flower: PlanetFlower): string => flower.name + this.query.trim())
    if (this.results().length === 0) {
      PlanetGuideEmpty({ onClear: (): void => {
        this.query = '';
        this.region = '全部';
        this.species = '全部';
      } })
    }
  }

  build() {
    PlanetGuideLayout({ guideTitle: '花卉 & 杂交', searchTitle: '搜索花卉', hint: '花卉、亲本或目标花色',
      regions: ['全部', '禾夏', '塔法', '沐雪季', '其他'], region: $region, query: $query,
      findResults: (term: string): string[] => this.searchResults(term),
      onSearchSelect: (term: string): void => { this.region = '全部'; this.species = '全部'; this.query = term; },
      content: (): void => {
        this.guideContent()
      }
    })
  }
}
