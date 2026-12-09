# 流放死亡法师

Godot 4.7／GDScript 方格战棋。导入本目录的 project.godot 后按 F5 启动。更新日期为 2026-12-09。

## 游戏流程

- 第一幕荒野路线共10个节点，第3、6、9节点是墓地，其余节点是战斗。
- 开局为苍白夫人（缚灵）和三名僵尸（仆役）。苍白夫人为20 HP、基础伤害5、6 AP、速度10。分散、进攻、防御各3 AP，冥祝5 AP。
- 亡灵先手，缚灵先于自动单位，各组按速度行动。苍白夫人存活时，仆役依指令行动，未接令则待命。她阵亡后，仆役自主寻找敌人。
- 队伍管理提供2×16布阵格。第一排放仆役和残魂，第二排放缚灵。六个独立测试均可在开战前调整站位。
- 每个亡灵回合开始，场上的己方尸体各有30%概率复生。复生单位的生命与基础伤害减半、向上取整，再次阵亡时不留尸体。
- 亡灵和强盗的围杀强化随普通攻击自动触发。强盗分散包围、集火并优先避开友伤；士气归零后基础伤害减半、向上取整。

## 操作与音乐

左键选择单位或目标，右键移动，数字键选动作，Esc 取消。用 WASD 或中键拖动镜头。可以结束当前单位，也可以结束己方全部剩余行动。开场对白期间可以操作。

测试一“荒野远射阵”可测试猎命者和伏击者。测试六“食尸鬼与强盗”可测试吞噬。

| 音乐 | assets/audio/music 下的文件 |
|---|---|
| 菜单曲《Iron Resolve》 | menu_theme.wav |
| 荒野战斗曲《Scavengers’ Resolve》 | wilderness_battle_bgm.wav |
| 第一幕营地、墓地和结算曲 | act1_exploration.wav |
| 《Sorrowful Prologue》 | sorrowful_prologue.mp3 |

## 资料与验证

- [游戏设定与技术规则总览](游戏设定与技术规则总览.md)包含战斗规则、路线、测试阵容和技术说明。
- [单位数据表](单位数据表.xlsx)列出己方和敌方数值、动作及围杀强化。
- 单位数值见 data/units.json；正式遭遇见 data/encounters.json；独立测试见 data/level_01.json 至 level_06.json。

Godot 4.7.1 无头回归测试共32项，全部通过。从仓库根目录运行：

    godot --headless --path 新版 --script res://tests/test_encirclement_actions.gd
    godot --headless --path 新版 --script res://tests/test_campaign.gd
    python 新版/tools/export_unit_reference.py --date 2026-12-09

表格生成器需要 openpyxl。
