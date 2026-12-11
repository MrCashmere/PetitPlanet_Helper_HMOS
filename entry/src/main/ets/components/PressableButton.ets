import { trResource } from '../components/UiLanguage';
import { HwColor, HwRadius } from '../utils/DesignTokens';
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
  onAction: () => void = (): void => {
  };

  build() {
    Stack() {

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
        .fontWeight(this.emphasized ? FontWeight.Medium : FontWeight.Normal)
        .backgroundColor(Color.Transparent)
        .enabled(!this.loading && !this.disabled)
        .onClick(() => {
          this.onAction();
        })
    }
    .width(this.fullWidth ? '100%' : 'auto')
  }

  private textColor(): ResourceColor {
    if (this.disabled) {
      return this.mutedInk;
    }
    if (this.role === ButtonRole.ERROR) {
      return HwColor.danger;
    }
    return this.emphasized ? this.accent() : this.mutedInk;
  }
}
