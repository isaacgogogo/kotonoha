#!/usr/bin/env python3
"""
Extract Simplified Chinese UI/Engine strings from Sources/**/*.swift into
Resources/Localizable.xcstrings and replace them with L10n.tr(...) calls.
"""

import argparse
import hashlib
import json
import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES_DIR = ROOT / "Sources"
XCSTRINGS_PATH = ROOT / "Resources" / "Localizable.xcstrings"

SKIP_FILES = {
    "Sources/App/L10n.swift",
    "Sources/Engine/JapaneseText.swift",
    "Sources/Engine/NumberReading.swift",
    "Sources/Shared/WidgetSnapshot.swift",
}

# Pure Japanese terms / JLPT category keys / linguistic literals that must NOT be localized
JAPANESE_EXACT = {
    "言の葉町", "言の葉", "言語知識", "読解", "聴解", "文字・語彙・文法",
    "結業済", "現在地", "漢字", "短文", "中文", "長文", "統合理解", "情報検索",
    "課題理解", "ポイント理解", "概要理解", "即時応答", "尊敬", "謙譲", "丁寧",
    "社長", "部長", "課長", "先生", "お客様", "医者", "患者", "私", "わたし",
    "仮名", "語彙", "文法", "敬語", "毎日", "今週", "復習", "日本語", "日本",
    "日本人", "出生", "何時", "何人", "何日", "何回", "何曜日", "今日", "明日",
    "昨日", "一人", "二人", "大人", "上手", "下手", "好き", "好きな", "今年",
    "今朝", "千代", "八百屋", "一日中", "音", "訓", "名", "回", "階", "か月",
    "ヶ月", "カ月", "か所", "個", "軒", "件", "社", "冊", "通", "皿", "品",
    "着", "足", "歳", "才", "年", "年間", "週", "週間", "本", "匹", "杯",
    "枚", "台", "度", "倍", "点", "割", "秒", "号", "番", "番目", "泊",
    "錠", "部", "組", "円", "月", "日", "時", "分", "日間", "時間", "分間",
    "木", "火", "水", "金", "土", "祝", "曜", "中", "外", "内", "力", "間",
    "所", "物", "国", "者", "化", "未", "証", "源",
    "語形成", "言い換え類義", "用法", "文章の文法", "文脈規定",
    "問題1", "問題2", "問題3", "問題4", "問題5", "問題6", "問題7",
    "見習い", "町の新顔", "町の住人", "頼れる先輩", "ベテラン", "言の葉マスター",
    "前へ", "次へ", "履歴", "音声", "戻る", "閉じる", "完了",
    "日", "中", "全",
}

# Characters strongly indicating Simplified Chinese instructional/UI prose
ZH_MARKERS = set(
    "的了吗呢吧用选填把请点按对错题词句读听说写译话级关分秒天周"
    "已未个条张篇次还就才都要会能可没只最更很太共约仅每各全半"
    "设置统计图鉴手账剧情场景居民小镇首页目录搜索筛选"
    "复习学习练习测试考试提示答案解析正确错误是在有和与或为从给让被"
    "开启关闭返回退出确定取消清空重置删除保存加载同步导出导入"
    "失败成功建议注意警告推荐默认自动手动"
)

CJK_RE = re.compile(r"[\u4e00-\u9fff]")
KANA_RE = re.compile(r"[\u3040-\u30ff～〜]")


def is_chinese_ui_text(static_text: str, full_context_before: str) -> bool:
    if not CJK_RE.search(static_text):
        return False
    stripped = static_text.strip()
    if not stripped or stripped in JAPANESE_EXACT:
        return False
    # Skip single-character CJK punctuation/kanji unless it's clearly Chinese UI
    if len(stripped) == 1 and stripped not in {"对", "错", "词", "字", "题", "关", "话", "分", "天", "秒", "读", "写", "听", "说"}:
        return False

    # Context exclusions
    ctx = full_context_before.rstrip()
    if re.search(r"(?:case|dateFormat\s*=|NSRegularExpression|regularExpression|print\(|debugPrint\(|@AppStorage\(|UserDefaults\.standard\.\w+\(forKey:)\s*$", ctx):
        return False
    if re.search(r"L10n\.tr\([^)]*,\s*$", ctx):
        return False

    # If contains Hiragana/Katakana/tilde, only treat as Chinese if it has clear Chinese markers
    if KANA_RE.search(static_text):
        if any(ch in ZH_MARKERS for ch in static_text):
            return True
        return False

    # Pure Kanji/punctuation without kana: check if it's a short Japanese compound inside a Japanese array/dict
    if re.search(r"static let \w+.*=\s*\[", ctx[-80:]):
        if not any(ch in ZH_MARKERS for ch in static_text):
            return False

    return True


def parse_string_literal(src: str, start: int):
    """
    Parse a Swift string literal starting at `start` (which points to `"`).
    Returns (end_index_exclusive, segments) where segments is a list of
    ("text", raw_unescaped_or_escaped_text) or ("interp", expr_str).
    Returns None if multiline `\"\"\"` or invalid.
    """
    if src[start:start + 3] == '"""':
        return None
    i = start + 1
    n = len(src)
    segments = []
    buf = []
    while i < n:
        ch = src[i]
        if ch == "\\":
            if i + 1 < n and src[i + 1] == "(":
                if buf:
                    segments.append(("text", "".join(buf)))
                    buf = []
                # Parse interpolation balanced parens
                j = i + 2
                depth = 1
                in_str = False
                while j < n and depth > 0:
                    c = src[j]
                    if in_str:
                        if c == "\\":
                            j += 2
                            continue
                        if c == '"':
                            in_str = False
                    else:
                        if c == '"':
                            in_str = True
                        elif c == "(":
                            depth += 1
                        elif c == ")":
                            depth -= 1
                            if depth == 0:
                                break
                    j += 1
                if depth != 0:
                    return None
                segments.append(("interp", src[i + 2:j]))
                i = j + 1
                continue
            else:
                # Escape sequence: keep as-is in raw Swift form, we'll unescape for xcstrings
                if i + 1 < n:
                    buf.append(src[i:i + 2])
                    i += 2
                    continue
        elif ch == '"':
            if buf:
                segments.append(("text", "".join(buf)))
            return i + 1, segments
        elif ch == "\n":
            return None
        else:
            buf.append(ch)
            i += 1
    return None


def swift_unescape(s: str) -> str:
    out = []
    i = 0
    while i < len(s):
        if s[i] == "\\" and i + 1 < len(s):
            nx = s[i + 1]
            if nx == "n":
                out.append("\n")
            elif nx == "t":
                out.append("\t")
            elif nx == "r":
                out.append("\r")
            elif nx == '"':
                out.append('"')
            elif nx == "\\":
                out.append("\\")
            else:
                out.append(s[i:i + 2])
            i += 2
        else:
            out.append(s[i])
            i += 1
    return "".join(out)


def swift_escape(s: str) -> str:
    return (
        s.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
        .replace("\t", "\\t")
        .replace("\r", "\\r")
    )


def area_prefix(rel_path: str) -> str:
    stem = Path(rel_path).stem
    stem = re.sub(r"(Views?|Service|Engine)$", "", stem)
    return stem[:1].lower() + stem[1:] if stem else "app"


def make_key(prefix: str, template_text: str, key_registry: dict) -> str:
    if template_text in key_registry:
        return key_registry[template_text]
    h = hashlib.sha1(template_text.encode("utf-8")).hexdigest()[:8]
    key = f"{prefix}.{h}"
    # Ensure uniqueness
    while key in key_registry.values():
        h = hashlib.sha1((h + "_").encode("utf-8")).hexdigest()[:8]
        key = f"{prefix}.{h}"
    key_registry[template_text] = key
    return key


def transform_code(src: str, rel_path: str, key_registry: dict, is_top_level: bool = True):
    """
    Scan Swift code, replace Chinese string literals with L10n.tr(...),
    and return (new_src, count_replaced).
    """
    out = []
    i = 0
    n = len(src)
    replaced = 0
    prefix = area_prefix(rel_path)
    in_debug_block = False

    while i < n:
        # Line comment
        if src[i:i + 2] == "//":
            nl = src.find("\n", i)
            if nl == -1:
                out.append(src[i:])
                break
            out.append(src[i:nl])
            i = nl
            continue

        # Block comment
        if src[i:i + 2] == "/*":
            end = src.find("*/", i + 2)
            if end == -1:
                out.append(src[i:])
                break
            out.append(src[i:end + 2])
            i = end + 2
            continue

        # Skip #if DEBUG blocks in StateMerge.swift
        if rel_path == "Sources/Services/StateMerge.swift":
            if src[i:i + 9] == "#if DEBUG":
                in_debug_block = True
            elif in_debug_block and src[i:i + 6] == "#endif":
                in_debug_block = False

        if in_debug_block:
            out.append(src[i])
            i += 1
            continue

        # Multiline string literal: skip
        if src[i:i + 3] == '"""':
            end = src.find('"""', i + 3)
            if end == -1:
                out.append(src[i:])
                break
            out.append(src[i:end + 3])
            i = end + 3
            continue

        # String literal
        if src[i] == '"':
            parsed = parse_string_literal(src, i)
            if parsed is None:
                out.append(src[i])
                i += 1
                continue
            end_idx, segments = parsed

            # Build static text (without interpolations) to check if it's Chinese UI text
            static_only = "".join(swift_unescape(val) for kind, val in segments if kind == "text")
            ctx_before = src[max(0, i - 120):i]

            # Special rule for Line("ja", "zh"): never localize 1st arg
            is_line_first_arg = bool(re.search(r"Line\(\s*$", ctx_before))
            # Special rule for StoryChoice(text: "ja", ... reply: "ja", ...)
            is_story_ja_arg = bool(re.search(r"(?:text|reply)\s*:\s*$", ctx_before)) and "StoryChoice" in src[max(0, i - 240):i]

            if not is_line_first_arg and not is_story_ja_arg and is_chinese_ui_text(static_only, ctx_before):
                # Recursively transform interpolation expressions first
                args = []
                template_parts = []
                arg_idx = 0
                for kind, val in segments:
                    if kind == "text":
                        template_parts.append(swift_unescape(val))
                    else:
                        new_expr, sub_rep = transform_code(val, rel_path, key_registry, is_top_level=False)
                        replaced += sub_rep
                        template_parts.append(f"{{{arg_idx}}}")
                        args.append(new_expr.strip())
                        arg_idx += 1

                template = "".join(template_parts)
                key = make_key(prefix, template, key_registry)
                escaped_default = swift_escape(template)
                if args:
                    call = f'L10n.tr("{key}", "{escaped_default}", {", ".join(args)})'
                else:
                    call = f'L10n.tr("{key}", "{escaped_default}")'
                out.append(call)
                replaced += 1
                i = end_idx
                continue
            else:
                # Even if outer string is not localized (e.g. pure interpolation or Japanese),
                # still transform any Chinese inside its interpolations
                if any(kind == "interp" for kind, _ in segments):
                    rebuilt = ['"']
                    for kind, val in segments:
                        if kind == "text":
                            rebuilt.append(val)
                        else:
                            new_expr, sub_rep = transform_code(val, rel_path, key_registry, is_top_level=False)
                            replaced += sub_rep
                            rebuilt.append(f"\\({new_expr})")
                    rebuilt.append('"')
                    out.append("".join(rebuilt))
                else:
                    out.append(src[i:end_idx])
                i = end_idx
                continue

        out.append(src[i])
        i += 1

    return "".join(out), replaced


def sync_existing_tr_calls(existing_strings: dict) -> int:
    """Ensure every manually-written L10n.tr("key", "default") call in Sources/ is in xcstrings."""
    tr_re = re.compile(r'L10n\.tr\(\s*"([^"]+)"\s*,\s*"((?:[^"\\]|\\.)*)"')
    added = 0
    for path in sorted(SOURCES_DIR.rglob("*.swift")):
        rel = path.relative_to(ROOT).as_posix()
        if rel == "Sources/App/L10n.swift":
            continue
        text = path.read_text(encoding="utf-8")
        for m in tr_re.finditer(text):
            key = m.group(1)
            default_val = swift_unescape(m.group(2))
            if key not in existing_strings:
                existing_strings[key] = {
                    "extractionState": "manual",
                    "localizations": {
                        "zh-Hans": {
                            "stringUnit": {
                                "state": "translated",
                                "value": default_val,
                            }
                        }
                    },
                }
                added += 1
            else:
                locs = existing_strings[key].setdefault("localizations", {})
                if "zh-Hans" not in locs:
                    locs["zh-Hans"] = {
                        "stringUnit": {
                            "state": "translated",
                            "value": default_val,
                        }
                    }
    return added


def sync_widget_localized_calls(existing_strings: dict) -> int:
    """Sync String(localized: "key", defaultValue: "...") calls from Widget files into xcstrings."""
    loc_re = re.compile(r'String\(\s*localized:\s*"([^"]+)"\s*,\s*defaultValue:\s*"((?:[^"\\]|\\.)*)"')
    interp_re = re.compile(r'\\\([^)]+\)')
    added = 0
    widget_paths = [ROOT / "Sources/Shared/WidgetSnapshot.swift"] + sorted((ROOT / "WidgetExtension").glob("*.swift"))
    for path in widget_paths:
        if not path.exists():
            continue
        text = path.read_text(encoding="utf-8")
        for m in loc_re.finditer(text):
            key = m.group(1)
            raw_val = swift_unescape(m.group(2))
            # Convert Swift interpolation \(...) in String(localized:) defaultValue to %lld for String Catalog
            catalog_val = interp_re.sub("%lld", raw_val)
            if key not in existing_strings:
                existing_strings[key] = {
                    "extractionState": "manual",
                    "localizations": {
                        "zh-Hans": {
                            "stringUnit": {
                                "state": "translated",
                                "value": catalog_val,
                            }
                        }
                    },
                }
                added += 1
    return added


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    # Load existing xcstrings catalog to preserve all existing keys and translations
    if XCSTRINGS_PATH.exists():
        catalog = json.loads(XCSTRINGS_PATH.read_text(encoding="utf-8"))
        existing_strings = catalog.get("strings", {})
    else:
        catalog = {"sourceLanguage": "zh-Hans", "strings": {}, "version": "1.0"}
        existing_strings = {}

    key_registry = {}  # template_text -> key (reuses existing keys for identical zh-Hans text)
    for k, entry in existing_strings.items():
        val = (
            entry.get("localizations", {})
            .get("zh-Hans", {})
            .get("stringUnit", {})
            .get("value")
        )
        if isinstance(val, str) and val not in key_registry:
            key_registry[val] = k

    initial_key_count = len(existing_strings)
    total_replaced = 0
    modified_files = 0
    new_keys = {}  # key -> template_text

    for path in sorted(SOURCES_DIR.rglob("*.swift")):
        rel = path.relative_to(ROOT).as_posix()
        if rel in SKIP_FILES:
            continue
        original = path.read_text(encoding="utf-8")
        before_registry = set(key_registry.values())
        updated, cnt = transform_code(original, rel, key_registry)
        if cnt > 0:
            modified_files += 1
            total_replaced += cnt
            print(f"{cnt:4d}  {rel}")
            for tpl, k in key_registry.items():
                if k not in before_registry:
                    new_keys[k] = tpl
            if not args.dry_run:
                path.write_text(updated, encoding="utf-8")

    print(
        f"\nSummary: {modified_files} files, {total_replaced} occurrences, "
        f"{len(new_keys)} new keys (existing: {initial_key_count})"
    )

    if not args.dry_run:
        for key, template_text in new_keys.items():
            if key not in existing_strings:
                existing_strings[key] = {
                    "extractionState": "manual",
                    "localizations": {
                        "zh-Hans": {
                            "stringUnit": {
                                "state": "translated",
                                "value": template_text,
                            }
                        }
                    },
                }

        synced = sync_existing_tr_calls(existing_strings)
        synced_widget = sync_widget_localized_calls(existing_strings)
        catalog["strings"] = dict(sorted(existing_strings.items(), key=lambda kv: kv[0]))
        XCSTRINGS_PATH.write_text(
            json.dumps(catalog, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        print(
            f"Merged into {XCSTRINGS_PATH}: {len(catalog['strings'])} total keys "
            f"(+{len(new_keys)} extracted, +{synced} synced from L10n.tr, +{synced_widget} synced from Widget)"
        )


if __name__ == "__main__":
    main()
