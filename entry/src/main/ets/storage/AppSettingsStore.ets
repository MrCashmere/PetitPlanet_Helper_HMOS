import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

const STORE_NAME = 'starvalley_settings';

export class AppSettingsStore {
  private static prefs: preferences.Preferences | null = null;
  private static flushTimer: number = -1;

  private static writeSeq: number = 0;
  private static flushedSeq: number = 0;

  static init(context: common.Context): void {
    if (AppSettingsStore.prefs === null) {
      AppSettingsStore.prefs = preferences.getPreferencesSync(context, {
        name: STORE_NAME
      });
    }
  }

  private static flushNow(): void {
    if (AppSettingsStore.flushedSeq >= AppSettingsStore.writeSeq || AppSettingsStore.prefs === null) {
      return;
    }
    const targetSeq = AppSettingsStore.writeSeq;
    AppSettingsStore.prefs.flush().then((): void => {
      if (targetSeq > AppSettingsStore.flushedSeq) {
        AppSettingsStore.flushedSeq = targetSeq;
      }
    }).catch((): void => {});
  }

  private static scheduleFlush(bumpSeq: boolean = true): void {
    if (bumpSeq) {
      AppSettingsStore.writeSeq++;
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

  private static store(): preferences.Preferences {
    if (AppSettingsStore.prefs === null) {
      throw new Error('settings store not initialized');
    }
    return AppSettingsStore.prefs;
  }

  static has(key: string): boolean {
    return AppSettingsStore.store().hasSync(key);
  }

  static getAll(): Record<string, Object> {
    return AppSettingsStore.store().getAllSync() as Record<string, Object>;
  }

  static getBoolean(key: string, defaultValue: boolean): boolean {
    const value = AppSettingsStore.store().getSync(key, defaultValue);
    return typeof value === 'boolean' ? value : defaultValue;
  }

  static getString(key: string, defaultValue: string): string {
    const value = AppSettingsStore.store().getSync(key, defaultValue);
    return typeof value === 'string' ? value : defaultValue;
  }

  static getNumber(key: string, defaultValue: number): number {
    const value = AppSettingsStore.store().getSync(key, defaultValue);
    return typeof value === 'number' ? value : defaultValue;
  }

  static getStringArray(key: string, defaultValue: string[]): string[] {
    const raw = AppSettingsStore.getString(key, '');
    if (raw.length === 0) {
      return defaultValue.slice();
    }
    try {
      const parsed = JSON.parse(raw) as Object;
      if (parsed instanceof Array) {
        return parsed.map((item: Object) => String(item));
      }
    } catch (err) {
    }
    return defaultValue.slice();
  }

  static setBoolean(key: string, value: boolean): void {
    const store = AppSettingsStore.store();
    if (store.hasSync(key) && store.getSync(key, !value) === value) {
      if (AppSettingsStore.flushedSeq < AppSettingsStore.writeSeq) {
        AppSettingsStore.scheduleFlush(false);
      }
      return;
    }
    store.putSync(key, value);
    AppSettingsStore.scheduleFlush();
  }

  static setString(key: string, value: string): void {
    const store = AppSettingsStore.store();
    if (store.hasSync(key) && store.getSync(key, '') === value) {
      if (AppSettingsStore.flushedSeq < AppSettingsStore.writeSeq) {
        AppSettingsStore.scheduleFlush(false);
      }
      return;
    }
    store.putSync(key, value);
    AppSettingsStore.scheduleFlush();
  }

  static setNumber(key: string, value: number): void {
    const store = AppSettingsStore.store();
    if (store.hasSync(key) && store.getSync(key, NaN) === value) {
      if (AppSettingsStore.flushedSeq < AppSettingsStore.writeSeq) {
        AppSettingsStore.scheduleFlush(false);
      }
      return;
    }
    store.putSync(key, value);
    AppSettingsStore.scheduleFlush();
  }

  static setStringArray(key: string, value: string[]): void {
    AppSettingsStore.setString(key, JSON.stringify(value));
  }

  static delete(key: string): void {
    const store = AppSettingsStore.store();
    if (!store.hasSync(key)) {
      if (AppSettingsStore.flushedSeq < AppSettingsStore.writeSeq) {
        AppSettingsStore.scheduleFlush(false);
      }
      return;
    }
    store.deleteSync(key);
    AppSettingsStore.scheduleFlush();
  }
}
