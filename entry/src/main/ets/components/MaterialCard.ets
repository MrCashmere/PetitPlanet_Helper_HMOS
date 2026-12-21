import { CardRowSurface } from './CardRowSurface';
import { HwGlassCardColor, HwRadius, withAlpha } from '../utils/DesignTokens';
import { applyMaterialCarrier, applySystemMaterial, frostedFallbackSurface, getSheetMaterial, getSheetMaterialBlur, immersiveMaterialUsable,
  materialWanted, SheetMaterialThickness } from '../utils/SystemMaterial';

@Component
export struct MaterialCardLayer {

  @Prop layerRadius: Length = 20;

  @Prop layerShadow: boolean = true;

  @Prop layerFallback: boolean = false;

  @Prop layerKeepMaterial: boolean = false;

  @Prop layerAlwaysMaterial: boolean = false;
  @Prop layerMaterialThickness: SheetMaterialThickness | null = null;

  @StorageProp('isDarkMode') isDarkMode: boolean = false;

  @StorageProp('immersiveLightEnabled') immersiveLightEnabled: boolean = false;

  private materialOn(): boolean {
    if (this.layerMaterialThickness !== null) {
      return getSheetMaterial(this.layerMaterialThickness) !== null;
    }
    return materialWanted(this.layerAlwaysMaterial || this.immersiveLightEnabled, this.layerKeepMaterial) &&
      immersiveMaterialUsable();
  }

  @Builder
  carrier() {
    Toggle({ type: ToggleType.Button, isOn: false })
      .width(LayoutPolicy.matchParent)
      .height(LayoutPolicy.matchParent)
      .borderRadius(this.layerRadius)

      .backgroundColor(Color.Transparent)
      .enabled(false)
      .focusable(false)
      .accessibilityLevel('no')
      .hitTestBehavior(HitTestMode.None)

      .attributeModifier({
        applyNormalAttribute: (instance: ToggleAttribute): void => {
          if (this.layerMaterialThickness !== null) {
            applySystemMaterial(instance, getSheetMaterial(this.layerMaterialThickness));
          } else {
            applyMaterialCarrier(instance, false, false, this.layerShadow, '', this.layerKeepMaterial,
              this.layerAlwaysMaterial);
          }
        }
      })
  }

  build() {

    if (this.layerFallback) {
      this.fallbackShell()
    } else {
      this.carrier()
    }
  }

  @Builder
  fallbackShell() {
    Column() {
      this.carrier()
    }
    .width(LayoutPolicy.matchParent)
    .height(LayoutPolicy.matchParent)
    .borderRadius(this.layerRadius)
    .backgroundColor(this.materialOn() ? Color.Transparent : frostedFallbackSurface(this.isDarkMode))

    .backgroundBlurStyle(this.materialOn() ? undefined : getSheetMaterialBlur(this.layerMaterialThickness ?? SheetMaterialThickness.THIN))
    .hitTestBehavior(HitTestMode.None)
    .accessibilityLevel('no')
  }
}

@Component
export struct MaterialCard {
  @StorageProp('cardSurface') cardSurface: string = '#FFFFFF';
  @StorageProp('accentColor') accent: string = '#0A59F7';
  @Prop cardMatchRowHeight: boolean = false;
  @Prop cardRadius: Length = 20;
  @Prop cardPadding: Length = 0;
  @Prop continuesBelow: boolean = false;
  @Prop cardAlignItems: ItemAlign = ItemAlign.Center;
  @Prop cardFocusable: boolean = false;
  @Prop cardOpacity: number = 1;
  @Prop cardMaterialEnabled: boolean = false;
  cardOnClick: () => void = () => {};
  @BuilderParam cardContent: () => void;

  @Builder
  private shell() {
    Flex({ direction: FlexDirection.Column, alignItems: this.cardAlignItems }) {
      this.cardContent()
    }
    .width('100%').height(LayoutPolicy.wrapContent)
    .padding(this.continuesBelow ?
      { left: this.cardPadding, right: this.cardPadding, top: this.cardPadding, bottom: 8 } : this.cardPadding)
    .borderRadius(this.continuesBelow ? { topLeft: this.cardRadius, topRight: this.cardRadius,
      bottomLeft: 0, bottomRight: 0 } : this.cardRadius)
    .backgroundColor(this.cardSurface)
    .border({ width: this.continuesBelow ? { top: 1, left: 1, right: 1, bottom: 0 } : 1,
      color: withAlpha(this.accent, 0.10) })
    .focusable(this.cardFocusable)
    .opacity(this.cardOpacity)
    .onClick(this.cardOnClick)
  }

  build() {
    if (this.cardMatchRowHeight) {
      CardRowSurface() { this.shell() }
    } else {
      this.shell()
    }
  }
}

@Component
export struct MaterialSheetPanel {
  @StorageProp('immersiveLightEnabled') immersiveLightEnabled: boolean = false;
  @StorageProp('isDarkMode') isDarkMode: boolean = false;

  @StorageProp('accentColor') accentColor: string = '';

  @StorageProp('cardSurface') cardSurface: string = '';

  @Prop panelRadius: number = HwRadius.card;

  @Prop panelPadding: Length = 0;

  @Prop panelFitContent: boolean = false;

  @Prop panelMaterialThickness: SheetMaterialThickness | null = null;

  @BuilderParam panelContent: () => void = this.emptyPanel;

  @Builder
  emptyPanel() {
  }

  private materialActive(): boolean {
    if (this.panelMaterialThickness !== null) {
      return getSheetMaterial(this.panelMaterialThickness) !== null;
    }
    return materialWanted(this.immersiveLightEnabled) && immersiveMaterialUsable();
  }

  private panelBlur(): BlurStyle | undefined {
    if (this.materialActive()) {
      return undefined;
    }
    if (this.panelMaterialThickness !== null || !immersiveMaterialUsable()) {
      return getSheetMaterialBlur(this.panelMaterialThickness);
    }
    return undefined;
  }

  private panelSurface(): ResourceColor {
    if (this.materialActive()) {
      return Color.Transparent;
    }
    if (this.panelBlur() !== undefined) {
      return frostedFallbackSurface(this.isDarkMode);
    }
    return this.cardSurface.length > 0 ? this.cardSurface : HwGlassCardColor.surface;
  }

  @Builder
  panelBody() {
    if (this.materialActive()) {

      ForEach([this.panelMaterialThickness], (thickness: SheetMaterialThickness | null) => {
        MaterialCardLayer({ layerRadius: this.panelRadius, layerMaterialThickness: thickness })
      }, (thickness: SheetMaterialThickness | null): string => `${thickness}`)
    }
    Column() {
      this.panelContent()
    }
    .width('100%')
    .height(this.panelFitContent ? LayoutPolicy.wrapContent : '100%')
    .padding(this.panelPadding)
  }

  build() {
    Stack() {
      this.panelBody()
    }
    .width('100%')
    .height(this.panelFitContent ? LayoutPolicy.wrapContent : '100%')
    .borderRadius({
      topLeft: this.panelRadius,
      topRight: this.panelRadius,
      bottomLeft: 0,
      bottomRight: 0
    })

    .backgroundColor(this.panelSurface())
    .backgroundBlurStyle(this.panelBlur())
    .clip(true)
  }
}

@Component
export struct AccentColorSentinel {
  @StorageProp('accentColor') accentColor: string = '';

  build() {

    Row()
      .width(0)
      .height(0)
      .opacity(0)
      .hitTestBehavior(HitTestMode.None)
      .accessibilityLevel('no')
      .backgroundColor(this.accentColor.length > 0 ? this.accentColor : Color.Transparent)
  }
}
