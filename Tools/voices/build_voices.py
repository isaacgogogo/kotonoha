#!/usr/bin/env python3
"""离线生成 App 内置语音（macOS `say` + afconvert → AAC .m4a），输出到 Speech/。

- 题目语音：s_<sha256("F|M|N" + "|" + cleanForSpeech(text)) 前 16 位>.m4a
  （和 SpeechService.bundledKey 一致）：词汇、例句、语法例句、听力原文
- NPC 台词：v_<id>_<sha256(id|clean(text)) 前 16 位>.m4a（和 TownieVoice.key 一致）

已存在的文件会跳过，可以反复运行。用法：python3 Tools/voices/build_voices.py [--limit N]
"""
import csv, hashlib, json, os, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CONTENT = os.path.join(ROOT, "Resources", "Content")
OUT = os.path.join(ROOT, "Speech")
OLD_VOICES = os.path.join(ROOT, "Resources", "Voices")

FEMALE, MALE = "Kyoko (Enhanced)", "Otoya (Enhanced)"
CLASS_VOICE = {"F": (FEMALE, 180), "M": (MALE, 180), "N": (FEMALE, 165)}
NPC_VOICE = {
    "shiraishi": (MALE, 165), "shizuku": (FEMALE, 172), "gonda": (MALE, 170), "haru": (MALE, 200),
    "gen": (MALE, 175), "chiyo": (FEMALE, 150), "kotone": (FEMALE, 195), "minami": (FEMALE, 205),
}


def sha16(s):
    return hashlib.sha256(s.encode("utf-8")).hexdigest()[:16]


def clean_for_speech(t):
    s = t
    for a, b in [("【", ""), ("】", ""), ("（　　）", "、"), ("（　）", "、"), ("＿★＿", "、"), ("＿＿＿", "、"), ("★", ""),
                 ("〜", ""), ("～", ""), ("…", "。"), ("「", ""), ("」", ""), ("『", ""), ("』", "")]:
        s = s.replace(a, b)
    s = re.sub(r"（[^ぁ-んァ-ン）]*）", "", s)
    s = re.sub(r"、+", "、", s)
    return re.sub(r"^[\s、]+|[\s、]+$", "", s)


def npc_clean(s):
    for c in "☆★♪「」":
        s = s.replace(c, "")
    return s


def speech_jobs():
    jobs = {}

    def add(cls, text):
        if not text or not text.strip():
            return
        c = clean_for_speech(text)
        if not c:
            return
        jobs.setdefault("s_" + sha16(f"{cls}|{c}"), (cls, c))

    with open(os.path.join(CONTENT, "vocab.tsv"), encoding="utf-8") as f:
        for row in csv.reader(f, delimiter="\t"):
            if not row or row[0].startswith("#") or len(row) < 8:
                continue
            add("F", row[1])
            add("F", row[6])
    for g in json.load(open(os.path.join(CONTENT, "grammar.json"), encoding="utf-8")):
        for ex in g.get("examples", []):
            add("M", ex["ja"])
    for l in json.load(open(os.path.join(CONTENT, "listening.json"), encoding="utf-8")):
        for ln in l["lines"]:
            sp = ln["speaker"]
            add(sp if sp in ("M", "N") else "F", ln["text"])
    return jobs


def npc_jobs():
    src = open(os.path.join(ROOT, "Sources", "Engine", "Cast.swift"), encoding="utf-8").read()
    jobs = {}
    names = {}
    for block in re.split(r"static let \w+ = Townie\(", src)[1:]:
        m = re.search(r'id: "(\w+)", name: "([^"]+)"', block)
        if not m:
            continue
        nid, name = m.group(1), m.group(2)
        names[name] = nid
        for ja in re.findall(r'Line\("([^"]+)"', block):
            jobs.setdefault(f"v_{nid}_{sha16(nid + '|' + npc_clean(ja))}", (nid, npc_clean(ja)))
    for ep in json.load(open(os.path.join(CONTENT, "story.json"), encoding="utf-8")):
        for sc in ep["scenes"]:
            nid = names.get(sc["speaker"])
            if nid:
                jobs.setdefault(f"v_{nid}_{sha16(nid + '|' + npc_clean(sc['text']))}", (nid, npc_clean(sc["text"])))
    return jobs


def render(key, voice, rate, text):
    out = os.path.join(OUT, key + ".m4a")
    if os.path.exists(out):
        return False
    with tempfile.TemporaryDirectory() as td:
        aiff = os.path.join(td, "a.aiff")
        subprocess.run(["say", "-v", voice, "-r", str(rate), "-o", aiff, "--", text], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        tmp = out + ".part"
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac@22050", "-b", "24000", "-c", "1", aiff, tmp], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        os.replace(tmp, out)
    return True


def main():
    limit = int(sys.argv[sys.argv.index("--limit") + 1]) if "--limit" in sys.argv else None
    os.makedirs(OUT, exist_ok=True)
    work = []
    old = set(os.path.splitext(f)[0] for f in os.listdir(OLD_VOICES)) if os.path.isdir(OLD_VOICES) else set()
    for k, (nid, text) in npc_jobs().items():
        if k in old:      # 已有 Azure 录音，直接用
            continue
        v, r = NPC_VOICE.get(nid, (FEMALE, 180))
        work.append((k, v, r, text))
    for k, (cls, text) in speech_jobs().items():
        v, r = CLASS_VOICE[cls]
        work.append((k, v, r, text))
    wanted = {w[0] + ".m4a" for w in work}
    # 删掉内容改动后不再需要的旧文件
    for f in os.listdir(OUT):
        if (f.endswith(".m4a") and f not in wanted) or f.endswith(".part"):
            os.remove(os.path.join(OUT, f))
    todo = [w for w in work if not os.path.exists(os.path.join(OUT, w[0] + ".m4a"))]
    if limit:
        todo = todo[:limit]
    print(f"total {len(work)} clips, {len(todo)} to render", flush=True)
    done = 0
    with ThreadPoolExecutor(max_workers=8) as ex:
        for _ in ex.map(lambda w: render(*w), todo):
            done += 1
            if done % 250 == 0:
                print(f"{done}/{len(todo)}", flush=True)
    print("done", flush=True)


if __name__ == "__main__":
    main()
