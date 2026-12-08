# 流放死亡法师

独立Godot 4.6／GDScript方格战棋工程。更新：2026-12-08。删除 `旧文件夹` 不影响新版。

## 启动与流程

导入本目录 `project.godot`，F5启动。主菜单“开始游戏”进入路线一；“测试关卡”有四场独立战斗。

- 开局1缚灵苍白夫人（20 HP、基础伤害5、6 AP、速度5）与3无主僵尸。分散、进攻各1 AP，防御3 AP，冥祝5 AP。
- 亡灵先手，缚灵先行动，自动单位随后行动。正式路线前两列部署无主及复生单位，后一列部署缚灵。开局三只僵尸都站在最前一列。
- 苍白夫人存活时，无主按指令行动，未接令则待命。她阵亡后，无主自动寻找敌人。围杀仍需十字三格包围，攻击可命中友军。
- 路线一共10节点，第3、6、9节点是墓地，其余节点从对应遭遇池抽取战斗。
- 每个亡灵回合开始，仍在场的敌我尸体各自有30%概率变为我方复生单位。复生单位自动行动，再次阵亡不留尸体。无主单位使用原型完整生命和伤害。
- 强盗初始士气10。友军阵亡和受伤会降低士气，归零时有75%概率崩溃、25%概率坚韧。亡灵没有士气。
- 墓地的收编和伤害升级各可使用一次。存活随从带入下一场并回满生命；路线进度保存在本次运行中。

## 操作与视觉

左键选中，再点同一单位取消；右键移动。数字键选动作，Esc取消当前动作。WASD、中键拖动镜头，限制在地图附近。右下有等待、结束当前与结束全部；顶部菜单可重试／管理队伍／返回。

世界格子78像素、棋子半径33。士气崩溃的棋子显示惨白色。开场和死亡台词各按单位独立判定20%，流民和拾荒者触发士气结果时另有20%概率说对应台词。开场气泡期间可以操作。

测试四“流民与拾荒者”为1苍白夫人＋8无主僵尸，对阵4流民＋4拾荒者。

## 音乐资源

- `assets/audio/music/menu_theme.wav` 为菜单主题曲《Iron Resolve》。
- `assets/audio/music/wilderness_battle_bgm.wav` 为荒野战斗曲《Scavengers’ Resolve》。

两首曲目已放进项目资源目录，播放逻辑待接入。

## 资料与数据

- [游戏设定与技术规则总览](游戏设定与技术规则总览.md)：游戏明细、单位、配置、技术实现与未来模型AI愿景。
- [单位数据表.xlsx](单位数据表.xlsx)：己方／敌方两个sheet，动作、费用和数值。
- `data/units.json`：单位数值；`data/encounters.json`：敌方配置；`data/routes.json`：节点显示。
- `data/level_01.json`～`level_04.json`：测试关；`level_101`～`104`保留作固定测试夹具。
- `tools/export_unit_reference.py`：单位表生成器（需要openpyxl）；历史根目录及旧文件夹不是新版规则来源。

## 验证

2026-12-08复测了苍白夫人、路线、复生、士气、围杀、测试关卡、墓地、行动顺序、射击遮挡和战术AI等12项专项测试。旧测试未做全量迁移。

```text
godot --headless --path 新版 --script tests/test_pale_lady.gd
godot --headless --path 新版 --script tests/test_corpse_revival.gd
godot --headless --path 新版 --script tests/test_bandit_morale.gd
godot --headless --path 新版 --script tests/test_position_turn_order.gd
godot --headless --path 新版 --script tests/test_campaign.gd
godot --headless --path 新版 --script tests/test_cemetery.gd
godot --headless --path 新版 --quit-after 3
python 新版/tools/export_unit_reference.py --date 2026-12-08
```

从本目录运行时，将 `--path 新版` 改为 `--path .`，Python脚本路径去掉 `新版/`。当前使用传统团队AI与无主／复生自动策略，不训练模型、不预测玩家未来行为；保留未来接入模型的观测与规则边界。分支路线、商店、其他章节和持久存档尚未实现。
