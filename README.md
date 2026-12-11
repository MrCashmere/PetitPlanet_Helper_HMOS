# 星谷小帮手 · HarmonyOS

星谷小帮手是一款离线游戏资料工具，提供图鉴与菜谱检索、花卉杂交、友邻喜好查询及兑换码收藏。应用使用 ArkTS、ArkUI 和 C++，随包数据位于 `entry/src/main/resources/rawfile/data/`。

## 构建

首次检出后，在项目根目录创建本机构建配置。

```sh
cp build-profile.example.json5 build-profile.json5
```

用装有 HarmonyOS SDK 26.0.0 及原生工具链的 DevEco Studio 打开项目，选择 `default` 产品构建 HAP。模板生成未签名包。真机安装时，可在 DevEco Studio 中为本机配置签名。

## 许可证

本项目的原创程序代码按 GNU 通用公共许可证第 3 版或任何后续版本授权（`GPL-3.0-or-later`）。游戏名称、商标及资料涉及的第三方权利归各自权利人。完整条款见 [LICENSE](LICENSE)。

原生渲染文件 `entry/src/main/cpp/dock_glass.cpp` 保留 Kyant（2025）和 Liugt（2026）的署名，按 [Apache License 2.0](LICENSES/Apache-2.0.txt) 授权。
