import { trResource } from '../components/UiLanguage';

import { HwColor, HwRadius, HwSpace } from '../utils/DesignTokens';
import { PressableButton } from './PressableButton';

@Component
export struct LoadingState {
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';

  @StorageProp('accentColor') accentColor: string = '';
  @Prop text: string = '加载中…';

  private accent(): string {
    return this.accentColor.length > 0 ? this.accentColor : HwColor.primary;
  }

  build() {
    Column({ space: HwSpace.md }) {
      LoadingProgress()
        .width(48)
        .height(48)
        .color(this.accent())
      Text(trResource(this.text, this.appLocale))
        .fontSize(14)
        .fontColor(this.mutedInk)
    }
    .width('100%')
    .padding({ top: 56, bottom: 56 })
    .justifyContent(FlexAlign.Center)
  }
}

@Component
export struct ErrorState {
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  @StorageProp('primaryInk') bodyInk: string = '#1A1A1A';
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';

  @Prop message: string = '';
  @Prop retryLabel: string = '重试';
  onRetry: () => void = (): void => {
  };

  build() {
    Column({ space: HwSpace.md }) {
      SymbolGlyph($r('sys.symbol.info_circle'))
        .fontSize(40)
        .fontColor([HwColor.danger])
      Text(trResource('加载失败', this.appLocale))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.bodyInk)
      Text(trResource(this.message, this.appLocale))
        .fontSize(13)
        .fontColor(this.mutedInk)
        .textAlign(TextAlign.Center)
        .maxLines(6)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .padding({ left: HwSpace.xl, right: HwSpace.xl })
      PressableButton({
        label: this.retryLabel,
        fullWidth: false,
        buttonHeight: 40,
        onAction: (): void => {
          this.onRetry();
        }
      })
    }
    .width('100%')
    .padding({ top: 40, bottom: 56 })
    .justifyContent(FlexAlign.Center)
  }
}

@Component
export struct EmptyState {
  @StorageProp('secondaryInk') mutedInk: string = '#526170';
  @StorageProp('primaryInk') bodyInk: string = '#1A1A1A';
  @StorageProp('appLanguageLocale') appLocale: string = 'zh-Hans';

  @Prop symbol: Resource = $r('sys.symbol.doc_text');
  @Prop title: string = '暂无内容';
  @Prop message: string = '';

  build() {
    Column({ space: HwSpace.sm }) {
      SymbolGlyph(this.symbol)
        .fontSize(40)
        .fontColor([this.mutedInk])
      Text(trResource(this.title, this.appLocale))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.bodyInk)
      if (this.message.length > 0) {
        Text(trResource(this.message, this.appLocale))
          .fontSize(13)
          .fontColor(this.mutedInk)
          .textAlign(TextAlign.Center)
          .padding({ left: HwSpace.xl, right: HwSpace.xl })
      }
    }
    .width('100%')
    .padding({ top: 48, bottom: 56 })
    .justifyContent(FlexAlign.Center)
  }
}
