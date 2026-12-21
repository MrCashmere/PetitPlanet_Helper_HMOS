import { curves } from '@kit.ArkUI';
import { trResource } from '../components/UiLanguage';
import { HwColor, HwRadius, onAccentColor } from '../utils/DesignTokens';
import { NO_PRESS_TINT_THEME } from '../utils/SystemMaterial';
import { MaterialCardLayer } from './MaterialCard';

@Component
export struct PressableButton {
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';

  @StorageProp('accentColor') accentColor: string = '';

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  @Prop label: string = '';
  @Prop emphasized: boolean = true;
  @Prop loading: boolean = false;
  @Prop disabled: boolean = false;
  @Prop fullWidth: boolean = true;
  @Prop buttonHeight: number = 48;
  @Prop role: ButtonRole = ButtonRole.NORMAL;

  @Prop buttonMaterialFallback: boolean = false;

  @Prop buttonKeepMaterial: boolean = false;

  @Prop buttonAlwaysMaterial: boolean = false;
  @Prop buttonFilled: boolean = false;
  @Prop buttonBackgroundColor: string = '';
  @Prop buttonTextColor: string = '';
  @Prop buttonFontSize: number = 16;
  @Prop strongText: boolean = false;
  @Prop springPress: boolean = false;
  @State private pressed: boolean = false;
  onAction: () => void = (): void => {
  };

  private surfaceColor(): ResourceColor {
    if (this.buttonBackgroundColor.length > 0) {
      return this.buttonBackgroundColor;
    }
    return this.buttonFilled ? this.accent() : Color.Transparent;
  }

  private textColor(): ResourceColor {
    if (this.buttonTextColor.length > 0) {
      return this.buttonTextColor;
    }
    if (this.disabled) {
      return this.mutedInk;
    }
    if (this.role === ButtonRole.ERROR) {
      return HwColor.danger;
    }
    if (this.buttonFilled) {
      return onAccentColor(this.accent());
    }
    return this.emphasized ? this.accent() : this.mutedInk;
  }

  private labelWeight(): FontWeight {
    if (this.strongText) {
      return FontWeight.Bold;
    }
    return this.emphasized ? FontWeight.Medium : FontWeight.Normal;
  }

  private buttonOpacity(): number {
    if (!this.buttonFilled && !this.springPress) {
      return 1;
    }
    if (this.disabled && !this.loading) {
      return 0.52;
    }
    if (this.loading) {
      return 0.92;
    }
    return 1;
  }

  private animatePress(down: boolean): void {
    if (!this.springPress || this.pressed === down) {
      return;
    }
    this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 340, 24) }, (): void => {
      this.pressed = down;
    });
  }

  build() {
    WithTheme({ theme: NO_PRESS_TINT_THEME }) {
      Stack() {
        if (this.buttonFilled || this.springPress || this.loading) {
          Button({ type: ButtonType.Capsule, stateEffect: false, role: this.role }) {
            Row({ space: 6 }) {
              if (this.loading) {
                LoadingProgress()
                  .width(16)
                  .height(16)
                  .color(this.textColor())
              }
              Text(trResource(this.label, this.appLocale))
                .fontSize(this.buttonFontSize)
                .fontWeight(this.labelWeight())
                .fontColor(this.textColor())
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .justifyContent(FlexAlign.Center)
          }
          .width(this.fullWidth ? '100%' : 'auto')
          .height(this.buttonHeight)
          .backgroundColor(this.surfaceColor())
          .enabled(!this.loading && !this.disabled)
          .hoverEffect(HoverEffect.None)
          .onClick(() => {
            this.onAction();
          })
        } else {
          MaterialCardLayer({
            layerRadius: HwRadius.pill,
            layerFallback: this.buttonMaterialFallback,
            layerKeepMaterial: this.buttonKeepMaterial,
            layerAlwaysMaterial: this.buttonAlwaysMaterial
          })
          Button(trResource(this.label, this.appLocale), {
            type: ButtonType.Capsule,
            stateEffect: false,
            role: this.role
          })
            .width(this.fullWidth ? '100%' : 'auto')
            .height(this.buttonHeight)
            .fontColor(this.textColor())
            .fontWeight(this.labelWeight())
            .backgroundColor(Color.Transparent)
            .enabled(!this.loading && !this.disabled)
            .hoverEffect(HoverEffect.None)
            .onClick(() => {
              this.onAction();
            })
        }
      }
      .width(this.fullWidth ? '100%' : 'auto')
      .opacity(this.buttonOpacity())
      .scale({ x: this.springPress && this.pressed ? 0.97 : 1,
        y: this.springPress && this.pressed ? 0.97 : 1 })
      .onTouch((event: TouchEvent): void => {
        if (this.springPress && event.type !== TouchType.Move) {
          this.animatePress(event.type === TouchType.Down);
        }
      })
    }
  }
}
