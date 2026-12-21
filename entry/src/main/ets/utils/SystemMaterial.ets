import { deviceInfo } from '@kit.BasicServicesKit';
import { CustomColors, CustomDarkColors, CustomTheme, uiMaterial } from '@kit.ArkUI';
import { PRESS_GLOW_STORAGE } from './DesignTokens';
import { extremePerfActive } from './PagePerf';

let api26OrAboveCache: boolean = false;
let api26OrAboveResolved: boolean = false;

export function isApi26OrAbove(): boolean {
  if (api26OrAboveResolved) {
    return api26OrAboveCache;
  }
  try {
    api26OrAboveCache = deviceInfo.sdkApiVersion >= 26;
  } catch (err) {
    api26OrAboveCache = false;
  }
  api26OrAboveResolved = true;
  return api26OrAboveCache;
}

let materialStateCache: uiMaterial.MaterialState | null = null;
let materialStateResolved: boolean = false;
let materialStateError: string = '';

export function systemMaterialState(): uiMaterial.MaterialState | null {
  if (!materialStateResolved) {
    materialStateResolved = true;
    try {
      materialStateCache = uiMaterial.getMaterialInfo().state;
    } catch (err) {
      materialStateCache = null;
      materialStateError = String((err as Error)?.message ?? err);
    }
  }
  return materialStateCache;
}

export function systemMaterialError(): string {
  systemMaterialState();
  return materialStateError;
}

export function isSystemMaterialDisabled(): boolean {
  try {
    return isApi26OrAbove() && systemMaterialState() === uiMaterial.MaterialState.DISABLE;
  } catch (_) {
    return false;
  }
}

let immersiveSupport: boolean | undefined = undefined;

function supportsImmersiveMaterial(): boolean {
  if (immersiveSupport === undefined) {
    immersiveSupport = false;
    try {
      if (isApi26OrAbove() && uiMaterial.isImmersiveMaterialSupported() === true) {
        const state = systemMaterialState();
        immersiveSupport = state !== null && state !== undefined && state !== uiMaterial.MaterialState.DISABLE;
      }
    } catch (err) {
      materialStateError = String((err as Error)?.message ?? err);
    }
  }
  return immersiveSupport;
}

export function frostedFallbackSurface(isDark: boolean): string {
  return isDark ? '#B326364F' : '#B3FFFFFF';
}

export function applyFrostedSurface(instance: CommonAttribute, surface: string): void {
  instance.backgroundColor(surface);
  instance.backgroundBlurStyle(BlurStyle.Thin);
}

let materialError: string = '';
let materialCache: uiMaterial.Material | null = null;
let materialResolved: boolean = false;
let flatMaterialCache: uiMaterial.Material | null = null;
let flatMaterialResolved: boolean = false;
let ultraThinMaterialCache: uiMaterial.Material | null = null;
let ultraThinMaterialResolved: boolean = false;
let ultraThinFlatMaterialCache: uiMaterial.Material | null = null;
let ultraThinFlatMaterialResolved: boolean = false;

const interactiveMaterials: Map<string, uiMaterial.Material | null> = new Map();

const DARK_THIN_MATERIAL_COLOR: string = '#6614141A';
const DARK_ULTRA_THIN_MATERIAL_COLOR: string = '#4D14141A';

export const BLUE_IMMERSIVE_MATERIAL_COLOR: string = '#BF0A59F7';

class NoPressTintColors implements CustomColors {
  interactiveHover: ResourceColor = Color.Transparent;
  interactivePressed: ResourceColor = Color.Transparent;
  interactiveFocus: ResourceColor = Color.Transparent;
  interactiveActive: ResourceColor = Color.Transparent;
  interactiveSelect: ResourceColor = Color.Transparent;
  interactiveClick: ResourceColor = Color.Transparent;
}

class NoPressTintTheme implements CustomTheme {
  colors: CustomColors = new NoPressTintColors();
  darkColors: CustomDarkColors = new NoPressTintColors();
}

export const NO_PRESS_TINT_THEME: CustomTheme = new NoPressTintTheme();

export function darkOverlayMaterialColor(ultraThin: boolean = false): string {
  return ultraThin ? DARK_ULTRA_THIN_MATERIAL_COLOR : DARK_THIN_MATERIAL_COLOR;
}

function buildImmersiveMaterial(interactive: boolean = false,
                               withShadow: boolean = true,
                               lightColor: string = '',
                               ultraThin: boolean = false,
                               materialColor: string = ''): uiMaterial.Material | null {
  try {
    const style = ultraThin ? uiMaterial.ImmersiveStyle.ULTRA_THIN : uiMaterial.ImmersiveStyle.THIN;
    if (interactive) {
      const lightOptions: uiMaterial.LightEffectOptions = {};
      if (lightColor.length > 0) {
        lightOptions.color = lightColor;
      }
      const options: uiMaterial.ImmersiveOptions = {
        style: style,
        interactive: true,
        lightEffect: lightOptions
      };
      if (materialColor.length > 0) {
        options.materialColor = materialColor;
      }
      return new uiMaterial.ImmersiveMaterial(options);
    }
    if (!withShadow) {

      const options: uiMaterial.ImmersiveOptions = {
        style: style,
        applyShadow: false
      };
      if (materialColor.length > 0) {
        options.materialColor = materialColor;
      }
      return new uiMaterial.ImmersiveMaterial(options);
    }

    const options: uiMaterial.ImmersiveOptions = {
      style: style
    };
    if (materialColor.length > 0) {
      options.materialColor = materialColor;
    }
    return new uiMaterial.ImmersiveMaterial(options);
  } catch (err) {
    materialError = String((err as Error)?.message ?? err);
    return null;
  }
}

export function getImmersiveMaterial(interactive: boolean = false,
                                     withShadow: boolean = true,
                                     lightColor: string = '',
                                     ultraThin: boolean = false,
                                     materialColor: string = ''): uiMaterial.Material | null {
  if (!supportsImmersiveMaterial()) {
    return null;
  }
  if (interactive) {
    const cacheKey: string = (ultraThin ? 'ultraThin:' : 'thin:') + materialColor + '|' + lightColor;
    const cached = interactiveMaterials.get(cacheKey);
    if (cached !== undefined) {
      return cached;
    }
    const built = buildImmersiveMaterial(true, withShadow, lightColor, ultraThin, materialColor);
    interactiveMaterials.set(cacheKey, built);
    return built;
  }
  if (materialColor.length > 0) {
    const cacheKey: string = (withShadow ? 'static:' : 'flat:') + (ultraThin ? 'ultraThin:' : 'thin:') + materialColor;
    const cached = interactiveMaterials.get(cacheKey);
    if (cached !== undefined) {
      return cached;
    }
    const built = buildImmersiveMaterial(false, withShadow, '', ultraThin, materialColor);
    interactiveMaterials.set(cacheKey, built);
    return built;
  }
  if (!withShadow) {
    if (ultraThin) {
      if (!ultraThinFlatMaterialResolved) {
        ultraThinFlatMaterialResolved = true;
        ultraThinFlatMaterialCache = buildImmersiveMaterial(false, false, '', true);
      }
      return ultraThinFlatMaterialCache;
    }
    if (!flatMaterialResolved) {
      flatMaterialResolved = true;
      flatMaterialCache = buildImmersiveMaterial(false, false);
    }
    return flatMaterialCache;
  }
  if (ultraThin) {
    if (!ultraThinMaterialResolved) {
      ultraThinMaterialResolved = true;
      ultraThinMaterialCache = buildImmersiveMaterial(false, true, '', true);
    }
    return ultraThinMaterialCache;
  }
  if (!materialResolved) {
    materialResolved = true;
    materialCache = buildImmersiveMaterial();
  }
  return materialCache;
}

export function immersiveMaterialError(): string {
  return materialError;
}

function immersiveEnabled(): boolean {
  try {
    const enabled = AppStorage.get<boolean>('immersiveLightEnabled');
    return enabled !== false;
  } catch (err) {
    return true;
  }
}

function currentDarkMode(): boolean {
  try {
    return AppStorage.get<boolean>('isDarkMode') === true;
  } catch (err) {
    return false;
  }
}

export function materialWanted(globalOn: boolean, keepMaterial: boolean = false): boolean {
  return globalOn || (keepMaterial && extremePerfActive());
}

export function immersiveMaterialUsable(withShadow: boolean = true, ultraThin: boolean = false): boolean {
  return getImmersiveMaterial(false, withShadow, '', ultraThin) !== null;
}

function themedLightEnabled(): boolean {
  try {
    const enabled = AppStorage.get<boolean>(PRESS_GLOW_STORAGE);
    return enabled !== false;
  } catch (err) {
    return true;
  }
}

export function pressLightColor(themedLightOn: boolean, accentColor: string): string {
  if (!themedLightOn || accentColor.length === 0) {
    return '';
  }
  return accentColor;
}

export function immersiveMaterialActive(): boolean {
  return immersiveEnabled() && immersiveMaterialUsable();
}

export class ImmersiveMaterialModifier implements AttributeModifier<CommonAttribute> {
  applyNormalAttribute(instance: CommonAttribute): void {
    applyMaterialCarrier(instance);
  }
}

export const immersiveMaterialModifier: ImmersiveMaterialModifier = new ImmersiveMaterialModifier();

export class LegacyMaterialModifier implements AttributeModifier<CommonAttribute> {
  applyNormalAttribute(instance: CommonAttribute): void {
    applyFrostedSurface(instance, frostedFallbackSurface(currentDarkMode()));
  }
}

export const legacyMaterialModifier: LegacyMaterialModifier = new LegacyMaterialModifier();

export function sheetSystemMaterial(): uiMaterial.Material | undefined {
  const material: uiMaterial.Material | null = getImmersiveMaterial();
  if (immersiveEnabled() && material !== null) {
    return material;
  }
  return undefined;
}

export function sheetBlurStyle(): BlurStyle | undefined {

  return immersiveMaterialActive() ? undefined : BlurStyle.Thin;
}

export enum SheetMaterialThickness {
  ULTRA_THIN,
  THIN,
  REGULAR,
  THICK,
  ULTRA_THICK
}

const sheetMaterials: Map<SheetMaterialThickness, uiMaterial.Material | null> = new Map();
const sheetBlurStyles: BlurStyle[] = [
  BlurStyle.COMPONENT_ULTRA_THIN, BlurStyle.COMPONENT_THIN, BlurStyle.COMPONENT_REGULAR,
  BlurStyle.COMPONENT_THICK, BlurStyle.COMPONENT_ULTRA_THICK
];

export function getSheetMaterial(thickness: SheetMaterialThickness): uiMaterial.Material | null {
  if (!supportsImmersiveMaterial()) {
    return null;
  }
  const cached = sheetMaterials.get(thickness);
  if (cached !== undefined) {
    return cached;
  }
  let material: uiMaterial.Material | null = null;
  try {
    const styles: uiMaterial.ImmersiveStyle[] = [
      uiMaterial.ImmersiveStyle.ULTRA_THIN, uiMaterial.ImmersiveStyle.THIN, uiMaterial.ImmersiveStyle.REGULAR,
      uiMaterial.ImmersiveStyle.THICK, uiMaterial.ImmersiveStyle.ULTRA_THICK
    ];
    material = new uiMaterial.ImmersiveMaterial({ style: styles[thickness], applyShadow: false });
  } catch (err) {
    materialError = String((err as Error)?.message ?? err);
  }
  sheetMaterials.set(thickness, material);
  return material;
}

export function getSheetMaterialBlur(thickness: SheetMaterialThickness | null): BlurStyle {
  return thickness === null ? BlurStyle.COMPONENT_THICK : sheetBlurStyles[thickness];
}

export function applySystemMaterial(instance: CommonAttribute, material: uiMaterial.Material | null): boolean {
  if (material === null || !isApi26OrAbove()) { return false; }
  try {
    instance.systemMaterial(material);
    return true;
  } catch (error) {
    materialError = (error as Error).message;
    return false;
  }
}

export function applyMaterialCarrier(
  instance: CommonAttribute,
  fallbackBlur: boolean = true,
  interactive: boolean = false,
  withShadow: boolean = true,
  lightColor: string = '',
  keepMaterial: boolean = false,
  alwaysMaterial: boolean = false,
  ultraThin: boolean = false,
  materialColor: string = ''
): boolean {
  if (alwaysMaterial || materialWanted(immersiveEnabled(), keepMaterial)) {
    const material = getImmersiveMaterial(interactive, withShadow, interactive ? lightColor : '', ultraThin, materialColor);
    if (applySystemMaterial(instance, material)) {
      return true;
    }
  }
  if (fallbackBlur) {
    applyFrostedSurface(instance, frostedFallbackSurface(currentDarkMode()));
  }
  return false;
}

export function applyButtonMaterial(instance: CommonAttribute, fallbackBlur: boolean = true): void {
  applyMaterialCarrier(instance, fallbackBlur, false);
}

export function applySolidSurfaceCarrier(instance: CommonAttribute, surface: string): void {
  if (surface.length > 0) {
    instance.backgroundColor(surface);
  }

  const shadow: ShadowOptions = {
    radius: SOLID_SHADOW_RADIUS,
    color: SOLID_SHADOW_COLOR,
    offsetX: 0,
    offsetY: SOLID_SHADOW_OFFSET_Y
  };
  instance.shadow(shadow);
  applySystemMaterial(instance, emptyMaterial());
}

const SOLID_SHADOW_RADIUS: number = 10;
const SOLID_SHADOW_OFFSET_Y: number = 3;
const SOLID_SHADOW_COLOR: string = '#33000000';

export function emptyMaterial(): uiMaterial.Material | null {
  if (!supportsImmersiveMaterial()) {
    return null;
  }
  try {
    return uiMaterial.Material.empty;
  } catch (err) {
    return null;
  }
}

export function materialCarrierActive(): boolean {
  return immersiveMaterialActive();
}

export function materialDiagnostics(themedLightOn: boolean = true, accentColor: string = ''): string {
  const api = deviceInfo.sdkApiVersion;
  const state = systemMaterialState();
  const stateText = state === null
    ? 'null(接口不可用)'
    : (isSystemMaterialDisabled() ? 'DISABLE(全局关闭)' : '非DISABLE');
  const material = getImmersiveMaterial();
  const materialText = material === null ? '构造失败' : '已构造';
  const light = pressLightColor(themedLightOn, accentColor);
  const lightText = light.length > 0 ? `流光=${light}` : '流光=系统白光';
  const err = systemMaterialError().length > 0 ? systemMaterialError() : immersiveMaterialError();
  const errText = err.length > 0 ? ` 错误=${err}` : '';
  const carrierText = materialCarrierActive()
    ? '下发材质'
    : '降级毛玻璃';
  return `API=${api} 材质=${materialText} 状态=${stateText} 开关=${immersiveEnabled() ? '开' : '关'} ${lightText} 承载=${carrierText}${errText}`;
}
