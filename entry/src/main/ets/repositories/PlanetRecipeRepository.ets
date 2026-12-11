import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { PlanetRecipeDataset, parsePlanetRecipesJson } from '../models/PlanetRecipeModels';
import { getAppContext } from '../storage/AppContextHolder';

export class PlanetRecipeRepository {
  private static cached: PlanetRecipeDataset | null = null;
  private static pending: Promise<PlanetRecipeDataset> | null = null;

  static load(context?: common.Context): Promise<PlanetRecipeDataset> {
    if (PlanetRecipeRepository.cached !== null) {
      return Promise.resolve(PlanetRecipeRepository.cached);
    }
    if (PlanetRecipeRepository.pending !== null) {
      return PlanetRecipeRepository.pending;
    }
    const target: common.Context | null = context ?? getAppContext();
    if (target === null) {
      return Promise.reject(new Error('Planet recipe resource context unavailable'));
    }
    PlanetRecipeRepository.pending = PlanetRecipeRepository.read(target).finally((): void => {
      PlanetRecipeRepository.pending = null;
    });
    return PlanetRecipeRepository.pending;
  }

  private static async read(context: common.Context): Promise<PlanetRecipeDataset> {
    const bytes: Uint8Array = await context.resourceManager.getRawFileContent('data/planet-recipes.json');
    const raw: string = util.TextDecoder.create('utf-8').decodeToString(bytes);
    const dataset: PlanetRecipeDataset = parsePlanetRecipesJson(raw);
    if (dataset.version.length === 0 || dataset.recipes.length === 0) {
      throw new Error('Invalid planet recipe resource');
    }
    PlanetRecipeRepository.cached = dataset;
    return dataset;
  }
}
