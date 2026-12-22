import { AppSettingsStore } from './AppSettingsStore';
import { PLANET_CODES } from '../models/PlanetCodes';

export class PlanetCodeStore {
  static used(): string[] {
    const saved = AppSettingsStore.getStringArray('svCodes.v1', []);
    return PLANET_CODES.filter(row => saved.includes(row.code)).map(row => row.code);
  }
  static ready(): boolean {
    return AppSettingsStore.arrayReadSucceeded('svCodes.v1');
  }
  private static pending: Map<string, number> = new Map<string, number>();

  static marking(code: string): boolean {
    return PlanetCodeStore.pending.has(code);
  }

  static async toggle(code: string, marked?: boolean): Promise<string[]> {
    // 连点产生多个排队写入时，最后一次结束前都不允许导出该码。
    if (marked) {
      PlanetCodeStore.pending.set(code, (PlanetCodeStore.pending.get(code) ?? 0) + 1);
    }
    try {
      const next = await AppSettingsStore.updateStringArray('svCodes.v1', (saved: string[]): string[] => {
        const used = PLANET_CODES.filter(row => saved.includes(row.code)).map(row => row.code);
        const shouldMark = marked ?? !used.includes(code);
        const toggled = shouldMark ? used.concat([code]) : used.filter(value => value !== code);
        return PLANET_CODES.filter(row => toggled.includes(row.code)).map(row => row.code);
      });
      AppStorage.setOrCreate('usedCodes', next);
      return next;
    } finally {
      if (marked) {
        const left = (PlanetCodeStore.pending.get(code) ?? 1) - 1;
        if (left > 0) { PlanetCodeStore.pending.set(code, left); }
        else { PlanetCodeStore.pending.delete(code); }
      }
    }
  }
}
