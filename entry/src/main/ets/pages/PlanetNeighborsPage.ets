/**
 * 友邻页：展示友邻喜好与送礼记录，并提供记礼物、编辑、删除和撤销入口。
 * 送礼记录独立存储，写操作成功后再更新界面；日期按本地日历日处理，搜索使用随应用发布的本地资料。
 */
import { curves } from '@kit.ArkUI';
import { FloatingTopTabBar } from '../components/FloatingTopTabBar';
import { TOP_TAB_AVOID_HEIGHT } from '../components/FloatingTopTabMotion';
import { HOME_STANDALONE_ACTION_SIZE } from '../components/HomeShellStyle';
import { ListDataSource } from '../components/ListDataSource';
import { MaterialCard, MaterialSheetPanel } from '../components/MaterialCard';
import { PlanetGuideEmpty, PlanetGuideLayout, planetTabs } from '../components/PlanetGuideLayout';
import { PressableButton } from '../components/PressableButton';
import { SelectChip } from '../components/SelectChip';
import { trResource } from '../components/UiLanguage';
import {
  cloneGiftCatalogRef,
  formatGiftDateDisplay,
  giftDateForPicker,
  giftSourceLabel,
  GiftSearchCandidate,
  isValidGiftDateKey,
  localGiftDateKey,
  NEIGHBOR_GIFT_SEARCH_CACHE,
  NeighborGiftCatalogRef,
  NeighborGiftRecord,
  NeighborGiftSearchIndex,
  NeighborGiftSource,
  neighborGiftDraftError,
  normalizeGiftSearch,
  shiftGiftDateKey,
  compareNeighborGiftRecords,
  todayGiftDateKey
} from '../models/NeighborGiftModels';
import { PlanetNeighbor, PLANET_NEIGHBORS } from '../models/PlanetNeighbors';
import { PlanetCatalogRepository } from '../repositories/PlanetCatalogRepository';
import { PlanetRecipeRepository } from '../repositories/PlanetRecipeRepository';
import { NeighborGiftHistoryStore } from '../storage/NeighborGiftHistoryStore';
import { PlanetGiftStore } from '../storage/PlanetGiftStore';
import {
  ExpressiveTokens,
  HwColor,
  HwRadius,
  HwSpace,
  TITLE_BAR_HEIGHT,
  mixHex,
  PRIMARY_INK_KEY,
  onAccentColor,
  withAlpha
} from '../utils/DesignTokens';
import { Haptic } from '../utils/Haptic';
import { emptyMaterial, NO_PRESS_TINT_THEME, SheetMaterialThickness } from '../utils/SystemMaterial';

const SHEET_RADIUS: number = 32;
const NEIGHBOR_REGIONS: string[] = ['全部', '初始', '禾夏', '塔法', '沐雪季'];

interface NeighborListRow {
  key: string;
  isRecord: boolean;
  person: PlanetNeighbor;
  record: NeighborGiftRecord | null;
  firstRecord: boolean;
  lastRecord: boolean;
  historyCount: number;
  expanded: boolean;
  hasConnectedRecords: boolean;
  deleting: boolean;
}

function neighborGiftErrorText(error: Error): string {
  try {
    const message: string = error.message;
    if (typeof message === 'string' && message.trim().length > 0) {
      return message.trim();
    }
  } catch (_) {
  }
  return '请重试';
}

function neighborGiftKeyPart(value: string): string {
  return value.length.toString() + ':' + value;
}

function neighborGiftRecordRenderKey(record: NeighborGiftRecord, deleting: boolean,
  index: number, total: number): string {
  const ref: NeighborGiftCatalogRef | null = record.catalogRef;
  return neighborGiftKeyPart(record.id) + '|' + neighborGiftKeyPart(record.sentOn) + '|' +
    neighborGiftKeyPart(record.giftName) + '|' +
    neighborGiftKeyPart(ref === null ? '' : ref.source) + '|' +
    neighborGiftKeyPart(ref === null ? '' : ref.id) + '|' +
    record.createdAtMs.toString() + '|' + (deleting ? '1' : '0') + '|' +
    (index === 0 ? 'f' : '') + (index === total - 1 ? 'l' : '');
}

function giftSourceTagBackground(source: NeighborGiftSource | null, palette: ExpressiveTokens,
  dark: boolean): string {
  if (source === 'recipe') {
    return palette.warmContainer;
  }
  if (source === 'catalog') {
    return palette.codexContainer;
  }
  return dark ? '#353535' : '#F3F4F6';
}

function giftSourceTagForeground(source: NeighborGiftSource | null, mutedInk: string,
  dark: boolean): string {
  if (source === 'recipe') {
    return dark ? '#F2D6AC' : '#764810';
  }
  if (source === 'catalog') {
    return dark ? '#DDD2FF' : '#503A89';
  }
  return mutedInk;
}

function giftSourceTagBorder(source: NeighborGiftSource | null, mutedInk: string,
  dark: boolean): string {
  return source === null ? withAlpha(mutedInk, dark ? 0.30 : 0.20) : withAlpha(mutedInk, 0);
}

function giftBadgeBackground(label: string, palette: ExpressiveTokens): string {
  if (label === '公测') {
    return palette.meadowContainer;
  }
  if (label === '扩展') {
    return palette.bloomContainer;
  }
  return palette.primaryContainer;
}

function giftBadgeForeground(label: string, palette: ExpressiveTokens, dark: boolean): string {
  if (label === '公测') {
    return dark ? '#CBEBD8' : '#24583F';
  }
  if (label === '扩展') {
    return dark ? '#F4C8D8' : '#7D2E4B';
  }
  return palette.onPrimaryContainer;
}

@Builder
export function PlanetNeighborsBuilder(name: string, param: Object) {
  PlanetNeighborsPage({ initialQuery: typeof param === 'string' ? param : '' })
}

@Component
struct GiftIconButton {
  @Prop symbol: Resource = $r('sys.symbol.xmark');
  @Prop buttonSize: number = 32;
  @Prop iconSize: number = 16;
  @Prop iconBackground: string = '';
  @Prop tint: string = '#1A1A1A';
  @Prop edgeStrokeColor: string = '';
  @Prop edgeStrokeWidth: number = 0;
  @Prop accessibilityLabel: string = '';
  @Prop buttonEnabled: boolean = true;
  @Prop loading: boolean = false;
  @Prop loadingText: string = '';
  onAction: () => void = (): void => {};
  @State private pressed: boolean = false;

  private animatePress(down: boolean): void {
    if (this.pressed === down) {
      return;
    }
    this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 340, 24) }, (): void => {
      this.pressed = down;
    });
  }

  build() {
    WithTheme({ theme: NO_PRESS_TINT_THEME }) {
      Button({ type: ButtonType.Capsule, stateEffect: false }) {
        if (this.loading) {
          LoadingProgress()
            .width(this.iconSize)
            .height(this.iconSize)
            .color(this.tint)
        } else {
          SymbolGlyph(this.symbol)
            .fontSize(this.iconSize)
            .fontColor([this.tint])
            .hitTestBehavior(HitTestMode.None)
            .accessibilityLevel('no')
        }
      }
      .width(this.buttonSize)
      .height(this.buttonSize)
      .padding(0)
      .borderRadius(this.buttonSize / 2)
      .backgroundColor(this.iconBackground.length > 0 ? this.iconBackground : Color.Transparent)
      .border({
        width: this.edgeStrokeWidth,
        color: this.edgeStrokeColor.length > 0 ? this.edgeStrokeColor : Color.Transparent
      })
      .enabled(this.buttonEnabled && !this.loading)
      .hoverEffect(HoverEffect.None)
      .scale({ x: this.pressed ? 0.92 : 1, y: this.pressed ? 0.92 : 1 })
      .onTouch((event: TouchEvent): void => {
        if (event.type !== TouchType.Move) {
          this.animatePress(event.type === TouchType.Down);
        }
      })
      .onClick((): void => {
        Haptic.light();
        this.onAction();
      })
      .accessibilityText(this.loading && this.loadingText.length > 0 ?
        this.loadingText : this.accessibilityLabel)
    }
  }
}

@Component
struct GiftCandidateRow {
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  @StorageProp(PRIMARY_INK_KEY) primaryInk: string = '#1A1A1A';
  @StorageProp('accentColor') accentColor: string = '';
  @StorageProp('isDarkMode') dark: boolean = false;
  @Prop candidate: GiftSearchCandidate = {
    key: '', source: 'catalog', id: '', name: '', badge: '', category: '', detail: '', sourceLabel: ''
  };
  @Prop selected: boolean = false;
  onPick: (candidate: GiftSearchCandidate) => void = (_candidate: GiftSearchCandidate): void => {};
  @State private pressed: boolean = false;

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private palette(): ExpressiveTokens {
    return new ExpressiveTokens(this.accent(), this.dark);
  }

  private surface(): string {
    if (this.selected) {
      return mixHex(this.palette().cardSurface, this.accent(), this.dark ? 0.14 : 0.06);
    }
    return this.palette().cardSurface;
  }

  private metaLine(): string {
    const parts: string[] = [];
    const category: string = this.candidate.category.trim();
    const detail: string = this.candidate.detail.trim();
    if (category.length > 0) {
      parts.push(category);
    }
    if (detail.length > 0) {
      parts.push(detail);
    }
    return parts.join(' · ');
  }

  private pressScale(down: boolean): void {
    if (this.pressed === down) {
      return;
    }
    this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 340, 24) }, (): void => {
      this.pressed = down;
    });
  }

  @Builder
  private tag(label: string, background: string, foreground: string) {
    Text(label)
      .fontSize(11)
      .fontWeight(FontWeight.Medium)
      .fontColor(foreground)
      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
      .borderRadius(6)
      .backgroundColor(background)
      .maxLines(1)
  }

  build() {
    WithTheme({ theme: NO_PRESS_TINT_THEME }) {
      Stack() {
        Column({ space: 4 }) {
          Row({ space: 6 }) {
            Text(this.candidate.name)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.primaryInk)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
            if (this.candidate.badge.length > 0 && this.candidate.badge !== this.candidate.sourceLabel) {
              this.tag(
                this.candidate.badge,
                giftBadgeBackground(this.candidate.badge, this.palette()),
                giftBadgeForeground(this.candidate.badge, this.palette(), this.dark)
              )
            }
            this.tag(
              this.candidate.sourceLabel,
              giftSourceTagBackground(this.candidate.source, this.palette(), this.dark),
              giftSourceTagForeground(this.candidate.source, this.mutedInk, this.dark)
            )
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          if (this.metaLine().length > 0) {
            Text(this.metaLine())
              .fontSize(12)
              .fontColor(this.mutedInk)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
        .borderRadius(14)
        .backgroundColor(this.surface())
        .border({
          width: this.selected ? 1.5 : 1,
          color: this.selected ? this.accent() : this.palette().outlineSoft
        })
      }
      .width('100%')
      .focusable(true)
      .hoverEffect(HoverEffect.None)
      .scale({ x: this.pressed ? 0.985 : 1, y: this.pressed ? 0.985 : 1 })
      .onTouch((event: TouchEvent): void => {
        if (event.type !== TouchType.Move) {
          this.pressScale(event.type === TouchType.Down);
        }
      })
      .onClick((): void => {
        Haptic.light();
        this.onPick(this.candidate);
      })
      .accessibilityText(this.candidate.name + (this.selected ? '，已选' : ''))
    }
  }
}

@Component
struct NeighborGiftEditorSheet {
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  @StorageProp(PRIMARY_INK_KEY) primaryInk: string = '#1A1A1A';
  @StorageProp('accentColor') accentColor: string = '';
  @StorageProp('navigationBarHeight') navigationBarHeight: number = 0;
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  @StorageProp('isDarkMode') dark: boolean = false;
  initialNeighbor: PlanetNeighbor = PLANET_NEIGHBORS[0];
  initialRecord: NeighborGiftRecord | null = null;
  @Link @Watch('onSearchStateChanged') searchRevision: number;
  @Link @Watch('onSearchStateChanged') searchLoading: boolean;
  @Link @Watch('onSearchStateChanged') searchFailed: boolean;
  searchCandidates: (query: string) => GiftSearchCandidate[] =
    (_query: string): GiftSearchCandidate[] => [];
  exactCandidates: (name: string) => GiftSearchCandidate[] =
    (_name: string): GiftSearchCandidate[] => [];
  onSubmit: (sentOn: string, giftName: string, catalogRef: NeighborGiftCatalogRef | null) => Promise<void> =
    (_sentOn: string, _giftName: string, _catalogRef: NeighborGiftCatalogRef | null): Promise<void> => Promise.resolve();
  onCancel: () => void = (): void => {};
  @State private sentOn: string = '';
  @State private giftName: string = '';
  @State private selectedRef: NeighborGiftCatalogRef | null = null;
  @State private selectedName: string = '';
  @State private error: string = '';
  @State private saving: boolean = false;
  @State private matchCount: number = 0;
  @State private searched: boolean = false;
  @State private datePressed: boolean = false;
  @State private inputFocused: boolean = false;
  private resultSource: ListDataSource<GiftSearchCandidate> = new ListDataSource<GiftSearchCandidate>();
  private alive: boolean = false;

  aboutToAppear(): void {
    this.alive = true;
    this.sentOn = this.initialRecord === null ? todayGiftDateKey() : this.initialRecord.sentOn;
    this.giftName = this.initialRecord === null ? '' : this.initialRecord.giftName;
    this.selectedRef = this.initialRecord === null ? null :
      cloneGiftCatalogRef(this.initialRecord.catalogRef);
    this.selectedName = this.initialRecord === null ? '' : this.initialRecord.giftName;
    this.refreshResults();
  }

  aboutToDisappear(): void {
    this.alive = false;
  }

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private palette(): ExpressiveTokens {
    return new ExpressiveTokens(this.accent(), this.dark);
  }

  private dateLabel(): string {
    const formatted: string = formatGiftDateDisplay(this.sentOn);
    return formatted.length > 0 ? formatted : '日期无效';
  }

  private animateDatePress(down: boolean): void {
    if (this.saving || this.datePressed === down) {
      return;
    }
    this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 340, 24) }, (): void => {
      this.datePressed = down;
    });
  }

  private neutralIconBackground(): string {
    return mixHex(this.palette().cardSurface, this.primaryInk, this.dark ? 0.10 : 0.05);
  }

  private cancelButtonBackground(): string {
    return mixHex(this.palette().cardSurface, this.primaryInk, this.dark ? 0.12 : 0.06);
  }

  private neighborChipForeground(): string {
    return this.dark ? '#CBEBD8' : '#24583F';
  }

  private boundSource(): NeighborGiftSource | null {
    return this.selectedRef === null ? null : this.selectedRef.source;
  }

  private boundBackground(): string {
    return giftSourceTagBackground(this.boundSource(), this.palette(), this.dark);
  }

  private boundForeground(): string {
    return giftSourceTagForeground(this.boundSource(), this.mutedInk, this.dark);
  }

  private clearGiftName(): void {
    if (this.saving) {
      return;
    }
    this.giftName = '';
    this.error = '';
    this.selectedRef = null;
    this.selectedName = '';
    this.refreshResults();
    try {
      this.getUIContext().getFocusController().requestFocus('neighbor-gift-input');
    } catch (_) {
    }
  }

  private clearBinding(): void {
    if (this.saving) {
      return;
    }
    this.selectedRef = null;
    this.selectedName = '';
    this.refreshResults();
  }

  private isTodayDate(): boolean {
    return this.sentOn === todayGiftDateKey();
  }

  private isYesterdayDate(): boolean {
    return this.sentOn === shiftGiftDateKey(todayGiftDateKey(), -1);
  }

  private chooseToday(): void {
    if (this.saving) {
      return;
    }
    this.sentOn = todayGiftDateKey();
    this.error = '';
  }

  private chooseYesterday(): void {
    if (this.saving) {
      return;
    }
    this.sentOn = shiftGiftDateKey(todayGiftDateKey(), -1);
    this.error = '';
  }

  private onSearchStateChanged(): void {
    this.refreshResults();
  }

  private refreshResults(): void {
    const query: string = normalizeGiftSearch(this.giftName);
    if (query.length === 0 || this.searchLoading || this.searchFailed) {
      this.resultSource.setAll([]);
      this.matchCount = 0;
      this.searched = false;
      return;
    }
    const found: GiftSearchCandidate[] = this.searchCandidates(this.giftName);
    this.resultSource.setAll(found);
    this.matchCount = found.length;
    this.searched = true;
  }

  private onGiftNameChange(value: string): void {
    if (this.saving) {
      return;
    }
    this.giftName = value;
    this.error = '';
    if (this.selectedRef !== null && value !== this.selectedName) {
      this.selectedRef = null;
      this.selectedName = '';
    }
    this.refreshResults();
  }

  private chooseCandidate(candidate: GiftSearchCandidate): void {
    if (this.saving) {
      return;
    }
    this.giftName = candidate.name;
    this.selectedRef = { source: candidate.source, id: candidate.id };
    this.selectedName = candidate.name;
    this.error = '';
    this.refreshResults();
    this.getUIContext().getFocusController().clearFocus();
  }

  private chooseQuick(name: string): void {
    if (this.saving) {
      return;
    }
    this.giftName = name;
    this.error = '';
    this.selectedRef = null;
    this.selectedName = '';
    if (!this.searchLoading && !this.searchFailed) {
      const exact: GiftSearchCandidate[] = this.exactCandidates(name);
      if (exact.length === 1) {
        const only: GiftSearchCandidate = exact[0];
        this.selectedRef = { source: only.source, id: only.id };
        this.selectedName = only.name;
      }
    }
    this.refreshResults();
  }

  private openDatePicker(): void {
    if (this.saving) {
      return;
    }
    const todayKey: string = todayGiftDateKey();
    const end: Date | null = giftDateForPicker(todayKey);
    if (end === null) {
      return;
    }
    const start: Date = giftDateForPicker('1900-01-31') ?? new Date(1900, 0, 31);
    const requested: Date = giftDateForPicker(this.sentOn) ?? end;
    const selected: Date = requested.getTime() < start.getTime() ? start :
      (requested.getTime() > end.getTime() ? end : requested);
    this.getUIContext().showDatePickerDialog({
      start: start,
      end: end,
      selected: selected,
      onDateAccept: (value: Date): void => {
        if (this.saving || !this.alive) {
          return;
        }
        const next: string = localGiftDateKey(value);
        if (isValidGiftDateKey(next) && next <= todayGiftDateKey()) {
          this.sentOn = next;
          this.error = '';
        }
      }
    });
  }

  private async submit(): Promise<void> {
    if (this.saving) {
      return;
    }
    const problem: string = neighborGiftDraftError(this.sentOn, this.giftName);
    if (problem.length > 0) {
      this.error = problem;
      return;
    }
    this.saving = true;
    this.error = '';
    const ref: NeighborGiftCatalogRef | null = cloneGiftCatalogRef(this.selectedRef);
    try {
      await this.onSubmit(this.sentOn, this.giftName, ref);
      if (this.alive) {
        this.saving = false;
      }
    } catch (error) {
      if (!this.alive) {
        return;
      }
      this.saving = false;
      this.error = '保存失败（' + neighborGiftErrorText(error as Error) + '）';
    }
  }

  @Builder
  private fieldTitle(label: string) {
    Text(label).fontSize(13).fontWeight(FontWeight.Bold).fontColor(this.mutedInk)
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      WithTheme({ theme: NO_PRESS_TINT_THEME }) {
        MaterialSheetPanel({
          panelRadius: SHEET_RADIUS,
          panelMaterialThickness: SheetMaterialThickness.THICK
        }) {
          Column() {
            Row({ space: HwSpace.sm }) {
              Text(this.initialRecord === null ? '记礼物' : '编辑记录')
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.primaryInk)
                .maxLines(1)
              Text(this.initialNeighbor.name)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.neighborChipForeground())
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .borderRadius(HwRadius.pill)
                .backgroundColor(this.palette().meadowContainer)
                .maxLines(1)
              Blank()
              GiftIconButton({
                symbol: $r('sys.symbol.xmark'),
                buttonSize: 32,
                iconSize: 15,
                iconBackground: this.neutralIconBackground(),
                tint: this.primaryInk,
                accessibilityLabel: '关闭',
                buttonEnabled: !this.saving,
                onAction: (): void => {
                  if (!this.saving) {
                    this.onCancel();
                  }
                }
              })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Row({ space: HwSpace.sm }) {
              Button({ type: ButtonType.Normal, stateEffect: false }) {
                Row({ space: 6 }) {
                  SymbolGlyph($r('sys.symbol.calendar'))
                    .fontSize(16)
                    .fontColor([this.palette().onPrimaryContainer])
                    .hitTestBehavior(HitTestMode.None)
                    .accessibilityLevel('no')
                  Text(this.dateLabel())
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette().onPrimaryContainer)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                  SymbolGlyph($r('sys.symbol.chevron_down'))
                    .fontSize(14)
                    .fontColor([this.palette().onPrimaryContainer])
                    .hitTestBehavior(HitTestMode.None)
                    .accessibilityLevel('no')
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
              }
              .layoutWeight(1)
              .height(36)
              .padding({ left: 10, right: 10 })
              .borderRadius(14)
              .backgroundColor(this.palette().primaryContainer)
              .hoverEffect(HoverEffect.None)
              .scale({ x: this.datePressed ? 0.97 : 1, y: this.datePressed ? 0.97 : 1 })
              .onTouch((event: TouchEvent): void => {
                if (event.type !== TouchType.Move) {
                  this.animateDatePress(event.type === TouchType.Down);
                }
              })
              .onClick((): void => {
                Haptic.light();
                this.openDatePicker();
              })
              .accessibilityText('日期，' + this.dateLabel())

              SelectChip({
                label: '今天',
                selected: this.isTodayDate(),
                materialEnabled: false,
                chipHeight: 36,
                fontSize: 14,
                minWidth: 0,
                onSelect: (): void => {
                  Haptic.light();
                  this.chooseToday();
                }
              })
              SelectChip({
                label: '昨天',
                selected: this.isYesterdayDate(),
                materialEnabled: false,
                chipHeight: 36,
                fontSize: 14,
                minWidth: 0,
                onSelect: (): void => {
                  Haptic.light();
                  this.chooseYesterday();
                }
              })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .enabled(!this.saving)
            .margin({ top: 12 })

            Column({ space: 6 }) {
              Row({ space: HwSpace.sm }) {
                SymbolGlyph($r('sys.symbol.magnifyingglass'))
                  .fontSize(17)
                  .fontColor([this.mutedInk])
                  .hitTestBehavior(HitTestMode.None)
                  .accessibilityLevel('no')
                TextInput({ text: this.giftName, placeholder: '输入礼物名称或搜索图鉴' })
                  .id('neighbor-gift-input')
                  .layoutWeight(1)
                  .height(44)
                  .backgroundColor(Color.Transparent)
                  .padding(0)
                  .fontSize(15)
                  .placeholderFont({ size: 15 })
                  .fontColor(this.primaryInk)
                  .placeholderColor(this.mutedInk)
                  .caretColor(this.accent())
                  .selectedBackgroundColor(withAlpha(this.accent(), 0.24))
                  .maxLines(1)
                  .enabled(!this.saving)
                  .enterKeyType(EnterKeyType.Search)
                  .onFocus((): void => {
                    this.inputFocused = true;
                  })
                  .onBlur((): void => {
                    this.inputFocused = false;
                  })
                  .onChange((value: string): void => this.onGiftNameChange(value))
                  .onSubmit((): void => this.getUIContext().getFocusController().clearFocus())
                if (this.giftName.length > 0) {
                  GiftIconButton({
                    symbol: $r('sys.symbol.xmark'),
                    buttonSize: 30,
                    iconSize: 13,
                    tint: this.mutedInk,
                    accessibilityLabel: '清空礼物名称',
                    buttonEnabled: !this.saving,
                    onAction: (): void => this.clearGiftName()
                  })
                }
              }
              .width('100%')
              .height(46)
              .padding({ left: 12, right: this.giftName.length > 0 ? 7 : 12 })
              .borderRadius(16)
              .backgroundColor(this.palette().cardSurface)
              .border({
                width: this.inputFocused ? 1.5 : 1,
                color: this.inputFocused ? this.accent() : this.palette().outlineSoft
              })

              if (this.selectedRef !== null) {
                Row({ space: 4 }) {
                  SymbolGlyph($r('sys.symbol.checkmark'))
                    .fontSize(12)
                    .fontColor([this.boundForeground()])
                  Text('已选 · ' + giftSourceLabel(this.boundSource()))
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.boundForeground())
                    .maxLines(1)
                  GiftIconButton({
                    symbol: $r('sys.symbol.xmark'),
                    buttonSize: 22,
                    iconSize: 10,
                    tint: this.boundForeground(),
                    accessibilityLabel: '清除绑定',
                    buttonEnabled: !this.saving,
                    onAction: (): void => this.clearBinding()
                  })
                }
                .padding({ left: 8, right: 2, top: 2, bottom: 2 })
                .borderRadius(8)
                .backgroundColor(this.boundBackground())
                .alignItems(VerticalAlign.Center)
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .focusable(true)
            .focusOnTouch(false)
            .margin({ top: 12 })

            if (this.initialNeighbor.gifts.length > 0) {
              Column({ space: 6 }) {
                this.fieldTitle('喜爱礼物')
                Scroll() {
                  Row({ space: HwSpace.sm }) {
                    ForEach(this.initialNeighbor.gifts, (name: string) => {
                      SelectChip({
                        label: name,
                        selected: this.giftName === name && this.selectedRef !== null,
                        materialEnabled: false,
                        chipHeight: 34,
                        fontSize: 13,
                        minWidth: 0,
                        unselectedBackgroundColor: this.palette().meadowContainer,
                        chipBorderColor: this.palette().outlineSoft,
                        chipBorderWidth: 1,
                        onSelect: (): void => {
                          Haptic.light();
                          this.chooseQuick(name);
                        }
                      })
                    }, (name: string): string => name + ':' + this.giftName + ':' +
                      (this.selectedRef === null ? '' : this.selectedRef.source + ':' + this.selectedRef.id))
                  }
                }
                .scrollable(ScrollDirection.Horizontal)
                .align(Alignment.Start)
                .scrollBar(BarState.Off)
                .edgeEffect(EdgeEffect.Spring)
                .width('100%')
                .height(34)
                .enabled(!this.saving)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .margin({ top: 10 })
            }

            Column() {
              if (normalizeGiftSearch(this.giftName).length > 0) {
                Row({ space: HwSpace.sm }) {
                  Text('共 ' + this.matchCount + ' 项')
                    .fontSize(12)
                    .fontColor(this.mutedInk)
                    .layoutWeight(1)
                  if (this.searchLoading) {
                    Text('资料加载中')
                      .fontSize(12)
                      .fontColor(this.mutedInk)
                  } else if (this.searchFailed) {
                    Text('图鉴暂不可用')
                      .fontSize(12)
                      .fontColor(HwColor.danger)
                  } else if (this.searched && this.matchCount === 0) {
                    Text('无匹配条目')
                      .fontSize(12)
                      .fontColor(this.mutedInk)
                  }
                }
                .width('100%')
                .height(22)
                .alignItems(VerticalAlign.Center)

                if (!this.searchLoading && !this.searchFailed && this.searched && this.matchCount > 0) {
                  List({ space: 6 }) {
                    LazyForEach(this.resultSource, (candidate: GiftSearchCandidate) => {
                      ListItem() {
                        GiftCandidateRow({
                          candidate: candidate,
                          selected: this.selectedRef !== null && this.selectedRef.source === candidate.source &&
                            this.selectedRef.id === candidate.id,
                          onPick: (picked: GiftSearchCandidate): void => this.chooseCandidate(picked)
                        })
                      }
                    }, (candidate: GiftSearchCandidate): string => candidate.key)
                  }
                  .width('100%')
                  .layoutWeight(1)
                  .enabled(!this.saving)
                  .scrollBar(BarState.Off)
                  .edgeEffect(EdgeEffect.Spring)
                  .cachedCount(6)
                }
              }
            }
            .width('100%')
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            .margin({ top: 10 })

            if (this.error.length > 0) {
              Text(trResource(this.error, this.appLocale))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(HwColor.danger)
                .width('100%')
                .margin({ top: 8 })
            }

            Row({ space: 12 }) {
              PressableButton({
                label: '取消',
                fullWidth: true,
                emphasized: false,
                disabled: this.saving,
                buttonFilled: true,
                buttonBackgroundColor: this.cancelButtonBackground(),
                buttonTextColor: this.primaryInk,
                buttonFontSize: 15,
                buttonHeight: 44,
                springPress: true,
                onAction: (): void => {
                  if (this.saving) {
                    return;
                  }
                  Haptic.light();
                  this.onCancel();
                }
              })
                .layoutWeight(1)
              PressableButton({
                label: this.saving ? '保存中' : '保存',
                fullWidth: true,
                emphasized: true,
                loading: this.saving,
                disabled: this.saving,
                buttonFilled: true,
                buttonBackgroundColor: this.accent(),
                buttonTextColor: this.palette().onPrimary,
                buttonFontSize: 15,
                strongText: true,
                buttonHeight: 44,
                springPress: true,
                onAction: (): void => {
                  Haptic.light();
                  this.submit();
                }
              })
                .layoutWeight(2)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .margin({ top: 10 })
          }
          .width('100%')
          .height('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({
            left: HwSpace.lg,
            right: HwSpace.lg,
            top: HwSpace.lg,
            bottom: this.navigationBarHeight + HwSpace.md
          })
        }
      }
    }
    .width('100%')
    .height('100%')
  }
}

@Component
struct GiftRecordCard {
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  @StorageProp(PRIMARY_INK_KEY) primaryInk: string = '#1A1A1A';
  @StorageProp('accentColor') accentColor: string = '';
  @StorageProp('isDarkMode') dark: boolean = false;
  @Prop record: NeighborGiftRecord = {
    id: '', neighborId: '', sentOn: '', giftName: '', catalogRef: null, createdAtMs: 0
  };
  @Prop deleting: boolean = false;
  @Prop firstRecord: boolean = true;
  @Prop lastRecord: boolean = true;
  onEdit: (record: NeighborGiftRecord) => void = (_record: NeighborGiftRecord): void => {};
  onDelete: (record: NeighborGiftRecord) => void = (_record: NeighborGiftRecord): void => {};

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private palette(): ExpressiveTokens {
    return new ExpressiveTokens(this.accent(), this.dark);
  }

  private sourceType(): NeighborGiftSource | null {
    return this.record.catalogRef === null ? null : this.record.catalogRef.source;
  }

  private sourceLabel(): string {
    return giftSourceLabel(this.sourceType());
  }

  private recordSurface(): string {
    return this.dark ? mixHex('#2B2B2B', this.accent(), 0.08) : mixHex('#FFFFFF', this.accent(), 0.04);
  }

  private sourceBackground(): string {
    return giftSourceTagBackground(this.sourceType(), this.palette(), this.dark);
  }

  private sourceForeground(): string {
    return giftSourceTagForeground(this.sourceType(), this.mutedInk, this.dark);
  }

  private sourceBorder(): string {
    return giftSourceTagBorder(this.sourceType(), this.mutedInk, this.dark);
  }

  private editForeground(): string {
    return this.dark ? mixHex('#FFFFFF', this.accent(), 0.35) : mixHex('#141B29', this.accent(), 0.62);
  }

  private dangerForeground(): string {
    return this.dark ? '#FFB4A9' : '#B83224';
  }

  build() {
    WithTheme({ theme: NO_PRESS_TINT_THEME }) {
      Row({ space: HwSpace.sm }) {
        Column({ space: 5 }) {
          Text(this.record.giftName)
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.primaryInk)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Row({ space: 8 }) {
            Text(formatGiftDateDisplay(this.record.sentOn))
              .fontSize(12)
              .fontColor(this.mutedInk)
              .maxLines(1)
            Text(this.sourceLabel())
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.sourceForeground())
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(6)
              .backgroundColor(this.sourceBackground())
              .border({
                width: this.sourceType() === null ? 1 : 0,
                color: this.sourceBorder()
              })
              .maxLines(1)
          }
          .alignItems(VerticalAlign.Center)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Row({ space: 6 }) {
          GiftIconButton({
            symbol: $r('sys.symbol.square_and_pencil'),
            buttonSize: 32,
            iconSize: 15,
            iconBackground: withAlpha(this.accent(), this.dark ? 0.18 : 0.10),
            tint: this.editForeground(),
            accessibilityLabel: '编辑',
            buttonEnabled: !this.deleting,
            onAction: (): void => this.onEdit(this.record)
          })
          GiftIconButton({
            symbol: $r('sys.symbol.trash'),
            buttonSize: 32,
            iconSize: 15,
            iconBackground: withAlpha(HwColor.danger, this.dark ? 0.20 : 0.10),
            tint: this.dangerForeground(),
            accessibilityLabel: '删除',
            loading: this.deleting,
            loadingText: '删除中',
            buttonEnabled: !this.deleting,
            onAction: (): void => this.onDelete(this.record)
          })
        }
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .padding({ left: 12, right: 10, top: 10, bottom: 10 })
      .backgroundColor(this.recordSurface())
      .borderRadius({
        topLeft: this.firstRecord ? 16 : 6,
        topRight: this.firstRecord ? 16 : 6,
        bottomLeft: this.lastRecord ? 16 : 6,
        bottomRight: this.lastRecord ? 16 : 6
      })
      .border({ width: 1, color: this.palette().outlineSoft })
      .clip(true)
    }
  }
}

@Component
struct PlanetNeighborCard {
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  @StorageProp(PRIMARY_INK_KEY) primaryInk: string = '#1A1A1A';
  @StorageProp('accentColor') accentColor: string = '';
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  @StorageProp('isDarkMode') dark: boolean = false;
  @StorageProp('giftRevision') @Watch('onGiftRevisionChanged') giftRevision: number = 0;
  person: PlanetNeighbor = PLANET_NEIGHBORS[0];
  @Prop query: string = '';
  @Prop expanded: boolean = false;
  @Prop hasConnectedRecords: boolean = false;
  @Prop historyCount: number = 0;
  @Prop historyReady: boolean = false;
  @Prop historyError: string = '';
  onToggle: () => void = (): void => {};
  onCreate: () => void = (): void => {};
  @State private marked: string[] = [];
  private marksReady: boolean = false;
  private marksRetry: number = -1;
  @State private headerPressed: boolean = false;
  @State private createPressed: boolean = false;
  private alive: boolean = false;

  aboutToAppear(): void {
    this.alive = true;
    this.restore();
  }

  aboutToDisappear(): void {
    this.alive = false;
    clearTimeout(this.marksRetry);
  }

  private onGiftRevisionChanged(): void {
    this.restore();
  }

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private palette(): ExpressiveTokens {
    return new ExpressiveTokens(this.accent(), this.dark);
  }

  private restore(retry: boolean = true): void {
    clearTimeout(this.marksRetry);
    this.marked = PlanetGiftStore.read(this.person);
    this.marksReady = PlanetGiftStore.ready(this.person);
    if (!this.marksReady && retry) {
      this.marksRetry = setTimeout((): void => {
        if (this.alive) { this.restore(false); }
      }, 500);
    }
  }

  private toggleItem(item: string): void {
    if (!this.marksReady) {
      this.restore();
      return;
    }
    PlanetGiftStore.setMarked(this.person, item, !this.marked.includes(item)).then((next: string[]): void => {
      if (this.alive) {
        this.marked = next;
      }
    }).catch((): void => {
      if (!this.alive) {
        return;
      }
      try {
        this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
      } catch (_) {}
    });
  }

  private highlight(item: string): boolean {
    return this.query.trim().length > 0 && item.includes(this.query.trim());
  }

  private animateHeaderPress(down: boolean): void {
    if (this.headerPressed === down) {
      return;
    }
    this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 340, 24) }, (): void => {
      this.headerPressed = down;
    });
  }

  private animateCreatePress(down: boolean): void {
    if (this.createPressed === down) {
      return;
    }
    this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 340, 24) }, (): void => {
      this.createPressed = down;
    });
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

  @Builder
  private historySection() {
    Row({ space: 8 }) {
      Text('送礼记录').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.primaryInk)
      if (this.historyReady) {
        Text('共 ' + this.historyCount + ' 条').fontSize(12).fontColor(this.mutedInk)
      }
      Blank()
      Button({ type: ButtonType.Capsule, stateEffect: false }) {
        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(14)
            .fontColor([onAccentColor(this.accent())])
            .hitTestBehavior(HitTestMode.None)
            .accessibilityLevel('no')
          Text('记礼物')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(onAccentColor(this.accent()))
            .maxLines(1)
        }
        .alignItems(VerticalAlign.Center)
      }
      .height(32)
      .padding({ left: 12, right: 12 })
      .borderRadius(16)
      .backgroundColor(this.accent())
      .hoverEffect(HoverEffect.None)
      .scale({ x: this.createPressed ? 0.94 : 1, y: this.createPressed ? 0.94 : 1 })
      .onTouch((event: TouchEvent): void => {
        if (event.type !== TouchType.Move) {
          this.animateCreatePress(event.type === TouchType.Down);
        }
      })
      .onClick((): void => {
        Haptic.light();
        this.onCreate();
      })
      .accessibilityText('记礼物')
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)

    if (this.historyError.length > 0) {
      Text('读取失败（' + this.historyError + '）')
        .fontSize(13)
        .fontColor(HwColor.danger)
        .width('100%')
    } else if (!this.historyReady) {
      Text('读取中').fontSize(13).fontColor(this.mutedInk).width('100%')
    }

    if (this.historyReady && this.historyCount === 0) {
      Text('暂无送礼记录')
        .fontSize(14)
        .fontColor(this.mutedInk)
        .width('100%')
        .padding({ top: 2, bottom: 2 })
    }
  }

  build() {
    WithTheme({ theme: NO_PRESS_TINT_THEME }) {
      MaterialCard({ cardPadding: 16, cardMaterialEnabled: false, continuesBelow: this.hasConnectedRecords }) {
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
          }
          .width('100%')
          .padding(0)
          .constraintSize({ minHeight: 48 })
          .backgroundColor(Color.Transparent)
          .hoverEffect(HoverEffect.None)
          .scale({ x: this.headerPressed ? 0.985 : 1, y: this.headerPressed ? 0.985 : 1 })
          .onTouch((event: TouchEvent): void => {
            if (event.type !== TouchType.Move) {
              this.animateHeaderPress(event.type === TouchType.Down);
            }
          })
          .accessibilityText(this.person.name + '，已解锁 ' + this.marked.length + '/' +
            this.person.markable().length + (this.expanded ? '，收起' : '，展开'))
          .onClick((): void => { this.onToggle(); })
          if (this.expanded) {
            Divider()
            this.options('喜爱礼物', this.person.gifts)
            this.options('好感词条', this.person.tags)
            Text('⊘ ' + trResource('反感 · 退回', this.appLocale)).fontSize(14).fontWeight(FontWeight.Bold)
              .fontColor(this.dark ? '#FFB8A9' : '#893B2E')
            Text(this.person.rejected.join('、')).fontSize(15)
            Divider()
              .strokeWidth(1)
              .color(this.palette().outlineSoft)
              .margin({ top: 4, bottom: 2 })
            this.historySection()
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }
}

@Component
struct PlanetNeighborsPage {
  initialQuery: string = '';
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  @StorageProp('cardSurface') cardSurface: string = '#FFFFFF';
  @StorageProp('statusBarHeight') statusBarHeight: number = 0;
  @StorageProp('navigationBarHeight') navigationBarHeight: number = 0;
  @StorageProp('floatingTopTabBar') floating: boolean = true;
  @StorageProp(PRIMARY_INK_KEY) primaryInk: string = '#1A1A1A';
  @StorageProp('accentColor') accentColor: string = '';
  @State @Watch('onFilterChanged') private region: string = '全部';
  @State @Watch('onFilterChanged') private query: string = '';
  @State private historyReady: boolean = false;
  @State private historyError: string = '';
  @State private resultCount: number = 0;
  @State private deletingId: string = '';
  @State private undoVisible: boolean = false;
  @State private undoRecord: NeighborGiftRecord | null = null;
  @State private undoMessage: string = '';
  @State private undoing: boolean = false;
  @State private editorOpen: boolean = false;
  @State private editorNeighbor: PlanetNeighbor = PLANET_NEIGHBORS[0];
  @State private editorRecord: NeighborGiftRecord | null = null;
  @State private editorSession: number = 0;
  @State private editorSaving: boolean = false;
  private editorSavingSession: number = 0;
  @State private searchIndex: NeighborGiftSearchIndex | null = null;
  @State private searchLoading: boolean = true;
  @State private searchFailed: boolean = false;
  @State private searchRevision: number = 0;
  private historyByNeighbor: Map<string, NeighborGiftRecord[]> = new Map<string, NeighborGiftRecord[]>();
  private expandedByNeighbor: Map<string, boolean> = new Map<string, boolean>();
  private settledQuery: string = '';
  private rowSource: ListDataSource<NeighborListRow> = new ListDataSource<NeighborListRow>();
  private listScroller: Scroller = new Scroller();
  private alive: boolean = false;

  aboutToAppear(): void {
    this.alive = true;
    this.query = this.initialQuery;
    this.settledQuery = this.query.trim();
    this.rebuildRows();
    this.refreshHistory();
    this.loadSearchIndex();
  }

  aboutToDisappear(): void {
    this.alive = false;
  }

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private results(): PlanetNeighbor[] {
    return PLANET_NEIGHBORS.filter((person: PlanetNeighbor): boolean =>
      (this.region === '全部' || this.region === person.region) && person.matches(this.query));
  }

  private onFilterChanged(): void {
    const trimmed: string = this.query.trim();
    if (trimmed !== this.settledQuery) {
      this.settledQuery = trimmed;
      this.expandedByNeighbor.clear();
    }
    this.rebuildRows();
  }

  private isNeighborExpanded(person: PlanetNeighbor, trimmedQuery: string): boolean {
    const saved: boolean | undefined = this.expandedByNeighbor.get(person.id);
    return saved !== undefined ? saved : trimmedQuery.length > 0;
  }

  private toggleNeighborExpanded(person: PlanetNeighbor): void {
    const next: boolean = !this.isNeighborExpanded(person, this.query.trim());
    this.expandedByNeighbor.set(person.id, next);
    this.rebuildRows();
  }

  private rebuildHistoryGroups(records: NeighborGiftRecord[]): void {
    const grouped: Map<string, NeighborGiftRecord[]> = new Map<string, NeighborGiftRecord[]>();
    for (const record of records) {
      const neighborId: string = record.neighborId;
      let bucket: NeighborGiftRecord[] | undefined = grouped.get(neighborId);
      if (bucket === undefined) {
        bucket = [];
        grouped.set(neighborId, bucket);
      }
      bucket.push(record);
    }
    this.historyByNeighbor = grouped;
  }

  private neighborRow(person: PlanetNeighbor, count: number): NeighborListRow {
    const query = this.query.trim();
    const expanded = this.isNeighborExpanded(person, query);
    const key = 'n:' + neighborGiftKeyPart(person.id) + '|' + neighborGiftKeyPart(query) + '|' +
      (expanded ? '1' : '0') + '|' + (this.historyReady ? '1' : '0') + '|' +
      neighborGiftKeyPart(this.historyError) + '|' + count.toString();
    return {
      key: key, isRecord: false, person: person, record: null, historyCount: count,
      firstRecord: false, lastRecord: false, expanded: expanded,
      hasConnectedRecords: expanded && this.historyReady && count > 0, deleting: false
    };
  }

  private giftRow(person: PlanetNeighbor, records: NeighborGiftRecord[], index: number): NeighborListRow {
    const record = records[index];
    const deleting = this.deletingId === record.id;
    return {
      key: 'r:' + neighborGiftKeyPart(person.id) + '|' +
        neighborGiftRecordRenderKey(record, deleting, index, records.length),
      isRecord: true, person: person, record: record, historyCount: 0,
      firstRecord: index === 0, lastRecord: index === records.length - 1,
      expanded: true, hasConnectedRecords: true, deleting: deleting
    };
  }

  private rebuildRows(): void {
    const matched: PlanetNeighbor[] = this.results();
    this.resultCount = matched.length;
    const rows: NeighborListRow[] = [];
    for (const person of matched) {
      const records: NeighborGiftRecord[] = this.historyByNeighbor.get(person.id) ?? [];
      const header = this.neighborRow(person, records.length);
      rows.push(header);
      if (header.hasConnectedRecords) {
        for (let i = 0; i < records.length; i++) {
          rows.push(this.giftRow(person, records, i));
        }
      }
    }
    this.rowSource.setAll(rows);
  }

  // 按分组跳过展开的记录。异步操作完成时用户可能已切换筛选或折叠分组。
  private headerIndex(neighborId: string): number {
    let index = 0;
    while (index < this.rowSource.totalCount()) {
      const row = this.rowSource.getData(index);
      if (row.person.id === neighborId) { return index; }
      index += 1 + (row.hasConnectedRecords ? row.historyCount : 0);
    }
    return -1;
  }

  private refreshGiftRow(record: NeighborGiftRecord): void {
    const header = this.headerIndex(record.neighborId);
    if (header < 0 || !this.rowSource.getData(header).hasConnectedRecords) { return; }
    const records = this.historyByNeighbor.get(record.neighborId);
    if (records === undefined) { return; }
    const index = records.findIndex((item: NeighborGiftRecord): boolean => item.id === record.id);
    if (index < 0) { return; }
    const row = this.giftRow(this.rowSource.getData(header).person, records, index);
    this.rowSource.replaceAt(header + 1 + index, row, row.key);
  }

  private async refreshHistory(): Promise<void> {
    try {
      const records: NeighborGiftRecord[] = await NeighborGiftHistoryStore.listAll();
      if (!this.alive) {
        return;
      }
      this.rebuildHistoryGroups(records);
      this.historyReady = true;
      this.historyError = '';
      this.rebuildRows();
    } catch (error) {
      if (!this.alive) {
        return;
      }
      this.historyError = neighborGiftErrorText(error as Error);
      this.rebuildRows();
    }
  }

  private async loadSearchIndex(): Promise<void> {
    this.searchLoading = true;
    this.searchFailed = false;
    this.searchRevision += 1;
    try {
      const datasets = await Promise.all([
        PlanetCatalogRepository.load(),
        PlanetRecipeRepository.load()
      ]);
      if (!this.alive) {
        return;
      }
      this.searchIndex = NEIGHBOR_GIFT_SEARCH_CACHE.get(datasets[0], datasets[1]);
      this.searchLoading = false;
      this.searchFailed = false;
    } catch (_) {
      if (!this.alive) {
        return;
      }
      this.searchIndex = null;
      this.searchLoading = false;
      this.searchFailed = true;
    }
    this.searchRevision += 1;
  }

  private searchGift(query: string): GiftSearchCandidate[] {
    return this.searchIndex === null ? [] : this.searchIndex.search(query);
  }

  private exactGifts(name: string): GiftSearchCandidate[] {
    return this.searchIndex === null ? [] : this.searchIndex.exactNameMatches(name);
  }

  private openEditor(person: PlanetNeighbor, record: NeighborGiftRecord | null): void {
    if (this.editorSaving && this.editorOpen) {
      return;
    }
    this.editorNeighbor = person;
    this.editorRecord = record;
    this.editorSession += 1;
    this.editorSaving = false;
    this.editorOpen = true;
  }

  private upsertLocal(record: NeighborGiftRecord): void {
    const records: NeighborGiftRecord[] = this.historyByNeighbor.get(record.neighborId) ?? [];
    const old = records.findIndex((item: NeighborGiftRecord): boolean => item.id === record.id);
    if (old >= 0 && compareNeighborGiftRecords(records[old], record) === 0) {
      records[old] = record;
      const index = this.headerIndex(record.neighborId);
      if (index >= 0 && this.rowSource.getData(index).hasConnectedRecords) {
        const updatedRow = this.giftRow(this.rowSource.getData(index).person, records, old);
        this.rowSource.replaceAt(index + 1 + old, updatedRow, updatedRow.key);
      }
      return;
    }
    if (old >= 0) { records.splice(old, 1); }
    // 历史分组已按日期、创建时间、ID 排序。修改日期、补记和撤销只需要定位一条。
    let low = 0;
    let high = records.length;
    while (low < high) {
      const mid = Math.floor((low + high) / 2);
      if (compareNeighborGiftRecords(records[mid], record) < 0) { low = mid + 1; }
      else { high = mid; }
    }
    records.splice(low, 0, record);
    this.historyByNeighbor.set(record.neighborId, records);

    const header = this.headerIndex(record.neighborId);
    if (header < 0) { return; }
    const person = this.rowSource.getData(header).person;
    const updated = this.neighborRow(person, records.length);
    if (old < 0) { this.rowSource.replaceAt(header, updated, updated.key); }
    if (!updated.hasConnectedRecords) { return; }
    const start = header + 1;
    const row = this.giftRow(person, records, low);
    if (old < 0) {
      this.rowSource.insertAt(start + low, [row]);
    } else {
      if (old !== low) { this.rowSource.move(start + old, start + low); }
      this.rowSource.replaceAt(start + low, row, row.key);
    }
    // 移动或插入改变首尾圆角时，补刷失去或获得边界位置的旧行。
    if (old !== low && records.length > 1) {
      const last = records.length - 1;
      if (old === 0 || low === 0) {
        const index = low === 0 ? 1 : 0;
        const edge = this.giftRow(person, records, index);
        this.rowSource.replaceAt(start + index, edge, edge.key);
      }
      if (old === last || low === last) {
        const index = low === last ? last - 1 : last;
        const edge = this.giftRow(person, records, index);
        this.rowSource.replaceAt(start + index, edge, edge.key);
      }
    }
  }

  private removeLocal(id: string, neighborId: string): void {
    const records = this.historyByNeighbor.get(neighborId);
    if (records === undefined) { return; }
    const index = records.findIndex((record: NeighborGiftRecord): boolean => record.id === id);
    if (index < 0) { return; }
    records.splice(index, 1);
    if (records.length === 0) { this.historyByNeighbor.delete(neighborId); }

    const header = this.headerIndex(neighborId);
    if (header < 0) { return; }
    const previous = this.rowSource.getData(header);
    if (previous.hasConnectedRecords) {
      this.rowSource.removeAt(header + 1 + index, 1);
      // 仅首尾两条的圆角及间距依赖位置，中间行的键和对象均可保留。
      if (records.length > 0 && (index === 0 || index === records.length)) {
        const edge = index === 0 ? 0 : records.length - 1;
        const row = this.giftRow(previous.person, records, edge);
        this.rowSource.replaceAt(header + 1 + edge, row, row.key);
      }
    }
    const updated = this.neighborRow(previous.person, records.length);
    this.rowSource.replaceAt(header, updated, updated.key);
  }

  private async saveEditor(session: number, neighborId: string, recordId: string | null,
    sentOn: string, giftName: string,
    catalogRef: NeighborGiftCatalogRef | null): Promise<void> {
    if (session !== this.editorSession || (this.editorSaving && this.editorSavingSession === session)) {
      return;
    }
    this.editorSaving = true;
    this.editorSavingSession = session;
    try {
      let saved: NeighborGiftRecord;
      if (recordId === null) {
        saved = await NeighborGiftHistoryStore.create(neighborId, sentOn, giftName, catalogRef);
      } else {
        saved = await NeighborGiftHistoryStore.update(recordId, sentOn, giftName, catalogRef);
      }
      if (!this.alive) {
        return;
      }
      this.upsertLocal(saved);
      if (this.editorSession === session) {
        this.editorOpen = false;
      }
      if (!this.historyReady) {
        this.refreshHistory();
      }
    } finally {
      if (this.editorSavingSession === session && this.editorSession === session) {
        this.editorSaving = false;
      }
    }
  }

  private async deleteGift(record: NeighborGiftRecord): Promise<void> {
    if (this.deletingId.length > 0 || this.undoing) {
      return;
    }
    this.deletingId = record.id;
    this.refreshGiftRow(record);
    try {
      const removed: NeighborGiftRecord = await NeighborGiftHistoryStore.delete(record.id);
      if (!this.alive) {
        return;
      }
      this.deletingId = '';
      this.removeLocal(removed.id, removed.neighborId);
      this.undoRecord = removed;
      this.undoMessage = '已删除';
      this.undoVisible = true;
      Haptic.light();
      if (!this.historyReady) {
        this.refreshHistory();
      }
    } catch (error) {
      if (!this.alive) {
        return;
      }
      this.deletingId = '';
      this.refreshGiftRow(record);
      this.showToast('删除失败（' + neighborGiftErrorText(error as Error) + '）');
    }
  }

  private async restoreUndo(): Promise<void> {
    if (this.undoing || this.undoRecord === null || !this.undoVisible) {
      return;
    }
    const snapshot: NeighborGiftRecord = this.undoRecord;
    this.undoing = true;
    try {
      const restored: NeighborGiftRecord = await NeighborGiftHistoryStore.restore(snapshot);
      if (!this.alive) {
        return;
      }
      this.undoing = false;
      if (this.undoRecord !== null && this.undoRecord.id === snapshot.id) {
        this.undoVisible = false;
        this.undoRecord = null;
      }
      this.upsertLocal(restored);
      if (!this.historyReady) {
        this.refreshHistory();
      }
    } catch (error) {
      if (!this.alive) {
        return;
      }
      this.undoing = false;
      this.showToast('撤销失败（' + neighborGiftErrorText(error as Error) + '）');
    }
  }

  private showToast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: trResource(message, this.appLocale) });
    } catch (_) {
    }
  }

  @Builder
  private undoOverlay() {
    Column() {
      Row({ space: HwSpace.sm }) {
        Text(this.undoMessage.length > 0 ? this.undoMessage : '已删除')
          .fontSize(14)
          .fontColor(this.primaryInk)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Button({ type: ButtonType.Capsule, stateEffect: false }) {
          Text(this.undoing ? '撤销中' : '撤销')
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.undoing ? withAlpha(onAccentColor(this.accent()), 0.55) :
              onAccentColor(this.accent()))
        }
        .height(40)
        .padding({ left: 14, right: 14 })
        .backgroundColor(this.accent())
        .hoverEffect(HoverEffect.None)
        .enabled(!this.undoing)
        .accessibilityText('撤销')
        .onClick((): void => {
          this.restoreUndo();
        })
      }
      .padding({ left: HwSpace.lg, right: HwSpace.sm, top: HwSpace.sm, bottom: HwSpace.sm })
      .borderRadius(HwRadius.pill)
      .backgroundColor(this.cardSurface)
      .border({ width: 1, color: withAlpha(this.accent(), 0.20) })
      .shadow(ShadowStyle.OUTER_FLOATING_SM)
      .constraintSize({ maxWidth: 560 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .padding({ left: HwSpace.lg, right: HwSpace.lg, bottom: this.navigationBarHeight + 78 })
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  private editorSheet() {
    Column() {
      ForEach([this.editorSession], (session: number) => {
        NeighborGiftEditorSheet({
          initialNeighbor: this.editorNeighbor,
          initialRecord: this.editorRecord,
          searchRevision: $searchRevision,
          searchLoading: $searchLoading,
          searchFailed: $searchFailed,
          searchCandidates: (value: string): GiftSearchCandidate[] => this.searchGift(value),
          exactCandidates: (value: string): GiftSearchCandidate[] => this.exactGifts(value),
          onSubmit: (sentOn: string, giftName: string,
            catalogRef: NeighborGiftCatalogRef | null): Promise<void> =>
            this.saveEditor(session, this.editorNeighbor.id,
              this.editorRecord === null ? null : this.editorRecord.id,
              sentOn, giftName, catalogRef),
          onCancel: (): void => {
            if (this.editorSaving || session !== this.editorSession) {
              return;
            }
            this.editorOpen = false;
          }
        })
      }, (session: number): string => 'gift-editor-' + session)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private neighborList() {
    List({ scroller: this.listScroller }) {
      ListItem() {
        Column({ space: 12 }) {
          if (!this.floating) {
            FloatingTopTabBar({
              options: planetTabs(NEIGHBOR_REGIONS),
              selectedKey: this.region,
              onSelect: (key: string): void => {
                this.region = key;
                this.query = '';
                this.listScroller.scrollEdge(Edge.Top);
              }
            })
          }
          if (this.query.length > 0) {
            Button(this.query + '  ×', { buttonStyle: ButtonStyleMode.TEXTUAL })
              .accessibilityText('清除搜索' + this.query)
              .onClick((): void => { this.query = ''; })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({
          top: TITLE_BAR_HEIGHT + this.statusBarHeight + (this.floating ? TOP_TAB_AVOID_HEIGHT : 0),
          bottom: (!this.floating || this.query.length > 0) ? 12 : 0
        })
      }
      LazyForEach(this.rowSource, (row: NeighborListRow) => {
        ListItem() {
          if (!row.isRecord) {
            PlanetNeighborCard({
              person: row.person,
              query: this.query,
              expanded: row.expanded,
              hasConnectedRecords: row.hasConnectedRecords,
              historyCount: row.historyCount,
              historyReady: this.historyReady,
              historyError: this.historyError,
              onToggle: (): void => {
                this.toggleNeighborExpanded(row.person);
              },
              onCreate: (): void => {
                this.openEditor(row.person, null);
              }
            })
          } else if (row.record !== null) {
            Column() {
              GiftRecordCard({
                record: row.record,
                deleting: row.deleting,
                firstRecord: row.firstRecord,
                lastRecord: row.lastRecord,
                onEdit: (target: NeighborGiftRecord): void => {
                  this.openEditor(row.person, target);
                },
                onDelete: (target: NeighborGiftRecord): void => {
                  this.deleteGift(target);
                }
              })
            }
            .width('100%')
            .padding({ left: 16, right: 16, bottom: row.lastRecord ? 16 : 4 })
            .backgroundColor(this.cardSurface)
            .borderRadius({ bottomLeft: row.lastRecord ? 20 : 0,
              bottomRight: row.lastRecord ? 20 : 0 })
            .border({ width: { left: 1, right: 1, bottom: row.lastRecord ? 1 : 0, top: 0 },
              color: withAlpha(this.accent(), 0.10) })
          }
        }
        .margin({ bottom: row.hasConnectedRecords && (!row.isRecord || !row.lastRecord) ? 0 : 12 })
      }, (row: NeighborListRow): string => row.key)
      if (this.resultCount === 0) {
        ListItem() {
          PlanetGuideEmpty({
            onClear: (): void => {
              this.query = '';
              this.region = '全部';
            }
          })
        }
      }
      ListItem() {
        Column()
          .width('100%')
          .height(this.navigationBarHeight + HOME_STANDALONE_ACTION_SIZE + (this.resultCount === 0 ? 32 : 20))
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: HwSpace.lg, right: HwSpace.lg })
    .scrollBar(BarState.Off)
    .cachedCount(6)
  }

  @Builder
  private undoSlot() {
    if (this.undoVisible && this.undoRecord !== null) {
      this.undoOverlay()
    }
  }

  build() {
    Stack() {
      PlanetGuideLayout({
        guideTitle: '友邻喜好',
        searchTitle: '搜索友邻',
        hint: '友邻、礼物或词条',
        regions: NEIGHBOR_REGIONS,
        region: $region,
        query: $query,
        customScroller: this.listScroller,
        findResults: (term: string): string[] => PLANET_NEIGHBORS.filter((person: PlanetNeighbor): boolean =>
          person.matches(term)).map((person: PlanetNeighbor): string => person.name),
        onSearchSelect: (term: string): void => {
          this.region = '全部';
          this.query = term;
        },
        guideOverlay: (): void => {
          this.undoSlot()
        },
        content: (): void => {
          this.neighborList()
        }
      })
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.editorOpen, this.editorSheet(), {
      height: SheetSize.LARGE,
      preferType: SheetType.BOTTOM,
      dragBar: false,
      showClose: false,
      backgroundColor: Color.Transparent,
      shadow: { radius: 0 },
      systemMaterial: emptyMaterial() ?? undefined,
      keyboardAvoidMode: SheetKeyboardAvoidMode.RESIZE_ONLY,
      onWillDismiss: (dismissSheetAction: DismissSheetAction): void => {
        if (!this.editorSaving) {
          dismissSheetAction.dismiss();
        }
      }
    })
  }
}
