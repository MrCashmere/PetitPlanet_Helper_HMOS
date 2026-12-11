export class CardRowMeasureScope {
  static height: number = 0;

  static measure(child: Measurable, constraint: ConstraintSizeOptions, height: number): MeasureResult {
    const previous = CardRowMeasureScope.height;
    CardRowMeasureScope.height = height;
    try {
      return child.measure(constraint);
    } finally {
      CardRowMeasureScope.height = previous;
    }
  }
}

export interface CardGridMeasurement {
  width: number;
  height: number;
  positions: Position[];
}

export function measureCardStrip(children: Measurable[], cardWidth: number, gap: number): CardGridMeasurement {
  if (children.length === 0) {
    return { width: 0, height: 0, positions: [] };
  }
  const spacing: number = Math.max(0, gap);
  const width: number = Math.max(0, cardWidth) * children.length + spacing * (children.length - 1);
  return measureCardGrid(children, width, children.length, spacing, 0, false);
}

export function measureCardGrid(children: Measurable[], width: number, columns: number,
  columnGap: number, rowGap: number, trailingGap: boolean, fillLastRow: boolean = false): CardGridMeasurement {
  const count = Math.max(1, Math.floor(columns));
  const gap = Math.max(0, columnGap < 0 ? width * 0.03 : columnGap);
  const positions: Position[] = [];
  let y = 0;
  for (let start = 0; start < children.length; start += count) {
    const end = Math.min(children.length, start + count);
    const rowColumns = fillLastRow ? end - start : count;
    const cellWidth = Math.max(0, (width - gap * (rowColumns - 1)) / rowColumns);
    let height = 0;
    const naturalHeights: number[] = [];
    for (let i = start; i < end; i++) {
      const natural = CardRowMeasureScope.measure(children[i], {
        minWidth: cellWidth, maxWidth: cellWidth, minHeight: 0, maxHeight: Number.POSITIVE_INFINITY
      }, 0);
      naturalHeights.push(natural.height);
      height = Math.max(height, natural.height);
    }
    for (let i = start; i < end; i++) {

      if (naturalHeights[i - start] < height) {
        CardRowMeasureScope.measure(children[i], {
          minWidth: cellWidth, maxWidth: cellWidth, minHeight: height, maxHeight: height
        }, height);
      }
      positions.push({ x: (i - start) * (cellWidth + gap), y: y });
    }
    y += height;
    if (end < children.length || trailingGap) {
      y += rowGap;
    }
  }
  return { width: width, height: y, positions: positions };
}
