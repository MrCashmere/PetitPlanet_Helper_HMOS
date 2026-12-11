import { curves } from '@kit.ArkUI';
import lazy { DockGlassController } from './DockGlass';
import { tr } from '../components/UiLanguage';
import {
  DOCK_ENHANCED_DEFAULT, DOCK_LEVEL_DEFAULT
} from '../models/HomeTabs';
import { HwColor, withAlpha } from '../utils/DesignTokens';
import {
  NO_PRESS_TINT_THEME, applyFrostedSurface, applyMaterialCarrier, frostedFallbackSurface, immersiveMaterialUsable
} from '../utils/SystemMaterial';
import {
  DOCK_CAPSULE_INSET,
  DOCK_DRAG_THRESHOLD_VP,
  DOCK_INDICATOR_HEIGHT,
  DOCK_PRESS_DAMPING,
  DOCK_PRESS_STIFFNESS,
  DOCK_RELEASE_DAMPING,
  DOCK_RELEASE_STIFFNESS,
  DOCK_SETTLE_DAMPING,
  DOCK_SETTLE_STIFFNESS,
  DockCapsulePalette,
  DockCommitDecision,
  DockIndicatorTransform,
  computeDockTransform,
  dockIconScale,
  dockLabelScale,
  dockProximityWeight,
  dockReleaseSlot,
  dockResolveCommitAction,
  dockSlotCenter,
  dockSlotIndexFromX,
  dockSlotWidth,
  dockSpringInitialVelocity,
  resolveDockCapsulePalette,
  shouldCancelDockVertical,
  shouldLockDockDrag
} from './HomeDockMotion';
import { HOME_STANDALONE_ACTION_SIZE, HOME_STANDALONE_BAR_HEIGHT, homeTabInactiveColor } from './HomeShellStyle';

const CAPSULE_RADIUS: number = HOME_STANDALONE_BAR_HEIGHT / 2;
const CLASSIC_INDICATOR_RADIUS: number = DOCK_INDICATOR_HEIGHT / 2;

export const HOME_STANDALONE_LENS_OVERFLOW_Y: number = 12;
const DOCK_HOST_HEIGHT: number = HOME_STANDALONE_BAR_HEIGHT + HOME_STANDALONE_LENS_OVERFLOW_Y * 2;

@Component
export struct StandaloneFloatingTabBar {
  @Prop @Watch('onVisibleTabsChanged') visibleTabs: number[] = [0, 1, 2];
  @Prop @Watch('onActiveTabChanged') activeTab: number = 0;
  @Prop sourceId: string = '';
  @Prop buttonOnRight: boolean = true;
  @Prop @Watch('onGlassLensEnabledChanged') glassLensEnabled: boolean = true;
  @Prop @Watch('onDockGenerationChanged') dockGeneration: number = 0;
  @StorageProp('accentColor') accentColor: string = '';
  @StorageProp('isDarkMode') isDarkMode: boolean = false;
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  @StorageProp('floatingBarUltraThin') ultraThin: boolean = false;
  onActivateTab: (tabId: number, fromDrag: boolean) => void = (_tabId: number, _fromDrag: boolean): void => {
  };

  @State private capsuleWidth: number = 0;
  @State private indicatorSlot: number = 0;
  @State private pressProgress: number = 0;
  @State private velocityX: number = 0;
  @State private dragDx: number = 0;

  @StorageProp('dockEnhanced') @Watch('onGlassLensEnabledChanged') private enhanced: boolean = DOCK_ENHANCED_DEFAULT;
  @StorageProp('dockGlassLevel') @Watch('onGlassLensEnabledChanged') private glassLevel: number = DOCK_LEVEL_DEFAULT;
  @State private glassReady: boolean = false;
  private readonly hostId: string = 'dockHost-' + this.getUniqueId();
  private readonly tabsId: string = 'dockTabs-' + this.getUniqueId();
  private glass: DockGlassController = new DockGlassController(
    (ready: boolean): void => { this.glassReady = ready; }, (): DockIndicatorTransform => this.currentTransform());
  private gestureActive: boolean = false;
  private pointerId: number = -1;
  private downTimeMs: number = 0;
  private downSlot: number = -1;
  private downX: number = 0;
  private downY: number = 0;
  private dragging: boolean = false;
  private cancelled: boolean = false;
  private cachedPaletteKey: string = '';
  private cachedPalette: DockCapsulePalette | undefined = undefined;
  private cachedTransformKey: string = '';
  private cachedTransform: DockIndicatorTransform | undefined = undefined;

  aboutToAppear(): void {
    this.indicatorSlot = this.activeSlotIndex();
  }

  aboutToDisappear(): void {
    this.abortGesture(false);
    this.glass.dispose();
  }

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private reducedMotion(): boolean {
    return !immersiveMaterialUsable();
  }

  private activeSlotIndex(): number {
    const idx: number = this.visibleTabs.indexOf(this.activeTab);
    return idx >= 0 ? idx : 0;
  }

  private onActiveTabChanged(): void {
    if (this.gestureActive) {
      return;
    }
    const targetSlot: number = this.activeSlotIndex();
    this.animateToSpring(DOCK_SETTLE_STIFFNESS, DOCK_SETTLE_DAMPING, 0, (): void => {
      this.indicatorSlot = targetSlot;
    });
  }

  private onVisibleTabsChanged(): void {
    this.abortGesture(true);
    this.indicatorSlot = this.activeSlotIndex();
  }

  private onDockGenerationChanged(): void {
    this.abortGesture(true);
  }

  private onGlassLensEnabledChanged(): void {
    this.abortGesture(false);
    this.indicatorSlot = this.activeSlotIndex();
  }

  private classicSlotWidth(): number {
    return dockSlotWidth(this.capsuleWidth, this.visibleTabs.length);
  }

  private classicIndicatorFill(): string {
    return this.isDarkMode ? withAlpha('#FFFFFF', 0.14) : withAlpha(this.accent(), 0.12);
  }

  private animateToSpring(stiffness: number, damping: number, velocity: number, action: () => void): void {
    this.getUIContext().animateTo({
      curve: curves.interpolatingSpring(velocity, 1, stiffness, damping)
    }, action);
  }

  private abortGesture(animated: boolean): void {
    this.glass.end();
    const hadInteraction: boolean = this.gestureActive || this.pressProgress > 0 || this.dragDx !== 0;
    this.gestureActive = false;
    this.pointerId = -1;
    this.downSlot = -1;
    this.dragging = false;
    this.cancelled = false;
    if (!hadInteraction) {
      return;
    }
    const targetSlot: number = this.activeSlotIndex();
    if (animated) {
      this.animateToSpring(DOCK_RELEASE_STIFFNESS, DOCK_RELEASE_DAMPING, 0, (): void => {
        this.pressProgress = 0;
        this.velocityX = 0;
        this.dragDx = 0;
      });
      this.animateToSpring(DOCK_SETTLE_STIFFNESS, DOCK_SETTLE_DAMPING, 0, (): void => {
        this.indicatorSlot = targetSlot;
      });
    } else {
      this.pressProgress = 0;
      this.velocityX = 0;
      this.dragDx = 0;
      this.indicatorSlot = targetSlot;
    }
  }

  private currentPalette(): DockCapsulePalette {
    const accentHex: string = this.accent();
    const dark: boolean = this.isDarkMode;
    const key: string = `${accentHex}|${dark ? 1 : 0}`;
    if (this.cachedPalette !== undefined && this.cachedPaletteKey === key) {
      return this.cachedPalette;
    }
    const palette: DockCapsulePalette = resolveDockCapsulePalette(accentHex, dark);
    this.cachedPaletteKey = key;
    this.cachedPalette = palette;
    return palette;
  }

  private currentTransform(): DockIndicatorTransform {
    const width: number = this.capsuleWidth;
    const count: number = this.visibleTabs.length;
    const slot: number = this.indicatorSlot;
    const press: number = this.pressProgress;
    const vx: number = this.velocityX;
    const dx: number = this.dragDx;
    const right: boolean = this.buttonOnRight;
    const reduced: boolean = this.reducedMotion();
    const key: string = `${width}|${count}|${slot}|${press}|${vx}|${dx}|${right ? 1 : 0}|${reduced ? 1 : 0}`;
    if (this.cachedTransform !== undefined && this.cachedTransformKey === key) {
      return this.cachedTransform;
    }
    const tf: DockIndicatorTransform = computeDockTransform(
      width, count, slot, press, vx, dx, right, reduced
    );
    this.cachedTransformKey = key;
    this.cachedTransform = tf;
    return tf;
  }

  private clampedPress(): number {
    return Math.min(1, Math.max(0, this.pressProgress));
  }

  private tabSymbol(tabId: number, selected: boolean): Resource {
    if (tabId === 0) {
      return selected ? $r('sys.symbol.house_fill') : $r('sys.symbol.house');
    }
    if (tabId === 1) {
      return selected ? $r('sys.symbol.envelope_fill') : $r('sys.symbol.envelope');
    }
    return selected ? $r('sys.symbol.person_fill') : $r('sys.symbol.person');
  }

  private tabLabel(tabId: number): string {
    return ['谷地', '兑换码', '我'][tabId];
  }

  private slotWeight(tabId: number): number {
    const idx: number = this.visibleTabs.indexOf(tabId);
    if (idx < 0) {
      return 0;
    }
    return dockProximityWeight(this.indicatorSlot, idx, this.pressProgress);
  }

  private isSlotHighlighted(tabId: number): boolean {
    return this.activeTab === tabId || this.slotWeight(tabId) > 0.45;
  }

  private slotIconColor(tabId: number): string {
    const palette: DockCapsulePalette = this.currentPalette();
    return this.isSlotHighlighted(tabId)
      ? palette.activeInk
      : palette.inactiveInk;
  }

  private slotLabelColor(tabId: number): string {
    const palette: DockCapsulePalette = this.currentPalette();
    return this.isSlotHighlighted(tabId) ? palette.activeInk : palette.inactiveInk;
  }

  private slotIconScaleValue(tabId: number): number {
    return dockIconScale(this.slotWeight(tabId));
  }

  private slotLabelScaleValue(tabId: number): number {
    return dockLabelScale(this.slotWeight(tabId));
  }

  private fallbackLensShadow(): ShadowOptions {
    const p: number = this.clampedPress();
    if (p <= 0.01) {
      return { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 };
    }
    return {
      radius: 16 * p,
      color: this.currentPalette().shadowColor,
      offsetX: 0,
      offsetY: 4 * p
    };
  }

  private findTouch(touches: TouchObject[], id: number): TouchObject | undefined {
    for (let i = 0; i < touches.length; i++) {
      if (touches[i].id === id) {
        return touches[i];
      }
    }
    return undefined;
  }

  private springBackCancelled(): void {
    this.glass.end();
    const targetSlot: number = this.activeSlotIndex();
    this.animateToSpring(DOCK_RELEASE_STIFFNESS, DOCK_RELEASE_DAMPING, 0, (): void => {
      this.pressProgress = 0;
      this.velocityX = 0;
      this.dragDx = 0;
    });
    this.animateToSpring(DOCK_SETTLE_STIFFNESS, DOCK_SETTLE_DAMPING, 0, (): void => {
      this.indicatorSlot = targetSlot;
    });
  }

  private handleTouch(event: TouchEvent): void {
    if (event.type === TouchType.Down) {
      if (this.capsuleWidth <= 0 || this.visibleTabs.length <= 0) {
        return;
      }
      if (this.gestureActive) {
        if (!this.cancelled) {
          this.cancelled = true;
          this.springBackCancelled();
        }
        return;
      }
      const primary: TouchObject | undefined = event.changedTouches.length > 0
        ? event.changedTouches[0]
        : (event.touches.length > 0 ? event.touches[0] : undefined);
      if (primary === undefined) {
        return;
      }
      this.gestureActive = true;
      this.pointerId = primary.id;
      this.downTimeMs = Date.now();
      this.downX = primary.x;
      this.downY = primary.y;
      this.downSlot = dockSlotIndexFromX(primary.x, this.capsuleWidth, this.visibleTabs.length);
      this.dragging = false;
      this.cancelled = event.touches.length > 1;
      if (!this.cancelled && this.downSlot >= 0) {
        const targetSlot: number = this.downSlot;
        if (immersiveMaterialUsable() && this.enhanced && this.glassLensEnabled && this.sourceId.length > 0) {
          this.glass.begin(this.getUIContext(), this.hostId, this.sourceId, this.tabsId, this.glassLevel);
        }
        this.animateToSpring(DOCK_PRESS_STIFFNESS, DOCK_PRESS_DAMPING, 0, (): void => {
          this.pressProgress = 1;
          this.velocityX = 0;
          this.dragDx = 0;
          this.indicatorSlot = targetSlot;
        });
      }
      return;
    }

    if (event.type === TouchType.Move) {
      if (!this.gestureActive) {
        return;
      }
      if (event.touches.length > 1) {
        if (!this.cancelled) {
          this.cancelled = true;
          this.springBackCancelled();
        }
        return;
      }
      if (this.cancelled) {
        return;
      }
      const tracked: TouchObject | undefined = this.findTouch(event.touches, this.pointerId)
        ?? this.findTouch(event.changedTouches, this.pointerId);
      if (tracked === undefined) {
        return;
      }
      const dx: number = tracked.x - this.downX;
      const dy: number = tracked.y - this.downY;
      if (!this.dragging) {
        if (shouldCancelDockVertical(dx, dy, false)) {
          this.cancelled = true;
          this.springBackCancelled();
          return;
        }
        if (shouldLockDockDrag(dx, dy, this.visibleTabs.length)) {
          this.dragging = true;
        }
      }
      if (this.dragging) {
        const slotWidth: number = dockSlotWidth(this.capsuleWidth, this.visibleTabs.length);
        if (slotWidth > 0) {
          const rawSlot: number = (tracked.x - DOCK_CAPSULE_INSET) / slotWidth - 0.5;
          const clampedSlot: number = Math.max(-0.5, Math.min(this.visibleTabs.length - 0.5, rawSlot));
          this.getUIContext().animateTo({ duration: 0 }, (): void => {
            this.indicatorSlot = clampedSlot;
            this.dragDx = dx;
          });
          this.glass.redraw();
        }
      }
      return;
    }

    if (event.type === TouchType.Up) {
      if (!this.gestureActive) {
        return;
      }
      const lifted: TouchObject | undefined = this.findTouch(event.changedTouches, this.pointerId);
      if (lifted === undefined) {
        return;
      }
      const elapsedMs: number = Date.now() - this.downTimeMs;
      const dx: number = lifted.x - this.downX;
      const dy: number = lifted.y - this.downY;
      const fromDrag: boolean = this.dragging;
      const releaseSlot: number = dockReleaseSlot(
        lifted.x, lifted.y, this.capsuleWidth, this.visibleTabs.length,
        this.downSlot, elapsedMs, dx, dy, fromDrag, this.cancelled
      );
      const decision: DockCommitDecision = dockResolveCommitAction(
        this.visibleTabs, this.activeTab, releaseSlot, fromDrag
      );
      const settleSlot: number = decision.settleSlot >= 0 ? decision.settleSlot : this.activeSlotIndex();
      const currentX: number = dockSlotCenter(this.indicatorSlot, this.capsuleWidth, this.visibleTabs.length);
      const targetX: number = dockSlotCenter(settleSlot, this.capsuleWidth, this.visibleTabs.length);
      const initVelocity: number = fromDrag
        ? dockSpringInitialVelocity(this.velocityX, currentX, targetX)
        : 0;

      this.glass.end();
      this.gestureActive = false;
      this.pointerId = -1;
      this.downSlot = -1;
      this.dragging = false;
      this.cancelled = false;

      this.animateToSpring(DOCK_RELEASE_STIFFNESS, DOCK_RELEASE_DAMPING, 0, (): void => {
        this.pressProgress = 0;
        this.velocityX = 0;
        this.dragDx = 0;
      });
      this.animateToSpring(DOCK_SETTLE_STIFFNESS, DOCK_SETTLE_DAMPING, initVelocity, (): void => {
        this.indicatorSlot = settleSlot;
      });

      if (decision.kind === 'select' || decision.kind === 'reselect') {
        this.onActivateTab(decision.tabId, fromDrag);
      }
      return;
    }

    if (event.type === TouchType.Cancel) {
      this.abortGesture(true);
    }
  }

  private activateFromNonTouch(tabId: number): void {
    const slot: number = this.visibleTabs.indexOf(tabId);
    const decision: DockCommitDecision = dockResolveCommitAction(this.visibleTabs, this.activeTab, slot, false);
    const settleSlot: number = decision.settleSlot >= 0 ? decision.settleSlot : this.activeSlotIndex();
    this.animateToSpring(DOCK_SETTLE_STIFFNESS, DOCK_SETTLE_DAMPING, 0, (): void => {
      this.indicatorSlot = settleSlot;
    });
    if (decision.kind === 'select' || decision.kind === 'reselect') {
      this.onActivateTab(decision.tabId, false);
    }
  }


  private capsuleMaterialModifier(ultraThin: boolean): AttributeModifier<ToggleAttribute> {
    const applySurface = (instance: ToggleAttribute): void => {
      instance.backgroundColor(Color.Transparent);
      instance.selectedColor(Color.Transparent);
      applyMaterialCarrier(instance, false, false, true, '', false, true, ultraThin);
    };
    return {
      applyNormalAttribute: applySurface,
      applyPressedAttribute: applySurface,
      applyFocusedAttribute: applySurface,
      applySelectedAttribute: applySurface
    };
  }

  private lensMaterialModifier(): AttributeModifier<ToggleAttribute> {

    const applyLens = (instance: ToggleAttribute): void => {
      instance.backgroundColor(Color.Transparent);
      instance.selectedColor(Color.Transparent);
      applyMaterialCarrier(instance, false, false, false, '', false, true, true);
    };
    return {
      applyNormalAttribute: applyLens,
      applyPressedAttribute: applyLens,
      applyFocusedAttribute: applyLens,
      applySelectedAttribute: applyLens
    };
  }

  build() {
    Stack({ alignContent: Alignment.Start }) {
      if (!immersiveMaterialUsable(true, this.ultraThin)) {
        Row()
          .width('100%')
          .height(HOME_STANDALONE_BAR_HEIGHT)
          .borderRadius(CAPSULE_RADIUS)
          .backgroundColor(frostedFallbackSurface(this.isDarkMode))
          .backgroundBlurStyle(BlurStyle.Thin)
          .border({ width: 0.6, color: this.isDarkMode ? '#38FFFFFF' : '#337089A0' })
          .shadow(ShadowStyle.OUTER_FLOATING_SM)
          .hitTestBehavior(HitTestMode.None)
          .accessibilityLevel('no')
      } else {
        WithTheme({
          theme: NO_PRESS_TINT_THEME,
          colorMode: this.isDarkMode ? ThemeColorMode.DARK : ThemeColorMode.LIGHT
        }) {
          Toggle({ type: ToggleType.Button, isOn: false })
            .width('100%')
            .height(HOME_STANDALONE_BAR_HEIGHT)
            .borderRadius(CAPSULE_RADIUS)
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

      if (this.glassLensEnabled) {
        if (this.currentTransform().renderWidth > 0 && this.visibleTabs.length > 0) {
          Stack({ alignContent: Alignment.Center }) {

            Row()
              .width('100%')
              .height('100%')
              .borderRadius(this.currentTransform().borderRadius)
              .backgroundColor(this.currentPalette().restFill)
              .border({ width: 0.6, color: this.currentPalette().borderEnd })
              .opacity(1 - this.clampedPress())
              .hitTestBehavior(HitTestMode.None)
              .accessibilityLevel('no')

            if (immersiveMaterialUsable() && this.enhanced && this.sourceId.length > 0) {

              Stack() {
                XComponent({ type: XComponentType.TEXTURE, controller: this.glass })
                  .width('100%')
                  .height('100%')
                  .backgroundColor(Color.Transparent)
                  .hitTestBehavior(HitTestMode.None)
                  .accessibilityLevel('no')
              }
              .width('100%')
              .height('100%')
              .borderRadius(this.currentTransform().borderRadius)
              .clip(true)
              .opacity(this.glassReady ? this.clampedPress() : 0)
              .hitTestBehavior(HitTestMode.None)
              .accessibilityLevel('no')
            }
            if (immersiveMaterialUsable() && !this.glassReady) {
              WithTheme({
                theme: NO_PRESS_TINT_THEME,
                colorMode: this.isDarkMode ? ThemeColorMode.DARK : ThemeColorMode.LIGHT
              }) {

                Toggle({ type: ToggleType.Button, isOn: false })
                  .width('100%')
                  .height('100%')
                  .borderRadius(this.currentTransform().borderRadius)
                  .clip(true)
                  .backgroundColor(Color.Transparent)
                  .selectedColor(Color.Transparent)
                  .focusable(false)
                  .accessibilityLevel('no')
                  .hitTestBehavior(HitTestMode.None)
                  .attributeModifier(this.lensMaterialModifier())
                  .hoverEffect(HoverEffect.None)
                  .opacity(this.clampedPress() * this.currentPalette().lensMaxOpacity)
              }
            }

            Row()
              .width('100%')
              .height('100%')
              .borderRadius(this.currentTransform().borderRadius)
              .backgroundColor(immersiveMaterialUsable() ? this.currentPalette().pressFill : this.classicIndicatorFill())
              .border({
                width: { top: 1.0, left: 0.9, right: 0.9, bottom: 0.8 },
                color: {
                  top: this.currentPalette().borderStart,
                  left: this.currentPalette().borderEnd,
                  right: this.currentPalette().borderEnd,
                  bottom: this.currentPalette().borderEnd
                }
              })
              .shadow(this.fallbackLensShadow())
              .opacity(this.clampedPress())
              .hitTestBehavior(HitTestMode.None)
              .accessibilityLevel('no')

            Stack({ alignContent: Alignment.TopStart }) {
              Row()
                .width('100%')
                .height(3)
                .radialGradient({
                  center: [this.currentTransform().spotX, 0],
                  radius: 10,
                  colors: [[this.currentPalette().spotCenter, 0], ['#00000000', 1]]
                })
                .hitTestBehavior(HitTestMode.None)
                .accessibilityLevel('no')
            }
            .width('100%')
            .height('100%')
            .borderRadius(this.currentTransform().borderRadius)
            .clip(true)
            .opacity(this.clampedPress())
            .hitTestBehavior(HitTestMode.None)
            .accessibilityLevel('no')
          }
          .width(this.currentTransform().renderWidth)
          .height(this.currentTransform().renderHeight)
          .borderRadius(this.currentTransform().borderRadius)
          .clip(false)
          .translate({
            x: this.currentTransform().centerX - this.currentTransform().renderWidth / 2,
            y: this.currentTransform().liftY
          })
          .hitTestBehavior(HitTestMode.None)
          .accessibilityLevel('no')
        }

        Row() {
          ForEach(this.visibleTabs, (tabId: number) => {
            Column({ space: 2 }) {
              SymbolGlyph(this.tabSymbol(tabId, this.activeTab === tabId))
                .fontSize(22)
                .fontColor([this.slotIconColor(tabId)])
                .scale({
                  x: this.slotIconScaleValue(tabId),
                  y: this.slotIconScaleValue(tabId),
                  centerX: '50%',
                  centerY: '50%'
                })
              Text(this.tabLabel(tabId))
                .fontSize(10)
                .fontWeight(this.isSlotHighlighted(tabId) ? FontWeight.Medium : FontWeight.Regular)
                .fontColor(this.slotLabelColor(tabId))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .scale({
                  x: this.slotLabelScaleValue(tabId),
                  y: this.slotLabelScaleValue(tabId),
                  centerX: '50%',
                  centerY: '50%'
                })
            }
            .layoutWeight(1)
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .focusable(true)
            .accessibilityText(this.tabLabel(tabId))
            .accessibilitySelected(this.activeTab === tabId)
            .hoverEffect(HoverEffect.None)
            .onClick((event: ClickEvent): void => {
              if (event.source === SourceType.KEY || event.source === SourceType.JOYSTICK) {
                this.activateFromNonTouch(tabId);
              }
            })
            .onAccessibilityActionIntercept((action: AccessibilityAction): AccessibilityActionInterceptResult => {
              if (action === AccessibilityAction.ACCESSIBILITY_CLICK) {
                this.activateFromNonTouch(tabId);
                return AccessibilityActionInterceptResult.ACTION_INTERCEPT;
              }
              return AccessibilityActionInterceptResult.ACTION_CONTINUE;
            })
          }, (tabId: number): string => String(tabId))
        }
        .width('100%')
        .height(HOME_STANDALONE_BAR_HEIGHT)
        .id(this.tabsId)
        .padding({ left: DOCK_CAPSULE_INSET, right: DOCK_CAPSULE_INSET })
        .translate({ x: this.currentTransform().panelOffsetX, y: 0 })
        .scale({
          x: this.currentTransform().panelScaleX,
          y: this.currentTransform().panelScaleY,
          centerX: '50%',
          centerY: '50%'
        })
        .hitTestBehavior(HitTestMode.BLOCK_HIERARCHY)
        .onTouch((event: TouchEvent): void => {
          this.handleTouch(event);
        })
        .parallelGesture(
          PanGesture({ fingers: 1, direction: PanDirection.Horizontal, distance: DOCK_DRAG_THRESHOLD_VP })
            .onActionUpdate((event: GestureEvent): void => {
              if (this.gestureActive && this.dragging && !this.cancelled && !this.reducedMotion()) {
                this.velocityX = event.velocityX;
                this.glass.redraw();
              }
            })
            .onActionEnd((): void => {
              if (!this.gestureActive) {
                this.velocityX = 0;
              }
            })
            .onActionCancel((): void => {
              this.velocityX = 0;
            }),
          GestureMask.Normal
        )
        .onAreaChange((_oldArea: Area, newArea: Area): void => {
          const width = newArea.width;
          if (typeof width === 'number' && width > 0 && Math.abs(width - this.capsuleWidth) > 0.5) {
            if (this.gestureActive) {
              this.abortGesture(false);
            }
            this.capsuleWidth = width;
          }
        })
      } else {
        if (this.classicSlotWidth() > 0 && this.visibleTabs.length > 0) {
          Row()
            .width(this.classicSlotWidth())
            .height(DOCK_INDICATOR_HEIGHT)
            .borderRadius(CLASSIC_INDICATOR_RADIUS)
            .backgroundColor(this.classicIndicatorFill())
            .margin({ left: DOCK_CAPSULE_INSET })
            .translate({ x: this.activeSlotIndex() * this.classicSlotWidth() })
            .animation({ curve: curves.interpolatingSpring(0, 1, 220, 24) })
            .hitTestBehavior(HitTestMode.None)
            .accessibilityLevel('no')
        }

        Row() {
          ForEach(this.visibleTabs, (tabId: number) => {
            Column({ space: 2 }) {
              SymbolGlyph(this.tabSymbol(tabId, this.activeTab === tabId))
                .fontSize(22)
                .fontColor([this.activeTab === tabId
                  ? this.accent() : homeTabInactiveColor(this.isDarkMode)])
              Text(this.tabLabel(tabId))
                .fontSize(10)
                .fontWeight(this.activeTab === tabId ? FontWeight.Medium : FontWeight.Regular)
                .fontColor(this.activeTab === tabId ? this.accent() : homeTabInactiveColor(this.isDarkMode))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .accessibilityText(this.tabLabel(tabId))
            .hoverEffect(HoverEffect.None)
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
            .onClick((): void => {
              this.onActivateTab(tabId, false);
            })
          }, (tabId: number): string => String(tabId))
        }
        .width('100%')
        .height(HOME_STANDALONE_BAR_HEIGHT)
        .padding({ left: DOCK_CAPSULE_INSET, right: DOCK_CAPSULE_INSET })
        .hitTestBehavior(HitTestMode.Default)
        .onAreaChange((_oldArea: Area, newArea: Area): void => {
          const width = newArea.width;
          if (typeof width === 'number' && width > 0 && Math.abs(width - this.capsuleWidth) > 0.5) {
            this.capsuleWidth = width;
          }
        })
      }
    }
    .width('100%')
    .id(this.hostId)
    .height(this.glassLensEnabled ? DOCK_HOST_HEIGHT : HOME_STANDALONE_BAR_HEIGHT)
    .clip(false)
    .hoverEffect(HoverEffect.None)
    .hitTestBehavior(HitTestMode.None)
  }
}

@Component
export struct StandaloneBlueActionButton {
  @Prop buttonSize: number = HOME_STANDALONE_ACTION_SIZE;
  @Prop iconSize: number = 24;
  @Prop symbol: Resource = $r('sys.symbol.magnifyingglass');
  @Prop accessibilityLabel: string = '搜索';
  @StorageProp('accentColor') accentColor: string = '';
  @StorageProp('isDarkMode') isDarkMode: boolean = false;
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  @StorageProp('floatingBarUltraThin') ultraThin: boolean = false;
  onAction: () => void = (): void => {
  };

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private carrierModifier(ultraThin: boolean): AttributeModifier<ToggleAttribute> {

    const materialColor: string = withAlpha(this.accent(), 0.75);
    const applySurface = (instance: ToggleAttribute): void => {
      instance.backgroundColor(Color.Transparent);
      instance.selectedColor(Color.Transparent);
      if (!applyMaterialCarrier(instance, false, false, true, '', false, true, ultraThin, materialColor)) {
        applyFrostedSurface(instance, materialColor);
        instance.shadow(ShadowStyle.OUTER_FLOATING_SM);
      }
    };
    return {
      applyNormalAttribute: applySurface,
      applyPressedAttribute: applySurface,
      applyFocusedAttribute: applySurface,
      applySelectedAttribute: applySurface
    };
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      WithTheme({
        theme: NO_PRESS_TINT_THEME,
        colorMode: this.isDarkMode ? ThemeColorMode.DARK : ThemeColorMode.LIGHT
      }) {
        if (this.ultraThin) {
          Toggle({ type: ToggleType.Button, isOn: false })
            .width(this.buttonSize)
            .height(this.buttonSize)
            .borderRadius(this.buttonSize / 2)
            .clip(true)
            .backgroundColor(Color.Transparent)
            .selectedColor(Color.Transparent)
            .focusable(false)
            .accessibilityLevel('no')
            .hitTestBehavior(HitTestMode.None)
            .attributeModifier(this.carrierModifier(true))
            .hoverEffect(HoverEffect.None)
        } else {
          Toggle({ type: ToggleType.Button, isOn: false })
            .width(this.buttonSize)
            .height(this.buttonSize)
            .borderRadius(this.buttonSize / 2)
            .clip(true)
            .backgroundColor(Color.Transparent)
            .selectedColor(Color.Transparent)
            .focusable(false)
            .accessibilityLevel('no')
            .hitTestBehavior(HitTestMode.None)
            .attributeModifier(this.carrierModifier(false))
            .hoverEffect(HoverEffect.None)
        }
      }

      SymbolGlyph(this.symbol)
        .fontSize(this.iconSize)
        .fontColor(['#FFFFFF'])
        .hitTestBehavior(HitTestMode.None)
        .accessibilityLevel('no')
    }
    .width(this.buttonSize)
    .height(this.buttonSize)
    .borderRadius(this.buttonSize / 2)
    .accessibilityText(tr(this.accessibilityLabel, this.appLocale))
    .hoverEffect(HoverEffect.None)
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
    .onClick((): void => {
      this.onAction();
    })
  }
}
