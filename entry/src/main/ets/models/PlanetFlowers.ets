export type FlowerQuality = '优质' | '珍稀' | '特等';

export class FlowerParents {
  first: string;
  second: string;

  constructor(first: string, second: string) {
    this.first = first;
    this.second = second;
  }
}

export class FlowerCross {
  parents: FlowerParents[];
  result: string;
  quality: FlowerQuality;

  constructor(first: string, second: string, result: string, quality: FlowerQuality, alternatives: FlowerParents[] = []) {
    this.parents = [new FlowerParents(first, second)].concat(alternatives);
    this.result = result;
    this.quality = quality;
  }
}

export class PlanetFlower {
  name: string;
  region: string;
  source: string;
  crosses: FlowerCross[];

  constructor(name: string, region: string, source: string, crosses: FlowerCross[]) {
    this.name = name;
    this.region = region;
    this.source = source;
    this.crosses = crosses;
  }

  fullName(color: string): string {
    if (this.name === '紫罗兰' && color === '紫') {
      return this.name;
    }
    return color + this.name;
  }

  private searchTerm(query: string): string {
    let term = query.trim().replace('黑绒紫罗兰', '雾绒紫罗兰').replace('浅粉雏菊', '淡粉雏菊')
      .replace('香槟雏菊', '淡粉雏菊').replace('摇篮百子莲', '摇蓝百子莲').replace('松叶牡丹', '大花马齿苋');
    if (!term.includes('大花马齿苋')) {
      term = term.replace('马齿苋', '大花马齿苋');
    }
    return term.replace('炽霞大花马齿苋', '绮霞大花马齿苋');
  }

  recipesFor(query: string): FlowerCross[] {
    const term = this.searchTerm(query);
    if (this.name.includes(term)) {
      return this.crosses;
    }
    const exact = this.crosses.filter((cross: FlowerCross): boolean => this.fullName(cross.result) === term);
    return exact.length > 0 ? exact : this.crosses.filter((cross: FlowerCross): boolean =>
      this.fullName(cross.result).includes(term) || cross.parents.some((pair: FlowerParents): boolean =>
        this.fullName(pair.first).includes(term) || this.fullName(pair.second).includes(term)));
  }
}

export const FLOWER_SWATCHES: Record<string, string> = {
  '淡粉': '#EB9FBA', '青夏': '#A8C851', '堇紫': '#8060B5', '灿黄': '#E5A336',
  '紫霞': '#AB71C9', '黑绒': '#753E61', '奶黄': '#E6C960', '浅粉': '#F4A995',
  '淡蓝': '#8CBFE4', '绯粉': '#DA7098', '星漫': '#6853BA', '奶桃': '#F1B4AE',
  '嫣紫': '#A374D6', '嫣红': '#CB607C', '鹅黄': '#E9C153', '嫣夜': '#9753AB',
  '星什': '#3656A7', '雾绒': '#563A7A', '炽橙': '#E68A46', '瑰茶': '#CF898E',
  '炽霞': '#E99554', '雀黄': '#E7B148', '蓝白': '#9CD1DD', '摇蓝': '#92AFC6',
  '炽金': '#ECB650', '玉金': '#E1CC74', '香槟': '#E6B898', '霞粉': '#EC8CAA',
  '浅蓝': '#71C4D9', '寒霜': '#A0D5E8', '绮霞': '#E99554', '朝颜': '#EBA5BE', '浅紫': '#C3A4E6'
};

const shop = '格连商店 · 露卡树 13 级解锁高山区域';
export const PLANET_FLOWERS: PlanetFlower[] = [
  new PlanetFlower('雏菊', '禾夏', shop + '的青雏菊', [
    new FlowerCross('白', '黄', '淡粉', '优质'), new FlowerCross('青', '青', '青夏', '优质'),
    new FlowerCross('淡粉', '青夏', '堇紫', '珍稀')
  ]),
  new PlanetFlower('百合', '禾夏', shop + '的青百合', [
    new FlowerCross('白', '黄', '灿黄', '优质'), new FlowerCross('青', '青', '紫霞', '优质'),
    new FlowerCross('紫霞', '紫霞', '黑绒', '珍稀')
  ]),
  new PlanetFlower('月季', '禾夏', shop + '的青月季', [
    new FlowerCross('粉', '蓝', '紫霞', '优质'), new FlowerCross('青', '青', '奶黄', '优质'),
    new FlowerCross('紫霞', '紫霞', '黑绒', '珍稀')
  ]),
  new PlanetFlower('风铃草', '禾夏', '禾夏星屿采集', [
    new FlowerCross('白', '白', '浅粉', '优质'), new FlowerCross('青', '黄', '淡蓝', '优质'),
    new FlowerCross('黄', '浅粉', '绯粉', '珍稀'),
    new FlowerCross('淡蓝', '绯粉', '星漫', '特等', [new FlowerParents('绯粉', '绯粉')])
  ]),
  new PlanetFlower('小丽花', '禾夏', '禾夏星屿采集', [
    new FlowerCross('黄', '青', '奶黄', '优质'), new FlowerCross('黄', '橙', '淡粉', '优质'),
    new FlowerCross('奶黄', '淡粉', '奶桃', '珍稀'), new FlowerCross('淡粉', '淡粉', '嫣紫', '珍稀')
  ]),
  new PlanetFlower('紫罗兰', '禾夏', '禾夏星屿采集', [
    new FlowerCross('紫', '粉', '嫣红', '优质'), new FlowerCross('粉', '青', '鹅黄', '优质'),
    new FlowerCross('紫', '嫣红', '嫣夜', '珍稀'), new FlowerCross('鹅黄', '嫣夜', '星什', '特等'),
    new FlowerCross('嫣夜', '嫣夜', '雾绒', '特等')
  ]),
  new PlanetFlower('向日葵', '塔法', shop + '的绿向日葵', [
    new FlowerCross('红', '黄', '炽橙', '优质'), new FlowerCross('绿', '绿', '奶黄', '优质'),
    new FlowerCross('炽橙', '奶黄', '淡粉', '珍稀')
  ]),
  new PlanetFlower('帝王花', '塔法', shop + '的红帝王花', [
    new FlowerCross('紫', '白', '奶桃', '优质'), new FlowerCross('红', '红', '瑰茶', '优质'),
    new FlowerCross('瑰茶', '瑰茶', '炽霞', '珍稀')
  ]),
  new PlanetFlower('朱顶红', '塔法', shop + '的橘朱顶红', [
    new FlowerCross('白', '红', '奶桃', '优质'), new FlowerCross('橘', '橘', '雀黄', '优质'),
    new FlowerCross('雀黄', '雀黄', '青夏', '珍稀')
  ]),
  new PlanetFlower('百子莲', '塔法', '塔法星屿采集', [
    new FlowerCross('白', '紫', '奶桃', '优质'), new FlowerCross('白', '蓝', '蓝白', '优质'),
    new FlowerCross('白', '蓝白', '摇蓝', '珍稀'), new FlowerCross('紫', '奶桃', '黑绒', '珍稀')
  ]),
  new PlanetFlower('美人蕉', '塔法', '塔法星屿采集', [
    new FlowerCross('红', '橙', '奶桃', '优质'), new FlowerCross('黄', '黄', '炽金', '优质'),
    new FlowerCross('炽金', '炽金', '玉金', '珍稀'), new FlowerCross('奶桃', '玉金', '香槟', '特等')
  ]),
  new PlanetFlower('大花马齿苋', '塔法', '塔法星屿采集', [
    new FlowerCross('白', '紫', '嫣红', '优质'), new FlowerCross('黄', '紫', '炽橙', '优质'),
    new FlowerCross('白', '嫣红', '奶桃', '珍稀'), new FlowerCross('黄', '奶桃', '绮霞', '特等'),
    new FlowerCross('奶桃', '奶桃', '霞粉', '特等')
  ]),
  new PlanetFlower('冰凌花', '沐雪季', '沐雪季 · 禾夏 H84 区星屿采集', [
    new FlowerCross('白', '红', '奶桃', '优质'), new FlowerCross('白', '橙', '奶黄', '优质'),
    new FlowerCross('白', '奶黄', '浅蓝', '珍稀'), new FlowerCross('白', '浅蓝', '寒霜', '特等')
  ]),

  new PlanetFlower('矮牵牛', '其他', '', [
    new FlowerCross('白', '红', '朝颜', '优质'), new FlowerCross('紫', '紫', '浅紫', '优质'),
    new FlowerCross('朝颜', '浅紫', '浅蓝', '珍稀')
  ])
];
