import { AppSettingsStore } from './AppSettingsStore';
import { PLANET_CODES } from '../models/PlanetCodes';

export class PlanetCodeStore {
  static used(): string[] {
    const saved = AppSettingsStore.getStringArray('svCodes.v1', []);
    return PLANET_CODES.filter(row => saved.includes(row.code)).map(row => row.code);
  }
  static async toggle(code: string): Promise<string[]> {
    const next = await AppSettingsStore.updateStringArray('svCodes.v1', (saved: string[]): string[] => {
      const used = PLANET_CODES.filter(row => saved.includes(row.code)).map(row => row.code);
      const toggled = used.includes(code) ? used.filter(value => value !== code) : used.concat([code]);
      return PLANET_CODES.filter(row => toggled.includes(row.code)).map(row => row.code);
    });
    AppStorage.setOrCreate('usedCodes', next);
    return next;
  }
}
