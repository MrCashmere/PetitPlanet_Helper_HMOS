export class PlanetCode {
  code: string;
  reward: string;
  tag: string;
  expiry: string;
  region: string;

  constructor(code: string, reward: string, tag: string,
    expiry: string, region: string) {
    this.code = code;
    this.reward = reward;
    this.tag = tag;
    this.expiry = expiry;
    this.region = region;
  }
}
export const PLANET_CODES: PlanetCode[] = [
  new PlanetCode('XBGDGOGO', '奇物海哨*5', '冬日赠礼', '至 2027.01.05', '国服'),
  new PlanetCode('XBGD1204', '奇物海哨*10', '公测前瞻', '约至 2027.02', '国服'),
  new PlanetCode('XBGD1204CC', '倒计时三天官号惊喜掉落', '官号掉落', '约至 2027.02', '国服'),
  new PlanetCode('HANVT5WDAL86', '米游社盖楼赠送', '社区活动', '约至 2027.02', '国服'),
  new PlanetCode('XBGDhykbFX', '好游快爆专属头像', '专属头像', '长期有效', '国服'),
  new PlanetCode('XBGDtapHP', 'tap专属头像', '专属头像', '长期有效', '国服'),
  new PlanetCode('XBGDbzYY', '哔哩专属头像', '专属头像', '长期有效', '国服'),
  new PlanetCode('XBGD4399ICON', '4399专属头像', '专属头像', '长期有效', '国服'),
  new PlanetCode('XBGDmysGZ', '米游社专属头像', '专属头像', '长期有效', '国服'),
  new PlanetCode('XBGDKLxhs', '小红书专属头像', '专属头像', '长期有效', '国服'),
  new PlanetCode('XBGDwbTT', '微博专属头像', '专属头像', '长期有效', '国服'),
  new PlanetCode('XBGDdyHAO', '抖音专属头像', '专属头像', '长期有效', '国服'),
  new PlanetCode('MWDX1204', '小海哨1、露芽60', '其余小礼物', '约至 2027.02', '国服'),
  new PlanetCode('XBGDYYDS', '碎钱50、碎石3', '其余小礼物', '约至 2027.02', '国服'),
  new PlanetCode('XBGD666', '碎钱50、碎木3', '其余小礼物', '约至 2027.02', '国服'),
  new PlanetCode('PTPL1204', '奇物海哨*10', '国际服礼包', '可能限时', '国际服'),
  new PlanetCode('EB6BZW2FK4YV', '小海哨1、露芽60', '国际服礼包', '可能限时', '国际服'),
  new PlanetCode('PTPL1204COZY', '露芽*60', '国际服礼包', '可能限时', '国际服'),
  new PlanetCode('PTPL1204MUFFIN', '碎钱100、碎木10', '国际服礼包', '可能限时', '国际服'),
  new PlanetCode('PTPL1204CHIITAN', '碎钱100、石英2', '国际服礼包', '可能限时', '国际服'),
  new PlanetCode('PTPL1204SMURFS', '碎钱100、热木10', '国际服礼包', '可能限时', '国际服'),
  new PlanetCode('CUPTPL1204', '碎钱100、石英1、碎石*10', '国际服礼包', '可能限时', '国际服'),
];
