import { UIContext } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import nativeGlass from 'libentry.so';
import { DOCK_LEVEL_DEFAULT, dockGlassLevel } from '../models/HomeTabs';
import { DockIndicatorTransform } from './HomeDockMotion';

const SAMPLE_MARGIN_VP: number = 40;

interface DockPixels {
  width: number;
  height: number;
  bgra: boolean;
  pixels: ArrayBuffer;
}

interface DockSnapshot {
  x: number;
  y: number;
  density: number;
  tabsWidth: number;
  page?: DockPixels;
  tabs?: DockPixels;
}

export function dockGlassUniforms(centerX: number, centerY: number, width: number, height: number,
  density: number, level: number): number[] {
  const mix: number = dockGlassLevel(level) / 2;
  return [centerX, centerY, width * density, height * density,
    (2.5 + 0.75 * mix) * density, (14 - 4 * mix) * density, 1 + 1.5 * mix, 1 - 0.18 * mix];
}

export class DockGlassController extends XComponentController {
  private surface: string = '';
  private lens: Object | undefined = undefined;
  private snapshot: DockSnapshot | undefined = undefined;
  private sequence: number = 0;
  private busy: boolean = false;
  private pending: boolean = false;
  private uploaded: boolean = false;
  private level: number = DOCK_LEVEL_DEFAULT;
  private ready: (value: boolean) => void;
  private geometry: () => DockIndicatorTransform;

  constructor(ready: (value: boolean) => void, geometry: () => DockIndicatorTransform) {
    super();
    this.ready = ready;
    this.geometry = geometry;
  }

  onSurfaceCreated(surfaceId: string): void {
    this.surface = surfaceId;
    this.redraw();
  }

  onSurfaceChanged(surfaceId: string, _rect: SurfaceRect): void {
    if (surfaceId === this.surface) {
      this.redraw();
    }
  }

  onSurfaceDestroyed(surfaceId: string): void {
    if (this.surface === surfaceId) {
      this.dispose();
    }
  }

  dispose(): void {
    this.surface = '';
    this.end();
    this.release();
  }

  private release(): void {
    if (this.lens) {
      nativeGlass.releaseDockLens(this.lens);
      this.lens = undefined;
      this.uploaded = false;
    }
  }

  end(): void {
    this.sequence++;
    this.snapshot = undefined;
    this.pending = false;
    this.ready(false);
    this.clearSnapshot();
  }

  private async clearSnapshot(): Promise<void> {
    if (this.busy || !this.surface || !this.lens || !this.uploaded) {
      return;
    }
    this.busy = true;
    this.uploaded = false;
    const lens: Object = this.lens;
    try {
      const ok: boolean = await nativeGlass.clearDockLens(lens);
      if (!ok && lens === this.lens) {
        this.release();
      }
    } catch (_) {
      this.release();
    } finally {
      this.finishFrame();
    }
  }

  private finishFrame(): void {
    this.busy = false;
    if (this.pending) {
      this.pending = false;
      this.redraw();
    } else if (!this.snapshot) {
      this.clearSnapshot();
    }
  }

  private async capture(request: Promise<image.PixelMap>, token: number): Promise<DockPixels | undefined> {
    const map = await request;
    try {
      if (token !== this.sequence) {
        return undefined;
      }
      const info = map.getImageInfoSync();
      const width: number = info.size.width;
      const height: number = info.size.height;
      const bgra: boolean = info.pixelFormat === image.PixelMapFormat.BGRA_8888;
      if ((!bgra && info.pixelFormat !== image.PixelMapFormat.RGBA_8888) || width <= 0 || height <= 0 ||
        width * height > 4194304 || map.getPixelBytesNumber() !== width * height * 4) {
        return undefined;
      }
      const pixels = new ArrayBuffer(width * height * 4);
      await map.readPixelsToBuffer(pixels);
      return { width: width, height: height, bgra: bgra, pixels: pixels };
    } catch (_) {
      return undefined;
    } finally {
      await map.release();
    }
  }

  async begin(ui: UIContext, dockId: string, sourceId: string, tabsId: string, level: number): Promise<void> {
    this.end();
    this.level = level;
    const token: number = this.sequence;
    try {
      const utils = ui.getComponentUtils();
      const source = utils.getRectangleById(sourceId);
      const host = utils.getRectangleById(dockId);
      const density: number = ui.vp2px(1);
      const x: number = host.windowOffset.x - source.windowOffset.x;
      const y: number = host.windowOffset.y - source.windowOffset.y + host.size.height / 2;
      const margin: number = SAMPLE_MARGIN_VP * density;
      const left: number = Math.max(0, Math.floor(x - margin));
      const right: number = Math.min(Math.floor(source.size.width), Math.ceil(x + host.size.width + margin));
      const top: number = Math.max(0, Math.floor(y - host.size.height / 2 - margin));
      const bottom: number = Math.min(Math.floor(source.size.height), Math.ceil(y + host.size.height / 2 + margin));
      if (host.size.width <= 0 || host.size.height <= 0 || x < left || y < top || y >= bottom ||
        right <= left || bottom <= top || (right - left) * (bottom - top) > 4194304) {
        return;
      }
      const camera = ui.getComponentSnapshot();
      const layers = await Promise.all([
        this.capture(camera.get(sourceId, { region: { left: left, right: right, top: top, bottom: bottom } }), token),
        this.capture(camera.get(tabsId), token)
      ]);
      const page = layers[0];
      const tabs = layers[1];
      if (token !== this.sequence || !page || !tabs || page.width !== right - left || page.height !== bottom - top ||
        Math.abs(tabs.width - host.size.width) > 2 || tabs.height > host.size.height + 2) {
        return;
      }
      this.snapshot = { x: x - left, y: y - top, density: density, tabsWidth: tabs.width, page: page, tabs: tabs };
      this.redraw();
    } catch (_) {
      if (token === this.sequence) {
        this.end();
      }
    }
  }

  async redraw(): Promise<void> {
    const snap = this.snapshot;
    if (!snap || !this.surface) {
      return;
    }
    if (this.busy) {
      this.pending = true;
      return;
    }
    const token: number = this.sequence;
    this.busy = true;
    try {
      if (!this.lens) {
        this.lens = nativeGlass.createDockLens(this.surface);
      }
      const g = this.geometry();
      const uniforms = dockGlassUniforms(snap.x + g.centerX * snap.density, snap.y,
        g.renderWidth, g.renderHeight, snap.density, this.level);

      uniforms.push((g.centerX - g.panelOffsetX) * snap.density - snap.tabsWidth / 2,
        g.panelScaleX, g.panelScaleY, snap.density);
      const page = snap.page;
      const tabs = snap.tabs;
      snap.page = undefined;
      snap.tabs = undefined;
      const ok: boolean = await nativeGlass.drawDockLens(this.lens, uniforms, page?.pixels,
        page?.width ?? 0, page?.height ?? 0, page?.bgra ?? false, tabs?.pixels, tabs?.width ?? 0, tabs?.height ?? 0);
      if (!ok) {
        this.release();
        if (token === this.sequence) {
          this.end();
        }
      } else if (this.lens) {
        this.uploaded = true;
        if (token === this.sequence) {
          this.ready(true);
        }
      }
    } catch (_) {
      this.release();
      if (token === this.sequence) {
        this.end();
      }
    } finally {
      this.finishFrame();
    }
  }
}
