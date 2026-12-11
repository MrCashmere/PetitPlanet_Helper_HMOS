import { common } from '@kit.AbilityKit';

let cachedContext: common.Context | null = null;

export function setAppContext(context: common.Context): void {
  cachedContext = context;
}

export function getAppContext(): common.Context | null {
  return cachedContext;
}
