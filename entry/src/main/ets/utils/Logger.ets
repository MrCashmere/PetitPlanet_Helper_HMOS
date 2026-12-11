import { hilog } from '@kit.PerformanceAnalysisKit';
export class Logger {
  static warn(message: string): void { hilog.warn(0x0001, 'StarValley', '%{public}s', message); }
}
