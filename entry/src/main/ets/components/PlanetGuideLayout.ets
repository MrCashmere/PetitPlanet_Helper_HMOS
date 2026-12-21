import { curves } from '@kit.ArkUI';
import { ToolScaffold, TOOL_CONTENT_MAX_WIDTH } from './ToolScaffold';
import { FloatingTopTabBar } from './FloatingTopTabBar';
import { FloatingTopTabOption, TOP_TAB_AVOID_HEIGHT } from './FloatingTopTabMotion';
import { HOME_FLOATING_SIDE_MARGIN, HOME_STANDALONE_ACTION_SIZE } from './HomeShellStyle';
import { StandaloneBlueActionButton } from './StandaloneFloatingTabBar';
import { GUIDE_SEARCH_BOTTOM_INSET, GuideSearchLayout } from '../components/GuideSearchLayout';
import { trResource } from '../components/UiLanguage';
import { HwColor, HwSpace, TITLE_BAR_HEIGHT } from '../utils/DesignTokens';
import { SmartGripController } from '../utils/SmartGripController';

export function planetTabs(labels: string[]): FloatingTopTabOption[] {
  return labels.map((label: string): FloatingTopTabOption => new FloatingTopTabOption(label, label));
}

@Component
export struct PlanetGuideLayout {
  @StorageProp('primaryInk') bodyInk: string = '#1A1A1A';
  @StorageProp('statusBarHeight') statusBarHeight: number = 0;
  @StorageProp('navigationBarHeight') navigationBarHeight: number = 0;
  @StorageProp('floatingTopTabBar') floating: boolean = true;
  @StorageProp('appForeground') @Watch('syncGrip') foreground: boolean = false;
  @Prop guideTitle: string = '';
  @Prop searchTitle: string = '';
  @Prop hint: string = '';
  @Prop regions: string[] = [];
  @Link query: string;
  @Link region: string;
  findResults: (query: string) => string[] = (_query: string): string[] => [];
  onSearchSelect: (term: string) => void = (_term: string): void => {};
  customScroller: Scroller | null = null;
  @BuilderParam content: () => void;
  @BuilderParam guideOverlay: () => void = this.emptyOverlay;
  @State private searching: boolean = false;
  @State private draft: string = '';
  @State private buttonRight: boolean = true;
  private visible: boolean = false;
  private scroller: Scroller = new Scroller();
  private searchScroller: Scroller = new Scroller();
  private grip: SmartGripController = new SmartGripController();

  @Builder
  private emptyOverlay() {
  }

  private syncGrip(): void {
    if (this.visible && this.foreground && !this.searching) {
      this.grip.start((right: boolean): void => {
        if (this.buttonRight !== right) {
          this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 170, 17) }, (): void => {
            this.buttonRight = right;
          });
        }
      });
    } else {
      this.grip.stop();
    }
  }

  aboutToDisappear(): void {
    this.visible = false;
    this.grip.stop();
  }

  private closeSearch(): void {
    this.getUIContext().getFocusController().clearFocus();
    this.searching = false;
  }

  private activeScroller(): Scroller {
    return this.customScroller ?? this.scroller;
  }

  private choose(term: string): void {
    this.onSearchSelect(term.trim());
    this.activeScroller().scrollEdge(Edge.Top);
    this.closeSearch();
  }

  private chooseRegion(key: string): void {
    this.region = key;
    this.query = '';
    this.activeScroller().scrollEdge(Edge.Top);
  }

  @Builder
  private searchResults() {
    List({ scroller: this.searchScroller }) {
      ForEach(this.findResults(this.draft), (label: string) => {
        ListItem() {
          Text(label).fontSize(16).fontColor(this.bodyInk)
            .width('100%').constraintSize({ minHeight: 48 }).padding({ left: 16, right: 16 })
            .onClick((): void => this.choose(label))
        }
      }, (label: string): string => label)
      if (this.findResults(this.draft).length === 0) {
        ListItem() { PlanetGuideEmpty({ onClear: (): void => { this.draft = ''; } }) }
      }
    }.width('100%').height('100%').scrollBar(BarState.Off).padding({ bottom: GUIDE_SEARCH_BOTTOM_INSET })
  }

  @Builder
  private searchSheet() {
    GuideSearchLayout({ title: this.searchTitle, placeholder: this.hint, keyword: this.draft,
      clearable: true, leadingLabel: '清除筛选', leadingSymbol: $r('sys.symbol.arrow_counterclockwise'),
      leadingActive: this.draft.length > 0 || this.region !== '全部' || this.query.length > 0,
      onLeadingAction: (): void => { this.draft = ''; this.onSearchSelect(''); },
      onKeywordChange: (value: string): void => {
        this.draft = value;
        this.searchScroller.scrollToIndex(0);
      },
      onSubmit: (value: string): void => this.choose(value),
      onClose: (): void => this.closeSearch(), body: (): void => { this.searchResults() } })
  }

  build() {
    ToolScaffold({ title: this.guideTitle, customScroller: this.activeScroller(),
      floatingTabOptions: planetTabs(this.regions), floatingTabSelectedKey: this.region,
      onFloatingTabSelect: (key: string): void => this.chooseRegion(key),
      onShownAction: (): void => { this.visible = true; this.syncGrip(); },
      onHiddenAction: (): void => { this.visible = false; this.syncGrip(); } }) {
      Stack({ alignContent: Alignment.Bottom }) {
        if (this.customScroller !== null) {
          this.content()
        } else {
          Scroll(this.scroller) {
            Column({ space: 12 }) {
              if (!this.floating) {
                FloatingTopTabBar({ options: planetTabs(this.regions), selectedKey: this.region,
                  onSelect: (key: string): void => this.chooseRegion(key) })
              }
              if (this.query.length > 0) {
                Button(this.query + '  ×', { buttonStyle: ButtonStyleMode.TEXTUAL })
                  .accessibilityText('清除搜索' + this.query)
                  .onClick((): void => { this.query = ''; })
              }
              this.content()
            }.width('100%').alignItems(HorizontalAlign.Start)
            .padding({ left: HwSpace.lg, right: HwSpace.lg,
              top: TITLE_BAR_HEIGHT + this.statusBarHeight + (this.floating ? TOP_TAB_AVOID_HEIGHT : 0),
              bottom: this.navigationBarHeight + HOME_STANDALONE_ACTION_SIZE + 32 })
          }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
        }
        if (!this.searching) {
          Flex({ direction: this.buttonRight ? FlexDirection.RowReverse : FlexDirection.Row }) {
            StandaloneBlueActionButton({ symbol: $r('sys.symbol.magnifyingglass'), accessibilityLabel: this.searchTitle,
              onAction: (): void => { this.draft = this.query; this.searching = true; this.syncGrip(); } })
          }.width('100%').hitTestBehavior(HitTestMode.None)
          .padding({ left: HOME_FLOATING_SIDE_MARGIN, right: HOME_FLOATING_SIDE_MARGIN, bottom: this.navigationBarHeight + 16 })
        }
        this.guideOverlay()
      }.width('100%').height('100%').constraintSize({ maxWidth: TOOL_CONTENT_MAX_WIDTH })
      .bindSheet($$this.searching, this.searchSheet(), {
        height: SheetSize.LARGE, dragBar: false, showClose: false, keyboardAvoidMode: SheetKeyboardAvoidMode.RESIZE_ONLY,
        onDisappear: (): void => { this.searching = false; this.syncGrip(); }
      })
    }
  }
}

@Component
export struct PlanetGuideEmpty {
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  onClear: () => void = (): void => {};

  build() {
    Column({ space: 12 }) {
      Text(trResource('没有匹配结果', this.appLocale)).fontSize(16)
      Button(trResource('清空条件', this.appLocale)).height(48).onClick(this.onClear)
    }.width('100%').padding(32)
  }
}
