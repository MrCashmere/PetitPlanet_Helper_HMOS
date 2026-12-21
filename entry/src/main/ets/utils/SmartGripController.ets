import { motion } from '@kit.MultimodalAwarenessKit';
import { Logger } from './Logger';

export const SMART_GRIP_DEBOUNCE_MS: number = 260;
export const HOLDING_HAND_NOT_HELD: number = 0;
export const HOLDING_HAND_LEFT: number = 1;
export const HOLDING_HAND_RIGHT: number = 2;
export const HOLDING_HAND_BOTH: number = 3;
export const HOLDING_HAND_UNKNOWN: number = 16;

export function resolveHoldingHandTarget(status: number): boolean | null {
  if (status === HOLDING_HAND_LEFT) {
    return false;
  }
  if (status === HOLDING_HAND_RIGHT) {
    return true;
  }
  return null;
}

export class SmartGripController {
  private subscribed: boolean = false;
  private timer: number = -1;
  private onSideChanged?: (onRight: boolean) => void;

  private readonly listener = (status: motion.HoldingHandStatus): void => {
    if (this.onSideChanged === undefined) {
      return;
    }

    this.cancelPendingChange();
    const targetRight: boolean | null = resolveHoldingHandTarget(status);
    if (targetRight === null) {
      return;
    }
    this.timer = setTimeout((): void => {
      this.timer = -1;
      this.onSideChanged?.(targetRight);
    }, SMART_GRIP_DEBOUNCE_MS);
  };

  start(onSideChanged: (onRight: boolean) => void): boolean {
    if (this.subscribed) {
      this.onSideChanged = onSideChanged;
      return true;
    }
    if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
      this.onSideChanged = onSideChanged;
      try {
        motion.on('holdingHandChanged', this.listener);
        this.subscribed = true;
        return true;
      } catch (error) {
        this.stop();
        Logger.warn(`智感握姿订阅失败：${error}`);
        return false;
      }
    }
    return false;
  }

  stop(): void {
    this.cancelPendingChange();
    this.onSideChanged = undefined;
    if (!this.subscribed) { return; }
    this.subscribed = false;
    if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
      try {
        motion.off('holdingHandChanged', this.listener);
      } catch (error) {
        Logger.warn(`智感握姿取消订阅失败：${error}`);
      }
    }
  }

  private cancelPendingChange(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }
}
