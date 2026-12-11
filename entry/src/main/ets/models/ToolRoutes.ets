export class PlanetRecipesRouteParam {
  focusAppliance: string;
  keyword: string;
  recipeId: string;

  constructor(focusAppliance: string = '', keyword: string = '', recipeId: string = '') {
    this.focusAppliance = focusAppliance;
    this.keyword = keyword;
    this.recipeId = recipeId;
  }
}
