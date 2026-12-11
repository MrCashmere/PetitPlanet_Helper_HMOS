import { IconCircleButton } from './IconCircleButton';
import { trResource } from './UiLanguage';
import { HwColor, HwRadius, HwSpace, onAccentColor, withAlpha } from '../utils/DesignTokens';
import { applyMaterialCarrier, frostedFallbackSurface, immersiveMaterialUsable } from '../utils/SystemMaterial';

const INPUT_HEIGHT: number = 44;
export const GUIDE_SEARCH_BOTTOM_INSET: number = 84;

@Component
export struct GuideSearchLayout {
  @StorageProp('isDarkMode') isDarkMode: boolean = false;
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  @StorageProp('primaryInk') bodyInk: string = '#1A1A1A';
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';
  @StorageProp('accentColor') accentColor: string = '';
  @Prop title: string = '搜索';
  @Prop subtitle: string = '';
  @Prop placeholder: string = '';
  @Prop keyword: string = '';
  @Prop clearable: boolean = false;
  @Prop leadingSymbol: Resource = $r('sys.symbol.line_3_horizontal');
  @Prop leadingLabel: string = '筛选';
  @Prop leadingActive: boolean = false;
  @Prop showPanel: boolean = false;
  @BuilderParam body: () => void = this.empty;
  @BuilderParam panel: () => void = this.empty;
  onClose: () => void = (): void => {};
  onLeadingAction: () => void = (): void => {};
  onKeywordChange: (value: string) => void = (_value: string): void => {};
  onSubmit: (value: string) => void = (_value: string): void => {};

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  @Builder
  private empty() {
  }

  @Builder
  private headerBar() {
    Row({ space: HwSpace.sm }) {
      IconCircleButton({
        forceImmersive: true, symbol: $r('sys.symbol.chevron_left'), buttonSize: 36, iconSize: 18,
        accessibilityLabel: '返回', onAction: this.onClose
      })
      Column({ space: 1 }) {
        Text(trResource(this.title, this.appLocale))
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.bodyInk)
          .width('100%')
        if (this.subtitle.length > 0) {
          Text(trResource(this.subtitle, this.appLocale))
            .fontSize(11)
            .fontColor(this.mutedInk)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height(52)
    .padding({ left: HwSpace.lg, right: HwSpace.lg })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private searchCard() {
    Row({ space: HwSpace.sm }) {
      IconCircleButton({
        symbol: this.leadingSymbol, buttonSize: INPUT_HEIGHT, iconSize: 18,
        accessibilityLabel: this.leadingLabel,
        tint: this.leadingActive ? this.accent() : this.bodyInk,
        onAction: this.onLeadingAction
      })
      Stack() {

        if (!immersiveMaterialUsable()) {
          Row()
            .width('100%').height('100%').borderRadius(HwRadius.pill)
            .backgroundColor(frostedFallbackSurface(this.isDarkMode))
            .backgroundBlurStyle(BlurStyle.Thin)
            .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        } else {
          Toggle({ type: ToggleType.Button, isOn: false })
            .width('100%')
            .height('100%')
            .borderRadius(HwRadius.pill)
            .clip(true)
            .enabled(false)
            .focusable(false)
            .accessibilityLevel('no')
            .hitTestBehavior(HitTestMode.None)
            .attributeModifier({
              applyNormalAttribute: (instance: ToggleAttribute): void => {
                applyMaterialCarrier(instance, true);
              }
            })
        }
        Row() {
          TextInput({ text: this.keyword, placeholder: trResource(this.placeholder, this.appLocale) })
            .keyboardAppearance(KeyboardAppearance.IMMERSIVE)
            .defaultFocus(true)
            .layoutWeight(1)
            .height(INPUT_HEIGHT)
            .backgroundColor(Color.Transparent)
            .padding({ left: HwSpace.md, right: HwSpace.md })
            .fontSize(15)
            .placeholderFont({ size: 15 })
            .fontColor(this.bodyInk)
            .placeholderColor(this.mutedInk)
            .caretColor(this.accent())
            .selectedBackgroundColor(withAlpha(this.accent(), 0.24))
            .maxLines(1)
            .enterKeyType(EnterKeyType.Search)
            .onChange((value: string): void => this.onKeywordChange(value))
            .onSubmit((): void => this.onSubmit(this.keyword))
          if (this.clearable && this.keyword.length > 0) {
            IconCircleButton({
              symbol: $r('sys.symbol.xmark'), buttonSize: 32, iconSize: 14,
              accessibilityLabel: '清空搜索', tint: this.accent(), onAction: (): void => this.onKeywordChange('')
            })
            .margin({ right: HwSpace.xs })
          }
        }
        .width('100%')
      }
      .layoutWeight(1)
      .height(INPUT_HEIGHT)
      Stack() {
        SymbolGlyph($r('sys.symbol.magnifyingglass'))
          .fontSize(19)
          .fontColor([onAccentColor(this.accent())])
          .hitTestBehavior(HitTestMode.None)
          .accessibilityLevel('no')
      }
      .width(INPUT_HEIGHT)
      .height(INPUT_HEIGHT)
      .borderRadius(INPUT_HEIGHT / 2)
      .backgroundColor(this.accent())
      .focusable(true)
      .accessibilityText(trResource(this.title, this.appLocale))
      .onClick((): void => this.onSubmit(this.keyword))
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        this.headerBar()
        Column() {
          this.body()
        }
        .layoutWeight(1)
        .width('100%')
      }
      .width('100%')
      .height('100%')

      Column({ space: 10 }) {
        if (this.showPanel) {
          this.panel()
        }
        this.searchCard()
      }
      .width('100%')
      .padding({ left: HwSpace.lg, right: HwSpace.lg, bottom: HwSpace.md })
    }
    .width('100%')
    .height('100%')
    .keyboardShortcut(FunctionKey.ESC, [], (): void => this.onClose())
  }
}
