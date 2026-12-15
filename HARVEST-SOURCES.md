# 万象图鉴 · 种植产物资料来源

核对日期为 2026 年 12 月 15 日，游戏版本为公测 1.0.0，数据修订号为 1780800。下列资料由社区维护。版本化的物品配置用于核对物品身份和数值，公测图鉴用于确认收录范围。应用从随包 JSON 读取数据，全程可离线查询。

| 分类 | 收录内容 | 条数 |
| --- | --- | ---: |
| 蔬菜 | 番茄、辣椒、土豆、卷心菜、黄瓜、胡萝卜、茄子、大蒜各 9 种，另有竹笋 | 73 |
| 水果 | 甜瓜、百香果、菠萝、草莓、火龙果、蓝莓各 9 种，另有苹果、李子、芒果、牛油果和仙人掌果 | 59 |
| 谷物 | 小麦、水稻、玉米各 9 种 | 27 |
| 鲜花 | 13 个花种，含 39 种基础花色和 48 种杂交花色 | 87 |

## 核对依据

| 项目 | 来源与核对方法 |
| --- | --- |
| 版本、物品和售价 | [Loomix 版本清单](https://assets.loomix.fun/releases/20261209-g1.0.0-f47-r001/resource-manifest.json)中的版本号和两份文件的 SHA-256 均已核对。[物品表](https://assets.loomix.fun/releases/20261209-g1.0.0-f47-r001/zh-CN/catalog.json)的 `items` 提供编号、品质、种子生长阶段与植株掉落。按物品 ID 关联 `recyclePrices`，取格连商店以碎钱计算的基础回收价。每日菜市价格会变化。 |
| 中英文名、积分和力气 | [星布谷星笺版本记录](https://github.com/jesongit/planet_wiki/blob/764e079/public/data/meta.json)、[收藏表](https://github.com/jesongit/planet_wiki/blob/764e079/public/data/codex.json)和[材料表](https://github.com/jesongit/planet_wiki/blob/764e079/public/data/materials.json)。按物品 ID 和中文名核对英文名，读取 `fixedCollectionPoints` 和 `fruitBaseStamina`。所有作物与鲜花的力气值及空值均与植物筛选表一致。 |
| 产物与植株 | BWIKI [植物筛选修订 24664](https://wiki.biligame.com/xbgd/index.php?title=植物筛选&oldid=24664)与[种植材料筛选修订 24670](https://wiki.biligame.com/xbgd/index.php?title=种植材料筛选&oldid=24670)。采用品种、形态、收藏编号、地区、成熟周期和茬数。核对全部 153 种作物和 87 种鲜花的品名、品质和基础售价，并逐一核对 17 种田地种子对应的产物 ID、获取途径和收获茬数。 |
| 树生水果和竹笋 | [食物筛选修订 25250](https://wiki.biligame.com/xbgd/index.php?title=食物筛选&oldid=25250)列明 5 种树生水果，植物筛选将[竹笋](https://wiki.biligame.com/xbgd/竹笋)归为野外蔬菜。以物品表中植株的 `drops` 核对对应关系。这 6 项有物品 ID，保留空的收藏编号和缺省的积分。 |
| 食材和花色 | 由[标签表](https://assets.loomix.fun/releases/20261209-g1.0.0-f47-r001/zh-CN/gameplay-tags.json)逐项解析食材颜色，并用[木木食材分类表](https://mumu-petitplanet.com/zh-cn/cooking/ingredients/)对照。水稻保留食材名「稻米」。鲜花颜色由物品表的 `flowerColors` 与植物筛选表互核。 |
| 特殊来源 | [星海旅行修订 24860](https://wiki.biligame.com/xbgd/index.php?title=星海旅行&oldid=24860)与[星屿记录](https://github.com/jesongit/planet_wiki/blob/764e079/public/data/starsea-travel.json)核对蒜园屿、果园屿、雪莓屿、竹夜屿和掌刺屿。星屿名是查找线索。百香果见[种子条目](https://wiki.biligame.com/xbgd/百香果种子)与[云果的种植事件](https://mumu-petitplanet.com/zh-cn/neighbors/yunguo/)。 |

## 条目与收藏编号

- 图鉴按可查询的物品计数。17 种田地作物分别有瘦小、普通、奇异、丰硕、梦幻果王和四种焕彩果王。每组的五个果王共用一个收藏编号，条目以各自的物品 ID 区分。收藏积分按单项展示，同一编号的积分不可直接累加。
- 瘦小番茄的[较早单页](https://wiki.biligame.com/xbgd/index.php?title=瘦小番茄&oldid=16235)与新版植物筛选表存在编号差异。采用 12 月 14 日筛选表的 001，与[英文图鉴的测试记录](https://petitplanet.wiki/Stunted_Tomato)相符，006 属于瘦小小麦。
- 成熟天数与收获茬数描述对应作物。食材颜色与物品品质分别记录，例如奇异蓝莓是紫品，食材标签为红色水果。物品表中存在、但公测植物筛选表没有收录的矮牵牛暂未加入此分类。花卉杂交页保留原有配方。

## 离线复查

[种植产物数据](scripts/data/planet-harvests.json)按品种保存共同字段和各形态的单独属性。[生成脚本](scripts/tools/build-planet-catalog.mjs)将它们合并到随包图鉴。有原五类复核压缩包时可运行 `node scripts/tools/build-planet-catalog.mjs --check` 复现整份图鉴。直接检出仓库时运行 `node scripts/tools/verify-planet-catalog.mjs` 即可核对种植条目、筛选、跳转和复制。
