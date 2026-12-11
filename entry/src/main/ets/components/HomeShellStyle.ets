import { HdsTabsFloatingStyle, hdsMaterial } from '@kit.UIDesignKit';
import { HwSpace, withAlpha } from '../utils/DesignTokens';

export const HOME_WIDE_BREAKPOINT: number = 600;
export const HOME_SIDE_BAR_WIDTH: number = 96;
export const HOME_TAB_ANIMATION_MS: number = 300;
export const HOME_MAX_CONTENT_WIDTH: number = 1080;
export const HOME_TITLE_ACTION_GAP: number = HwSpace.sm;
export const HOME_FLOATING_SIDE_MARGIN: number = 16;
export const HOME_STANDALONE_BAR_HEIGHT: number = 56;
export const HOME_STANDALONE_ACTION_SIZE: number = 56;
export const HOME_STANDALONE_BAR_GAP: number = 12;
const HOME_NATIVE_TITLE_ACTION_SIZE: number = 40;

export interface HomeStandaloneDockMetrics {
  sideMargin: number;
  bottomMargin: number;
  barHeight: number;
  actionSize: number;
  gap: number;
  capsuleWidth: number;
}

export function homeTitleSelectorEndInset(wide: boolean, nativeActions: number): number {
  return HwSpace.lg + (wide ? 0 : nativeActions * (HOME_NATIVE_TITLE_ACTION_SIZE + HOME_TITLE_ACTION_GAP));
}

export function homeTopOffset(wide: boolean, statusBarHeight: number): number {
  return wide ? 12 : 137 + statusBarHeight;
}

export function homeBottomOffset(wide: boolean, navigationBarHeight: number): number {
  return wide ? HwSpace.lg : navigationBarHeight + 72;
}

export function homeTabInactiveColor(dark: boolean): string {
  return dark ? '#8A94A6' : '#7A8493';
}

export function homeFloatingTabs(navigationBarHeight: number, accentColor: string): HdsTabsFloatingStyle {
  return {
    barBottomMargin: 12 + navigationBarHeight,
    barSideMargin: 16,
    gradientMask: { maskColor: '#00000000', maskHeight: 1 },
    systemMaterialEffect: {
      materialType: hdsMaterial.MaterialType.ADAPTIVE,
      materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
    },
    lightColor: accentColor.length > 0 ? withAlpha(accentColor, 0.5) : '#4DFFFFFF'
  };
}

export function homeStandaloneDockMetrics(navigationBarHeight: number, screenWidthVp: number): HomeStandaloneDockMetrics {
  const safeWidth: number = Math.max(screenWidthVp, 0);
  const capsuleWidth: number = Math.max(
    0,
    safeWidth - HOME_FLOATING_SIDE_MARGIN * 2 - HOME_STANDALONE_ACTION_SIZE - HOME_STANDALONE_BAR_GAP
  );
  return {
    sideMargin: HOME_FLOATING_SIDE_MARGIN,
    bottomMargin: 12 + navigationBarHeight,
    barHeight: HOME_STANDALONE_BAR_HEIGHT,
    actionSize: HOME_STANDALONE_ACTION_SIZE,
    gap: HOME_STANDALONE_BAR_GAP,
    capsuleWidth: capsuleWidth
  };
}

export class HomeShellScrollers {
  home: Scroller = new Scroller();
  tools: Scroller = new Scroller();
  mine: Scroller = new Scroller();
}

export function resetHomeScrollers(scrollers: Scroller[]): void {
  for (const scroller of scrollers) {
    try {
      scroller.scrollEdge(Edge.Top);
    } catch (_) {

    }
  }
}
