export class PlanetNeighbor {
  id: string;
  name: string;
  region: string;
  gifts: string[];
  tags: string[];
  rejected: string[];
  alias: string;

  constructor(id: string, name: string, region: string, gifts: string[],
    tags: string[], rejected: string[], alias: string = '') {
    this.id = id;
    this.name = name;
    this.region = region;
    this.gifts = gifts;
    this.tags = tags;
    this.rejected = rejected;
    this.alias = alias;
  }

  matches(query: string): boolean {
    const term = query.trim();
    return [this.name, this.region, this.alias].concat(this.gifts, this.tags, this.rejected)
      .some((entry: string): boolean => entry.includes(term));
  }

  markable(): string[] {
    return this.gifts.concat(this.tags);
  }
}

export const PLANET_NEIGHBORS: PlanetNeighbor[] = [
  new PlanetNeighbor('yunguo', '云果', '初始', ['外婆菜饭', '竹子', '竹香苹果冰', '苹果'],
    ['红色', '绿色', '农牧装饰', '肥料', '竹制', '神秘菜肴'], ['黑色', '塑料']),
  new PlanetNeighbor('duojielang', '多杰朗', '禾夏', ['牧流云制帽箱', '冬虫夏草煲'],
    ['红色', '橙色', '藤草', '烧烤', '头部饰品', '含海鲜', '浪漫'], ['甲虫', '金属']),
  new PlanetNeighbor('yizuoqi', '伊佐奇', '禾夏', ['黄金大兜丸雕像', '野趣犬屋', '独角仙米面包', '独角仙'],
    ['黄色', '甲虫', '木制', '街道装饰', '运动'], ['水生生物', '古典']),
  new PlanetNeighbor('manman', '蛮蛮', '禾夏', ['桃林侠风木人桩', '桃林侠风梅花桩', '专业放映机'],
    ['白色', '黑色', '含水果', '拖鞋'], ['辣椒', '浅黄循环回收箱'], '蜜蜜'),
  new PlanetNeighbor('safeili', '萨飞里', '塔法', ['落日原风滚草', '手作虎斑猫玩偶', '黄花仙人球盆栽', '拾穗麦草垛', '骄阳橙运动鞋'],
    ['棕色', '藤草', '烧烤'], ['浴缸', '饮品', '果蔬沙拉']),
  new PlanetNeighbor('tika', '缇卡', '塔法', ['果果乐实验箱', '时尚黑猫眼墨镜', '百果甜甜圈', '牛油果'],
    ['绿色', '毛线', '木制', '树生水果', '农牧装饰', '含水果'], ['杂草', '学术用品'], '提卡'),
  new PlanetNeighbor('hapeinuo', '哈佩诺', '塔法', ['泊光启航氛围灯', '泊光充能书柜', '有电充电桩', '卡拉红汁炖肉'],
    ['彩色', '炖菜', '木制', '眼镜'], ['玻璃', '笔记本电脑']),
  new PlanetNeighbor('rebeier', '热贝尔', '沐雪季', ['流金石', '轰炸大菇肉'],
    ['青色', '绿色', '石制', '荤菜', '冰箱'], ['塑料', '素菜', '古典']),
  new PlanetNeighbor('mianduoli', '绵朵莉', '沐雪季', ['毛绒天空玩偶', '眠月睡袍', '云朵小饼干', '杂草'],
    ['白色', '蓝色', '玩偶', '鲜花', '连衣裙', '含番茄'], ['金属', '海岸生物', '含海鲜']),
  new PlanetNeighbor('heyu', '鹤玉', '沐雪季', ['鹤长生书法组', '得闲茶炉', '地三鲜', '迎客松种子'],
    ['白色', '黑色', '甜点', '浴缸', '水景'], ['荤菜'])
];
