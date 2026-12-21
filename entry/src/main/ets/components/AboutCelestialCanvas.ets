import { pasteboard } from '@kit.BasicServicesKit';
import { ExpressiveTokens, mixHex, withAlpha } from '../utils/DesignTokens';
import { Haptic } from '../utils/Haptic';
import { StarburstCopyEffect } from './ExpressiveDecor';
import { ValleyCanvas, disc, star } from './ValleyCanvas';

const TURN = 2 * Math.PI;
const BURST_SECONDS = 0.6;

function flower(c: CanvasRenderingContext2D, radius: number, petals: number, phase: number, fill: string): void {
  c.fillStyle = fill;
  c.beginPath();
  for (let i = 0; i <= 120; i++) {
    const angle = TURN * i / 120;
    const r = radius * (0.90 + 0.10 * Math.cos(petals * angle + phase));
    const x = r * Math.cos(angle);
    const y = r * Math.sin(angle);
    if (i === 0) { c.moveTo(x, y); } else { c.lineTo(x, y); }
  }
  c.closePath();
  c.fill();
}

function sprout(c: CanvasRenderingContext2D, ink: string, leaf: string, time: number): void {
  c.strokeStyle = ink;
  c.lineCap = 'round';
  c.lineWidth = 3.2;
  c.beginPath();
  c.moveTo(0, 25);
  c.bezierCurveTo(-6, 10, 6, -2, 1, -19);
  c.stroke();
  const sway = Math.sin(time * 1.3) * 4 * Math.PI / 180;
  for (let side = -1; side <= 1; side += 2) {
    c.save();
    c.translate(0, side < 0 ? 11 : 4);
    c.scale(side, 1);
    c.rotate(side * sway);
    c.fillStyle = side < 0 ? leaf : ink;
    c.beginPath();
    c.moveTo(0, 0);
    c.bezierCurveTo(5, -13, 15, -15, 25, -15);
    c.bezierCurveTo(23, -4, 14, 4, 0, 0);
    c.fill();
    c.restore();
  }
  const glow = c.createRadialGradient(1, -21, 1, 1, -21, 20);
  glow.addColorStop(0, '#F8D578');
  glow.addColorStop(1, 'rgba(248,213,120,0)');
  c.fillStyle = glow;
  c.fillRect(-20, -42, 42, 42);
  star(c, 1, -21, 15, 4, ink);
  disc(c, 1, -21, 3.4, '#F8D578');
}

@Component
export struct AboutFlowerMark {
  @Prop markSize: number = 18;
  @Prop @Watch('paint') ink: string = '#0A59F7';
  @Prop @Watch('paint') fill: string = '#E5EEFF';
  @Prop sprout: boolean = false;
  private c = new CanvasRenderingContext2D(new RenderingContextSettings(true));

  private paint(): void {
    const c = this.c;
    if (!c.width || !c.height) { return; }
    c.clearRect(0, 0, c.width, c.height);
    c.save();
    c.translate(c.width / 2, c.height / 2);
    flower(c, c.width * 0.49, 8, 0, this.fill);
    if (this.sprout) {
      c.scale(c.width / 95, c.height / 95);
      sprout(c, this.ink, mixHex('#3FA77A', this.ink, 0.24), 0);
    } else {
      disc(c, 0, 0, c.width * 0.15, this.ink);
    }
    c.restore();
  }

  build() {
    Canvas(this.c).width(this.markSize).height(this.markSize).onReady(() => this.paint())
      .hitTestBehavior(HitTestMode.None)
  }
}

@Component
export struct AboutCelestialCanvas {
  @Prop active: boolean = false;
  @Prop version: string = '';
  @StorageProp('accentColor') accent: string = '#0A59F7';
  @StorageProp('isDarkMode') dark: boolean = false;
  @StorageProp('primaryInk') ink: string = '#1A1A1A';
  @State private copies: number = 0;
  private lastFrame: number = 0;
  private orbitTime: number = 0;
  private burstAt: number = -1;
  private tapX: number = 0;
  private tapY: number = 0;

  private sky(c: CanvasRenderingContext2D, x: number, y: number, palette: ExpressiveTokens): void {
    const sky = c.createRadialGradient(x, y, 4, x, y, Math.max(c.width * 0.67, c.height * 0.8));
    sky.addColorStop(0, this.dark ? '#0E1A30' : mixHex('#FFFFFF', this.accent, 0.14));
    sky.addColorStop(1, this.dark ? mixHex('#1E2F50', this.accent, 0.24) : palette.primaryContainer);
    c.fillStyle = sky;
    c.fillRect(0, 0, c.width, c.height);
  }

  private orbits(c: CanvasRenderingContext2D, ink: string): void {
    c.save();
    c.rotate(0.18 * this.orbitTime);
    c.strokeStyle = ink;
    c.lineWidth = 1;
    c.globalAlpha = 0.25;
    c.beginPath(); c.arc(0, 0, 84, 0, TURN); c.stroke();
    c.globalAlpha = 0.60;
    for (let i = 0; i < 24; i++) {
      const angle = TURN * i / 24;
      disc(c, 84 * Math.cos(angle), 84 * Math.sin(angle), i % 6 === 0 ? 2 : 1, ink);
    }
    c.globalAlpha = 1;
    for (let i = 0; i < 3; i++) {
      const angle = TURN * i / 3;
      star(c, 84 * Math.cos(angle), 84 * Math.sin(angle), 5, 4, i === 0 ? '#F8D578' : ink);
    }
    c.restore();
    c.save();
    c.rotate(-0.28 * this.orbitTime);
    c.strokeStyle = ink;
    c.globalAlpha = 0.50;
    c.setLineDash([3, 5]);
    c.beginPath(); c.arc(0, 0, 58, 0, TURN); c.stroke();
    c.setLineDash([]);
    for (let i = 0; i < 4; i++) {
      c.rotate(TURN / 4);
      c.fillStyle = ink;
      c.beginPath(); c.moveTo(58, -4); c.lineTo(61, 0); c.lineTo(58, 4); c.lineTo(55, 0); c.closePath(); c.fill();
    }
    c.restore();
  }

  private dust(c: CanvasRenderingContext2D, t: number, ink: string): void {
    c.save();
    for (let i = 0; i < 14; i++) {
      const x = ((i * 0.618 + 0.07) % 1) * c.width + 5 * Math.sin(t * 0.28 + i);
      const y = ((i * 0.381 + 0.12) % 1) * c.height + 7 * Math.cos(t * 0.22 + i);
      c.globalAlpha = 0.32 + 0.19 * Math.sin(t + i);
      if (i % 3 === 0) { star(c, x, y, 3, 4, ink); } else { disc(c, x, y, 1.5, ink); }
    }
    c.restore();
  }

  private shockwave(c: CanvasRenderingContext2D, progress: number, ink: string): void {
    const ease = 1 - (1 - progress) * (1 - progress);
    c.save();
    c.translate(this.tapX, this.tapY);
    c.rotate(0.28 * ease);
    c.globalAlpha = 1 - progress;
    c.lineWidth = 1.6;
    star(c, 0, 0, 9 + 46 * ease, 8, ink, true);
    star(c, 0, 0, 4 + 32 * ease, 8, '#F8D578', true);
    for (let i = 0; i < 10; i++) {
      const angle = TURN * i / 10;
      const radius = 14 + (44 + 6 * (i % 3)) * ease;
      star(c, radius * Math.cos(angle), radius * Math.sin(angle), 3.8 - 2 * ease, 4, i % 2 ? ink : '#F8D578');
    }
    c.restore();
  }

  private draw(c: CanvasRenderingContext2D, t: number): void {
    const p = Math.min(1, Math.max(0, (t - this.burstAt) / BURST_SECONDS));
    const decay = (1 - p) * (1 - p);
    this.orbitTime += Math.max(0, t - this.lastFrame) * (1 + 6 * decay);
    this.lastFrame = t;
    const palette = new ExpressiveTokens(this.accent, this.dark);
    const ink = mixHex(this.dark ? '#DBF6F6' : '#234657', this.accent, 0.32);
    const x = c.width / 2;
    const y = 93;
    this.sky(c, x, y, palette);
    this.dust(c, t, ink);
    c.save();
    c.translate(x, y);
    this.orbits(c, ink);
    const breathing = 1 + 0.025 * Math.sin(t * 1.1);
    flower(c, 47 * breathing, 10, t * 0.25, mixHex(palette.primaryContainer, this.accent, 0.25));
    const settle = Math.max(0, (p - 0.2) / 0.8);
    const spring = p <= 0.2 ? 1 + 0.12 * Math.sin(p * Math.PI / 0.4) :
      1 + 0.12 * Math.cos(settle * TURN) * Math.exp(-5 * settle) * (1 - settle);
    c.scale(spring, spring);
    sprout(c, ink, mixHex('#3FA77A', this.accent, 0.22), t);
    c.restore();
    if (p < 1) { this.shockwave(c, p, this.accent); }
  }

  private async copyVersion(): Promise<void> {
    let message: string = '已复制版本信息';
    try {
      await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.version));
      if (this.active) { this.copies++; }
    } catch (_) {
      message = '复制失败，请重试';
    }
    if (!this.active) { return; }
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (_) {}
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      ValleyCanvas({ active: this.active, revision: this.accent + this.dark,
        draw: (c, t) => this.draw(c, t) })
        .hoverEffect(HoverEffect.None)
        .onClick((event: ClickEvent) => {
          this.tapX = event.x; this.tapY = event.y; this.burstAt = this.lastFrame;
          Haptic.light();
        })
      Column({ space: 1 }) {
        Text($r('app.string.app_name')).fontSize(22).fontWeight(FontWeight.Bold).fontColor(this.ink)
          .hitTestBehavior(HitTestMode.None)
        Stack() {
          Button(this.version || '—', { type: ButtonType.Capsule, stateEffect: false })
            .height(32).fontSize(13).fontColor(this.ink).enabled(!!this.version)
            .backgroundColor(withAlpha(this.accent, 0.15)).hoverEffect(HoverEffect.None)
            .accessibilityText('复制版本信息 ' + this.version).onClick(() => this.copyVersion())
          if (this.active) { StarburstCopyEffect({ trigger: this.copies }) }
        }.height(42)
      }.padding({ bottom: 4 })
    }.width('100%').height(252).borderRadius(32).clip(true).hoverEffect(HoverEffect.None)
    .border({ width: 1, color: new ExpressiveTokens(this.accent, this.dark).outlineSoft })
  }
}

@Component
export struct AboutConstellationFooter {
  @Prop active: boolean = false;
  @StorageProp('accentColor') accent: string = '#0A59F7';

  private draw(c: CanvasRenderingContext2D, t: number): void {
    const x = c.width / 2;
    c.strokeStyle = withAlpha(this.accent, 0.36);
    c.lineWidth = 1;
    c.beginPath(); c.moveTo(x - 40, 22); c.quadraticCurveTo(x, 0, x + 40, 22); c.stroke();
    for (let i = 0; i < 3; i++) {
      c.globalAlpha = 0.50 + 0.28 * Math.sin(t * 1.4 + TURN * i / 3);
      star(c, x + (i - 1) * 40, i === 1 ? 11 : 22, i === 1 ? 4.5 : 3.2, 4, this.accent);
    }
  }

  build() {
    ValleyCanvas({ active: this.active, revision: this.accent, draw: (c, t) => this.draw(c, t) })
      .width('100%').height(36).hitTestBehavior(HitTestMode.None)
  }
}
