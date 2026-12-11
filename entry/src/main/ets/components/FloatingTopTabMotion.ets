export const TOP_TAB_BAR_HEIGHT: number = 44;
export const TOP_TAB_CAPSULE_INSET: number = 4;
export const TOP_TAB_INDICATOR_HEIGHT: number = 36;

export const TOP_TAB_BAR_TOP_GAP: number = 6;

export const TOP_TAB_BAR_BOTTOM_GAP: number = 10;

export const TOP_TAB_AVOID_HEIGHT: number = TOP_TAB_BAR_TOP_GAP + TOP_TAB_BAR_HEIGHT + TOP_TAB_BAR_BOTTOM_GAP;
export const TOP_TAB_LONG_PRESS_MS: number = 420;

export function topTabStackAvoidHeight(heights: number[], gap: number = 8): number {
  let total: number = 0;
  let count: number = 0;
  for (let i: number = 0; i < heights.length; i++) {
    const h: number = heights[i];
    if (Number.isFinite(h) && h > 0) {
      total += h;
      count++;
    }
  }
  if (count === 0) {
    return 0;
  }
  const safeGap: number = Number.isFinite(gap) && gap > 0 ? gap : 0;
  return TOP_TAB_BAR_TOP_GAP + total + (count - 1) * safeGap + TOP_TAB_BAR_BOTTOM_GAP;
}

export const TOP_TAB_SPRING_STIFFNESS: number = 220;
export const TOP_TAB_SPRING_DAMPING: number = 24;

export class FloatingTopTabOption {
  key: string;
  label: string;
  count: number;
  translateLabel: boolean;

  constructor(key: string, label: string, count: number = -1, translateLabel: boolean = true) {
    this.key = key;
    this.label = label;
    this.count = count;
    this.translateLabel = translateLabel;
  }
}

export interface TopTabRect {
  x: number;
  width: number;
}

function clamp(value: number, lower: number, upper: number): number {
  return Math.min(upper, Math.max(lower, value));
}

export function topTabUniformSlotWidth(capsuleWidth: number, count: number): number {
  if (!Number.isFinite(capsuleWidth) || capsuleWidth <= TOP_TAB_CAPSULE_INSET * 2 ||
    !Number.isInteger(count) || count <= 0) {
    return 0;
  }
  return (capsuleWidth - TOP_TAB_CAPSULE_INSET * 2) / count;
}

export function topTabItemRect(rects: TopTabRect[], index: number, capsuleWidth: number, count: number): TopTabRect {
  if (count <= 0) {
    return { x: 0, width: 0 };
  }
  const safeIndex: number = clamp(Math.floor(index), 0, count - 1);
  if (safeIndex < rects.length && rects[safeIndex].width > 0) {
    return rects[safeIndex];
  }
  const slotWidth: number = topTabUniformSlotWidth(capsuleWidth, count);
  if (slotWidth <= 0) {
    return { x: 0, width: 0 };
  }
  return {
    x: TOP_TAB_CAPSULE_INSET + safeIndex * slotWidth,
    width: slotWidth
  };
}

export function topTabRevealScrollOffset(rect: TopTabRect, viewportWidth: number, contentWidth: number,
  currentOffset: number): number | null {
  if (!Number.isFinite(viewportWidth) || viewportWidth <= 0 || rect.width <= 0 || contentWidth <= viewportWidth + 1) {
    return null;
  }
  const maxOffset: number = Math.max(0, contentWidth - viewportWidth);
  const margin: number = TOP_TAB_CAPSULE_INSET + 12;
  const visibleLeft: number = currentOffset + margin;
  const visibleRight: number = currentOffset + viewportWidth - margin;
  if (rect.x >= visibleLeft && rect.x + rect.width <= visibleRight) {
    return null;
  }
  const centered: number = rect.x + rect.width / 2 - viewportWidth / 2;
  return clamp(centered, 0, maxOffset);
}

export function topTabInactiveInk(isDark: boolean): string {
  return isDark ? '#8A94A6' : '#7A8493';
}

export function topTabScrollAnchor(expandedAnchor: number, collapsedAnchor: number, scrollY: number): number {
  const expanded: number = Number.isFinite(expandedAnchor) ? Math.max(0, expandedAnchor) : 0;
  const collapsed: number = Number.isFinite(collapsedAnchor) && collapsedAnchor >= 0
    ? Math.min(expanded, collapsedAnchor) : expanded;
  const y: number = Number.isFinite(scrollY) ? Math.max(0, scrollY) : 0;
  return Math.max(collapsed, expanded - y);
}
