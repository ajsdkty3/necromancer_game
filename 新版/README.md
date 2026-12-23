# 流放死亡法师

用 Godot 4.x（GL Compatibility，本轮验证 4.7.1）打开本目录的 `project.godot`，按 F5 运行 `Battle.tscn`。新会话请先读[项目交接](项目交接.md)。

拉取更新后请等待编辑器完成资源导入。若路线二的地面全白、棋子和树木仍然正常，检查日志中是否缺少 `campaign_ground.png` 对应的 `.ctex`。在本目录执行 `godot --headless --import` 后重新启动游戏即可重建本地缓存。

- [现行规则与单位数值](游戏设定与技术规则总览.md)记录正式路线、战斗和残骸经济。
- [本轮变更记录](本轮变更记录.md)按日期记录版本差异。[测试基线](测试基线.md)列出未通过的脚本和首次错误。
- [12 月 18 日的旧规则](history/2026-12-18-规则.md)保留早期设计、剧情和历史测试，旧数值及流程仅供追溯。

## 试玩

正式游戏在主菜单选路线。路线二为11节点单线（前两节点招募，3／5／7／9／11节点战斗，无Boss），路线三保留分支地图，两者独立进度。路线二已使用第32测试关的荒野美术和14×10战场，队伍管理支持拖动调整阵型和候补。看最新美术请进测试关卡的 **荒野古道 · 隐藏 UI 14×10（第 32 关）**。也可直接运行 `preview/gallows/CleanViewTest.tscn`。

第 32 关左下角的半透明按钮可隐藏或恢复界面。隐藏后仍可滚轮缩放、中键拖动、按 C 切换视角。当前行动格在隐藏UI后仍高亮。[全景](../MeadowShots/road32-corner-1.jpg) · [低视角](../MeadowShots/road32-corner-2.jpg)

开局固定亡灵先手。左键选单位或确认技能目标，默认选中后左右键均可移动到合法空格。技能选目标时右键取消。数字键对应技能栏。等待保留 AP 并移到队尾，每轮限一次。按 Esc 打开菜单。开场为中等距离，滚轮缩放，F全图总览。

## 本地验证

在此目录执行，下例假定 Godot 可执行文件已加入 PATH。首次运行先导入资源。无头模式只验证加载和逻辑，画面检查请运行最后一行。

```powershell
godot --headless --import
godot --headless --quit-after 5
godot --headless --script res://tests/test_casualty_rewards.gd
godot --headless --script res://tests/test_route_two_linear.gd
godot --headless --script res://tests/test_skeleton_variants.gd
godot --headless --script res://tests/test_mage_summon_config.gd
godot res://preview/gallows/CleanViewTest.tscn
```
