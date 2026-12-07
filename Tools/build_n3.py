#!/usr/bin/env python3
"""把 Tools/n3src/ 下的紧凑格式源文件转换成 Resources/Content/n3_*.json / n3_vocab.tsv，并做校验。

用法：python3 Tools/build_n3.py

源格式（各文件夹里的 *.txt 按文件名顺序读取）：

grammar/  每条以「# 」开头：
  # 句型 | 中文意思 | 接续 | 分组 | 周
  ~ 语感说明
  = 日语例句 | 中文 | 例句中体现语法的片段
  x 错句 | 正句 | 说明                （可选）

vocab/    每行：単語|読み|中文|词性|周|例句|例句中文

kanji/    每行：字|音读|训读|意思|周|部件|记忆故事|词:读:义;词:读:义

reading/  每篇以「@ 」开头：
  @ 题型 | 周 | 标题
  正文（可多行，换行即分段）
  ? 问题 | 选项1 | 选项2 | 选项3 | 选项4 | 正确选项(1起) | 依据句中的一段原文 | 中文解析
  ! 一句话主旨

listening/ 每段以「@ 」开头：
  @ 题型 | 周 | 标题
  N: 旁白   M: 男   F: 女
  ? 问题
  - 错误选项    * 正确选项
  e 中文解析
  t 中文翻译

jlpt/
  I 带【】的句子 | 正确答案 | 选项1 / 选项2 / 选项3 / 选项4 | 解析
  U 词 | 读音 | 解析   后接 + 正确句  - 错误句 ×3
  B 标题  后接正文（空格写（1）…（5）），再接  1 选项/选项/选项/选项 | 正确(1起) | 解析
"""
import json, os, re, sys, glob

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "Tools", "n3src")
OUT = os.path.join(ROOT, "Resources", "Content")
errors, warns = [], []

def files(sub):
    return sorted(glob.glob(os.path.join(SRC, sub, "*.txt")))

def lines(path):
    with open(path, encoding="utf-8") as f:
        for i, l in enumerate(f, 1):
            l = l.rstrip("\n")
            if l.strip() == "" or l.startswith("//"):
                continue
            yield i, l

def split(l, n=None):
    parts = [p.strip() for p in l.split("|")]
    if n and len(parts) != n:
        raise ValueError(f"应有 {n} 段，实际 {len(parts)} 段")
    return parts

def sentences(text):
    out, cur = [], ""
    for ch in text:
        cur += ch
        if ch in "。！？!?\n":
            t = cur.strip()
            if t: out.append(t)
            cur = ""
    if cur.strip(): out.append(cur.strip())
    return out

def fw(s):
    """（１）→（1）"""
    return re.sub(r"（([０-９])）", lambda m: "（" + chr(ord(m.group(1)) - 0xFEE0) + "）", s)

# ---------- N2 已有内容（去重用）
n2_words = set()
with open(os.path.join(OUT, "vocab.tsv"), encoding="utf-8") as f:
    for l in f:
        if l.startswith("#") or not l.strip(): continue
        c = l.rstrip("\n").split("\t")
        if len(c) > 1: n2_words.add(c[1])
n2_kanji = {k["char"] for k in json.load(open(os.path.join(OUT, "kanji.json"), encoding="utf-8"))}
n2_patterns = {g["pattern"] for g in json.load(open(os.path.join(OUT, "grammar.json"), encoding="utf-8"))}

# ---------- 语法
grammar = []
for p in files("grammar"):
    cur = None
    for i, l in lines(p):
        try:
            tag, rest = l[:2], l[2:]
            if tag == "# ":
                pat, mean, conn, group, week = split(rest, 5)
                cur = {"id": f"n3-{len(grammar)+1:03d}", "pattern": pat, "meaning": mean, "connection": conn,
                       "nuance": "", "week": int(week), "group": group, "examples": [], "mistake": None}
                grammar.append(cur)
            elif tag == "~ ": cur["nuance"] = rest.strip()
            elif tag == "= ":
                ja, zh, hit = split(rest, 3)
                if hit not in ja: raise ValueError(f"片段「{hit}」不在例句里")
                cur["examples"].append({"ja": ja, "zh": zh, "hit": hit})
            elif tag == "x ":
                w, r, note = split(rest, 3)
                cur["mistake"] = {"wrong": w, "right": r, "note": note}
            else: raise ValueError("无法识别的行")
        except Exception as e:
            errors.append(f"{os.path.basename(p)}:{i} {e}  → {l[:60]}")
seen = set()
for g in grammar:
    if not g["examples"]: errors.append(f"语法 {g['pattern']} 没有例句")
    if g["pattern"] in seen: errors.append(f"语法重复：{g['pattern']}")
    if g["pattern"] in n2_patterns: warns.append(f"语法与 N2 重复：{g['pattern']}")
    seen.add(g["pattern"])

# ---------- 词汇
vocab, seenw = [], set()
for p in files("vocab"):
    for i, l in lines(p):
        try:
            w, r, m, pos, week, ja, zh = split(l, 7)
            if w in n2_words: warns.append(f"词与 N2 重复，已跳过：{w}"); continue
            if w in seenw: warns.append(f"词重复，已跳过：{w}"); continue
            if ja and w not in ja: warns.append(f"例句不含原词：{w} / {ja}")
            if re.search(r"[ァ-ヴ一-龯]", r) and not re.fullmatch(r"[ァ-ヴー]+", r):
                raise ValueError(f"读音应为假名：{r}")
            seenw.add(w)
            vocab.append((w, r, m, pos, int(week), ja, zh))
        except Exception as e:
            errors.append(f"{os.path.basename(p)}:{i} {e}  → {l[:60]}")

# ---------- 汉字
kanji, seenk = [], set()
for p in files("kanji"):
    for i, l in lines(p):
        try:
            c, on, kun, m, week, parts, story, words = split(l, 8)
            if len(c) != 1: raise ValueError("应为单个汉字")
            if c in n2_kanji: warns.append(f"汉字与 N2 重复，已跳过：{c}"); continue
            if c in seenk: warns.append(f"汉字重复，已跳过：{c}"); continue
            ws = []
            for wt in [x for x in words.split(";") if x.strip()]:
                a = wt.split(":")
                if len(a) != 3: raise ValueError(f"词条格式错：{wt}")
                ws.append({"word": a[0].strip(), "reading": a[1].strip(), "meaning": a[2].strip()})
            seenk.add(c)
            kanji.append({"char": c, "on": on, "kun": kun, "meaning": m, "week": int(week),
                          "parts": parts, "story": story, "words": ws})
        except Exception as e:
            errors.append(f"{os.path.basename(p)}:{i} {e}  → {l[:60]}")

# ---------- 阅读
readings = []
for p in files("reading"):
    cur, body = None, []
    def close():
        if not cur: return
        cur["text"] = "\n".join(body).strip()
        sents = sentences(cur["text"])
        for q in cur["questions"]:
            ev = q.pop("_ev")
            idx = next((k for k, s in enumerate(sents) if ev and ev in s), None)
            if ev and idx is None: errors.append(f"{cur['title']}：依据「{ev}」在原文里找不到")
            q["evidence"] = idx
        if not cur["questions"]: errors.append(f"{cur['title']}：没有问题")
        readings.append(cur)
    for i, l in lines(p):
        try:
            if l.startswith("@ "):
                close(); body = []
                kind, week, title = split(l[2:], 3)
                if kind not in ("短文", "中文", "長文", "情報検索"): raise ValueError(f"未知阅读题型 {kind}")
                cur = {"id": f"n3r{len(readings)+1:03d}", "title": title, "week": int(week), "kind": kind,
                       "text": "", "questions": [], "summaryHint": ""}
            elif l.startswith("? "):
                a = split(l[2:], 8)
                ans = int(a[5]) - 1
                if not 0 <= ans < 4: raise ValueError("正确选项应为 1–4")
                cur["questions"].append({"q": a[0], "choices": a[1:5], "answer": ans, "_ev": a[6], "explain": a[7]})
            elif l.startswith("! "): cur["summaryHint"] = l[2:].strip()
            else: body.append(l.strip())
        except Exception as e:
            errors.append(f"{os.path.basename(p)}:{i} {e}  → {l[:60]}")
    close()

# ---------- 听力
listening = []
for p in files("listening"):
    cur = None
    def closel():
        if not cur: return
        if cur["answer"] is None: errors.append(f"听力 {cur['title']} 没有正确选项")
        if not 3 <= len(cur["choices"]) <= 4: errors.append(f"听力 {cur['title']} 选项数 {len(cur['choices'])}")
        listening.append(cur)
    for i, l in lines(p):
        try:
            if l.startswith("@ "):
                closel()
                kind, week, title = split(l[2:], 3)
                if kind not in ("課題理解", "ポイント理解", "概要理解", "発話表現", "即時応答"): raise ValueError(f"未知听力题型 {kind}")
                cur = {"id": f"n3l{len(listening)+1:03d}", "title": title, "week": int(week), "kind": kind,
                       "lines": [], "question": "", "choices": [], "answer": None, "explain": "", "translation": ""}
            elif l[:2] in ("N:", "M:", "F:"): cur["lines"].append({"speaker": l[0], "text": l[2:].strip()})
            elif l.startswith("? "): cur["question"] = l[2:].strip()
            elif l.startswith("- "): cur["choices"].append(l[2:].strip())
            elif l.startswith("* "): cur["answer"] = len(cur["choices"]); cur["choices"].append(l[2:].strip())
            elif l.startswith("e "): cur["explain"] = l[2:].strip()
            elif l.startswith("t "): cur["translation"] = l[2:].strip()
            else: raise ValueError("无法识别的行")
        except Exception as e:
            errors.append(f"{os.path.basename(p)}:{i} {e}  → {l[:60]}")
    closel()

# ---------- JLPT 题型素材
jl = {"iikae": [], "youhou": [], "bunshou": []}
for p in files("jlpt"):
    mode, cur = None, None
    for i, l in lines(p):
        try:
            if l.startswith("I "):
                s, a, cs, ex = split(l[2:], 4)
                c = [x.strip() for x in cs.split("/")]
                if len(c) != 4 or a not in c: raise ValueError("言い換え：需 4 个选项且包含答案")
                if "【" not in s: raise ValueError("言い換え：句子里要用【】标出词")
                jl["iikae"].append({"s": s, "a": a, "c": c, "ex": ex}); mode = None
            elif l.startswith("U "):
                w, r, ex = split(l[2:], 3)
                cur = {"w": w, "r": r, "c": [], "a": -1, "ex": ex}; jl["youhou"].append(cur); mode = "U"
            elif mode == "U" and l[:2] in ("+ ", "- "):
                if l[0] == "+": cur["a"] = len(cur["c"])
                cur["c"].append(l[2:].strip())
            elif l.startswith("B "):
                cur = {"id": f"n3b{len(jl['bunshou'])+1:02d}", "title": l[2:].strip(), "text": "", "blanks": []}
                jl["bunshou"].append(cur); mode = "B"
            elif mode == "B" and re.match(r"^[1-5] ", l):
                cs, ans, ex = split(l[2:], 3)
                c = [x.strip() for x in cs.split("/")]
                if len(c) != 4: raise ValueError("文章の文法：需 4 个选项")
                cur["blanks"].append({"choices": c, "answer": int(ans) - 1, "explain": ex})
            elif mode == "B":
                cur["text"] += ("\n" if cur["text"] else "") + fw(l.strip())
            else: raise ValueError("无法识别的行")
        except Exception as e:
            errors.append(f"{os.path.basename(p)}:{i} {e}  → {l[:60]}")
for u in jl["youhou"]:
    if len(u["c"]) != 4 or u["a"] < 0: errors.append(f"用法 {u['w']}：需 4 句且标出正确句")
for b in jl["bunshou"]:
    for k in range(1, len(b["blanks"]) + 1):
        if f"（{k}）" not in b["text"]: errors.append(f"文章の文法「{b['title']}」缺少空格（{k}）")
    if len(b["blanks"]) != 5: warns.append(f"文章の文法「{b['title']}」空格数 {len(b['blanks'])}")

# ---------- 输出
if errors:
    print("\n".join("✗ " + e for e in errors)); print(f"\n共 {len(errors)} 个错误，未写出文件"); sys.exit(1)

def dump(name, obj):
    with open(os.path.join(OUT, name), "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False, indent=1)

counts = {}
by_week = {}
with open(os.path.join(OUT, "n3_vocab.tsv"), "w", encoding="utf-8") as f:
    f.write("# id\tword\treading\tmeaning\tweek\tpos\texJa\texZh\n")
    for w, r, m, pos, week, ja, zh in vocab:
        by_week[week] = by_week.get(week, 0) + 1
        f.write(f"n3w{week:02d}-{by_week[week]:03d}\t{w}\t{r}\t{m}\t{week}\t{pos}\t{ja}\t{zh}\n")
dump("n3_grammar.json", grammar); dump("n3_kanji.json", kanji)
dump("n3_reading.json", readings); dump("n3_listening.json", listening); dump("n3_jlpt.json", jl)

from collections import Counter
print(f"语法 {len(grammar)} · 词汇 {len(vocab)} · 汉字 {len(kanji)} · 阅读 {len(readings)} {dict(Counter(r['kind'] for r in readings))}")
print(f"听力 {len(listening)} {dict(Counter(l['kind'] for l in listening))}")
print(f"言い換え {len(jl['iikae'])} · 用法 {len(jl['youhou'])} · 文章の文法 {len(jl['bunshou'])}")
if warns:
    print(f"\n{len(warns)} 条提示：")
    for w in warns: print("· " + w)
