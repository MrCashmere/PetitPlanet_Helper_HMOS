import { ValleyCanvas, star, disc } from './ValleyCanvas';
import { ExpressiveTokens } from '../utils/DesignTokens';

@Component
export struct StarValleyEmblemCanvas {
  @Prop kind: number = 0;
  @Prop emblemSize: number = 56;
  @Prop active: boolean = true;
  @StorageProp('accentColor') accent: string = '#0A59F7';
  @StorageProp('isDarkMode') dark: boolean = false;

  private pot(c: CanvasRenderingContext2D, t: number): void {
    c.fillStyle = '#CB7954'; c.beginPath(); c.moveTo(-13,-1); c.lineTo(13,-1);
    c.quadraticCurveTo(13,13,5,13); c.lineTo(-6,13); c.quadraticCurveTo(-13,13,-13,-1); c.fill();
    c.strokeStyle = '#95624E'; c.lineWidth=2.5;
    c.beginPath(); c.moveTo(-16,1); c.lineTo(-12,3); c.moveTo(12,3); c.lineTo(16,1); c.stroke();
    c.fillStyle='#EFB88F'; c.beginPath(); c.ellipse(0,-2,13,4.5,0,0,Math.PI*2); c.fill();
    star(c,0,-7,4,4,'#B07B42'); star(c,0,6,4,4,'#FFF2D7');
    c.strokeStyle=this.dark?'#F2D8BB':'#A98474'; c.lineWidth=1.1;
    for (let i=0;i<3;i++) {
      const x=(i-1)*5; const y=-10-2*Math.sin(t+i);
      c.beginPath(); c.moveTo(x,y); c.bezierCurveTo(x+3,y-3,x-3,y-4,x+Math.sin(t+i),y-8); c.stroke();
    }
  }
  private flowers(c: CanvasRenderingContext2D, t: number): void {
    for (let j=0;j<2;j++) {
      c.save(); c.translate(j===0?-6:7,j===0?3:-4);
      for (let i=0;i<5;i++) {
        c.rotate(2*Math.PI/5); c.fillStyle=j===0?'#D9899A':'#AD9AD6'; c.beginPath();
        c.ellipse(0,-6,3.9,6,0,0,Math.PI*2); c.fill();
      }
      disc(c,0,0,3.2,'#F8D578'); c.restore();
    }
    for (let i=0;i<3;i++) { disc(c,-13+i*9,-13+2*Math.sin(t+i),1.4,'#E0AC4C'); }
  }
  private gift(c: CanvasRenderingContext2D, t: number): void {
    c.fillStyle='#65A58F'; c.fillRect(-11,0,22,14); c.fillStyle='#8BBEA8'; c.fillRect(-13,-4,26,5);
    c.fillStyle='#FFD99C'; c.fillRect(-2,-4,4,18); c.strokeStyle='#DBA864'; c.lineWidth=2;
    c.beginPath(); c.moveTo(0,-4); c.bezierCurveTo(-16,-18,-14,-2,0,-4);
    c.bezierCurveTo(15,-18,15,-2,0,-4); c.stroke();
    const y=-13+1.8*Math.sin(t);
    c.fillStyle='#DF859A'; c.beginPath(); c.moveTo(3,y); c.bezierCurveTo(-3,y-4,0,y-8,3,y-5);
    c.bezierCurveTo(8,y-9,10,y-5,3,y); c.fill();
  }
  private ticket(c: CanvasRenderingContext2D, t: number): void {
    c.rotate(-0.22); c.fillStyle='#648CB4'; c.beginPath(); c.moveTo(-15,-9); c.lineTo(15,-9);
    for (let i=0;i<3;i++) { c.lineTo(12,-6+i*6); c.lineTo(15,-3+i*6); }
    c.lineTo(-15,9);
    for (let i=0;i<3;i++) { c.lineTo(-12,6-i*6); c.lineTo(-15,3-i*6); } c.closePath(); c.fill();
    c.save(); c.clip(); c.strokeStyle='#FFF1C9'; c.lineWidth=1.5; c.beginPath();
    for (let i=0;i<=48;i++) {
      const a=i*0.20; const r=0.6+i*0.115;
      if (i===0) { c.moveTo(r,0); } else { c.lineTo(r*Math.cos(a),r*Math.sin(a)); }
    }
    c.stroke(); c.strokeStyle='rgba(255,255,255,0.24)'; c.lineWidth=4; c.beginPath();
    const x=(t*10)%46-23; c.moveTo(x,-11); c.lineTo(x-9,11); c.stroke(); c.restore();
  }
  private book(c: CanvasRenderingContext2D, t: number): void {
    c.fillStyle='#9287B8'; c.beginPath(); c.moveTo(-14,-8); c.quadraticCurveTo(-6,-11,0,-5);
    c.quadraticCurveTo(6,-11,14,-8); c.lineTo(14,11); c.quadraticCurveTo(5,9,0,14);
    c.quadraticCurveTo(-5,9,-14,11); c.closePath(); c.fill();
    c.strokeStyle='#E8DEF9'; c.lineWidth=1.5; c.beginPath(); c.moveTo(0,-4); c.lineTo(0,12); c.stroke();
    star(c,-7,1,3.5,4,'#EDE4F7'); star(c,4,-11+2*Math.sin(t),6,4,'#D6AD67');
  }
  private draw(c: CanvasRenderingContext2D,t: number): void {
    const palette=new ExpressiveTokens(this.accent,this.dark);
    c.scale(c.width/56,c.height/56); c.translate(28,28);
    const petals=[8,4,4,10,6][this.kind]; const amp=[0.13,0.17,0.12,0.11,0.12][this.kind];
    c.beginPath();
    for (let i=0;i<72;i++) {
      const angle=i*Math.PI/36; const r=27*(1-amp+amp*Math.cos(petals*angle-(this.kind===2?Math.PI/4:0)));
      if (i===0) { c.moveTo(r,0); } else { c.lineTo(r*Math.cos(angle),r*Math.sin(angle)); }
    }
    c.closePath(); c.fillStyle=[palette.warmContainer,palette.bloomContainer,palette.meadowContainer,
      palette.primaryContainer,palette.catalogContainer][this.kind]; c.fill();
    c.lineJoin='round'; c.lineCap='round';
    switch (this.kind) {
      case 0: this.pot(c,t); break;
      case 1: this.flowers(c,t); break;
      case 2: this.gift(c,t); break;
      case 3: this.ticket(c,t); break;
      default: this.book(c,t);
    }
  }
  build() {
    Stack() {
      ValleyCanvas({ active: this.active, revision: this.accent+this.dark, draw: (c,t) => this.draw(c,t) })
    }.width(this.emblemSize).height(this.emblemSize).accessibilityLevel('no')
  }
}
