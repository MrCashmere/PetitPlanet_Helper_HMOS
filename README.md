# 星谷小帮手 · HarmonyOS

星谷小帮手是一款 HarmonyOS 离线游戏资料工具。图鉴和菜谱随应用安装，兑换码的使用标记和友邻收集进度保存在本机。

[下载最新版未签名 HAP](https://github.com/MrCashmere/PetitPlanet_Helper_HMOS/releases/latest)。在发布页的 Assets 中选择 `.hap` 文件，真机安装前需先签名。

## 功能

- 在图鉴中按分类、名称和标签查找物品，查看收藏和套装信息。
- 在「家具」分类中查看获取途径、占地尺寸、颜色、材质、常驻/限时、相关活动与友邻、购买价、售价和收藏状态，并查看手工图桌制作材料、创想卡及其来源。
- 在「种植」分类中查找蔬菜、水果、谷物和鲜花，按食材颜色、成熟天数或收获茬数筛选，查看获取途径和售价。
- 在「采集」分类中查找树木、灌木、野草、矿产、木材、野果与蘑菇、海滩材料等 171 项资料，基础材料可查看品质、获取途径、描述与售价。
- 按食材反查菜谱，也可组合搜索风味、耗时和食用效果。详情列出厨具、备选食材、力气恢复量和售价。
- 按花色查找杂交亲本。
- 查看友邻的礼物喜好，勾选已解锁的条目，并记录、编辑或撤销送礼记录。
- 按区服筛选兑换码，一键复制并标记使用状态。

## 构建

首次检出后，在项目根目录创建本机构建配置。

```sh
cp build-profile.example.json5 build-profile.json5
```

用装有 HarmonyOS SDK 26.0.0 及原生工具链的 DevEco Studio 打开项目，选择 `default` 产品构建 HAP。模板生成未签名包。真机安装时，可在 DevEco Studio 中为本机配置签名。

## 源码与验证

页面、数据模型和本机存储位于 `entry/src/main/ets/`，原生渲染代码位于 `entry/src/main/cpp/`，图鉴与菜谱位于 `entry/src/main/resources/rawfile/data/`。种植条目的核对依据见[种植产物资料来源](HARVEST-SOURCES.md)，采集与基础材料的核对依据见[采集与基础材料资料来源](GATHERING-SOURCES.md)，家具与制作方式的核对依据见[家具资料来源](FURNITURE-SOURCES.md)。在项目根目录使用 Node.js 24 运行以下命令，可检查 ArkTS 源文件的词法闭合情况，并验证图鉴和菜谱的数据、筛选与复制功能。

```sh
node scripts/tools/check-lexical-closure.mjs
node scripts/tools/verify-planet-catalog.mjs
node scripts/tools/verify-planet-recipes.mjs
```

## 许可证

本项目的原创程序代码按 GNU 通用公共许可证第 3 版或任何后续版本授权（`GPL-3.0-or-later`）。游戏名称、商标及资料涉及的第三方权利归各自权利人。完整条款见 [LICENSE](LICENSE)。

原生渲染文件 `entry/src/main/cpp/dock_glass.cpp` 保留 Kyant（2025）和 Liugt（2026）的署名，按 [Apache License 2.0](LICENSES/Apache-2.0.txt) 授权。
