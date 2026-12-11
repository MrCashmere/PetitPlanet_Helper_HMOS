import {
  NO_PRESS_TINT_THEME, applyFrostedSurface, applyMaterialCarrier, applySolidSurfaceCarrier, darkOverlayMaterialColor,
  frostedFallbackSurface, pressLightColor
} from '../utils/SystemMaterial';
import { HwColor, PRIMARY_INK_KEY, SOLID_SURFACE_KEY } from '../utils/DesignTokens';
import { tr } from './UiLanguage';

@Component
export struct IconCircleButton {
  @Prop buttonSize: number = 40;
  @Prop iconSize: number = 20;
  @Prop buttonEnabled: boolean = true;
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  @Prop accessibilityLabel: string = '';

  @Prop tint: string = '';

  @StorageProp(PRIMARY_INK_KEY) primaryInk: string = '';

  @StorageProp('iconButtonSolid') solidFallback: boolean = true;

  @StorageProp(SOLID_SURFACE_KEY) solidSurface: string = '';

  @Prop forceImmersive: boolean = false;

  @Prop ultraThinMaterial: boolean = false;

  @Prop darkMaterial: boolean = false;

  @Prop materialColor: string = '';

  @Prop buttonInteractive: boolean = true;

  @StorageProp('accentColor') accentColor: string = '';
  @StorageProp('isDarkMode') isDarkMode: boolean = false;
  @StorageProp('immersivePressGlow') pressGlowSwitch: boolean = true;

  @Prop @Watch('onSpinningChanged') spinning: boolean = false;
  @Prop symbol: Resource = $r('sys.symbol.house');
  onAction: () => void = (): void => {
  };
  @State private spinAngle: number = 0;
  @State private toggleOn: boolean = false;
  private spinActive: boolean = false;

  aboutToAppear(): void {
    this.syncSpinTimer();
  }

  aboutToDisappear(): void {
    this.stopSpin();
  }

  aboutToRecycle(): void {
    this.stopSpin();
    this.toggleOn = false;
    this.onAction = (): void => {
    };
  }

  aboutToReuse(params: Record<string, ESObject>): void {

    this.onAction = params['onAction'] !== undefined
      ? params['onAction'] as () => void : (): void => {
      };
    this.stopSpin();
    this.syncSpinTimer();
  }

  private syncSpinTimer(): void {
    if (this.spinning) {
      this.startSpin();
    } else {
      this.stopSpin();
    }
  }

  onSpinningChanged(): void {
    this.syncSpinTimer();
  }

  private startSpin(): void {
    if (this.spinActive) {
      return;
    }
    this.spinActive = true;

    this.spinAngle = 0;
    try {
      this.getUIContext().animateTo({ duration: 900, curve: Curve.Linear, iterations: -1 }, (): void => {
        this.spinAngle = 360;
      });
    } catch (_) {
      this.spinActive = false;
    }
  }

  private stopSpin(): void {
    if (!this.spinActive && this.spinAngle === 0) {
      return;
    }
    this.spinActive = false;
    try {
      this.getUIContext().animateTo({ duration: 0 }, (): void => {
        this.spinAngle = 0;
      });
    } catch (_) {
      this.spinAngle = 0;
    }
  }

  private resolvedTint(): string {
    if (this.tint.length > 0) {
      return this.tint;
    }
    return this.primaryInk.length > 0 ? this.primaryInk : this.primaryInk;
  }

  private carrierModifier(): AttributeModifier<ToggleAttribute> {
    const lightColor = pressLightColor(this.pressGlowSwitch, this.accentColor);

    const solid: boolean = this.solidFallback && !this.forceImmersive;
    const ultraThin: boolean = this.ultraThinMaterial;
    const dark: boolean = this.darkMaterial;
    const customColor: string = this.materialColor;
    const surface: string = this.solidSurface.length > 0 ? this.solidSurface : HwColor.surface;
    const applySurface = (instance: ToggleAttribute): void => {
      if (solid) {
        applySolidSurfaceCarrier(instance, surface);
        return;
      }
      instance.backgroundColor(Color.Transparent);
      instance.selectedColor(Color.Transparent);
      const color = customColor.length > 0 ? customColor : (dark ? darkOverlayMaterialColor(ultraThin) : '');
      if (!applyMaterialCarrier(instance, false, this.buttonInteractive, true, lightColor, false, true, ultraThin, color)) {
        applyFrostedSurface(instance, frostedFallbackSurface(dark || this.isDarkMode));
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
    Stack() {

      WithTheme({
        theme: NO_PRESS_TINT_THEME,
        colorMode: (this.darkMaterial || this.isDarkMode) ? ThemeColorMode.DARK : ThemeColorMode.LIGHT
      }) {
        Toggle({ type: ToggleType.Button, isOn: this.toggleOn })
          .width(this.buttonSize)
          .height(this.buttonSize)
          .borderRadius(this.buttonSize / 2)
          .clip(true)

          .backgroundColor(Color.Transparent)

          .selectedColor(Color.Transparent)
          .enabled(this.buttonEnabled)
          .accessibilityText(tr(this.accessibilityLabel, this.appLocale))

          .attributeModifier(this.carrierModifier())
          .onChange((isOn: boolean): void => {
            if (isOn !== this.toggleOn) {
              this.toggleOn = isOn;
              this.onAction();
            }
          })

          .hoverEffect(HoverEffect.None)
      }

      SymbolGlyph(this.symbol)
        .fontSize(this.iconSize)

        .fontColor([this.resolvedTint()])
        .rotate({ angle: this.spinAngle })
        .hitTestBehavior(HitTestMode.None)
        .accessibilityLevel('no')
    }
    .width(this.buttonSize)
    .height(this.buttonSize)
    .onAppear((): void => {
      this.syncSpinTimer();
    })
  }
}
