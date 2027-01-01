#!/usr/bin/env python3
"""数据表校验：牌名唯一、引用不悬空、数值合法、写法统一。

读取 data/ 下除 data/rules/ 以外的所有 .json 数据表。每个文件是一个列表（或含列表的对象），
列表里每一项是一条数据（一张卡、一个角色……）。

检查：
1. 每条数据必须有 id，id 在全部数据里唯一；
2. 同一个数据表目录里 name 不重复（例如两张卡不能同名）；
3. 以 _id 结尾的字段 / 以 _ids 结尾的列表，引用的 id 必须存在；
4. 数值必须落在 data/rules/ranges.json 规定的范围里；
5. 文字里不能出现 data/rules/glossary.json 列出的“不允许的写法”。

还没有任何数据表时，直接通过。
"""
import json
import re
import sys
from pathlib import Path

ID_PATTERN = re.compile(r"^[a-z][a-z0-9_]*$")


def load_json(path: Path, problems: list):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception as e:  # noqa: BLE001
        problems.append(f"{path}：不是合法的 JSON（{e}）")
        return None


def records_of(doc):
    if isinstance(doc, list):
        return doc
    if isinstance(doc, dict):
        for value in doc.values():
            if isinstance(value, list):
                return value
    return []


def walk_strings(value):
    if isinstance(value, str):
        yield value
    elif isinstance(value, list):
        for v in value:
            yield from walk_strings(v)
    elif isinstance(value, dict):
        for k, v in value.items():
            yield from walk_strings(k)
            yield from walk_strings(v)


def main() -> int:
    root = Path(__file__).resolve().parent.parent
    data_dir = root / "data"
    rules_dir = data_dir / "rules"
    problems: list = []

    ranges_doc = load_json(rules_dir / "ranges.json", problems) or {}
    glossary_doc = load_json(rules_dir / "glossary.json", problems) or {}
    ranges = ranges_doc.get("ranges", {})
    replace = glossary_doc.get("replace", {})

    tables = sorted(p for p in data_dir.rglob("*.json") if rules_dir not in p.parents)
    entries = []  # (文件, 表名, 记录)
    for path in tables:
        doc = load_json(path, problems)
        if doc is None:
            continue
        table = path.relative_to(data_dir).parts[0]
        for i, rec in enumerate(records_of(doc)):
            if not isinstance(rec, dict):
                problems.append(f"{path.relative_to(root)} 第 {i + 1} 项：不是一条完整数据")
                continue
            entries.append((path.relative_to(root), table, rec))

    # 1. id 唯一
    ids = {}
    for path, table, rec in entries:
        rid = rec.get("id")
        if not isinstance(rid, str) or not ID_PATTERN.match(rid):
            problems.append(f"{path}：数据 {rec.get('name', '?')} 缺少 id 或格式不对（要求英文小写、数字、下划线）")
            continue
        if rid in ids:
            problems.append(f"{path}：id「{rid}」重复（另一处在 {ids[rid]}）")
        ids[rid] = path

    # 2. 同表 name 唯一
    names = {}
    for path, table, rec in entries:
        name = rec.get("name")
        if not isinstance(name, str) or not name.strip():
            problems.append(f"{path}：{rec.get('id', '?')} 缺少 name")
            continue
        key = (table, name.strip())
        if key in names:
            problems.append(f"{path}：名字「{name}」在 {table} 里重复（另一处是 {names[key]}）")
        names[key] = rec.get("id")

    # 3. 引用不悬空 / 4. 数值合法
    for path, table, rec in entries:
        who = rec.get("id", "?")
        for field, value in rec.items():
            refs = []
            if field.endswith("_id") and isinstance(value, str):
                refs = [value]
            elif field.endswith("_ids") and isinstance(value, list):
                refs = [v for v in value if isinstance(v, str)]
            for ref in refs:
                if ref not in ids:
                    problems.append(f"{path}：{who} 的 {field} 引用了不存在的「{ref}」")
            limits = ranges.get(table, {}).get(field)
            if limits and isinstance(value, (int, float)) and not isinstance(value, bool):
                lo, hi = limits
                if not (lo <= value <= hi):
                    problems.append(f"{path}：{who} 的 {field} = {value}，超出合法范围 [{lo}, {hi}]")

    # 5. 写法统一
    for path, table, rec in entries:
        for text in walk_strings(rec):
            for wrong, right in replace.items():
                if wrong in text:
                    problems.append(f"{path}：{rec.get('id', '?')} 里出现「{wrong}」，应写作「{right}」")

    if problems:
        print("✗ 数据表校验未通过：")
        for p in problems:
            print("  - " + p)
        return 1
    if not entries:
        print("✓ 数据表校验通过（目前还没有数据表）")
    else:
        print(f"✓ 数据表校验通过（{len(tables)} 个表，{len(entries)} 条数据）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
