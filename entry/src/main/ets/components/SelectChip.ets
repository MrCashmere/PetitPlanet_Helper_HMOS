import { trResource } from '../components/UiLanguage';

import { HwColor, HwRadius, HwSpace, onAccentColor, withAlpha } from '../utils/DesignTokens';
import { MaterialCardLayer } from './MaterialCard';

@Component
export struct SelectChip {
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  @StorageProp('primaryInk') bodyInk: string = '#1A1A1A';
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';

  @StorageProp('accentColor') accentColor: string = '';

  @Prop label: string = '';

  @Prop selected: boolean = false;

  @Prop count: number = -1;
  @Prop fontSize: number = 14;
  @Prop chipHeight: number = 32;
  @Prop minWidth: number = 64;

  @Prop materialEnabled: boolean = true;

  @Prop chipMargin: Margin = { top: 0, right: 0, bottom: 0, left: 0 };

  @Prop longPressEnabled: boolean = false;

  onSelect: () => void = (): void => {
  };
  onLongPress: () => void = (): void => {
  };

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  private labelColor(): string {
    return this.selected ? onAccentColor(this.accent()) : this.bodyInk;
  }

  private countColor(): string {
    return this.selected ? onAccentColor(this.accent()) : this.mutedInk;
  }

  @Builder
  chipStackContent() {

    Row()
      .width(LayoutPolicy.matchParent)
      .height(LayoutPolicy.matchParent)
      .borderRadius(HwRadius.pill)
      .backgroundColor(this.selected ? this.accent() : withAlpha(this.bodyInk, 0.06))

    if (this.materialEnabled) {
      MaterialCardLayer({ layerRadius: HwRadius.pill, layerShadow: false })
    }

    Row({ space: HwSpace.xs }) {
      Text(trResource(this.label, this.appLocale))
        .fontSize(this.fontSize)
        .fontColor(this.labelColor())
        .maxLines(1)
      if (this.count >= 0) {
        Text(trResource(`${trResource(String(this.count), this.appLocale)}`, this.appLocale))
          .fontSize(11)
          .fontColor(this.countColor())
          .opacity(0.85)
          .maxLines(1)
      }
    }
    .alignItems(VerticalAlign.Center)
    .padding({ left: HwSpace.md, right: HwSpace.md })
    .hitTestBehavior(HitTestMode.None)
    .accessibilityLevel('no')
  }

  build() {
    Column() {
      if (this.longPressEnabled) {
        Stack() {
          this.chipStackContent()
        }
        .height(this.chipHeight)
        .hoverEffect(HoverEffect.None)
        .onClick((): void => {
          this.onSelect();
        })
        .gesture(
          LongPressGesture({ repeat: false })
            .onAction((): void => {
              this.onLongPress();
            })
        )
      } else {
        Stack() {
          this.chipStackContent()
        }
        .height(this.chipHeight)
        .hoverEffect(HoverEffect.None)
        .onClick((): void => {
          this.onSelect();
        })
      }
    }
    .constraintSize({ minWidth: this.minWidth })
    .margin(this.chipMargin)
  }
}
