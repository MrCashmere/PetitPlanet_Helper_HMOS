export interface HwColorPalette {
  primary: string;
  background: string;
  backgroundDark: string;
  surface: string;
  textPrimary: string;
  textSecondary: string;
  danger: string;
  online: string;
}

export interface AccentPreset {
  key: string;
  label: string;
  value: string;
}

export const DEFAULT_ACCENT_KEY: string = 'harmony';

export const DEFAULT_ACCENT_VALUE: string = '#0A59F7';

export const ACCENT_PRESETS: AccentPreset[] = [
  { key: 'harmony', label: '鸿蒙蓝', value: '#0A59F7' },
  { key: 'peach', label: '云霞粉', value: '#E0627F' },
  { key: 'sage', label: '星草绿', value: '#3FA77A' },
  { key: 'amber', label: '晨蜜金', value: '#D98C2B' },
];

export const PAGE_BACKGROUND_KEY: string = 'pageBackground';

export const CARD_SURFACE_KEY: string = 'cardSurface';

export const PRIMARY_INK_KEY: string = 'primaryInk';

export const SOLID_SURFACE_KEY: string = 'solidSurface';

export const TITLE_BAR_HEIGHT: number = 56;

export function normalizeAccentList(raw: string[]): string[] {
  const list: string[] = [];
  for (let i = 0; i < raw.length; i++) {
    const hex = normalizeAccentHex(String(raw[i])).replace('#', '');
    if (hex.length === 6 && list.indexOf(hex) < 0) {
      list.push(hex);
    }
  }
  return list;
}

export function withAlpha(color: string, alpha: number): string {
  const normalized = normalizeAccentHex(color);
  if (normalized.length === 0) {
    return color;
  }
  const clamped = Math.max(0, Math.min(1, alpha));
  const channel = Math.round(clamped * 255).toString(16).toUpperCase().padStart(2, '0');
  return `#${channel}${normalized.substring(1)}`;
}

export function resolvePageBackground(isDark: boolean, background: string): string {
  if (background.length > 0) {
    return background;
  }

  return isDark ? HwColor.backgroundDark : HwColor.background;
}

export function resolveTitleBarTint(isDark: boolean): string {
  return isDark ? '#6626364F' : '#66FFFFFF';
}

export function mixHex(base: string, tint: string, ratio: number): string {
  const a = normalizeAccentHex(base);
  const b = normalizeAccentHex(tint);
  if (a.length === 0 || b.length === 0) {
    return a.length > 0 ? a : base;
  }
  const clamped = Math.max(0, Math.min(1, ratio));
  let out = '#';
  for (let i = 1; i < 7; i += 2) {
    const ca = parseInt(a.substring(i, i + 2), 16);
    const cb = parseInt(b.substring(i, i + 2), 16);
    const mixed = Math.round(ca + (cb - ca) * clamped);
    out += mixed.toString(16).toUpperCase().padStart(2, '0');
  }
  return out;
}

export function onAccentColor(accentColor: string): string {
  const normalized = normalizeAccentHex(accentColor);
  if (normalized.length === 0) {
    return '#FFFFFF';
  }
  const r = parseInt(normalized.substring(1, 3), 16);
  const g = parseInt(normalized.substring(3, 5), 16);
  const b = parseInt(normalized.substring(5, 7), 16);
  const luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
  return luminance > 0.62 ? '#1A1A1A' : '#FFFFFF';
}

export function isPresetAccentKey(key: string): boolean {
  for (let i = 0; i < ACCENT_PRESETS.length; i++) {
    if (ACCENT_PRESETS[i].key === key) {
      return true;
    }
  }
  return false;
}

export function isPresetAccent(color: string): boolean {
  const normalized = normalizeAccentHex(color);
  if (normalized.length === 0) {
    return false;
  }
  for (let i = 0; i < ACCENT_PRESETS.length; i++) {
    if (normalizeAccentHex(ACCENT_PRESETS[i].value) === normalized) {
      return true;
    }
  }
  return false;
}

export function normalizeAccentHex(input: string): string {
  const raw = input.trim().replace('#', '');
  if (raw.length !== 6) {
    return '';
  }
  for (let i = 0; i < raw.length; i++) {
    const c = raw.charAt(i).toLowerCase();
    const isDigit = c >= '0' && c <= '9';
    const isHex = c >= 'a' && c <= 'f';
    if (!isDigit && !isHex) {
      return '';
    }
  }
  return `#${raw.toUpperCase()}`;
}

export function normalizeAccentKey(key: string): string {
  return key === 'custom' || isPresetAccentKey(key) ? key : DEFAULT_ACCENT_KEY;
}

export function resolveAccentColor(accentKey: string, customHex: string): string {
  for (let i = 0; i < ACCENT_PRESETS.length; i++) {
    if (ACCENT_PRESETS[i].key === accentKey) {
      return ACCENT_PRESETS[i].value;
    }
  }
  if (accentKey !== 'custom') { return DEFAULT_ACCENT_VALUE; }
  const normalized = normalizeAccentHex(customHex);
  return normalized.length > 0 ? normalized : DEFAULT_ACCENT_VALUE;
}

const BACKGROUND_BASE_LIGHT: string = '#DCEAF8';
const BACKGROUND_BASE_DARK: string = '#1A2D44';

export const HwColor: HwColorPalette = {
  primary: DEFAULT_ACCENT_VALUE,
  background: BACKGROUND_BASE_LIGHT,
  backgroundDark: BACKGROUND_BASE_DARK,
  surface: '#FFFFFF',
  textPrimary: '#1A1A1A',
  textSecondary: '#7A8089',
  danger: '#D94838',
  online: '#1AAB6A'
};

export interface HwRadiusScale {
  card: number;
  control: number;
  pill: number;
  small: number;
  large: number;
}

export const HwRadius: HwRadiusScale = {
  card: 14,
  control: 12,
  pill: 999,
  small: 8,
  large: 18
};

export interface HwSpaceScale {
  xs: number;
  sm: number;
  md: number;
  lg: number;
  xl: number;
}

export const HwSpace: HwSpaceScale = {
  xs: 4,
  sm: 8,
  md: 12,
  lg: 16,
  xl: 24
};

export interface HwGlassCardPalette {
  surface: string;
  border: string;
}

export const HwGlassCardColor: HwGlassCardPalette = {
  surface: '#E8F0F8',

  border: '#1A0A59F7'
};

export const PRESS_GLOW_STORAGE = 'immersivePressGlow';
export function extremeCardSolidColor(dark: boolean): string {
  return dark ? '#2B2B2B' : '#FFFFFF';
}
export function applyAppTheme(dark: boolean, accent: string): void {
  const preset = AppStorage.get<string>('accentKey') !== 'custom';
  HwColor.primary = accent;
  HwColor.backgroundDark = preset ? mixHex('#1A2D44', accent, 0.18) : '#1A2D44';
  HwColor.background = dark ? HwColor.backgroundDark : (preset ? mixHex('#FFFFFF', accent, 0.12) : '#DCEAF8');
  HwColor.textPrimary = dark ? '#EDF1F7' : '#1A1A1A';
  HwColor.textSecondary = dark ? '#B9C4D4' : '#526170';
  HwColor.surface = extremeCardSolidColor(dark);
  HwGlassCardColor.surface = HwColor.surface;
  HwGlassCardColor.border = withAlpha(accent, 0.1);
  AppStorage.setOrCreate('accentColor', accent);
  AppStorage.setOrCreate('isDarkMode', dark);
  AppStorage.setOrCreate(PAGE_BACKGROUND_KEY, HwColor.background);
  AppStorage.setOrCreate(PRIMARY_INK_KEY, HwColor.textPrimary);
  AppStorage.setOrCreate('secondaryInk', HwColor.textSecondary);
  AppStorage.setOrCreate(CARD_SURFACE_KEY, HwColor.surface);
  AppStorage.setOrCreate(SOLID_SURFACE_KEY, HwColor.surface);
}
export class ExpressiveTokens {
  primary: string;
  onPrimary: string;
  primaryContainer: string;
  onPrimaryContainer: string;
  warmContainer: string;
  bloomContainer: string;
  meadowContainer: string;
  catalogContainer: string;
  codexContainer: string;
  cardSurface: string;
  outlineSoft: string;

  constructor(accent: string, dark: boolean) {
    this.primary = accent;
    this.onPrimary = onAccentColor(accent);
    this.primaryContainer = dark ? mixHex('#1E2A3D', accent, 0.28) : mixHex('#FFFFFF', accent, 0.16);
    this.onPrimaryContainer = dark ? mixHex('#FFFFFF', accent, 0.16) : mixHex('#141B29', accent, 0.42);
    this.warmContainer = dark ? mixHex('#362A1B', accent, 0.08) : mixHex('#FFF3DF', accent, 0.06);
    this.bloomContainer = dark ? mixHex('#38222D', accent, 0.10) : mixHex('#FCEBF1', accent, 0.08);
    this.meadowContainer = dark ? mixHex('#1C3127', accent, 0.10) : mixHex('#E6F5EC', accent, 0.08);
    this.catalogContainer = dark ? mixHex('#27223B', accent, 0.10) : mixHex('#EEE9FC', accent, 0.08);
    this.codexContainer = this.catalogContainer;
    this.cardSurface = extremeCardSolidColor(dark);
    this.outlineSoft = withAlpha(accent, dark ? 0.22 : 0.14);
  }
}
