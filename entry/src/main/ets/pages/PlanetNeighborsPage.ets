/**
 * 友邻页：展示友邻喜好与送礼记录，并提供记礼物、编辑、删除和撤销入口。
 * 送礼记录独立存储，写操作成功后再更新界面；日期按本地日历日处理，搜索使用随应用发布的本地资料。
 */
import { curves } from '@kit.ArkUI';
import { ListDataSource } from '../components/ListDataSource';
import { MaterialCard, MaterialSheetPanel } from '../components/MaterialCard';
import { PlanetGuideEmpty, PlanetGuideLayout } from '../components/PlanetGuideLayout';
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
  sortNeighborGiftRecords,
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
  mixHex,
  PRIMARY_INK_KEY,
  onAccentColor,
  withAlpha
} from '../utils/DesignTokens';
import { Haptic } from '../utils/Haptic';
import { emptyMaterial, NO_PRESS_TINT_THEME, SheetMaterialThickness } from '../utils/SystemMaterial';

const SHEET_RADIUS: number = 32;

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
    if (this.datePressed === down) {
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
    this.sentOn = todayGiftDateKey();
    this.error = '';
  }

  private chooseYesterday(): void {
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
    this.giftName = value;
    this.error = '';
    if (this.selectedRef !== null && value !== this.selectedName) {
      this.selectedRef = null;
      this.selectedName = '';
    }
    this.refreshResults();
  }

  private chooseCandidate(candidate: GiftSearchCandidate): void {
    this.giftName = candidate.name;
    this.selectedRef = { source: candidate.source, id: candidate.id };
    this.selectedName = candidate.name;
    this.error = '';
    this.refreshResults();
    this.getUIContext().getFocusController().clearFocus();
  }

  private chooseQuick(name: string): void {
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
                onAction: (): void => this.onCancel()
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
  @Prop recordIndex: number = 0;
  @Prop recordCount: number = 1;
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
        topLeft: this.recordIndex === 0 ? 16 : 6,
        topRight: this.recordIndex === 0 ? 16 : 6,
        bottomLeft: this.recordIndex === this.recordCount - 1 ? 16 : 6,
        bottomRight: this.recordIndex === this.recordCount - 1 ? 16 : 6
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
  person: PlanetNeighbor = PLANET_NEIGHBORS[0];
  @Prop query: string = '';
  @Link historyRecords: NeighborGiftRecord[];
  @Link historyReady: boolean;
  @Link historyError: string;
  @Link deletingId: string;
  onCreate: () => void = (): void => {};
  onEdit: (record: NeighborGiftRecord) => void = (_record: NeighborGiftRecord): void => {};
  onDelete: (record: NeighborGiftRecord) => void = (_record: NeighborGiftRecord): void => {};
  @State private marked: string[] = [];
  @State private expanded: boolean = false;
  @State private headerPressed: boolean = false;
  @State private createPressed: boolean = false;

  aboutToAppear(): void {
    this.restore();
    this.expanded = this.query.trim().length > 0;
  }

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private palette(): ExpressiveTokens {
    return new ExpressiveTokens(this.accent(), this.dark);
  }

  private restore(): void {
    this.marked = PlanetGiftStore.read(this.person);
  }

  private recordsForPerson(): NeighborGiftRecord[] {
    return this.historyRecords.filter((record: NeighborGiftRecord): boolean =>
      record.neighborId === this.person.id);
  }

  private toggleItem(item: string): void {
    this.marked = PlanetGiftStore.setMarked(this.person, item, !this.marked.includes(item));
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
        Text('共 ' + this.recordsForPerson().length + ' 条').fontSize(12).fontColor(this.mutedInk)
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

    if (this.historyReady) {
      if (this.recordsForPerson().length === 0) {
        Text('暂无送礼记录')
          .fontSize(14)
          .fontColor(this.mutedInk)
          .width('100%')
          .padding({ top: 2, bottom: 2 })
      }
      if (this.recordsForPerson().length > 0) {
        Column({ space: 4 }) {
          ForEach(this.recordsForPerson(), (record: NeighborGiftRecord, index: number) => {
            GiftRecordCard({
              record: record,
              deleting: this.deletingId === record.id,
              recordIndex: index,
              recordCount: this.recordsForPerson().length,
              onEdit: (target: NeighborGiftRecord): void => this.onEdit(target),
              onDelete: (target: NeighborGiftRecord): void => this.onDelete(target)
            })
          }, (record: NeighborGiftRecord, index: number): string =>
            neighborGiftRecordRenderKey(record, this.deletingId === record.id, index,
              this.recordsForPerson().length))
        }
        .width('100%')
      }
    }
  }

  build() {
    WithTheme({ theme: NO_PRESS_TINT_THEME }) {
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
          .onClick((): void => { this.expanded = !this.expanded; })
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
  @StorageProp('navigationBarHeight') navigationBarHeight: number = 0;
  @StorageProp(PRIMARY_INK_KEY) primaryInk: string = '#1A1A1A';
  @StorageProp('accentColor') accentColor: string = '';
  @State private region: string = '全部';
  @State private query: string = '';
  @State private historyRecords: NeighborGiftRecord[] = [];
  @State private historyReady: boolean = false;
  @State private historyError: string = '';
  @State private deletingId: string = '';
  @State private undoVisible: boolean = false;
  @State private undoRecord: NeighborGiftRecord | null = null;
  @State private undoMessage: string = '';
  @State private undoing: boolean = false;
  @State private editorOpen: boolean = false;
  @State private editorNeighbor: PlanetNeighbor = PLANET_NEIGHBORS[0];
  @State private editorRecord: NeighborGiftRecord | null = null;
  @State private editorSession: number = 0;
  @State private searchIndex: NeighborGiftSearchIndex | null = null;
  @State private searchLoading: boolean = true;
  @State private searchFailed: boolean = false;
  @State private searchRevision: number = 0;
  private alive: boolean = false;

  aboutToAppear(): void {
    this.alive = true;
    this.query = this.initialQuery;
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

  private async refreshHistory(): Promise<void> {
    try {
      const records: NeighborGiftRecord[] = await NeighborGiftHistoryStore.listAll();
      if (!this.alive) {
        return;
      }
      this.historyRecords = records;
      this.historyReady = true;
      this.historyError = '';
    } catch (error) {
      if (!this.alive) {
        return;
      }
      this.historyError = neighborGiftErrorText(error as Error);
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
    this.editorNeighbor = person;
    this.editorRecord = record;
    this.editorSession += 1;
    this.editorOpen = true;
  }

  private upsertLocal(record: NeighborGiftRecord): void {
    const rows: NeighborGiftRecord[] = [];
    let replaced: boolean = false;
    for (const item of this.historyRecords) {
      if (item.id === record.id) {
        rows.push(record);
        replaced = true;
      } else {
        rows.push(item);
      }
    }
    if (!replaced) {
      rows.push(record);
    }
    this.historyRecords = sortNeighborGiftRecords(rows);
  }

  private removeLocal(id: string): void {
    this.historyRecords = this.historyRecords.filter((record: NeighborGiftRecord): boolean =>
      record.id !== id);
  }

  private async saveEditor(sentOn: string, giftName: string,
    catalogRef: NeighborGiftCatalogRef | null): Promise<void> {
    let saved: NeighborGiftRecord;
    if (this.editorRecord === null) {
      saved = await NeighborGiftHistoryStore.create(this.editorNeighbor.id, sentOn, giftName, catalogRef);
    } else {
      saved = await NeighborGiftHistoryStore.update(this.editorRecord.id, sentOn, giftName, catalogRef);
    }
    if (!this.alive) {
      return;
    }
    this.editorOpen = false;
    this.upsertLocal(saved);
    this.refreshHistory();
  }

  private async deleteGift(record: NeighborGiftRecord): Promise<void> {
    if (this.deletingId.length > 0 || this.undoing) {
      return;
    }
    this.deletingId = record.id;
    try {
      const removed: NeighborGiftRecord = await NeighborGiftHistoryStore.delete(record.id);
      if (!this.alive) {
        return;
      }
      this.deletingId = '';
      this.removeLocal(removed.id);
      this.undoRecord = removed;
      this.undoMessage = '已删除';
      this.undoVisible = true;
      Haptic.light();
      this.refreshHistory();
    } catch (error) {
      if (!this.alive) {
        return;
      }
      this.deletingId = '';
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
      this.refreshHistory();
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
            this.saveEditor(sentOn, giftName, catalogRef),
          onCancel: (): void => {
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
    ForEach(this.results(), (person: PlanetNeighbor) => {
      PlanetNeighborCard({
        person: person,
        query: this.query,
        historyRecords: $historyRecords,
        historyReady: $historyReady,
        historyError: $historyError,
        deletingId: $deletingId,
        onCreate: (): void => {
          this.openEditor(person, null);
        },
        onEdit: (record: NeighborGiftRecord): void => {
          this.openEditor(person, record);
        },
        onDelete: (record: NeighborGiftRecord): void => {
          this.deleteGift(record);
        }
      })
    }, (person: PlanetNeighbor): string => person.id + ':' + this.query.trim())
    if (this.results().length === 0) {
      PlanetGuideEmpty({
        onClear: (): void => {
          this.query = '';
          this.region = '全部';
        }
      })
    }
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
        regions: ['全部', '初始', '禾夏', '塔法', '沐雪季'],
        region: $region,
        query: $query,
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
      onDisappear: (): void => {
        this.editorOpen = false;
      }
    })
  }
}
