#!/usr/bin/env python3
"""数据表校验：牌名唯一、引用不悬空、数值合法、写法统一。

读取 data/ 下除 data/rules/ 以外的所有 .json 数据表。每个文件是一个列表（或含列表的对象），
列表里每一项是一条数据（一张卡、一个角色……）。一个文件里可以有好几个列表，第一个是主表。

检查：
1. 主表的每条数据必须有 id；写了 id 的（不管嵌在哪一层），在全部数据里唯一；
2. 同一个数据表目录里，同名列表的 name 不重复（例如两张卡不能同名）；
3. 以 _id 结尾的字段 / 以 _ids 结尾的列表，不管嵌在哪一层，引用的 id 必须存在；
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


def lists_of(doc):
    """文件里的各个列表：[(列表名, 条目)]。第一个是主表，其余的只收写了 id 的条目。"""
    if isinstance(doc, list):
        return [("", doc)]
    if not isinstance(doc, dict):
        return []
    out = [(k, v) for k, v in doc.items() if isinstance(v, list) and all(isinstance(x, dict) for x in v)]
    return [(k, v if i == 0 else [x for x in v if "id" in x]) for i, (k, v) in enumerate(out)]


def walk_dicts(value):
    if isinstance(value, dict):
        yield value
        for v in value.values():
            yield from walk_dicts(v)
    elif isinstance(value, list):
        for v in value:
            yield from walk_dicts(v)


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
    entries = []  # (文件, 表名, 列表名, 记录)
    docs = []  # (文件, 表名, 整份内容)
    for path in tables:
        doc = load_json(path, problems)
        if doc is None:
            continue
        rel = path.relative_to(root)
        table = path.relative_to(data_dir).parts[0]
        docs.append((rel, table, doc))
        for name, rows in lists_of(doc):
            entries += [(rel, table, name, rec) for rec in rows]

    # 1. 主表必须有 id；凡是写了的，全部唯一
    ids = {}
    for path, table, _, rec in entries:
        if not isinstance(rec.get("id"), str):
            problems.append(f"{path}：数据 {rec.get('name', '?')} 缺少 id")
    for path, table, doc in docs:
        for rec in walk_dicts(doc):
            rid = rec.get("id")
            if rid is None:
                continue
            if not isinstance(rid, str) or not ID_PATTERN.match(rid):
                problems.append(f"{path}：id「{rid}」格式不对（要求英文小写、数字、下划线）")
                continue
            if rid in ids:
                problems.append(f"{path}：id「{rid}」重复（另一处在 {ids[rid]}）")
            ids[rid] = path

    # 2. 同表 name 唯一
    names = {}
    for path, table, part, rec in entries:
        name = rec.get("name")
        if name is None and "who_id" in rec:
            continue  # 某个人物在这桩案子里的戏份，名字在人物表里
        if not isinstance(name, str) or not name.strip():
            problems.append(f"{path}：{rec.get('id', '?')} 缺少 name")
            continue
        key = (table, part, name.strip())
        if key in names:
            problems.append(f"{path}：名字「{name}」在 {table} 里重复（另一处是 {names[key]}）")
        names[key] = rec.get("id")

    # 3. 引用不悬空 / 4. 数值合法
    for path, table, doc in docs:
        for rec in walk_dicts(doc):
            who = rec.get("id", "某一项")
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
    for path, table, doc in docs:
        for text in walk_strings(doc):
            for wrong, right in replace.items():
                if wrong in text:
                    problems.append(f"{path}：「{text[:20]}」里出现「{wrong}」，应写作「{right}」")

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
