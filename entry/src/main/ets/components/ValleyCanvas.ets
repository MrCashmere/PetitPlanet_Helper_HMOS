type ClockListener = (dt: number) => void;

class ValleyCanvasClock {
  private listeners: Set<ClockListener> = new Set<ClockListener>();
  private timer: number = -1;
  private last: number = 0;

  subscribe(listener: ClockListener): void {
    this.listeners.add(listener);
    if (this.timer < 0) {
      this.last = Date.now();
      this.timer = setInterval((): void => {
        const now: number = Date.now();
        const dt: number = Math.min(80, Math.max(0, now - this.last)) / 1000;
        this.last = now;
        for (const callback of this.listeners) {
          callback(dt);
        }
      }, 33);
    }
  }

  unsubscribe(listener: ClockListener): void {
    this.listeners.delete(listener);
    if (this.listeners.size === 0 && this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }
}

const canvasClock: ValleyCanvasClock = new ValleyCanvasClock();

@Component
export struct ValleyCanvas {
  @Prop @Watch('sync') active: boolean = true;
  @Prop @Watch('paint') revision: string = '';
  @Prop parallax: number = 0;
  @StorageProp('appForeground') @Watch('sync') foreground: boolean = false;
  draw: (ctx: CanvasRenderingContext2D, time: number, offset: number) => void = () => {};
  private ctx = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private visible: boolean = false;
  private ready: boolean = false;
  private subscribed: boolean = false;
  private elapsed: number = 0;
  private readonly onTick: ClockListener = (dt: number): void => {
    if (!this.subscribed || !this.ready) { return; }
    this.elapsed += dt;
    this.paint();
  };

  private paint(): void {
    if (!this.ready) { return; }
    this.ctx.clearRect(0, 0, this.ctx.width, this.ctx.height);
    this.ctx.save();
    this.draw(this.ctx, this.elapsed, this.parallax);
    this.ctx.restore();
  }
  private sync(): void {
    if (this.ready && this.visible && this.active && this.foreground) {
      if (this.subscribed) { return; }
      this.subscribed = true;
      canvasClock.subscribe(this.onTick);
    } else if (this.subscribed) {
      this.subscribed = false;
      canvasClock.unsubscribe(this.onTick);
    }
  }
  aboutToDisappear(): void { this.ready = false; this.sync(); }
  build() {
    Canvas(this.ctx).width('100%').height('100%')
      .onReady(() => {
        this.ready = true;
        this.paint();
        this.sync();
      })
      .onVisibleAreaChange([0], (visible: boolean) => { this.visible = visible; this.sync(); })
  }
}

export function disc(c: CanvasRenderingContext2D, x: number, y: number, r: number, color: string): void {
  c.fillStyle = color;
  c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.fill();
}
export function star(c: CanvasRenderingContext2D, x: number, y: number, r: number,
  rays: number, ink: string, ring: boolean = false): void {
  c.beginPath();
  for (let i = 0; i < rays * 2; i++) {
    const a = Math.PI * i / rays - Math.PI / 2;
    const k = i % 2 === 0 ? r : r * (ring ? 0.67 : 0.28);
    const px = x + k * Math.cos(a);
    const py = y + k * Math.sin(a);
    if (i === 0) { c.moveTo(px, py); } else { c.lineTo(px, py); }
  }
  c.closePath();
  if (ring) { c.strokeStyle = ink; c.stroke(); } else { c.fillStyle = ink; c.fill(); }
}
