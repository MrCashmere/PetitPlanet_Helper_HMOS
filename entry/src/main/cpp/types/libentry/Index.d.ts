declare const dockGlass: {
  createDockLens(surfaceId: string): Object;
  drawDockLens(lens: Object, uniforms: number[], pixels: ArrayBuffer | undefined, width: number,
    height: number, bgra: boolean, tabs: ArrayBuffer | undefined, tabsWidth: number, tabsHeight: number): Promise<boolean>;
  clearDockLens(lens: Object): Promise<boolean>;
  releaseDockLens(lens: Object): void;
};
export default dockGlass;
