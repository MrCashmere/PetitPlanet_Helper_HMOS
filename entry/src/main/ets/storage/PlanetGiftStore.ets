import { AppSettingsStore } from './AppSettingsStore';
import { PlanetNeighbor } from '../models/PlanetNeighbors';

export class PlanetGiftStore {
  private static key(person: PlanetNeighbor): string {
    return 'svGift.v1.' + person.name;
  }

  static read(person: PlanetNeighbor): string[] {
    const saved = AppSettingsStore.getStringArray(PlanetGiftStore.key(person), []);
    const marks = new Set<string>(saved);
    if (person.name === '伊佐奇' && marks.has('户外装饰')) {
      marks.add('街道装饰');
    }
    return person.markable().filter((item: string): boolean => marks.has(item));
  }

  static setMarked(person: PlanetNeighbor, item: string, marked: boolean): string[] {
    const saved = PlanetGiftStore.read(person);
    if (!person.markable().includes(item) || saved.includes(item) === marked) {
      return saved;
    }
    const next = marked ? saved.concat([item]) : saved.filter((entry: string): boolean => entry !== item);
    AppSettingsStore.setStringArray(PlanetGiftStore.key(person), next);
    AppSettingsStore.flushPending();
    AppStorage.setOrCreate('giftRevision', (AppStorage.get<number>('giftRevision') ?? 0) + 1);
    return next;
  }
}
