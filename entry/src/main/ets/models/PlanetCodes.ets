// 只识别完整的北京时间；不让设备时区或日期自动进位改变截止时刻。
function beijingDeadline(text: string): number | null {
  const parts = /^至 (\d{4})\.(\d{2})\.(\d{2}) (\d{2}):(\d{2})（北京时间）$/.exec(text);
  if (parts === null) { return null; }
  const year = Number(parts[1]);
  const month = Number(parts[2]) - 1;
  const day = Number(parts[3]);
  const hour = Number(parts[4]);
  const minute = Number(parts[5]);
  const value = Date.UTC(year, month, day, hour, minute);
  const date = new Date(value);
  if (date.getUTCFullYear() !== year || date.getUTCMonth() !== month || date.getUTCDate() !== day ||
    date.getUTCHours() !== hour || date.getUTCMinutes() !== minute) {
    return null;
  }
  return value - 8 * 60 * 60 * 1000;
}

export class PlanetCode {
  code: string;
  reward: string;
  tag: string;
  expiry: string;
  region: string;
  private deadline: number | null;

  constructor(code: string, reward: string, tag: string,
    expiry: string, region: string) {
    this.code = code;
    this.reward = reward;
    this.tag = tag;
    this.expiry = expiry;
    this.region = region;
    this.deadline = beijingDeadline(expiry);
  }

  hasDeadline(): boolean {
    return this.deadline !== null;
  }

  isExpired(nowMs: number): boolean {
    return this.deadline !== null && nowMs >= this.deadline;
  }
}
export const PLANET_CODES: PlanetCode[] = [
  new PlanetCode('XBGDGOGO', '奇物海哨*5', '冬日赠礼', '至 2027.01.05 23:59（北京时间）', '国服'),
  new PlanetCode('XBGD1204', '奇物海哨*10', '公测前瞻', '至 2027.01.03 10:00（北京时间）', '国服'),
  new PlanetCode('XBGD1204CC', '碎钱*100、石英*1、碎石*10', '官号掉落', '效期未确认', '国服'),
  new PlanetCode('HANVT5WDAL86', '碎钱*300、足迹*200', '社区活动', '效期未确认', '国服'),
  new PlanetCode('XBGDhykbFX', '好游快爆专属头像', '专属头像', '效期未确认', '国服'),
  new PlanetCode('XBGDtapHP', 'TapTap专属头像', '专属头像', '效期未确认', '国服'),
  new PlanetCode('XBGDbzYY', '哔哩哔哩专属头像', '专属头像', '效期未确认', '国服'),
  new PlanetCode('XBGD4399ICON', '4399游戏盒专属头像', '专属头像', '效期未确认', '国服'),
  new PlanetCode('XBGDmysGZ', '米游社专属头像', '专属头像', '效期未确认', '国服'),
  new PlanetCode('XBGDKLxhs', '小红书专属头像', '专属头像', '效期未确认', '国服'),
  new PlanetCode('XBGDwbTT', '微博专属头像', '专属头像', '效期未确认', '国服'),
  new PlanetCode('XBGDdyHAO', '抖音专属头像', '专属头像', '效期未确认', '国服'),
  new PlanetCode('MWDX1204', '小海哨*1、露芽*60', '萌物登星', '效期未确认', '国服'),
  new PlanetCode('XBGDYYDS', '碎钱*50、碎石*3', '其余小礼物', '效期未确认', '国服'),
  new PlanetCode('XBGD666', '碎钱*50、碎木*3', '其余小礼物', '效期未确认', '国服'),
  new PlanetCode('ABP43HSNWSGE', '露芽*60', '年末赠礼', '至 2026.12.31 23:59（北京时间）', '国服'),
  new PlanetCode('PTPL1204', '奇物海哨*10', '公测前瞻', '至 2027.01.03 10:00（北京时间）', '国际服'),
  new PlanetCode('EB6BZW2FK4YV', '小海哨*1、露芽*60', '国际服礼包', '至 2027.02.24 23:59（北京时间）', '国际服'),
  new PlanetCode('PTPL1204COZY', '露芽*60', '国际服礼包', '至 2027.02.24 23:59（北京时间）', '国际服'),
  new PlanetCode('PTPL1204MUFFIN', '碎钱*100、碎木*10', '国际服礼包', '效期未确认', '国际服'),
  new PlanetCode('PTPL1204CHIITAN', '碎钱*100、石英*2', '国际服礼包', '效期未确认', '国际服'),
  new PlanetCode('PTPL1204SMURFS', '碎钱*100、热木*10', '国际服礼包', '至 2027.02.24 23:59（北京时间）', '国际服'),
  new PlanetCode('CUPTPL1204', '碎钱*100、石英*1、碎石*10', '国际服礼包', '至 2027.02.24 23:59（北京时间）', '国际服'),
  new PlanetCode('QB6TGE3Q4R4V', '露芽*40', '友邻茶会', '至 2026.12.31 23:59（北京时间）', '国际服'),
  new PlanetCode('PEPXMAS1225', '露芽*20、绿色仙女棒*2', '节日赠礼', '至 2026.12.31 23:59（北京时间）', '国际服'),
  new PlanetCode('PTPLCOZYGIFT', '奇物海哨*5', '冬日赠礼', '至 2027.01.05 23:59（北京时间）', '国际服'),
  new PlanetCode('9ANAGW395R5Z', '露芽*60', '新年赠礼', '至 2027.02.14 23:59（北京时间）', '国际服'),
  new PlanetCode('PTPL1204MIRALA', '碎钱*100、碎木*10', '国际服礼包', '至 2027.02.24 23:59（北京时间）', '国际服'),
  new PlanetCode('PTPL1204WINX', '碎钱*100、原木*10', '国际服礼包', '至 2027.02.24 23:59（北京时间）', '国际服'),
  new PlanetCode('PTPL1204PLANET', '碎钱*100、碎贝壳*10', '国际服礼包', '效期未确认', '国际服'),
  new PlanetCode('PTPL1204LOOPY', '碎钱*100、铁矿石*2', '国际服礼包', '效期未确认', '国际服'),
  new PlanetCode('PTPL1204LIFESIM', '碎钱*100、碎木*10、碎石*8', '国际服礼包', '效期未确认', '国际服'),
  new PlanetCode('PTPL1204GA', '碎钱*100、碎木*10、碎石*8', '国际服礼包', '效期未确认', '国际服'),
  new PlanetCode('PTPL1204LIFE3', '石英*3', '国际服礼包', '效期未确认', '国际服'),
];
