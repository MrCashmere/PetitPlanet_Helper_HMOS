import { trResource } from '../components/UiLanguage';

import { HdsNavDestination, HdsNavDestinationTitleMode, HdsNavigationMenuContentOptions, HdsNavigationTitleBarOptions, ScrollEffectType,
  TitleBarContentOptions, hdsMaterial } from '@kit.UIDesignKit';
import { FloatingTopTabOverlay } from './FloatingTopTabBar';
import { FloatingTopTabOption, TOP_TAB_AVOID_HEIGHT } from './FloatingTopTabMotion';
import { AccentColorSentinel, MaterialCard } from './MaterialCard';
import { HwColor, HwRadius, HwSpace, resolvePageBackground, TITLE_BAR_HEIGHT, withAlpha } from '../utils/DesignTokens';
import { pageFadeInMs, pageFadeOutMs } from '../utils/PageFade';

export const TOOL_CONTENT_MAX_WIDTH: number = 720;

@Component
export struct ToolScaffold {
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';

  @Consume('pageInfos') pageInfos: NavPathStack;

  @StorageProp('pageFadeTransition') fadeOn: boolean = false;

  @State private fadeAlpha: number = 1;
  @StorageProp('isDarkMode') isDarkMode: boolean = false;
  @StorageProp('pageBackground') pageBackground: string = '';
  @StorageProp('accentColor') accentColor: string = '';
  @StorageProp('statusBarHeight') statusBarHeight: number = 0;
  @StorageProp('floatingTopTabBar') floatingTopTabBarEnabled: boolean = true;

  @Prop title: string = '';

  @BuilderParam content: () => void;
  titleContent: (() => void) | undefined = undefined;

  customScroller: Scroller | null = null;

  @Prop customScrollFullWidth: boolean = false;

  @Prop immersiveOverlayVisible: boolean = false;

  onBackAction: (() => void) | null = null;
  onShownAction: (() => void) | null = null;
  onHiddenAction: (() => void) | null = null;
  @Prop showRefresh: boolean = false;
  @Prop refreshEnabled: boolean = true;
  @Prop titleMenu: HdsNavigationMenuContentOptions | undefined = undefined;
  onRefresh: () => void = (): void => {};

  @Prop floatingTabOptions: FloatingTopTabOption[] = [];
  @Prop floatingTabSelectedKey: string = '';
  @Prop floatingTabLongPressEnabled: boolean = false;
  onFloatingTabSelect: (key: string) => void = (_key: string): void => {};
  onFloatingTabLongPress: (key: string) => void = (_key: string): void => {};

  private scroller: Scroller = new Scroller();

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private hasFloatingTabs(): boolean {
    return this.floatingTopTabBarEnabled && this.floatingTabOptions.length > 0;
  }

  private titleBarOptions(): HdsNavigationTitleBarOptions {
    const content: TitleBarContentOptions = this.titleContent === undefined
      ? { title: { mainTitle: trResource(this.title, this.appLocale) } }
      : { stackBuilder: this.titleContent };
    if (this.showRefresh) {
      content.menu = { maxCount: 1, value: [{ content: {
        label: trResource('刷新', this.appLocale),
        icon: $r('sys.symbol.arrow_counterclockwise'),
        isEnabled: this.refreshEnabled,
        action: this.onRefresh
      } }] };
    } else if (this.titleMenu !== undefined) {
      content.menu = this.titleMenu;
    }
    return {
      avoidLayoutSafeArea: true,
      style: {
        scrollEffectOpts: {
          enableScrollEffect: true,
          scrollEffectType: ScrollEffectType.GRADIENT_BLUR
        },
        systemMaterialEffect: {
          materialType: hdsMaterial.MaterialType.ADAPTIVE,
          materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
        }
      },
      content: content
    };
  }

  aboutToAppear(): void {

    if (this.fadeOn) {
      this.fadeAlpha = 0;
    }
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        AccentColorSentinel()
        Column().width('100%').height('100%').backgroundColor(this.pageBackground)

        Column() {
          if (this.customScroller !== null) {
            Column() {
              this.content()
            }
            .width('100%')
            .height('100%')
            .constraintSize({ maxWidth: this.customScrollFullWidth ? '100%' : TOOL_CONTENT_MAX_WIDTH })
          } else {
            Scroll(this.scroller) {

              Column({ space: HwSpace.md }) {
                this.content()
              }
              .width('100%')
              .constraintSize({ maxWidth: TOOL_CONTENT_MAX_WIDTH })

              .padding({
                left: HwSpace.lg,
                right: HwSpace.lg,
                top: TITLE_BAR_HEIGHT + this.statusBarHeight + (this.hasFloatingTabs() ? TOP_TAB_AVOID_HEIGHT : 0),
                bottom: HwSpace.xl
              })
            }
            .scrollBar(BarState.Off)
            .layoutWeight(1)
            .width('100%')
            .align(Alignment.Top)
          }
        }
        .width('100%')
        .height('100%')

        if (this.hasFloatingTabs() && !this.immersiveOverlayVisible) {
          FloatingTopTabOverlay({
            options: this.floatingTabOptions,
            selectedKey: this.floatingTabSelectedKey,
            topAnchor: TITLE_BAR_HEIGHT + this.statusBarHeight,
            maxWidth: TOOL_CONTENT_MAX_WIDTH,
            longPressEnabled: this.floatingTabLongPressEnabled,
            onSelect: (key: string): void => {
              this.onFloatingTabSelect(key);
            },
            onLongPress: (key: string): void => {
              this.onFloatingTabLongPress(key);
            }
          })
        }
      }
      .width('100%')
      .height('100%')

      .opacity(this.fadeAlpha)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(resolvePageBackground(this.isDarkMode, this.pageBackground))

    .titleBar(this.titleBarOptions())
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .hideTitleBar(this.immersiveOverlayVisible)
    .bindToScrollable([this.customScroller ?? this.scroller])
    .hideToolBar(true, true)
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])

    .onBackPressed((): boolean => {
      if (this.onBackAction !== null) {
        this.onBackAction();
        return true;
      }
      return false;
    })

    .keyboardShortcut(FunctionKey.ESC, [], (): void => {
      if (this.onBackAction !== null) {
        this.onBackAction();
      } else {
        this.pageInfos.pop();
      }
    })
    .onShown((): void => {
      if (this.onShownAction !== null) {
        this.onShownAction();
      }
    })
    .onHidden((): void => {
      if (this.onHiddenAction !== null) {
        this.onHiddenAction();
      }
    })
    .onWillShow((): void => {

      if (this.fadeAlpha >= 1) {
        return;
      }
      if (!this.fadeOn) {
        this.fadeAlpha = 1;
        return;
      }
      this.getUIContext().animateTo({ duration: pageFadeInMs(), curve: Curve.EaseOut }, (): void => {
        this.fadeAlpha = 1;
      });
    })
    .onWillDisappear((): void => {

      if (!this.fadeOn) {
        return;
      }
      this.getUIContext().animateTo({ duration: pageFadeOutMs(), curve: Curve.EaseOut }, (): void => {
        this.fadeAlpha = 0;
      });
    })
  }
}
