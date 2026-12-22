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
  static async toggle(code: string, marked?: boolean): Promise<string[]> {
    const next = await AppSettingsStore.updateStringArray('svCodes.v1', (saved: string[]): string[] => {
      const used = PLANET_CODES.filter(row => saved.includes(row.code)).map(row => row.code);
      const shouldMark = marked ?? !used.includes(code);
      const toggled = shouldMark ? used.concat([code]) : used.filter(value => value !== code);
      return PLANET_CODES.filter(row => toggled.includes(row.code)).map(row => row.code);
    });
    AppStorage.setOrCreate('usedCodes', next);
    return next;
  }
}
