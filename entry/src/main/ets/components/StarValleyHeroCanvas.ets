import { ValleyCanvas, disc, star } from './ValleyCanvas';
import { ExpressiveTokens, mixHex } from '../utils/DesignTokens';
import { Haptic } from '../utils/Haptic';

@Component
export struct StarValleyHeroCanvas {
  @StorageProp('accentColor') @Watch('paintMark') accent: string = '#0A59F7';
  @StorageProp('isDarkMode') dark: boolean = false;
  @Prop active: boolean = true;
  @Prop scrollY: number = 0;
  @Prop counts: string = '';
  private mark = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private paintMark(): void {
    this.mark.clearRect(0, 0, 14, 14);
    star(this.mark, 7, 7, 6, 4, this.accent);
  }
  private tapX: number = 0;
  private tapY: number = 0;
  private tappedAt: number = -1000;

  private sky(c: CanvasRenderingContext2D, w: number, h: number, t: number): void {
    const grad = c.createLinearGradient(0, 0, 0, h);
    grad.addColorStop(0, mixHex(this.dark ? '#0D192E' : '#CFE8FF', this.accent, this.dark ? 0.22 : 0.18));
    grad.addColorStop(0.62, this.dark ? '#1B2D4F' : '#EEF7FF');
    grad.addColorStop(1, this.dark ? '#2B3F66' : '#FFF8EC');
    c.fillStyle = grad; c.fillRect(0, 0, w, h);
    c.save(); c.translate(w * 0.82, h * 0.25);
    if (this.dark) {
      c.fillStyle = '#FFF2CA'; c.beginPath(); c.arc(0, 0, 19, 0.28, 4.45);
      c.bezierCurveTo(-12, 1, 2, 15, 18, 5); c.fill();
    } else {
      c.rotate(t * 0.035); c.globalAlpha = 0.10;
      for (let i = 0; i < 6; i++) {
        c.rotate(Math.PI / 3); c.beginPath(); c.moveTo(0, 0); c.lineTo(160, 8); c.lineTo(160, 25);
        c.fillStyle = '#FFF7C8'; c.fill();
      }
      disc(c, 0, 0, 48 + 5 * Math.sin(t + 1), '#FFE7A2'); c.globalAlpha = 0.23;
      disc(c, 0, 0, 34 + 3 * Math.sin(t), '#FFF4C7'); c.globalAlpha = 1;
      disc(c, 0, 0, 22, '#FFF8DE');
    }
    c.restore();
    if (this.dark) {
      for (let i = 0; i < 2; i++) {
        const shift = 12 * Math.sin(t * 0.7 + i);
        const glow = c.createLinearGradient(0, 0, w, 0);
        glow.addColorStop(0, this.accent); glow.addColorStop(1, '#88E4D4');
        c.fillStyle = glow; c.globalAlpha = 0.16; c.beginPath(); c.moveTo(0, 70 + i * 14);
        c.bezierCurveTo(w * 0.32, shift, w * 0.64, 78, w, 24 + shift);
        c.bezierCurveTo(w * 0.63, 105, w * 0.30, shift + 3, 0, 76 + i * 14); c.fill();
      }
      for (let i = 0; i < 14; i++) {
        c.globalAlpha = 0.6 + 0.35 * Math.sin(t + i);
        star(c, w * ((i * 37 + 7) % 97) / 98, 12 + (i * 19) % 79, 1.6 + i % 3, 4, '#FFF9DE');
      }
      c.globalAlpha = 1;
    }
  }
  private hill(c: CanvasRenderingContext2D, w: number, h: number, y: number, phase: number, ink: string): void {
    c.beginPath(); c.moveTo(0, y);
    c.bezierCurveTo(w * 0.24, y - phase, w * 0.42, y + phase, w * 0.57, y + 3);
    c.bezierCurveTo(w * 0.78, y - phase, w * 0.86, y - 8, w, y + 3);
    c.lineTo(w, h); c.lineTo(0, h); c.closePath(); c.fillStyle = ink; c.fill();
  }
  private village(c: CanvasRenderingContext2D, w: number, y: number, t: number): void {
    c.save(); c.translate(w * 0.77, y);
    c.fillStyle = this.dark ? '#506882' : '#EEDAB8'; c.fillRect(-18, -14, 23, 16);
    c.fillStyle = this.dark ? '#394860' : '#B28278'; c.beginPath(); c.moveTo(-21,-14);
    c.lineTo(-7,-25); c.lineTo(8,-14); c.fill();
    c.save(); c.shadowBlur = this.dark ? 9 : 0; c.shadowColor = '#FFD57E';
    c.fillStyle = this.dark ? '#FFD57E' : '#749493'; c.fillRect(-13,-11,5,6); c.restore();
    c.translate(24, -22); c.fillStyle = this.dark ? '#85999E' : '#EEE0C5';
    c.beginPath(); c.moveTo(-2,0); c.lineTo(-5,24); c.lineTo(5,24); c.lineTo(2,0); c.fill();
    c.rotate(t * 0.55);
    for (let i = 0; i < 4; i++) {
      c.rotate(Math.PI / 2); c.beginPath(); c.moveTo(0,0); c.lineTo(3,-18); c.lineTo(-2,-17);
      c.lineTo(-1,-4); c.fillStyle = this.dark ? '#C4CECC' : '#A98464'; c.fill();
    }
    disc(c,0,0,2,'#927C69'); c.restore();
  }
  private tree(c: CanvasRenderingContext2D, x: number, y: number, t: number): void {
    c.save(); c.translate(x,y); c.strokeStyle = this.dark ? '#466880' : '#927D66'; c.lineCap = 'round';
    c.lineWidth = 5; c.beginPath(); c.moveTo(0,0); c.quadraticCurveTo(5,-18,-1,-51); c.stroke();
    c.lineWidth = 3; c.beginPath(); c.moveTo(1,-20); c.quadraticCurveTo(-10,-30,-16,-39);
    c.moveTo(1,-32); c.quadraticCurveTo(13,-39,19,-48); c.stroke();
    for (let i = 0; i < 5; i++) {
      const px = (i - 2) * 11; const py = -47 - 13 * Math.sin(i * Math.PI / 4);
      const leaf = c.createLinearGradient(px,py-18,px,py+18);
      leaf.addColorStop(0, this.dark ? '#85C4BD' : '#AAD9AD'); leaf.addColorStop(1, this.dark ? '#387F85' : '#69AB90');
      c.fillStyle = leaf; c.beginPath(); c.arc(px,py,16 + i % 2 * 3,0,Math.PI*2); c.fill();
    }
    for (let i = 0; i < 6; i++) {
      star(c,(i-2.5)*9,-45-(i*13)%25+2*Math.sin(t*1.4+i),4+i%2,4,'#FFF2B9');
    }
    c.restore();
  }
  private scene(c: CanvasRenderingContext2D, t: number, offset: number): void {
    const w = c.width; const h = c.height;
    const dy = Math.min(180, Math.max(0, offset));
    this.sky(c,w,h,t);
    this.hill(c,w,h,h*0.57+dy*0.10,34,this.dark?'#324E6F':'#B9D8D0');
    const mid = h*0.68+dy*0.22;
    this.hill(c,w,h,mid,27,this.dark?'#305868':'#8FC4AD');
    this.village(c,w,mid-17,t);
    const near = h*0.80+dy*0.34;
    this.hill(c,w,h,near,-26,this.dark?'#234B53':'#77B69B');
    this.tree(c,w*0.20,near+4,t);
    for (let i=0;i<10;i++) {
      disc(c,w*((i*17+5)%100)/100,near+13+(i*9)%23,2+i%2,['#FFE3EF','#FFF0AB','#DED8FA'][i%3]);
    }
    for (let i=0;i<16;i++) {
      const y = h - ((i*29+t*(5+i%5))%h);
      const x = ((i*37+t*4+7*Math.sin(t+i))%w+w)%w;
      c.globalAlpha = 0.72*Math.min(1,y/22,(h-y)/18);
      if (i%2 === 0) { star(c,x,y,2.8,4,'#FFF5CB'); }
      else {
        c.fillStyle='#F9D9E4'; c.beginPath(); c.moveTo(x,y-3);
        c.bezierCurveTo(x+5,y-1,x+2,y+6,x,y+3); c.quadraticCurveTo(x-2,y+1,x,y-3); c.fill();
      }
    }
    c.globalAlpha = 1;
    const age = (Date.now()-this.tappedAt)/520;
    if (age >= 0 && age < 1) {
      const ease = 1-(1-age)*(1-age); const radius = 6+40*ease;
      c.save(); c.translate(this.tapX,this.tapY); c.rotate(ease*0.6); c.globalAlpha=0.75*(1-age);
      c.lineWidth=1.8; star(c,0,0,radius,8,'#FFFFFF',true);
      c.beginPath(); c.arc(0,0,radius*0.78,0,Math.PI*2); c.lineWidth=0.8; c.stroke();
      for (let i=0;i<6;i++) { c.rotate(Math.PI/3); star(c,radius*1.25,0,3,4,'#FFF1B4'); }
      c.restore();
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      ValleyCanvas({ active: this.active, parallax: this.scrollY, revision: this.accent+this.dark,
        draw: (c,t,offset) => this.scene(c,t,offset) })
      Column({ space: 3 }) {
        Row({ space: 5 }) {
          Canvas(this.mark).width(14).height(14).onReady(() => this.paintMark())
          Text('万象图鉴').fontSize(12).fontWeight(FontWeight.Medium).fontColor(this.dark?'#EDF7F6':'#224841')
        }.padding({ left: 10, right: 10, top: 5, bottom: 5 }).borderRadius(18)
        .backgroundColor(new ExpressiveTokens(this.accent,this.dark).primaryContainer)
        Blank()
        Text('谷地总览').fontSize(26).fontWeight(FontWeight.Bold).fontColor(this.dark?'#F1FFF9':'#143D36')
        Text(this.counts).fontSize(11).fontColor(this.dark?'#F6FFFD':'#183D36').fontWeight(FontWeight.Medium)
          .padding({ left: 9, right: 9, top: 4, bottom: 4 }).borderRadius(12)
          .backgroundColor(this.dark?'#B3264C52':'#CDE7F6EB')
      }.alignItems(HorizontalAlign.Start).padding(16).height('100%').hitTestBehavior(HitTestMode.Transparent)
    }.width('100%').height(216).borderRadius(32).clip(true).hoverEffect(HoverEffect.None)
    .border({ width: 1, color: new ExpressiveTokens(this.accent,this.dark).outlineSoft, radius: 32 })
    .onClick((event: ClickEvent) => {
      this.tapX = event.x; this.tapY = event.y; this.tappedAt = Date.now(); Haptic.light();
    })
  }
}
