import { TITLE_BAR_HEIGHT } from '../utils/DesignTokens';
import { ToolScaffold } from '../components/ToolScaffold';
import { PlanetCodesPane } from '../components/PlanetCodesPane';
@Builder
export function PlanetCodesBuilder(name: string, param: Object) {
  PlanetCodesPage({ initialCode: typeof param === 'string' ? param : '' })
}
@Component
struct PlanetCodesPage {
  initialCode: string = '';
  private scroller = new Scroller();
  @StorageProp('statusBarHeight') top: number = 0;
  @StorageProp('navigationBarHeight') bottom: number = 0;
  build() {
    ToolScaffold({title:'已知兑换码',customScroller:this.scroller}) {
      PlanetCodesPane({scroller:this.scroller,initialCode:this.initialCode,topInset:TITLE_BAR_HEIGHT + this.top,collapsedTopInset:TITLE_BAR_HEIGHT + this.top,bottomInset:this.bottom+20})
    }
  }
}
