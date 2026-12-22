import { MaterialSheetPanel, MaterialCard } from './MaterialCard';
import { AccentSettings, AppSettingsStore } from '../storage/AppSettingsStore';
import { ACCENT_PRESETS, AccentPreset, ExpressiveTokens, applyAppTheme, resolveAccentColor, mixHex, normalizeAccentList, withAlpha,
  onAccentColor } from '../utils/DesignTokens';
import { ExpressiveBentoCard } from './ExpressiveDecor';
import { AboutFlowerMark } from './AboutCelestialCanvas';
import { immersiveMaterialUsable } from '../utils/SystemMaterial';
import { Logger } from '../utils/Logger';
import { star } from './ValleyCanvas';

@Component
export struct ThemeSettingsPane {
  @StorageProp('accentKey') selectionKey: string = 'harmony';
  @StorageProp('accentColor') accent: string = '#0A59F7';
  @StorageProp('isDarkMode') dark: boolean = false;
  @StorageProp('primaryInk') ink: string = '#1A1A1A';
  @StorageProp('settingsRevision') @Watch('reloadCustom') settingsRevision: number = 0;
  @State custom: string[] = [];
  @State input: string = '';
  @State adding: boolean = false;
  @StorageProp('secondaryInk') muted: string = '#526170';
  @StorageProp('selfVersionName') versionName: string = '';
  onOpenAbout: () => void = () => {};
  scroller: Scroller = new Scroller();
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 80;
  private canvas = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  aboutToAppear(): void { this.reloadCustom(); }
  private reloadCustom(): void { this.custom=normalizeAccentList(AppSettingsStore.getStringArray('accentCustomList',[])); }
  private valid(): boolean { return /^[0-9a-fA-F]{6}$/.test(this.input); }
  private async save(change: string | ((current: AccentSettings) => AccentSettings)): Promise<boolean> {
    let saved: AccentSettings;
    try {
      saved = await AppSettingsStore.updateAccent(change);
    } catch (_) {
      try {
        this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
      } catch (_) {
        Logger.warn('主题设置保存失败');
      }
      return false;
    }
    if (typeof change !== 'string') { this.custom = saved.list; }
    const color = resolveAccentColor(saved.key, saved.custom);
    AppStorage.setOrCreate('accentKey', saved.key);
    applyAppTheme(this.dark, color);
    this.preview(color);
    return true;
  }
  private choose(key: string, color: string): Promise<boolean> {
    if (key !== 'custom') { return this.save(key); }
    return this.save((current: AccentSettings): AccentSettings => {
      const list = normalizeAccentList(current.list);
      const hex = color.slice(1);
      if (!list.includes(hex)) { list.push(hex); }
      return { key: key, custom: color, list: list };
    });
  }
  private async add(): Promise<void> {
    if (!this.valid()) { return; }
    const input = this.input;
    if (await this.choose('custom', '#' + input.toUpperCase()) && this.input === input) {
      this.adding = false;
    }
  }
  private remove(hex: string): void {
    this.save((current: AccentSettings): AccentSettings => {
      if (current.key === 'custom' && current.custom.toUpperCase() === '#' + hex) {
        current.key = 'harmony';
      }
      current.list = normalizeAccentList(current.list).filter(value => value !== hex);
      return current;
    });
  }
  private preview(color: string): void {
    const c=this.canvas; const w=c.width/2; const h=c.height;
    for (let i=0;i<2;i++) {
      const palette=new ExpressiveTokens(color,i===1); c.save(); c.translate(i*w,0);
      c.fillStyle=palette.primaryContainer; c.fillRect(0,0,w,h);
      c.fillStyle=palette.meadowContainer; c.beginPath(); c.moveTo(0,h*0.66);
      c.bezierCurveTo(w*0.32,h*0.12,w*0.72,h,w,h*0.45); c.lineTo(w,h); c.lineTo(0,h); c.fill();
      c.fillStyle=color; c.beginPath(); c.arc(w*0.72,h*0.34,13,0,Math.PI*2); c.fill();
      star(c,w*0.72,h*0.34,8,4,palette.onPrimary);
      c.restore();
    }
  }
  @Builder
  private swatch(label: string, color: string, key: string) {
    Button({type:ButtonType.Normal,stateEffect:false}) {
      Column({space:5}) {
        Stack() {
          Row().width(34).height(34).borderRadius(17).backgroundColor(color)
          if (this.selectionKey===key && this.accent===color) {
            SymbolGlyph($r('sys.symbol.checkmark')).fontSize(17).fontColor([onAccentColor(color)])
          }
        }
        Text(label).fontSize(12).fontColor(this.ink)
      }.width('100%')
    }.hoverEffect(HoverEffect.None).padding(8).borderRadius(18).backgroundColor(Color.Transparent)
    .accessibilityText(label+(this.selectionKey===key && this.accent===color?'，已选':''))
    .onClick(() => this.choose(key,color))
  }
  @Builder
  private inputSheet() {
    MaterialSheetPanel({panelRadius:32,panelPadding:20,panelFitContent:true}) {
      Column({space:14}) {
        Text('新增主题色').fontSize(20).fontWeight(FontWeight.Bold)
        Row({space:10}) {
          Row().width(34).height(34).borderRadius(17).backgroundColor(this.valid()?'#'+this.input:this.accent)
          TextInput({text:this.input,placeholder:'RRGGBB'}).layoutWeight(1)
            .onChange(value => { this.input=value; }).onSubmit(() => this.add())
        }
        if (this.input.length && !this.valid()) { Text('请输入 6 位十六进制色值').fontSize(13).fontColor('#BD4956') }
        Row({space:12}) {
          Button('取消',{buttonStyle:ButtonStyleMode.TEXTUAL}).onClick(() => {this.adding=false;})
          Button('确定').enabled(this.valid()).backgroundColor(this.accent).fontColor(onAccentColor(this.accent)).onClick(() => this.add())
        }
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
  }
  build() {
    Scroll(this.scroller) {
      Column({space:14}) {
        Stack({ alignContent: Alignment.BottomStart }) {
          Canvas(this.canvas).height(98).width('100%').onReady(() => this.preview(this.accent))
          Row() {
            Text('浅色').fontSize(14).fontWeight(FontWeight.Medium).layoutWeight(1)
              .fontColor(mixHex('#13212B', this.accent, 0.20)).padding({ left: 12 })
            Text('深色').fontSize(14).fontWeight(FontWeight.Medium).layoutWeight(1)
              .fontColor(mixHex('#F5F9FF', this.accent, 0.14)).padding({ left: 12 })
          }.width('100%').padding({ bottom: 10 }).hitTestBehavior(HitTestMode.Transparent)
        }.width('100%').height(98).borderRadius(24).clip(true)
        MaterialCard({cardPadding:14,cardMaterialEnabled:false}) {
          Column({space:8}) {
            Text('预设主题色').fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.ink)
            Row() {
              ForEach(ACCENT_PRESETS,(item:AccentPreset) => {
                Column() { this.swatch(item.label,item.value,item.key) }.layoutWeight(1)
              },(item:AccentPreset) => item.key)
            }.width('100%')
          }.alignItems(HorizontalAlign.Start).width('100%')
        }
        MaterialCard({cardPadding:14,cardMaterialEnabled:false}) {
          Column({space:10}) {
            Text('自定义主题色').fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.ink)
            Flex({wrap:FlexWrap.Wrap}) {
              ForEach(this.custom,(hex:string) => {
                Stack({alignContent:Alignment.TopEnd}) {
                  this.swatch('#'+hex,'#'+hex,'custom')
                  Button('×', {stateEffect:false}).hoverEffect(HoverEffect.None).width(25).height(25).padding(0).fontSize(16)
                    .accessibilityText('删除 #'+hex).onClick(() => this.remove(hex))
                }.width(88)
              },(hex:string) => hex)
              Button('＋ 新增',{buttonStyle:ButtonStyleMode.TEXTUAL,stateEffect:false}).hoverEffect(HoverEffect.None).height(66)
                .onClick(() => {this.input=''; this.adding=true;})
            }
          }.alignItems(HorizontalAlign.Start).width('100%')
        }
        ExpressiveBentoCard({ cardPadding: 16, onOpen: this.onOpenAbout }) {
          Row({ space: 12 }) {
            AboutFlowerMark({ markSize: 44, sprout: true, ink: this.accent,
              fill: new ExpressiveTokens(this.accent, this.dark).primaryContainer })
            Column({ space: 4 }) {
              Text('关于').fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.ink)
              Text() {
                Span($r('app.string.app_name'))
                if (this.versionName) { Span(' · v' + this.versionName) }
              }.fontSize(12).fontColor(this.muted)
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor([this.ink])
              .padding(8).borderRadius(18).backgroundColor(withAlpha(this.accent, 0.12))
          }.width('100%')
        }
      }.width('100%').padding({left:16,right:16,top:this.topInset,bottom:this.bottomInset})
    }.height('100%').width('100%').scrollBar(BarState.Off).align(Alignment.Top).edgeEffect(EdgeEffect.None)
    .bindSheet($$this.adding,this.inputSheet(),{height:SheetSize.FIT_CONTENT,showClose:false,dragBar:false,
      backgroundColor:immersiveMaterialUsable() ? undefined : Color.Transparent,
      keyboardAvoidMode:SheetKeyboardAvoidMode.RESIZE_ONLY})
  }
}
