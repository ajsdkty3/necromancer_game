"""Export the two-sheet unit reference from authoritative runtime definitions."""
import argparse
import json
from pathlib import Path
from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

ROOT = Path(__file__).resolve().parents[1]
UNITS = json.loads((ROOT / "data/units.json").read_text(encoding="utf-8"))
ENEMY_KEYS = ["scavenger", "vagrant", "raider", "ambusher", "brute", "butcher", "dog", "executioner", "headhunter", "hook", "shield"]
ALLY_KEYS = ["pale_lady", "pale_knight", "bound_zombie", "hollow_zombie", "revenant", "hollow_hook"]
for key in ENEMY_KEYS:
    for prefix in ["hollow_", "bound_"]:
        if prefix + key in UNITS and prefix + key not in ALLY_KEYS:
            ALLY_KEYS.append(prefix + key)


def action(d, slot="normal"):
    k, b = d[slot], d["damage"]
    if not k:
        return "无"
    effects = {
        "DEATH_EMBRACE": f"7×7内一名存活友军（可选自己），恢复{b}生命，不超过其生命上限",
        "WITHER": "9×9内单个敌人，施加3层创伤",
        "SLASH": f"十字1格单体，{b}伤害",
        "SCRATCH": f"十字1格单体，{b}伤害",
        "THRUST": f"十字1格单体，{b * 2}伤害",
        "GNAW": f"十字1格单体，{b}伤害；按实际扣血量治疗自己，不超过生命上限",
        "SWEEP": f"周围8格各{b}伤害，含友伤",
        "CLEAVE": f"十字1格单体，{b * 2}伤害",
        "BRACE": f"八邻格敌人先受1基础伤害，可空放；主动步行进入、区内移动、离开，每步{b}基础伤害；可反复触发且不另扣AP，自身移动解除",
        "DISARM": f"十字1格，{b}伤害＋缴械一回合",
        "PROTECT": "八邻格友军所受伤害转给自己；不连锁，独立创伤伤害除外；自身移动解除",
        "BASH": f"十字1格，{b}伤害＋眩晕一回合",
        "CARVE": f"十字1格，{b}伤害＋1创伤",
        "STONE": f"八向直线3格，{b}伤害＋挫伤",
        "CHOP": f"十字1格，连续2次{b}伤害",
        "FRENZY": f"十字1格，连续3次{b}伤害",
        "SHOOT": f"八向直线5格，{b}伤害",
        "WEAK_SHOT": f"八向直线5格，{b * 2}伤害",
        "CRUSH_ADVANCE": f"十字1格，{b}伤害并击退1格，成功击退才跟进；受阻仅被击退者眩晕",
        "SMASH": f"十字1格，{b * 2}伤害",
        "LACERATE": f"十字1格，{b}伤害＋1创伤",
        "BLOODLETTING": f"十字1格，{b}伤害＋3创伤",
        "BITE": f"十字1格，{b}伤害＋1创伤",
        "SLAUGHTER": f"选择十字方向，前方与其两侧共3格，各{b}伤害＋1创伤，含友伤",
        "EXECUTION": f"十字1格，{b * 2}＋目标当前创伤层数伤害；不消耗创伤",
        "HAMSTRING": f"八向直线5格，{b}伤害＋1创伤",
        "SNIPE": f"八向直线5格，{b}伤害＋5创伤",
    }
    text = f"{d[slot + '_name']}：{d[slot + '_cost']}AP；{effects[k]}"
    if k in ["STONE", "SHOOT", "WEAK_SHOT", "HAMSTRING", "SNIPE"]:
        text += "；障碍挡弹，单位／尸体拦截"
    if slot == "special":
        text += "；仅限被包围敌人"
        if k in ["SNIPE", "WEAK_SHOT"]:
            text += "，须无遮挡"
    return text


def normal_actions(d):
    return "；".join(action(d, slot) for slot in ("normal", "secondary") if slot in d)


def markdown_table(keys):
    lines = ["| 单位 | HP | 速度 | AP | 基础伤害 | 普通动作 | 围杀动作 |", "|---|---:|---:|---:|---:|---|---|"]
    for key in keys:
        d = UNITS[key]
        lines.append(f"| {d['name']} | {d['hp']} | {d['speed']} | {d['ap']} | {d['damage']} | {normal_actions(d)} | {action(d, "special")} |")
    return "\n".join(lines)


def export(date):
    workbook = Workbook()
    workbook.remove(workbook.active)
    for title, keys in [("己方", ALLY_KEYS), ("敌方", ENEMY_KEYS)]:
        sheet = workbook.create_sheet(title)
        sheet.append(["新版单位数据｜" + title])
        sheet.merge_cells("A1:K1")
        sheet.append([f"更新：{date}。全部独立AP；伤害未计特性和挫伤；围杀须十字三格包围。灵魂系统已废除。"])
        sheet.merge_cells("A2:K2")
        sheet.append(["单位", "类别／阵营", "控制方式", "生命值", "速度", "AP上限", "基础伤害", "移动", "普通动作", "围杀动作", "特性／说明"])
        for key in keys:
            d = UNITS[key]
            ally = title == "己方"
            control = "自动" if not ally or key.startswith("hollow_") else "玩家"
            trait = "尸阵：尸体计入十字三格包围" if ally else ("众志成城：十字每名王国军友军使伤害+1" if key in ["hook", "shield"] else "恃众凌弱：目标被包围时基础伤害+1")
            if ally:
                trait += "；首次死亡化为残魂：生命上限与基础伤害在当时数值上减半向上取整，最低1；自动行动，再死永久消亡"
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
        if title == "己方":
            notes = [
                "残魂不是固定兵种表：以该随从转化前的实际最大生命与永久基础伤害（含此前升级）减半一次，向上取整、最低1；不按敌方原型重新折算。AP、速度与技能费用不变。",
                "例：缚灵苍白骑士15HP／5伤害→残魂8HP／3伤害；缚灵僵尸10／4→残魂5／2；空洞拾荒者5／1→残魂3／1。残魂替换原前缀，灰白显示；缚灵有红点，空洞青色。",
                "尸体复生和战后补位获得的随从，死亡不留尸体；首次带残魂归队，再次死亡永久消亡。开局原有单位仍按原规则留尸体。",
            ]
            for note in notes:
                sheet.append([note])
                sheet.merge_cells(start_row=sheet.max_row,start_column=1,end_row=sheet.max_row,end_column=11)
                sheet.cell(sheet.max_row,1).alignment=Alignment(wrap_text=True,vertical="top")
                sheet.row_dimensions[sheet.max_row].height=42
        sheet.sheet_properties.pageSetUpPr.fitToPage = True
        sheet.page_setup.orientation = "landscape"
        sheet.page_setup.paperSize = sheet.PAPERSIZE_A3
        sheet.page_setup.fitToWidth = 1
        sheet.page_setup.fitToHeight = 0
        sheet.print_title_rows = "1:3"
    workbook.save(ROOT / "单位数据表.xlsx")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--date", required=True, help="Reference update date, YYYY-MM-DD")
    export(parser.parse_args().date)
