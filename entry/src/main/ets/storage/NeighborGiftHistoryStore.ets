/**
 * 友邻送礼记录的本地持久化存储。
 * 写操作串行执行，并在数据实际落盘后返回；读写失败时保留原始数据并向上返回错误。
 */
import { preferences } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import {
  cloneGiftCatalogRef,
  cloneNeighborGiftRecord,
  encodeNeighborGiftDocument,
  isValidNeighborGiftRecord,
  NeighborGiftCatalogRef,
  NeighborGiftDocument,
  NeighborGiftRecord,
  neighborGiftDraftError,
  parseNeighborGiftDocument,
  sortNeighborGiftRecords
} from '../models/NeighborGiftModels';
import { getAppContext } from './AppContextHolder';

const STORE_NAME: string = 'starvalley_neighbor_gift_history';
const HISTORY_KEY: string = 'history.v1';

export class NeighborGiftHistoryStore {
  private static prefs: preferences.Preferences | null = null;
  private static loaded: boolean = false;
  private static current: NeighborGiftDocument = { schemaVersion: 1, records: [] };
  private static lastPersistedRaw: string = '';
  private static hadPersistedKey: boolean = false;
  private static queue: Promise<void> = Promise.resolve();

  private static store(): preferences.Preferences {
    if (NeighborGiftHistoryStore.prefs === null) {
      const context = getAppContext();
      if (context === null) {
        throw new Error('存储不可用');
      }
      try {
        NeighborGiftHistoryStore.prefs = preferences.getPreferencesSync(context, { name: STORE_NAME });
      } catch (_) {
        throw new Error('存储不可用');
      }
    }
    return NeighborGiftHistoryStore.prefs;
  }

  private static document(): NeighborGiftDocument {
    const prefs: preferences.Preferences = NeighborGiftHistoryStore.store();
    if (!NeighborGiftHistoryStore.loaded) {
      let hasKey: boolean = false;
      let saved: preferences.ValueType = '';
      try {
        hasKey = prefs.hasSync(HISTORY_KEY);
        if (hasKey) { saved = prefs.getSync(HISTORY_KEY, ''); }
      } catch (_) {
        throw new Error('存储不可用');
      }
      if (typeof saved !== 'string') { throw new Error('数据格式无效'); }
      const raw: string = saved;
      NeighborGiftHistoryStore.current = parseNeighborGiftDocument(raw);
      NeighborGiftHistoryStore.lastPersistedRaw = raw;
      NeighborGiftHistoryStore.hadPersistedKey = hasKey;
      NeighborGiftHistoryStore.loaded = true;
    }
    return NeighborGiftHistoryStore.current;
  }

  private static enqueue<T>(task: () => Promise<T>): Promise<T> {
    const run: Promise<T> = NeighborGiftHistoryStore.queue.then((): Promise<T> => task(),
      (): Promise<T> => task());
    NeighborGiftHistoryStore.queue = run.then((): void => {
    }, (): void => {
    });
    return run;
  }

  private static async persist(next: NeighborGiftDocument): Promise<void> {
    const prefs: preferences.Preferences = NeighborGiftHistoryStore.store();
    const encoded: string = encodeNeighborGiftDocument(next);
    try {
      prefs.putSync(HISTORY_KEY, encoded);
      await prefs.flush();
    } catch (_) {
      try {
        if (NeighborGiftHistoryStore.hadPersistedKey) {
          prefs.putSync(HISTORY_KEY, NeighborGiftHistoryStore.lastPersistedRaw);
        } else {
          prefs.deleteSync(HISTORY_KEY);
        }
        await prefs.flush();
      } catch (_) {
      }
      throw new Error('写入失败');
    }
    NeighborGiftHistoryStore.current = {
      schemaVersion: 1,
      records: next.records.map((record: NeighborGiftRecord): NeighborGiftRecord =>
        cloneNeighborGiftRecord(record))
    };
    NeighborGiftHistoryStore.lastPersistedRaw = encoded;
    NeighborGiftHistoryStore.hadPersistedKey = true;
    const revision: number = AppStorage.get<number>('neighborGiftRevision') ?? 0;
    AppStorage.setOrCreate('neighborGiftRevision', revision + 1);
  }

  private static normalizedRef(ref: NeighborGiftCatalogRef | null): NeighborGiftCatalogRef | null {
    if (ref === null) {
      return null;
    }
    if ((ref.source !== 'catalog' && ref.source !== 'recipe') || typeof ref.id !== 'string' ||
      ref.id.trim().length === 0) {
      throw new Error('来源无效');
    }
    return cloneGiftCatalogRef(ref);
  }

  static listForNeighbor(neighborId: string): Promise<NeighborGiftRecord[]> {
    return NeighborGiftHistoryStore.enqueue(async (): Promise<NeighborGiftRecord[]> => {
      const records: NeighborGiftRecord[] = [];
      for (const record of NeighborGiftHistoryStore.document().records) {
        if (record.neighborId === neighborId) {
          records.push(cloneNeighborGiftRecord(record));
        }
      }
      return sortNeighborGiftRecords(records);
    });
  }

  static listAll(): Promise<NeighborGiftRecord[]> {
    return NeighborGiftHistoryStore.enqueue(async (): Promise<NeighborGiftRecord[]> => {
      const records: NeighborGiftRecord[] = [];
      for (const record of NeighborGiftHistoryStore.document().records) {
        records.push(cloneNeighborGiftRecord(record));
      }
      return sortNeighborGiftRecords(records);
    });
  }

  static create(neighborId: string, sentOn: string, giftName: string,
    catalogRef: NeighborGiftCatalogRef | null): Promise<NeighborGiftRecord> {
    return NeighborGiftHistoryStore.enqueue(async (): Promise<NeighborGiftRecord> => {
      if (neighborId.trim().length === 0) {
        throw new Error('友邻无效');
      }
      const error: string = neighborGiftDraftError(sentOn, giftName);
      if (error.length > 0) {
        throw new Error(error);
      }
      const record: NeighborGiftRecord = {
        id: util.generateRandomUUID(true),
        neighborId: neighborId,
        sentOn: sentOn,
        giftName: giftName.trim(),
        catalogRef: NeighborGiftHistoryStore.normalizedRef(catalogRef),
        createdAtMs: Date.now()
      };
      const document: NeighborGiftDocument = NeighborGiftHistoryStore.document();
      if (document.records.some((item: NeighborGiftRecord): boolean => item.id === record.id)) {
        throw new Error('记录无效');
      }
      await NeighborGiftHistoryStore.persist({
        schemaVersion: 1,
        records: document.records.concat([record])
      });
      return cloneNeighborGiftRecord(record);
    });
  }

  static update(id: string, sentOn: string, giftName: string,
    catalogRef: NeighborGiftCatalogRef | null): Promise<NeighborGiftRecord> {
    return NeighborGiftHistoryStore.enqueue(async (): Promise<NeighborGiftRecord> => {
      const error: string = neighborGiftDraftError(sentOn, giftName);
      if (error.length > 0) {
        throw new Error(error);
      }
      const document: NeighborGiftDocument = NeighborGiftHistoryStore.document();
      const records: NeighborGiftRecord[] = document.records.slice();
      const index: number = records.findIndex((record: NeighborGiftRecord): boolean => record.id === id);
      if (index < 0) {
        throw new Error('记录不存在');
      }
      const previous: NeighborGiftRecord = records[index];
      const updated: NeighborGiftRecord = {
        id: previous.id,
        neighborId: previous.neighborId,
        sentOn: sentOn,
        giftName: giftName.trim(),
        catalogRef: NeighborGiftHistoryStore.normalizedRef(catalogRef),
        createdAtMs: previous.createdAtMs
      };
      records[index] = updated;
      await NeighborGiftHistoryStore.persist({ schemaVersion: 1, records: records });
      return cloneNeighborGiftRecord(updated);
    });
  }

  static delete(id: string): Promise<NeighborGiftRecord> {
    return NeighborGiftHistoryStore.enqueue(async (): Promise<NeighborGiftRecord> => {
      const document: NeighborGiftDocument = NeighborGiftHistoryStore.document();
      const index: number = document.records.findIndex((record: NeighborGiftRecord): boolean => record.id === id);
      if (index < 0) {
        throw new Error('记录不存在');
      }
      const removed: NeighborGiftRecord = document.records[index];
      const records: NeighborGiftRecord[] = document.records.filter(
        (record: NeighborGiftRecord): boolean => record.id !== id);
      await NeighborGiftHistoryStore.persist({ schemaVersion: 1, records: records });
      return cloneNeighborGiftRecord(removed);
    });
  }

  static restore(record: NeighborGiftRecord): Promise<NeighborGiftRecord> {
    return NeighborGiftHistoryStore.enqueue(async (): Promise<NeighborGiftRecord> => {
      if (!isValidNeighborGiftRecord(record)) {
        throw new Error('记录无效');
      }
      const document: NeighborGiftDocument = NeighborGiftHistoryStore.document();
      const existing: NeighborGiftRecord | undefined =
        document.records.find((item: NeighborGiftRecord): boolean => item.id === record.id);
      if (existing !== undefined) {
        return cloneNeighborGiftRecord(existing);
      }
      const restored: NeighborGiftRecord = cloneNeighborGiftRecord(record);
      await NeighborGiftHistoryStore.persist({
        schemaVersion: 1,
        records: document.records.concat([restored])
      });
      return cloneNeighborGiftRecord(restored);
    });
  }
}
