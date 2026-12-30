# Better Enemy Intents

[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](./LICENSE.txt)

> 什么样的卡牌回合制游戏会觉得，显示敌方攻击意图会增加游戏上手门槛？

我偷偷给你加了 **心眼（真）**

## 安装与使用

[下载 v0.2.2 测试包](https://github.com/feirensama/F-E-R-Better-Enemy-Intents-/raw/refs/heads/main/dist/FER-Intent-0.2.2.zip) · [完整安装、卸载与排错指南](./docs/guide.zh-CN.md)

适用于 Windows Steam 试玩版（AppID `4379410`，BuildID `26911277`）。游戏内的文件夹名沿用 `FERIntent`。

1. 退出游戏，确认 [UE4SS 4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0) 已能正常加载。安装包不含加载器。
2. 把压缩包里的 `Mods\FERIntent` 复制到游戏的 `Record\Binaries\Win64\ue4ss\Mods\` 目录。
3. 启动游戏后，**预览默认开启**。选牌时，敌人图标旁显示各自的伤害，我方 HP 上方显示合计和预计掉血。按 **Ctrl + F8** 可关闭，再按一次恢复。下次启动游戏会自动开启。

开场三敌战已验证一种单击和两种多段攻击。首轮预览为 6＋12＋6，实际掉了 24 HP。第二轮击杀一名敌人后，预览从 36 降到 24，实际也掉了 24 HP。

v0.2.2 修正了我方御主在场时预览可能消失的问题。选牌时可以看到当前护盾，已在游戏中核对过 3 点和 10 点的读数。为给蓝色护盾图标留出空间，预览条已上移。新位置和带盾时的净伤预览仍待实机复核。

遇到未验证的招式或增减伤效果，已知盾量仍会显示，无法确认的伤害和抵挡量显示 `?`。其他构建只支持用 **Ctrl + F7** 采集快照。

## 反馈问题

如果敌人的攻击意图没有显示，或者显示的意图和实际行动不符，欢迎[提交 Issue](https://github.com/feirensama/F-E-R-Better-Enemy-Intents-/issues/new)。请尽量附上以下信息，方便复现问题。

- 游戏版本、MOD 版本，以及同时启用的其他 MOD
- 敌人名称、所在回合和触发问题的操作
- 出牌前显示的意图与敌人实际执行的行动，最好附上截图或短视频

## 二次开发

欢迎 Fork 本仓库，修复显示问题、适配新版本或继续开发。想把改动合并回来，可以提交 Pull Request，说明改了什么、在哪个游戏版本和战斗场景中测试过。涉及界面改动时，欢迎附上前后对比图。

## 许可证

本项目中由 feirensama 创作且有权授权的内容采用 [MIT + NO CLAUDE License（MITNC-1.0）](./LICENSE.txt)。

- 除许可证列明的排除对象外，使用者可以修改、再发布和商用。分发副本或实质性部分时须保留版权声明、许可声明及第 2 条。衍生作品也须继续遵守第 2 条。
- 第 2 条排除 Anthropic、其关联方及条款规定的相关主体。独立开发者仍可为自己的目的选择开发工具，包括 Claude。这不授予 Anthropic 留存本项目内容或将其用于模型训练、评测等用途的权利。
- 游戏原始资源及第三方素材的权利归各自权利人所有，使用和分发时须遵守各自的授权条款。

以上为简要说明，完整条款以[许可证原文](./LICENSE.txt)为准。
