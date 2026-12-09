"""Export the two-sheet unit reference from authoritative runtime definitions."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
UNITS = json.loads((ROOT / "data/units.json").read_text(encoding="utf-8"))
ENEMY_KEYS = ["scavenger", "vagrant", "raider", "ambusher", "brute", "butcher", "dog", "executioner", "headhunter", "hook", "shield"]
ALLY_KEYS = ["pale_lady", "pale_knight", "bound_zombie", "hollow_zombie", "revenant", "hollow_hook", "hollow_ghoul"]
for key in ENEMY_KEYS:
    for prefix in ["hollow_", "bound_"]:
        if prefix + key in UNITS and prefix + key not in ALLY_KEYS:
            ALLY_KEYS.append(prefix + key)


def action(d, slot="normal"):
    k, b = d[slot], d["damage"]
    if not k:
        return "无"
    effects = {
        "BLESSING": f"9×9内一名存活友军（可选自己），当前生命、最大生命和基础伤害各+{b}，至下一亡灵回合开始",
        "SLASH": f"十字1格单体，{b}伤害",
        "SCRATCH": f"十字1格单体，{b}伤害",
        "SWEEP": f"周围8格各{b}伤害，含友伤",
        "CLEAVE": f"十字1格单体，{b * 2}伤害",
        "BRACE": f"八邻格一名单位先受1基础伤害，可空放；主动步行进入、区内移动、离开，每步{b}基础伤害；可反复触发且不另扣AP，自身移动解除",
        "DISARM": f"十字1格，{b}伤害＋缴械一回合",
        "PROTECT": "八邻格友军所受伤害转给自己；不连锁，独立创伤伤害除外；自身移动解除",
        "BASH": f"十字1格，{b}伤害＋眩晕一回合",
        "CARVE": f"十字1格，{b}伤害＋1创伤",
        "STONE": f"八向直线3格，{b}伤害＋挫伤",
        "CHOP": f"十字1格，连续2次{b}伤害",
        "SHOOT": f"八向直线5格，{b}伤害",
        "CRUSH_ADVANCE": f"十字1格，{b}伤害",
        "LACERATE": f"十字1格，{b}伤害＋1创伤",
        "BITE": f"十字1格，{b}伤害＋1创伤",
        "SLAUGHTER": f"选择十字方向，前方与其两侧共3格，各{b}伤害＋1创伤，含友伤",
        "EXECUTION": f"十字1格，{b * 2}伤害",
        "HAMSTRING": f"八向直线5格，{b}伤害＋3创伤",
        "REND": f"十字1格，敌方单体受{b}伤害",
    }
    text = f"{d[slot + '_name']}：{d[slot + '_cost']}AP；{effects[k]}"
    if k in ["STONE", "SHOOT", "HAMSTRING"]:
        text += "；障碍挡弹，单位／尸体拦截"
    if slot == "special":
        text += "；仅限被包围单位"
    return text + surround_text(d,k)


def surround_text(d, kind):
    upgrade = d.get("surround_upgrades", {}).get(kind)
    return f"；围杀自动强化：{upgrade['description']}" if upgrade else ""


def normal_actions(d):
    if "command_costs" not in d:
        parts = [action(d)]
        for kind, extra in d.get("extra_actions", {}).items():
            effects = {
                "CLEAVE": "十字1格单体，基础伤害×2",
                "EXECUTION": "十字1格单体，基础伤害×2",
                "GUARD_ALLY": "替十字相邻一名友军承伤一回合，期间不能移动",
                "DEVOUR": "吞噬十字相邻尸体，最大生命增加其当前生命值，并回满生命",
            }
            parts.append(f"{extra['name']}：{extra['cost']}AP；{effects[kind]}{surround_text(d,kind)}")
        if d["normal_cost"] > d["ap"]:
            parts.append("横扫费用超过默认AP，默认不可使用")
        return "；".join(parts)
    costs = d["command_costs"]
    return "；".join([
        f"分散：{costs['SCATTER']}AP，仆役拉开间距",
        f"进攻：{costs['ORDER_ATTACK']}AP，仆役及复生单位向指定格推进并攻击沿途可命中的敌人；目标格友军或尸体也会被攻击",
        f"防御：{costs['ORDER_DEFEND']}AP，仆役向指定格推进并优先绕开敌人",
        action(d),
    ])


def markdown_table(keys):
    lines = ["| 单位 | HP | 速度 | AP | 基础伤害 | 普通动作 | 优势动作 |", "|---|---:|---:|---:|---:|---|---|"]
    for key in keys:
        d = UNITS[key]
        lines.append(f"| {d['name']} | {d['hp']} | {d['speed']} | {d['ap']} | {d['damage']} | {normal_actions(d)} | {action(d, "special")} |")
    return "\n".join(lines)


def export(date):
    from openpyxl import Workbook
    from openpyxl.styles import Alignment, Font, PatternFill
    from openpyxl.utils import get_column_letter

    workbook = Workbook()
    workbook.remove(workbook.active)
    for title, keys in [("己方", ALLY_KEYS), ("敌方", ENEMY_KEYS)]:
        sheet = workbook.create_sheet(title)
        sheet.append(["新版单位数据｜" + title])
        sheet.merge_cells("A1:K1")
        sheet.append([f"更新：{date}。全部独立AP；伤害未计特性和挫伤；围杀须十字三格包围。灵魂系统已废除。"])
        sheet.merge_cells("A2:K2")
        sheet.append(["单位", "类别／阵营", "控制方式", "生命值", "速度", "AP上限", "基础伤害", "移动", "普通动作", "优势动作", "特性／说明"])
        for key in keys:
            d = UNITS[key]
            ally = title == "己方"
            control = "自动" if not ally or key.startswith("hollow_") else "玩家"
            trait = "尸阵：尸体计入十字三格包围" if ally else ("众志成城：十字每名王国军友军使伤害+1" if key in ["hook", "shield"] else "恃众凌弱：目标被包围时基础伤害+1")
            sheet.append([d["name"], d["role"], control, d["hp"], d["speed"], d["ap"], d["damage"], "上下左右每格1AP", normal_actions(d), action(d, "special"), trait])
        end = sheet.max_row
        sheet.auto_filter.ref = f"A3:K{end}"
        sheet.freeze_panes = "D4"
        for row in sheet.iter_rows():
            for cell in row:
                cell.alignment = Alignment(vertical="top", wrap_text=True)
                cell.font = Font(name="Microsoft YaHei", size=10, color="19383B")
                if cell.row <= 3:
                    cell.fill = PatternFill("solid", fgColor="204A50")
                    cell.font = Font(name="Microsoft YaHei", size=11, bold=True, color="FFFFFF")
                elif cell.row % 2 == 0:
                    cell.fill = PatternFill("solid", fgColor="EAF2F1")
        for col, width in enumerate([25, 20, 11, 9, 8, 10, 11, 20, 65, 60, 65], 1):
            sheet.column_dimensions[get_column_letter(col)].width = width
        sheet.row_dimensions[1].height = 30
        sheet.row_dimensions[2].height = 36
        for row in range(4, end + 1):
            sheet.row_dimensions[row].height = 90
        sheet.sheet_properties.pageSetUpPr.fitToPage = True
        sheet.page_setup.orientation = "landscape"
        sheet.page_setup.paperSize = sheet.PAPERSIZE_A3
        sheet.page_setup.fitToWidth = 1
        sheet.page_setup.fitToHeight = 0
        sheet.print_title_rows = "1:3"
        if title == "己方":
            note_row = sheet.max_row + 2
            sheet.cell(note_row, 1, "复生：死亡单位的永久生命上限与基础伤害各÷2，向上取整、最低1；例如禁卫为10HP、3基础伤害。AP、速度、技能费用不变；可执行当前进攻指令，不可收编，再次死亡不留尸体。仆役单位使用原型完整数值；残魂钩镰兵的生命与伤害为原型的1/5，向上取整、最低1。")
            sheet.merge_cells(start_row=note_row, start_column=1, end_row=note_row, end_column=11)
            sheet.cell(note_row, 1).alignment = Alignment(vertical="top", wrap_text=True)
            sheet.cell(note_row, 1).font = Font(name="Microsoft YaHei", size=10)
            sheet.row_dimensions[note_row].height = 45
    workbook.save(ROOT / "单位数据表.xlsx")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--date", required=True, help="Reference update date, YYYY-MM-DD")
    export(parser.parse_args().date)
