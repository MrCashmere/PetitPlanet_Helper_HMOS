import { curves } from '@kit.ArkUI';
import { ExpressiveTokens } from '../utils/DesignTokens';
import { NO_PRESS_TINT_THEME } from '../utils/SystemMaterial';
import { pageEnterPendingMs } from '../utils/PageEnter';
import { star } from './ValleyCanvas';

@Component
export struct ExpressiveWaveDivider {
  @StorageProp('accentColor') @Watch('paint') accent: string = '#0A59F7';
  private c = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private paint(): void {
    const c=this.c; c.clearRect(0,0,c.width,c.height); c.strokeStyle=this.accent; c.globalAlpha=0.30;
    c.lineWidth=1.6; c.beginPath(); c.moveTo(0,6);
    for (let x=1;x<=c.width;x++) { c.lineTo(x,6+2.4*Math.sin(x*Math.PI/12)); } c.stroke();
  }
  build() { Canvas(this.c).width('100%').height(12).onReady(() => this.paint()) }
}
@Component
export struct ExpressiveWavyRing {
  @Prop @Watch('paint') progress: number = 0;
  @StorageProp('accentColor') @Watch('paint') accent: string = '#0A59F7';
  private c = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private arc(fraction: number): void {
    const c=this.c; c.beginPath();
    for (let i=0;i<=100;i++) {
      const a=i*fraction*Math.PI/50-Math.PI/2; const r=18+0.8*Math.cos(a*12);
      const x=22+r*Math.cos(a); const y=22+r*Math.sin(a);
      if (i===0) { c.moveTo(x,y); } else { c.lineTo(x,y); }
    }
    c.stroke();
  }
  private paint(): void {
    const c=this.c; c.clearRect(0,0,44,44); c.strokeStyle=this.accent; c.lineWidth=3;
    c.lineCap='round'; c.globalAlpha=0.14; this.arc(1); c.globalAlpha=1;
    if (this.progress>0) { this.arc(Math.min(this.progress,1)); }
  }
  build() {
    Stack() {
      Canvas(this.c).width(44).height(44).onReady(() => this.paint())
      Text(Math.round(this.progress*100)+'%').fontSize(9).fontWeight(FontWeight.Bold)
    }.width(44).height(44)
  }
}
@Component
export struct ExpressiveBentoCard {
  @StorageProp('accentColor') accent: string = '#0A59F7';
  @StorageProp('isDarkMode') dark: boolean = false;
  @Prop single: boolean = false;
  @Prop ordinal: number = 1;
  @Prop cardPadding: number = 14;
  @State private pressed: boolean = false;
  @State private entered: boolean = false;
  @BuilderParam content: () => void;
  onOpen: () => void = () => {};
  build() {
    WithTheme({ theme: NO_PRESS_TINT_THEME }) {
      Stack() {
        this.content()
      }.width('100%').padding(this.single?18:this.cardPadding).hoverEffect(HoverEffect.None)
      .backgroundColor(new ExpressiveTokens(this.accent,this.dark).cardSurface)
      .border({width:1,color:new ExpressiveTokens(this.accent,this.dark).outlineSoft})
      .borderRadius(this.pressed?18:(this.single?28:26)).clip(true)
      .scale({ x: this.pressed?0.968:(this.entered?1:0.95), y: this.pressed?0.968:(this.entered?1:0.95) })
      .opacity(this.entered?1:0).translate({y:this.entered?0:16})
      .onAppear(() => {
        if (pageEnterPendingMs() === 0) { this.entered = true; return; }
        this.getUIContext().animateTo({delay:45*this.ordinal,curve:curves.interpolatingSpring(0,1,240,22)},
          () => { this.entered=true; });
      })
      .onTouch(event => {
        if (event.type!==TouchType.Move) {
          this.getUIContext().animateTo({curve:curves.interpolatingSpring(0,1,340,24)},
            () => { this.pressed=event.type===TouchType.Down; });
        }
      }).onClick(() => this.onOpen())
    }
  }
}
@Component
export struct StarburstCopyEffect {
  @StorageProp('appForeground') @Watch('pause') foreground: boolean = false;
  @Prop @Watch('burst') trigger: number = 0;
  @StorageProp('accentColor') accent: string = '#0A59F7';
  private c = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private timer: number = -1;
  private stop(): void { if (this.timer>=0) { clearInterval(this.timer); this.timer=-1; } }
  private pause(): void {
    if (!this.foreground) {
      this.stop();
      this.c.clearRect(0, 0, this.c.width, this.c.height);
    }
  }
  private burst(): void {
    this.stop();
    this.c.clearRect(0, 0, this.c.width, this.c.height);
    if (this.trigger <= 0 || !this.foreground) { return; }
    const started = Date.now();
    this.timer=setInterval(() => {
      const c=this.c; const p=Math.min(1,(Date.now()-started)/420);
      c.clearRect(0,0,c.width,c.height);
      if (p>=1) { this.stop(); return; }
      c.globalAlpha=1-p;
      for (let i=0;i<6;i++) {
        const a=i*Math.PI/3-0.25;
        star(c,c.width/2+Math.cos(a)*(18+22*p),c.height/2+Math.sin(a)*(8+14*p),4*(1-p),4,this.accent);
      }
    },20);
  }
  aboutToDisappear(): void { this.stop(); }
  build() { Canvas(this.c).width(94).height(48).hitTestBehavior(HitTestMode.None) }
}
