import { AppSettingsStore } from './AppSettingsStore';
import { PlanetNeighbor } from '../models/PlanetNeighbors';

export class PlanetGiftStore {
  private static key(person: PlanetNeighbor): string {
    return 'svGift.v1.' + person.name;
  }

  private static normalize(person: PlanetNeighbor, saved: string[]): string[] {
    const marks = new Set<string>(saved);
    if (person.name === '伊佐奇' && marks.has('户外装饰')) {
      marks.add('街道装饰');
    }
    return person.markable().filter((item: string): boolean => marks.has(item));
  }

  static read(person: PlanetNeighbor): string[] {
    const saved = AppSettingsStore.getStringArray(PlanetGiftStore.key(person), []);
    return PlanetGiftStore.normalize(person, saved);
  }

  static ready(person: PlanetNeighbor): boolean {
    return AppSettingsStore.arrayReadSucceeded(PlanetGiftStore.key(person));
  }

  static async setMarked(person: PlanetNeighbor, item: string, marked: boolean): Promise<string[]> {
    if (!person.markable().includes(item)) {
      return PlanetGiftStore.read(person);
    }
    let changed: boolean = false;
    const next = await AppSettingsStore.updateStringArray(
      PlanetGiftStore.key(person),
      (saved: string[]): string[] | null => {
        const current = PlanetGiftStore.normalize(person, saved);
        if (current.includes(item) === marked) {
          return null;
        }
        changed = true;
        const nextSet = new Set<string>(current);
        if (marked) {
          nextSet.add(item);
        } else {
          nextSet.delete(item);
        }
        return person.markable().filter((entry: string): boolean => nextSet.has(entry));
      }
    );
    if (changed) {
      AppStorage.setOrCreate('giftRevision', (AppStorage.get<number>('giftRevision') ?? 0) + 1);
    }
    return next;
  }

  static async toggle(person: PlanetNeighbor, item: string): Promise<string[]> {
    if (!person.markable().includes(item)) {
      return PlanetGiftStore.read(person);
    }
    const next = await AppSettingsStore.updateStringArray(
      PlanetGiftStore.key(person),
      (saved: string[]): string[] => {
        const current = PlanetGiftStore.normalize(person, saved);
        const nextSet = new Set<string>(current);
        if (nextSet.has(item)) {
          nextSet.delete(item);
        } else {
          nextSet.add(item);
        }
        return person.markable().filter((entry: string): boolean => nextSet.has(entry));
      }
    );
    AppStorage.setOrCreate('giftRevision', (AppStorage.get<number>('giftRevision') ?? 0) + 1);
    return next;
  }
}
