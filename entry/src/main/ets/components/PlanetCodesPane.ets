import { pasteboard } from '@kit.BasicServicesKit';
import { LengthMetrics, curves } from '@kit.ArkUI';
import { PlanetCode, PLANET_CODES } from '../models/PlanetCodes';
import { PlanetCodeStore } from '../storage/PlanetCodeStore';
import { TOP_TAB_AVOID_HEIGHT, topTabScrollAnchor } from './FloatingTopTabMotion';
import { FloatingTopTabOverlay } from './FloatingTopTabBar';
import { planetTabs } from './PlanetGuideLayout';
import { MaterialCard } from './MaterialCard';
import { SelectChip } from './SelectChip';
import { StarburstCopyEffect } from './ExpressiveDecor';
import { EmptyState } from './StateViews';
import { Haptic } from '../utils/Haptic';
import { onAccentColor, withAlpha } from '../utils/DesignTokens';

@Component
export struct PlanetCodesPane {
  @Prop collapsedTopInset: number = -1;
  @State private scrollY: number = 0;
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 80;
  initialCode: string = '';
  scroller: Scroller = new Scroller();
  @StorageProp('accentColor') accent: string = '#0A59F7';
  @StorageProp('primaryInk') ink: string = '#1A1A1A';
  @StorageProp('usedCodes') used: string[] = [];
  @StorageProp('codeNowMs') codeNowMs: number = Date.now();
  @State region: string = '全部';
  @State filter: string = '未过期';
  @State focus: string = '';
  @State copied: string = '';
  @State serial: number = 0;
  @StorageProp('settingsRevision') @Watch('onSettingsRecovered') settingsRevision: number = 0;
  @State private marksReady: boolean = false;
  private retryTimer: number = -1;
  private resetTimer: number = -1;
  private alive: boolean = false;
  aboutToAppear(): void {
    this.alive = true; this.focus = this.initialCode;
    this.refreshMarks();
  }
  private onSettingsRecovered(): void {
    if (this.alive) { this.refreshMarks(); }
  }
  private refreshMarks(retry: boolean = true): void {
    clearTimeout(this.retryTimer);
    const used = PlanetCodeStore.used();
    this.marksReady = PlanetCodeStore.ready();
    if (this.marksReady) {
      AppStorage.setOrCreate('usedCodes', used);
    } else if (retry) {
      this.retryTimer = setTimeout((): void => {
        if (this.alive) { this.refreshMarks(false); }
      }, 500);
    }
  }
  aboutToDisappear(): void {
    this.alive = false;
    clearTimeout(this.resetTimer);
    clearTimeout(this.retryTimer);
  }
  private selectedFilter(): string {
    if (this.focus && PLANET_CODES.some(row => row.code === this.focus && row.isExpired(this.codeNowMs))) {
      return '已过期';
    }
    return this.filter;
  }
  private rows(): PlanetCode[] {
    const filter = this.selectedFilter();
    return PLANET_CODES.filter(row => (this.focus === '' || this.focus === row.code) &&
      (this.region === '全部' || row.region === this.region) &&
      row.isExpired(this.codeNowMs) === (filter === '已过期') &&
      (filter !== '未标记' || !this.used.includes(row.code)) &&
      (filter !== '效期未确认' || !row.hasDeadline()) &&
      (filter !== '限时礼包' || row.hasDeadline()));
  }
  private unused(forExport: boolean = true): string[] {
    if (!this.marksReady) { return []; }
    const now = forExport ? Date.now() : this.codeNowMs;
    return this.rows().filter(row => !row.isExpired(now) && !this.used.includes(row.code) &&
      (!forExport || !PlanetCodeStore.marking(row.code))).map(row => row.code);
  }
  private async copy(text: string, key: string): Promise<void> {
    if (!text.length) { return; }
    try {
      await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN,text));
      if (!this.alive) { return; }
      Haptic.light(); clearTimeout(this.resetTimer);
      this.getUIContext().animateTo({curve:curves.interpolatingSpring(0,1,240,22)}, () => {
        this.copied = key; this.serial++;
      });
      this.resetTimer=setTimeout(() => { this.copied=''; },1250);
    } catch (_) {
      if (!this.alive) { return; }
      try {
        this.getUIContext().getPromptAction().showToast({message:'复制失败，请重试'});
      } catch (_) {}
    }
  }
  private toggleUsed(code: string): void {
    if (!this.marksReady) {
      this.refreshMarks();
      return;
    }
    PlanetCodeStore.toggle(code, !this.used.includes(code)).catch((): void => {
      if (!this.alive) { return; }
      try {
        this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
      } catch (_) {}
    });
  }
  @Builder
  private badge(text: string, color: string) {
    Text(text).fontSize(11).fontColor(this.ink).padding({left:7,right:7,top:3,bottom:3})
      .backgroundColor(withAlpha(color,0.18)).borderRadius(12)
  }
  @Builder
  private card(row: PlanetCode) {
    MaterialCard({cardRadius:18,cardPadding:14,cardMaterialEnabled:false,cardOpacity:this.used.includes(row.code)?0.72:1}) {
      Column({space:9}) {
        Flex({
          wrap: FlexWrap.Wrap,
          alignItems: ItemAlign.Center,
          space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(6) }
        }) {
          Text(row.code).fontFamily('monospace').fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.ink)
          this.badge(row.region,this.accent)
          if (row.isExpired(this.codeNowMs)) { this.badge('已过期','#D94848') }
          this.badge(row.expiry,row.hasDeadline() ? '#D98A00' : this.ink)
        }
        Row({space:8}) {
          Text(row.reward).fontSize(14).fontColor(this.ink).layoutWeight(1)
          this.badge(row.tag,this.accent)
        }.width('100%')
        Row() {
          SelectChip({label:this.used.includes(row.code)?'已使用':'标记已用',selected:this.used.includes(row.code),
            fontSize:12,materialEnabled:false,onSelect:() => this.toggleUsed(row.code)})
          Blank()
          Stack() {
            Button(this.copied===row.code?'已复制':'复制').height(32).fontSize(13)
              .fontColor(onAccentColor(this.accent)).backgroundColor(this.accent)
              .scale({x:this.copied===row.code?1.05:1,y:this.copied===row.code?1.05:1})
              .onClick(() => this.copy(row.code,row.code))
            StarburstCopyEffect({trigger:this.copied===row.code?this.serial:0})
          }.height(40)
        }.width('100%')
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
  }
  build() {
    Stack({alignContent:Alignment.Top}) {
      List({scroller:this.scroller,space:10}) {
        ListItem() { Column().height(this.topInset + TOP_TAB_AVOID_HEIGHT) }
        ListItem() {
          Column({space:8}) {
            Scroll() {
              Row({space:6}) {
                ForEach(['未过期','已过期','效期未确认','限时礼包','未标记'], (word:string) => {
                  SelectChip({label:word,selected:this.selectedFilter()===word,materialEnabled:false,
                    onSelect:() => { this.filter=word; this.focus=''; }})
                })
              }
            }.scrollable(ScrollDirection.Horizontal).align(Alignment.Start).scrollBar(BarState.Off).width('100%')
            Row({space:8}) {
              Text('共 '+this.rows().length+' 条').fontSize(13).fontColor(this.ink)
              if (this.focus.length) {
                Button(this.focus+' ×',{buttonStyle:ButtonStyleMode.TEXTUAL}).fontSize(12).onClick(() => {this.focus='';})
              }
              Blank()
              if (this.selectedFilter() !== '已过期') {
                Button(this.copied==='batch'?'已复制':'复制未用',{buttonStyle:ButtonStyleMode.TEXTUAL})
                  .enabled(!this.marksReady || this.unused(false).length > 0).onClick(() => {
                    if (!this.marksReady) { this.refreshMarks(); return; }
                    this.copy(this.unused().join('\n'), 'batch');
                  })
              }
            }.width('100%')
          }
        }
        ForEach(this.rows(), (row:PlanetCode) => { ListItem() { this.card(row) } }, (row:PlanetCode) => row.code)
        if (!this.rows().length) { ListItem() { EmptyState({title:'没有匹配兑换码'}) } }
        ListItem() { Column().height(this.bottomInset) }
      }.width('100%').height('100%').scrollBar(BarState.Off)
      .padding({left:16,right:16}).edgeEffect(EdgeEffect.None)
      .onDidScroll(() => { this.scrollY = Math.max(0, this.scroller.currentOffset().yOffset); })
      FloatingTopTabOverlay({
        options: planetTabs(['全部','国服','国际服']), selectedKey: this.region,
        topAnchor: topTabScrollAnchor(this.topInset, this.collapsedTopInset, this.scrollY),
        onSelect: (key: string) => {
          this.region = key; this.focus = ''; this.scrollY = 0; this.scroller.scrollEdge(Edge.Top);
        }
      })
    }.width('100%').height('100%')
  }
}
