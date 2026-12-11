import { FrameCallback, LengthMetrics, UIContext } from '@kit.ArkUI';

export class ListLayoutFrame extends FrameCallback {
  private readonly action: () => void;

  constructor(action: () => void) {
    super();
    this.action = action;
  }

  onIdle(_timeLeft: number): void {
    this.action();
  }
}

export class ListRowAnchor {
  readonly key: string;
  readonly y: number;

  constructor(key: string, y: number) {
    this.key = key;
    this.y = y;
  }
}

export function placeListRow(scroller: Scroller, index: number, y: number): void {
  scroller.scrollToIndex(index, false, ScrollAlign.START, { extraOffset: LengthMetrics.vp(-y) });
}

export function visibleListRect(scroller: Scroller, index: number): RectResult {
  if (index >= 0) {
    try {
      return scroller.getItemRect(index);
    } catch (_error) {

    }
  }
  return { x: 0, y: 0, width: 0, height: 0 };
}

export function listAnchorResidual(actual: number, desired: number): number {
  const delta = actual - desired;
  return Math.abs(delta) > 1 ? delta : 0;
}

export class MessageListPosition {
  private first: number = 0;
  private last: number = -1;
  private generation: number = 0;
  private anchors: ListRowAnchor[] = [];

  indices(first: number, last: number): void {
    this.first = first;
    this.last = last;
  }

  cancel(): void {
    this.generation++;
    this.anchors = [];
  }

  capture(scroller: Scroller, keys: string[], minimumY: number): void {
    this.anchors = [];
    for (let index = Math.max(2, this.first); index <= Math.min(keys.length + 1, this.last)
      && this.anchors.length < 3; index++) {
      const rect = visibleListRect(scroller, index);
      if (rect.height > 0 && rect.y + rect.height > minimumY) {
        this.anchors.push(new ListRowAnchor(keys[index - 2], rect.y));
      }
    }
  }

  restore(context: UIContext, scroller: Scroller, keys: string[]): void {
    const anchors = this.anchors;
    if (anchors.length === 0) {
      return;
    }
    this.anchors = [];
    const generation = ++this.generation;
    for (const anchor of anchors) {
      const index = keys.indexOf(anchor.key) + 2;
      if (index < 2) {
        continue;
      }
      context.postFrameCallback(new ListLayoutFrame((): void => {
        this.align(context, scroller, generation, index, anchor.y, 3);
      }));
      break;
    }
  }

  private align(context: UIContext, scroller: Scroller, generation: number, index: number, y: number, tries: number): void {
    if (generation !== this.generation || tries <= 0) {
      return;
    }
    const rect = visibleListRect(scroller, index);
    if (rect.height > 0) {
      const delta = listAnchorResidual(rect.y, y);
      if (delta !== 0) {
        scroller.scrollBy(0, delta);
      }
    } else {
      placeListRow(scroller, index, y);
      context.postFrameCallback(new ListLayoutFrame((): void => {
        this.align(context, scroller, generation, index, y, tries - 1);
      }));
    }
  }
}
