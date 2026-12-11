import { curves } from '@kit.ArkUI';
import { HwColor, HwSpace, withAlpha } from '../utils/DesignTokens';
import { NO_PRESS_TINT_THEME, applyMaterialCarrier, frostedFallbackSurface, immersiveMaterialUsable } from '../utils/SystemMaterial';
import { trResource } from './UiLanguage';
import { ListLayoutFrame } from './VirtualListPosition';
import {
  FloatingTopTabOption,
  TOP_TAB_BAR_HEIGHT,
  TOP_TAB_BAR_TOP_GAP,
  TOP_TAB_CAPSULE_INSET,
  TOP_TAB_LONG_PRESS_MS,
  TOP_TAB_SPRING_DAMPING,
  TOP_TAB_SPRING_STIFFNESS,
  TopTabRect,
  topTabInactiveInk,
  topTabRevealScrollOffset
} from './FloatingTopTabMotion';

@Component
export struct FloatingTopTabBar {
  @Prop @Watch('onOptionsChanged') options: FloatingTopTabOption[] = [];
  @Prop @Watch('onSelectedKeyChanged') selectedKey: string = '';
  @Prop barHeight: number = TOP_TAB_BAR_HEIGHT;
  @Prop floatingShadow: boolean = false;
  @Prop longPressEnabled: boolean = false;
  @StorageProp('accentColor') accentColor: string = '';
  @StorageProp('isDarkMode') isDarkMode: boolean = false;
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  @StorageProp('floatingBarUltraThin') ultraThin: boolean = false;

  onSelect: (key: string) => void = (_key: string): void => {};
  onLongPress: (key: string) => void = (_key: string): void => {};

  @State private capsuleWidth: number = 0;
  @State private contentWidth: number = 0;
  @State private indicatorX: number = 0;
  @State private indicatorWidth: number = 0;
  @State private indicatorAnimated: boolean = false;

  private scroller: Scroller = new Scroller();
  private rectByKey: Map<string, TopTabRect> = new Map<string, TopTabRect>();
  private lastOptionsSignature: string = '';
  private revealQueued: boolean = false;
  private animateReveal: boolean = false;
  private revealGeneration: number = 0;
  private animatedTargetOffset: number | null = null;

  aboutToAppear(): void {
    this.lastOptionsSignature = this.optionsSignature();
    this.syncIndicator(false);
  }

  aboutToDisappear(): void {
    this.revealGeneration++;
    this.revealQueued = false;
    this.animateReveal = false;
    this.animatedTargetOffset = null;
  }

  private resolvedBarHeight(): number {
    return this.barHeight > TOP_TAB_CAPSULE_INSET * 2 ? this.barHeight : TOP_TAB_BAR_HEIGHT;
  }

  private resolvedIndicatorHeight(): number {
    return Math.max(24, this.resolvedBarHeight() - TOP_TAB_CAPSULE_INSET * 2);
  }

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private optionsSignature(): string {
    const parts: string[] = [];
    for (let i = 0; i < this.options.length; i++) {
      const opt: FloatingTopTabOption = this.options[i];
      parts.push(`${opt.key}|${opt.label}|${opt.count}`);
    }
    return parts.join(';;');
  }

  private effectiveSelectedKey(): string {
    for (let i = 0; i < this.options.length; i++) {
      if (this.options[i].key === this.selectedKey) {
        return this.selectedKey;
      }
    }
    return this.options.length > 0 ? this.options[0].key : '';
  }

  private onOptionsChanged(): void {
    const sig: string = this.optionsSignature();
    if (sig === this.lastOptionsSignature) {

      this.syncIndicator(true);
      return;
    }
    this.lastOptionsSignature = sig;
    const validKeys: Set<string> = new Set<string>();
    for (let i = 0; i < this.options.length; i++) {
      validKeys.add(this.options[i].key);
    }
    const staleKeys: string[] = [];
    this.rectByKey.forEach((_rect: TopTabRect, key: string): void => {
      if (!validKeys.has(key)) {
        staleKeys.push(key);
      }
    });
    for (let i = 0; i < staleKeys.length; i++) {
      this.rectByKey.delete(staleKeys[i]);
    }
    this.syncIndicator(false);
    this.scheduleReveal(false);
  }

  private onSelectedKeyChanged(): void {
    this.syncIndicator(true);
    this.scheduleReveal(true);
  }

  private syncIndicator(animate: boolean): void {

    if (this.options.length === 0) {
      this.indicatorWidth = 0;
      this.indicatorAnimated = false;
      return;
    }
    const key: string = this.effectiveSelectedKey();
    const rect: TopTabRect | undefined = this.rectByKey.get(key);
    if (rect === undefined || rect.width <= 0) {
      return;
    }
    const hadIndicator: boolean = this.indicatorWidth > 0;
    const shouldAnimate: boolean = animate && hadIndicator;
    if (this.indicatorAnimated !== shouldAnimate) {
      this.indicatorAnimated = shouldAnimate;
    }
    if (Math.abs(this.indicatorX - rect.x) > 0.25 || Math.abs(this.indicatorWidth - rect.width) > 0.25) {
      this.indicatorX = rect.x;
      this.indicatorWidth = rect.width;
    }
  }

  private scheduleReveal(animated: boolean): void {
    this.animateReveal = this.animateReveal || animated;
    if (this.revealQueued) {
      return;
    }
    this.revealQueued = true;
    const generation: number = this.revealGeneration;

    this.getUIContext().postFrameCallback(new ListLayoutFrame((): void => {
      if (generation !== this.revealGeneration) {
        return;
      }
      this.revealQueued = false;
      const animate: boolean = this.animateReveal;
      this.animateReveal = false;
      this.revealActiveTab(animate);
    }));
  }

  private revealActiveTab(animated: boolean): void {
    if (this.capsuleWidth <= 0 || this.contentWidth <= this.capsuleWidth + 1 || this.options.length === 0) {
      return;
    }
    const key: string = this.effectiveSelectedKey();
    const rect: TopTabRect | undefined = this.rectByKey.get(key);
    if (rect === undefined || rect.width <= 0) {
      return;
    }
    let currentOffset: number = 0;
    try {
      currentOffset = this.scroller.currentOffset().xOffset;
    } catch (_) {
      return;
    }

    const referenceOffset: number = this.animatedTargetOffset ?? currentOffset;
    const targetOffset: number | null = topTabRevealScrollOffset(rect, this.capsuleWidth, this.contentWidth,
      referenceOffset);
    if (targetOffset === null || Math.abs(targetOffset - referenceOffset) < 0.5) {
      return;
    }
    const animate: boolean = animated && Math.abs(targetOffset - currentOffset) >= 0.5;
    this.animatedTargetOffset = animate ? targetOffset : null;
    try {
      this.scroller.scrollTo({
        xOffset: targetOffset,
        yOffset: 0,
        animation: animate ? { duration: 220, curve: Curve.EaseOut } : false
      });
    } catch (_) {
      this.animatedTargetOffset = null;

    }
  }

  private indicatorFill(): string {
    return this.isDarkMode ? withAlpha('#FFFFFF', 0.14) : withAlpha(this.accent(), 0.12);
  }


  private itemDisplayLabel(opt: FloatingTopTabOption): string {
    return opt.translateLabel ? trResource(opt.label, this.appLocale) : opt.label;
  }

  private recordItemArea(key: string, area: Area): void {
    const x: number = Number(area.position.x);
    const width: number = Number(area.width);
    if (!Number.isFinite(x) || !Number.isFinite(width) || width <= 0) {
      return;
    }
    const prev: TopTabRect | undefined = this.rectByKey.get(key);
    if (prev === undefined || Math.abs(prev.x - x) > 0.25 || Math.abs(prev.width - width) > 0.25) {
      this.rectByKey.set(key, { x: x, width: width });
      if (key === this.effectiveSelectedKey()) {
        this.syncIndicator(false);
        this.scheduleReveal(false);
      }
    }
  }

  private capsuleMaterialModifier(ultraThin: boolean): AttributeModifier<ToggleAttribute> {
    const withShadow: boolean = this.floatingShadow;
    const applySurface = (instance: ToggleAttribute): void => {
      instance.backgroundColor(Color.Transparent);
      instance.selectedColor(Color.Transparent);

      applyMaterialCarrier(instance, false, false, withShadow, '', false, true, ultraThin);
    };
    return {
      applyNormalAttribute: applySurface,
      applyPressedAttribute: applySurface,
      applyFocusedAttribute: applySurface,
      applySelectedAttribute: applySurface
    };
  }

  build() {
    Stack({ alignContent: Alignment.Start }) {
      if (!immersiveMaterialUsable(this.floatingShadow, this.ultraThin)) {
        Row()
          .width('100%')
          .height(this.resolvedBarHeight())
          .borderRadius(this.resolvedBarHeight() / 2)
          .backgroundColor(frostedFallbackSurface(this.isDarkMode))
          .backgroundBlurStyle(BlurStyle.Thin)
          .border({ width: 0.6, color: this.isDarkMode ? '#38FFFFFF' : '#337089A0' })
          .shadow(this.floatingShadow ? ShadowStyle.OUTER_FLOATING_SM
            : { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 })
          .hitTestBehavior(HitTestMode.None)
          .accessibilityLevel('no')
      } else {
        WithTheme({
          theme: NO_PRESS_TINT_THEME,
          colorMode: this.isDarkMode ? ThemeColorMode.DARK : ThemeColorMode.LIGHT
        }) {
          Toggle({ type: ToggleType.Button, isOn: false })
            .width('100%')
            .height(this.resolvedBarHeight())
            .borderRadius(this.resolvedBarHeight() / 2)
            .clip(true)
            .backgroundColor(Color.Transparent)
            .selectedColor(Color.Transparent)
            .focusable(false)
            .accessibilityLevel('no')
            .hitTestBehavior(HitTestMode.None)
            .attributeModifier(this.capsuleMaterialModifier(this.ultraThin))
            .hoverEffect(HoverEffect.None)
        }
      }

      Scroll(this.scroller) {
        Stack({ alignContent: Alignment.Start }) {
          if (this.indicatorWidth > 0 && this.options.length > 0) {
            Row()
              .width(this.indicatorWidth)
              .height(this.resolvedIndicatorHeight())
              .borderRadius(this.resolvedIndicatorHeight() / 2)
              .backgroundColor(this.indicatorFill())
              .translate({ x: this.indicatorX })
              .animation(this.indicatorAnimated
                ? { curve: curves.interpolatingSpring(0, 1, TOP_TAB_SPRING_STIFFNESS, TOP_TAB_SPRING_DAMPING) }
                : { duration: 0 })
              .hitTestBehavior(HitTestMode.None)
              .accessibilityLevel('no')
          }

          Row({ space: 2 }) {
            ForEach(this.options, (opt: FloatingTopTabOption) => {
              Row({ space: 4 }) {
                Text(this.itemDisplayLabel(opt))
                  .fontSize(13)
                  .fontWeight(opt.key === this.effectiveSelectedKey() ? FontWeight.Medium : FontWeight.Regular)
                  .fontColor(opt.key === this.effectiveSelectedKey() ? this.accent() : topTabInactiveInk(this.isDarkMode))
                  .maxLines(1)
                if (opt.count >= 0) {
                  Text(String(opt.count))
                    .fontSize(11)
                    .fontColor(opt.key === this.effectiveSelectedKey() ? this.accent() : topTabInactiveInk(this.isDarkMode))
                    .maxLines(1)
                }
              }
              .padding({ left: 16, right: 16 })
              .height(this.resolvedIndicatorHeight())
              .constraintSize({ minWidth: 56 })
              .flexGrow(1)
              .flexShrink(0)
              .justifyContent(FlexAlign.Center)
              .alignItems(VerticalAlign.Center)
              .borderRadius(this.resolvedIndicatorHeight() / 2)
              .focusable(true)
              .accessibilityGroup(true)
              .accessibilityText(this.itemDisplayLabel(opt) + (opt.count >= 0 ? ` ${opt.count}` : ''))
              .accessibilitySelected(opt.key === this.effectiveSelectedKey())
              .accessibilityRole(AccessibilityRoleType.BUTTON)
              .hoverEffect(HoverEffect.None)
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
              .onClick((): void => {

                this.onSelect(opt.key);
              })
              .gesture(
                LongPressGesture({ repeat: false, duration: TOP_TAB_LONG_PRESS_MS })
                  .onAction((): void => {
                    if (this.longPressEnabled) {
                      this.onLongPress(opt.key);
                    }
                  })
              )
              .onAreaChange((_oldArea: Area, newArea: Area): void => {
                this.recordItemArea(opt.key, newArea);
              })
            }, (opt: FloatingTopTabOption): string => opt.key)
          }
          .height(this.resolvedBarHeight())
          .padding({ left: TOP_TAB_CAPSULE_INSET, right: TOP_TAB_CAPSULE_INSET })
          .alignItems(VerticalAlign.Center)
          .constraintSize({ minWidth: this.capsuleWidth })
          .onAreaChange((_oldArea: Area, newArea: Area): void => {
            const w: number = Number(newArea.width);
            if (Number.isFinite(w) && w > 0 && Math.abs(w - this.contentWidth) > 0.5) {
              this.contentWidth = w;
              this.scheduleReveal(false);
            }
          })
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .onScrollStop((): void => { this.animatedTargetOffset = null; })
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .width('100%')
      .height(this.resolvedBarHeight())
      .borderRadius(this.resolvedBarHeight() / 2)
      .clip(true)
    }
    .width('100%')
    .height(this.resolvedBarHeight())
    .hoverEffect(HoverEffect.None)
    .hitTestBehavior(HitTestMode.None)
    .onAreaChange((_oldArea: Area, newArea: Area): void => {
      const width: number = Number(newArea.width);
      if (Number.isFinite(width) && width > 0 && Math.abs(width - this.capsuleWidth) > 0.5) {
        this.capsuleWidth = width;
        this.scheduleReveal(false);
      }
    })
  }
}

@Component
export struct FloatingTopTabOverlay {
  @Prop options: FloatingTopTabOption[] = [];
  @Prop selectedKey: string = '';
  @Prop topAnchor: number = 0;
  @Prop maxWidth: number = 720;
  @Prop horizontalPadding: number = HwSpace.lg;
  @Prop longPressEnabled: boolean = false;

  onSelect: (key: string) => void = (_key: string): void => {};
  onLongPress: (key: string) => void = (_key: string): void => {};

  build() {
    if (this.options.length > 0) {
      Column() {
        Column() {
          FloatingTopTabBar({
            options: this.options,
            selectedKey: this.selectedKey,
            floatingShadow: true,
            longPressEnabled: this.longPressEnabled,
            onSelect: (key: string): void => {
              this.onSelect(key);
            },
            onLongPress: (key: string): void => {
              this.onLongPress(key);
            }
          })
        }
        .width('100%')
        .constraintSize({ maxWidth: this.maxWidth })
        .padding({ left: this.horizontalPadding, right: this.horizontalPadding })
        .hitTestBehavior(HitTestMode.None)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .translate({ x: 0, y: Math.max(0, this.topAnchor + TOP_TAB_BAR_TOP_GAP) })
      .hitTestBehavior(HitTestMode.None)
    }
  }
}

@Component
export struct FloatingTopTabStack {
  @Prop topAnchor: number = 0;
  @BuilderParam bars: () => void = this.emptyBars;

  @Builder
  emptyBars() {
  }

  build() {
    Column({ space: HwSpace.sm }) {
      this.bars()
    }
    .width('100%')
    .padding({ left: HwSpace.lg, right: HwSpace.lg })
    .translate({ x: 0, y: Math.max(0, this.topAnchor + TOP_TAB_BAR_TOP_GAP) })
    .hitTestBehavior(HitTestMode.None)
  }
}
