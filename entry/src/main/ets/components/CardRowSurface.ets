import { CardRowMeasureScope } from './CardRowLayout';

@Component
export struct CardRowSurface {
  @BuilderParam content: () => void;

  onMeasureSize(_self: GeometryInfo, children: Measurable[], constraint: ConstraintSizeOptions): SizeResult {
    const height = CardRowMeasureScope.height;
    let width = 0;
    let measuredHeight = 0;
    for (let i = 0; i < children.length; i++) {
      const childConstraint: ConstraintSizeOptions = {
        minWidth: constraint.minWidth, maxWidth: constraint.maxWidth,
        minHeight: height > 0 ? height : constraint.minHeight,
        maxHeight: height > 0 ? height : constraint.maxHeight
      };

      const size = CardRowMeasureScope.measure(children[i], childConstraint, 0);
      const margin = children[i].getMargin();
      width = Math.max(width, size.width + (margin.start ?? 0) + (margin.end ?? 0));
      measuredHeight = Math.max(measuredHeight, size.height + (margin.top ?? 0) + (margin.bottom ?? 0));
    }
    return { width: width, height: measuredHeight };
  }

  onPlaceChildren(_self: GeometryInfo, children: Layoutable[], _constraint: ConstraintSizeOptions): void {
    for (let i = 0; i < children.length; i++) {
      const margin = children[i].getMargin();
      children[i].layout({ x: margin.start ?? 0, y: margin.top ?? 0 });
    }
  }

  build() {
    this.content()
  }
}
