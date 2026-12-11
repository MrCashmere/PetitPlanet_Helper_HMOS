import { PlanetRecipesPage } from './PlanetRecipesPage';
import { PlanetRecipesRouteParam } from '../models/ToolRoutes';
@Builder
export function PlanetCatalogBuilder(name: string, param: Object) {
  PlanetRecipesPage({ catalog: true, param: new PlanetRecipesRouteParam('', '', typeof param === 'string' ? param : '') })
}
