import { common } from '@kit.AbilityKit';
import { taskpool, util } from '@kit.ArkTS';
import { parsePlanetCatalog } from '../models/PlanetCatalogModels';
import { PlanetRecipeDataset } from '../models/PlanetRecipeModels';
import { getAppContext } from '../storage/AppContextHolder';

@Concurrent
function decodeAndParseCatalog(bytes: Uint8Array): PlanetRecipeDataset {
  const raw: string = util.TextDecoder.create('utf-8').decodeToString(bytes);
  return parsePlanetCatalog(raw);
}

export class PlanetCatalogRepository {
  private static cached: PlanetRecipeDataset | null = null;
  private static pending: Promise<PlanetRecipeDataset> | null = null;

  static load(context?: common.Context): Promise<PlanetRecipeDataset> {
    if (PlanetCatalogRepository.cached !== null) {
      return Promise.resolve(PlanetCatalogRepository.cached);
    }
    if (PlanetCatalogRepository.pending !== null) {
      return PlanetCatalogRepository.pending;
    }
    const target: common.Context | null = context ?? getAppContext();
    if (target === null) {
      return Promise.reject(new Error('Planet recipe resource context unavailable'));
    }
    PlanetCatalogRepository.pending = PlanetCatalogRepository.read(target).finally((): void => {
      PlanetCatalogRepository.pending = null;
    });
    return PlanetCatalogRepository.pending;
  }

  private static async read(context: common.Context): Promise<PlanetRecipeDataset> {
    try {
      const bytes: Uint8Array = await context.resourceManager.getRawFileContent('data/planet-catalog.json');
      const dataset: PlanetRecipeDataset = await taskpool.execute(decodeAndParseCatalog, bytes) as PlanetRecipeDataset;
      if (dataset.version.length === 0) {
        throw new Error('Invalid planet recipe resource');
      }
      PlanetCatalogRepository.cached = dataset;
      return dataset;
    } catch (error) {
      throw new Error('Planet catalog load failed: ' + (error as Error).message);
    }
  }
}
