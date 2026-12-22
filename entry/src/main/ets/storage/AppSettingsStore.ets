import { Logger } from '../utils/Logger';
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

const STORE_NAME = 'starvalley_settings';

export interface AccentSettings {
  key: string;
  custom: string;
  list: string[];
}

export class AppSettingsStore {
  private static prefs: preferences.Preferences | null = null;
  private static failedReads: Set<string> = new Set<string>();
  private static lastKnownGoodArrays: Map<string, string[]> = new Map<string, string[]>();
  private static flushTimer: number = -1;

  private static plainWriteSeq: number = 0;
  private static flushedPlainSeq: number = 0;
  private static plainFlushQueued: boolean = false;
  private static commitQueue: Promise<void> = Promise.resolve();
  private static inFlightBaseline: Map<string, preferences.ValueType | null> =
    new Map<string, preferences.ValueType | null>();
  private static rollbackPending: Map<string, preferences.ValueType | null> =
    new Map<string, preferences.ValueType | null>();

  static init(context: common.Context): void {
    if (AppSettingsStore.prefs === null) {
      try {
        AppSettingsStore.prefs = preferences.getPreferencesSync(context, { name: STORE_NAME });
      } catch (_) {
        Logger.warn('设置存储暂不可用');
      }
    }
  }

  private static hasBaseline(key: string): boolean {
    return AppSettingsStore.inFlightBaseline.has(key) || AppSettingsStore.rollbackPending.has(key);
  }

  private static getBaseline(key: string): preferences.ValueType | null {
    if (AppSettingsStore.inFlightBaseline.has(key)) {
      return AppSettingsStore.inFlightBaseline.get(key) ?? null;
    }
    return AppSettingsStore.rollbackPending.get(key) ?? null;
  }

  private static reconcileRollbacks(store: preferences.Preferences): boolean {
    if (AppSettingsStore.rollbackPending.size === 0) {
      return true;
    }
    const keys: string[] = [];
    AppSettingsStore.rollbackPending.forEach((_value: preferences.ValueType | null, pendingKey: string): void => {
      keys.push(pendingKey);
    });
    for (let i: number = 0; i < keys.length; i++) {
      const pendingKey: string = keys[i];
      const baseline = AppSettingsStore.rollbackPending.get(pendingKey);
      try {
        if (baseline === null || baseline === undefined) {
          store.deleteSync(pendingKey);
        } else {
          store.putSync(pendingKey, baseline);
        }
        AppSettingsStore.rollbackPending.delete(pendingKey);
      } catch (_) {
        Logger.warn('设置回滚重试失败');
        return false;
      }
    }
    return true;
  }

  private static flushNow(): void {
    if (AppSettingsStore.prefs === null || AppSettingsStore.plainFlushQueued) {
      return;
    }
    if (AppSettingsStore.flushedPlainSeq >= AppSettingsStore.plainWriteSeq &&
      AppSettingsStore.rollbackPending.size === 0) {
      return;
    }
    AppSettingsStore.plainFlushQueued = true;
    const run = AppSettingsStore.commitQueue.then(async (): Promise<void> => {
      AppSettingsStore.plainFlushQueued = false;
      const store = AppSettingsStore.prefs;
      if (store === null) {
        return;
      }
      if (!AppSettingsStore.reconcileRollbacks(store)) {
        return;
      }
      if (AppSettingsStore.flushedPlainSeq >= AppSettingsStore.plainWriteSeq) {
        return;
      }
      const targetSeq = AppSettingsStore.plainWriteSeq;
      try {
        await store.flush();
        if (targetSeq > AppSettingsStore.flushedPlainSeq) {
          AppSettingsStore.flushedPlainSeq = targetSeq;
        }
        if (AppSettingsStore.flushedPlainSeq >= AppSettingsStore.plainWriteSeq &&
          AppSettingsStore.flushTimer !== -1) {
          clearTimeout(AppSettingsStore.flushTimer);
          AppSettingsStore.flushTimer = -1;
        }
      } catch (_) {
        Logger.warn('设置落盘失败，将在下次写入或退出时重试');
      }
    });
    AppSettingsStore.commitQueue = run.then((): void => {}, (): void => {});
  }

  private static scheduleFlush(bumpSeq: boolean = true): void {
    if (bumpSeq) {
      AppSettingsStore.plainWriteSeq++;
    }
    if (AppSettingsStore.flushTimer !== -1) {
      return;
    }
    AppSettingsStore.flushTimer = setTimeout((): void => {
      AppSettingsStore.flushTimer = -1;
      AppSettingsStore.flushNow();
    }, 120);
  }

  static flushPending(): void {
    if (AppSettingsStore.flushTimer !== -1) {
      clearTimeout(AppSettingsStore.flushTimer);
      AppSettingsStore.flushTimer = -1;
    }
    AppSettingsStore.flushNow();
  }

  static has(key: string): boolean {
    if (AppSettingsStore.hasBaseline(key)) {
      return AppSettingsStore.getBaseline(key) !== null;
    }
    try {
      return AppSettingsStore.prefs?.hasSync(key) ?? false;
    } catch (_) {
      Logger.warn('无法检查设置项');
      return false;
    }
  }

  static getAll(): Record<string, Object> {
    try {
      return (AppSettingsStore.prefs?.getAllSync() ?? {}) as Record<string, Object>;
    } catch (_) {
      Logger.warn('无法读取设置');
      return {};
    }
  }

  private static read(key: string, fallback: preferences.ValueType): preferences.ValueType {
    if (AppSettingsStore.hasBaseline(key)) {
      const baseline = AppSettingsStore.getBaseline(key);
      return baseline === null ? fallback : baseline;
    }
    const store = AppSettingsStore.prefs;
    if (store === null) { return fallback; }
    try {
      const value = store.getSync(key, fallback);
      AppSettingsStore.failedReads.delete(key);
      return value;
    } catch (_) {
      AppSettingsStore.failedReads.add(key);
      Logger.warn('设置项读取失败');
      return fallback;
    }
  }

  static getBoolean(key: string, defaultValue: boolean): boolean {
    const value = AppSettingsStore.read(key, defaultValue);
    return typeof value === 'boolean' ? value : defaultValue;
  }

  static getString(key: string, defaultValue: string): string {
    const value = AppSettingsStore.read(key, defaultValue);
    return typeof value === 'string' ? value : defaultValue;
  }

  static getNumber(key: string, defaultValue: number): number {
    const value = AppSettingsStore.read(key, defaultValue);
    return typeof value === 'number' ? value : defaultValue;
  }

  private static parseStrictStringArray(raw: preferences.ValueType): string[] {
    if (typeof raw !== 'string') {
      throw new Error('设置列表类型无效');
    }
    const parsed = JSON.parse(raw) as Object;
    if (!Array.isArray(parsed)) {
      throw new Error('设置列表格式无效');
    }
    const items: string[] = [];
    for (let i: number = 0; i < parsed.length; i++) {
      const entry: Object = parsed[i] as Object;
      if (typeof entry !== 'string') {
        throw new Error('设置列表元素无效');
      }
      items.push(entry as string);
    }
    return items;
  }

  private static lastKnownGoodArrayOr(key: string, defaultValue: string[]): string[] {
    const cached = AppSettingsStore.lastKnownGoodArrays.get(key);
    return cached !== undefined ? cached.slice() : defaultValue.slice();
  }

  static getStringArray(key: string, defaultValue: string[]): string[] {
    if (AppSettingsStore.hasBaseline(key)) {
      const baseline = AppSettingsStore.getBaseline(key);
      if (baseline === null) {
        return defaultValue.slice();
      }
      try {
        return AppSettingsStore.parseStrictStringArray(baseline);
      } catch (_) {
        return AppSettingsStore.lastKnownGoodArrayOr(key, defaultValue);
      }
    }
    const store = AppSettingsStore.prefs;
    if (store === null) {
      return AppSettingsStore.lastKnownGoodArrayOr(key, defaultValue);
    }
    try {
      if (!store.hasSync(key)) {
        AppSettingsStore.failedReads.delete(key);
        AppSettingsStore.lastKnownGoodArrays.delete(key);
        return defaultValue.slice();
      }
      const raw = store.getSync(key, '');
      const parsed = AppSettingsStore.parseStrictStringArray(raw);
      AppSettingsStore.failedReads.delete(key);
      AppSettingsStore.lastKnownGoodArrays.set(key, parsed.slice());
      return parsed;
    } catch (_) {
      AppSettingsStore.failedReads.add(key);
      Logger.warn('设置列表读取失败');
      return AppSettingsStore.lastKnownGoodArrayOr(key, defaultValue);
    }
  }

  static updateStringArray(key: string, transform: (current: string[]) => string[] | null): Promise<string[]> {
    const run = AppSettingsStore.commitQueue.then(async (): Promise<string[]> => {
      const store = AppSettingsStore.prefs;
      if (store === null) {
        throw new Error('设置存储暂不可用');
      }
      if (!AppSettingsStore.reconcileRollbacks(store)) {
        throw new Error('设置回滚未完成');
      }
      let existed: boolean = false;
      let previousRaw: preferences.ValueType = '';
      let current: string[] = [];
      try {
        existed = store.hasSync(key);
        if (existed) {
          previousRaw = store.getSync(key, '');
          current = AppSettingsStore.parseStrictStringArray(previousRaw);
          AppSettingsStore.lastKnownGoodArrays.set(key, current.slice());
        } else {
          AppSettingsStore.lastKnownGoodArrays.delete(key);
        }
        AppSettingsStore.failedReads.delete(key);
      } catch (_) {
        AppSettingsStore.failedReads.add(key);
        Logger.warn('设置列表读取失败');
        throw new Error('设置读取失败');
      }
      const next = transform(current);
      if (next === null) {
        return current;
      }
      const serialized = JSON.stringify(next);
      if (existed && typeof previousRaw === 'string' && previousRaw === serialized) {
        return next;
      }
      AppSettingsStore.inFlightBaseline.set(key, existed ? previousRaw : null);
      try {
        store.putSync(key, serialized);
      } catch (_) {
        AppSettingsStore.inFlightBaseline.delete(key);
        Logger.warn('设置写入失败');
        throw new Error('设置写入失败');
      }
      const targetPlainSeq = AppSettingsStore.plainWriteSeq;
      try {
        await store.flush();
        if (targetPlainSeq > AppSettingsStore.flushedPlainSeq) {
          AppSettingsStore.flushedPlainSeq = targetPlainSeq;
        }
        if (AppSettingsStore.flushedPlainSeq >= AppSettingsStore.plainWriteSeq &&
          AppSettingsStore.flushTimer !== -1) {
          clearTimeout(AppSettingsStore.flushTimer);
          AppSettingsStore.flushTimer = -1;
        }
        AppSettingsStore.lastKnownGoodArrays.set(key, next.slice());
        AppSettingsStore.inFlightBaseline.delete(key);
        return next;
      } catch (_) {
        let rolledBack: boolean = false;
        try {
          if (existed) {
            store.putSync(key, previousRaw);
          } else {
            store.deleteSync(key);
          }
          rolledBack = true;
        } catch (_) {
          Logger.warn('设置回滚失败');
        }
        AppSettingsStore.inFlightBaseline.delete(key);
        if (!rolledBack) {
          AppSettingsStore.rollbackPending.set(key, existed ? previousRaw : null);
        }
        Logger.warn('设置落盘失败');
        throw new Error('设置落盘失败');
      }
    });
    AppSettingsStore.commitQueue = run.then((): void => {}, (): void => {});
    return run;
  }

  // 同一个提交队列内重读并更新三项。落盘前读者只看到旧值，失败时阻止其他 flush 带出半次更新。
  static updateAccent(change: (current: AccentSettings) => AccentSettings): Promise<AccentSettings> {
    const run = AppSettingsStore.commitQueue.then(async (): Promise<AccentSettings> => {
      const store = AppSettingsStore.prefs;
      if (store === null || !AppSettingsStore.reconcileRollbacks(store)) {
        throw new Error('设置存储暂不可用');
      }
      const keys: string[] = ['accentKey', 'accentCustom', 'accentCustomList'];
      const before: Array<string | null> = [];
      for (const key of keys) {
        const value = store.hasSync(key) ? store.getSync(key, '') : null;
        if (value !== null && typeof value !== 'string') { throw new Error('主题设置类型无效'); }
        before.push(value as string | null);
      }
      const next = change({
        key: before[0] ?? 'harmony',
        custom: before[1] ?? '',
        list: AppSettingsStore.parseStrictStringArray(before[2] ?? '[]')
      });
      const values: string[] = [next.key, next.custom, JSON.stringify(next.list)];
      try {
        for (let i = 0; i < keys.length; i++) {
          if (before[i] === values[i]) { continue; }
          AppSettingsStore.inFlightBaseline.set(keys[i], before[i]);
          store.putSync(keys[i], values[i]);
        }
        await store.flush();
      } catch (_) {
        for (const key of keys) {
          if (AppSettingsStore.inFlightBaseline.has(key)) {
            AppSettingsStore.rollbackPending.set(key, AppSettingsStore.getBaseline(key));
          }
        }
        AppSettingsStore.reconcileRollbacks(store);
        throw new Error('主题设置保存失败');
      } finally {
        for (const key of keys) { AppSettingsStore.inFlightBaseline.delete(key); }
      }
      for (const key of keys) { AppSettingsStore.failedReads.delete(key); }
      AppSettingsStore.lastKnownGoodArrays.set('accentCustomList', next.list.slice());
      return next;
    });
    AppSettingsStore.commitQueue = run.then((): void => {}, (): void => {});
    return run;
  }

  private static write(key: string, value: preferences.ValueType | null): void {
    const store = AppSettingsStore.prefs;
    if (store === null || AppSettingsStore.failedReads.has(key) || AppSettingsStore.hasBaseline(key)) { return; }
    try {
      const exists = store.hasSync(key);
      if (value === null ? !exists : (exists && store.getSync(key, value) === value)) {
        if (AppSettingsStore.flushedPlainSeq < AppSettingsStore.plainWriteSeq) {
          AppSettingsStore.scheduleFlush(false);
        }
        return;
      }
      if (value === null) { store.deleteSync(key); }
      else { store.putSync(key, value); }
      AppSettingsStore.scheduleFlush();
    } catch (_) {
      Logger.warn('设置写入失败');
    }
  }

  static setBoolean(key: string, value: boolean): void {
    AppSettingsStore.write(key, value);
  }

  static setString(key: string, value: string): void {
    AppSettingsStore.write(key, value);
  }

  static setNumber(key: string, value: number): void {
    AppSettingsStore.write(key, value);
  }

  static setStringArray(key: string, value: string[]): void {
    AppSettingsStore.setString(key, JSON.stringify(value));
  }

  static delete(key: string): void {
    AppSettingsStore.write(key, null);
  }
}
