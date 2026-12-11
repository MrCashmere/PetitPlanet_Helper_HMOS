import { AppSettingsStore } from './AppSettingsStore';
import { PLANET_CODES } from '../models/PlanetCodes';

export class PlanetCodeStore {
  static used(): string[] {
    const saved = AppSettingsStore.getStringArray('svCodes.v1', []);
    return PLANET_CODES.filter(row => saved.includes(row.code)).map(row => row.code);
  }
  static toggle(code: string): void {
    const used = PlanetCodeStore.used();
    const next = used.includes(code) ? used.filter(value => value !== code) : used.concat([code]);
    AppSettingsStore.setStringArray('svCodes.v1', next);
    AppSettingsStore.flushPending();
    AppStorage.setOrCreate('usedCodes', next);
  }
}
