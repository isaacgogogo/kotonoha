#!/usr/bin/env python3
"""离线生成 App 内置语音（Azure 神经语音 → AAC .m4a），输出到 Speech/。

- 题目语音：s_<sha256("F|M|N" + "|" + cleanForSpeech(text)) 前 16 位>.m4a
  （和 SpeechService.bundledKey 一致）：词汇、例句、语法例句、听力原文
  F → Nanami，M → Keita，N（旁白）→ Aoi
- NPC 台词：v_<id>_<sha256(id|clean(text)) 前 16 位>.m4a（和 TownieVoice.key 一致），
  声音、音高、语速、风格和 TownieVoice.specs 一致

Azure Key 从钥匙串读取（service app.kotonoha.n2 / account azure，App 设置里填的那个），区域默认 japaneast。
已是 Azure 录音的文件（Speech/.azure 清单里记着）会跳过，可以反复运行。
用法：python3 Tools/voices/build_voices.py [--limit N] [--workers N] [--clean-only]
"""
import csv, hashlib, http.client, json, os, re, subprocess, sys, tempfile, threading, time, urllib.request, urllib.error
from concurrent.futures import ThreadPoolExecutor
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CONTENT = os.path.join(ROOT, "Resources", "Content")
OUT = os.path.join(ROOT, "Speech")
MANIFEST = os.path.join(OUT, ".azure")
REGION = os.environ.get("AZURE_REGION", "japaneast")

CLASS_SPEC = {"F": ("ja-JP-NanamiNeural", None, "0%", "0%"), "M": ("ja-JP-KeitaNeural", None, "0%", "0%"),
              "N": ("ja-JP-AoiNeural", None, "0%", "-4%")}

OPPONENT_SPECS = {
    "of1": ("ja-JP-NanamiNeural", None, "0%", "0%"),
    "of2": ("ja-JP-ShioriNeural", None, "0%", "0%"),
    "of3": ("ja-JP-AoiNeural", None, "0%", "0%"),
    "of4": ("ja-JP-MayuNeural", None, "0%", "0%"),
    "of5": ("ja-JP-Nanami:DragonHDLatestNeural", None, "0%", "0%"),
    "om1": ("ja-JP-KeitaNeural", None, "0%", "0%"),
    "om2": ("ja-JP-NaokiNeural", None, "0%", "0%"),
    "om3": ("ja-JP-DaichiNeural", None, "0%", "0%"),
    "om4": ("ja-JP-Masaru:DragonHDLatestNeural", None, "0%", "0%"),
}

NARRATOR_SPECS = {
    "nf1": ("ja-JP-NanamiNeural", None, "0%", "-4%"),
    "nf2": ("ja-JP-ShioriNeural", None, "0%", "-4%"),
    "nf3": ("ja-JP-AoiNeural", None, "0%", "-4%"),
    "nf4": ("ja-JP-MayuNeural", None, "0%", "-4%"),
    "nf5": ("ja-JP-Nanami:DragonHDLatestNeural", None, "0%", "-4%"),
    "nm1": ("ja-JP-KeitaNeural", None, "0%", "-4%"),
    "nm2": ("ja-JP-NaokiNeural", None, "0%", "-4%"),
    "nm3": ("ja-JP-DaichiNeural", None, "0%", "-4%"),
    "nm4": ("ja-JP-Masaru:DragonHDLatestNeural", None, "0%", "-4%"),
}

NPC_SPECS = {
    "shiraishi": ("ja-JP-KeitaNeural", None, "-4%", "-6%"),
    "shizuku":   ("ja-JP-ShioriNeural", None, "-4%", "-6%"),
    "gonda":     ("ja-JP-NaokiNeural", None, "-8%", "-4%"),
    "haru":      ("ja-JP-DaichiNeural", None, "+6%", "+12%"),
    "gen":       ("ja-JP-Masaru:DragonHDLatestNeural", None, "-6%", "+2%"),
    "chiyo":     ("ja-JP-MayuNeural", None, "-12%", "-16%"),
    "kotone":    ("ja-JP-NanamiNeural", "cheerful", "+6%", "+8%"),
    "minami":    ("ja-JP-AoiNeural", None, "+8%", "+6%"),
    "sakurai":   ("ja-JP-Nanami:DragonHDLatestNeural", None, "-2%", "-2%"),
}

SCENE_NPC = {
    1: "kotone",
    2: "chiyo",
    3: "shiraishi",
    4: "haru",
    5: "gen",
    6: "sakurai",
    7: "gonda",
    8: "minami",
    9: "shizuku",
}


def npc_specs():
    return dict(NPC_SPECS)


def all_specs():
    return {**CLASS_SPEC, **NPC_SPECS, **OPPONENT_SPECS, **NARRATOR_SPECS}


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
    extra_lookup = {}
    ex_patterns = []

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
            nid = SCENE_NPC[int(row[4])]
            word, reading, ex = row[1], row[2], row[6]
            add(nid, word)
            add(nid, ex)
            extra_lookup.setdefault(ex, nid)
            if word in ex:
                extra_lookup.setdefault(ex.replace(word, f"【{reading}】"), nid)
                extra_lookup.setdefault(ex.replace(word, "（　　）"), nid)
                extra_lookup.setdefault(ex.replace(word, "（　）"), nid)
            ex_patterns.append((ex, nid))
    for g in json.load(open(os.path.join(CONTENT, "grammar.json"), encoding="utf-8")):
        nid = SCENE_NPC[g["week"]]
        for ex in g.get("examples", []):
            ja, hit = ex["ja"], ex.get("hit", "")
            add(nid, ja)
            extra_lookup.setdefault(ja, nid)
            if hit and hit in ja:
                extra_lookup.setdefault(ja.replace(hit, "（　　）"), nid)
                extra_lookup.setdefault(ja.replace(hit, "（　）"), nid)
                extra_lookup.setdefault(ja.replace(hit, "＿★＿"), nid)
            ex_patterns.append((ja, nid))
    for l in json.load(open(os.path.join(CONTENT, "listening.json"), encoding="utf-8")):
        for ln in l["lines"]:
            sp = ln.get("voice") or (ln["speaker"] if ln["speaker"] in ("M", "N") else "F")
            add(sp, ln["text"])
    # 阅读文章逐句朗读（和 JapaneseText.splitSentences 一致）
    for p in json.load(open(os.path.join(CONTENT, "reading.json"), encoding="utf-8")):
        nid = SCENE_NPC[p["week"]]
        cur = ""
        for ch in p["text"]:
            cur += ch
            if ch in "。！？!?\n":
                add(nid, cur.strip()); cur = ""
        add(nid, cur.strip())
    # 多读故事逐句朗读（TadokuReaderView 默认使用女声 F）
    tadoku_path = os.path.join(CONTENT, "tadoku.json")
    if os.path.exists(tadoku_path):
        for st in json.load(open(tadoku_path, encoding="utf-8")):
            for para in st.get("paragraphs", []):
                for sent in para:
                    add("F", sent.get("ja", ""))
    for k in json.load(open(os.path.join(CONTENT, "kanji.json"), encoding="utf-8")):
        nid = SCENE_NPC[k["week"]]
        for w in k.get("words", []):
            add(nid, w["word"])
    # JLPT N2 专项词汇题（言い換え類義题干、用法词条与正确例句、語形成完整句）
    jv_path = os.path.join(CONTENT, "jlpt_vocab.json")
    if os.path.exists(jv_path):
        jv = json.load(open(jv_path, encoding="utf-8"))
        for it in jv.get("iikae", []):
            add("F", it.get("s", ""))
        for it in jv.get("youhou", []):
            add("F", it.get("w", ""))
            cs = it.get("c", [])
            a = it.get("a", 0)
            if isinstance(a, int) and 0 <= a < len(cs):
                add("F", cs[a])
        for it in jv.get("goukei", []):
            s = it.get("s", "")
            a = it.get("a", "")
            if s and a:
                add("F", s.replace("（　）", a).replace("（　　）", a))
    # JLPT N3 专项题（言い換え類義、用法、文章の文法）
    n3_path = os.path.join(CONTENT, "n3_jlpt.json")
    if os.path.exists(n3_path):
        n3 = json.load(open(n3_path, encoding="utf-8"))
        for it in n3.get("iikae", []):
            add("F", it.get("s", ""))
        for it in n3.get("youhou", []):
            add("F", it.get("w", ""))
            cs = it.get("c", [])
            a = it.get("a", 0)
            if isinstance(a, int) and 0 <= a < len(cs):
                add("F", cs[a])
        for it in n3.get("bunshou", []):
            add("F", it.get("text", ""))
    # 敬语题（普通形题干 + 首选标准敬语答案）
    kg_path = os.path.join(CONTENT, "keigo.json")
    if os.path.exists(kg_path):
        for it in json.load(open(kg_path, encoding="utf-8")):
            add("F", it.get("plain", ""))
            ans = it.get("answers", [])
            if ans:
                add("F", ans[0])
    # 故事里不是 NPC 的配角（和 SessionView.gender 一致；主角「私」无语音，跳过）
    cast = set(re.findall(r'name:\s*' + _SWIFT_STR, open(os.path.join(ROOT, "Sources", "Engine", "Cast.swift"), encoding="utf-8").read()))
    for ep in json.load(open(os.path.join(CONTENT, "story.json"), encoding="utf-8")):
        for sc in ep["scenes"]:
            sp = sc["speaker"]
            if sp in cast or sp in ("私", "わたし"):
                continue
            m = any(x in sp for x in ["部長", "課長", "店長", "先輩", "大家さん", "医者", "記者", "教授", "館長", "主人"])
            add("M" if m else "F", sc["text"])
    # 题目生成器改写出来的题干（填空句、假名标注句等），由 App 的 -auditSpeech 列出
    extra = os.path.join(os.path.dirname(os.path.abspath(__file__)), "extra_lines.txt")
    if os.path.exists(extra):
        for line in open(extra, encoding="utf-8"):
            raw = line.rstrip("\n")
            if not raw.strip():
                continue
            nid = extra_lookup.get(raw)
            if not nid:
                parts = [p for p in re.split(r"【[^】]*】|（\s*）|＿★＿|＿＿＿", raw) if len(p) >= 3]
                if parts:
                    for ja, cand_nid in ex_patterns:
                        if all(p in ja for p in parts):
                            nid = cand_nid
                            break
            if not nid:
                nid = SCENE_NPC[(int(sha16(raw), 16) % 9) + 1]
            add(nid, raw)
    return jobs


# 兼容普通字符串字面量与 L10n.tr("key", "原文")
_SWIFT_STR = r'(?:L10n\.tr\("[^"]*",\s*)?"([^"]+)"\)?'


def townlife_npc_jobs():
    """从 Sources/Engine/TownLife.swift 提取所有会播放的 NPC 台词：
    1) TownSchedule 时段作息台词（CastView 点击头像）
    2) TownLife.cameos 跨场景串门彩蛋（CameoCard）
    3) TownLife.bulletins 每日町内回览板（DailyBulletinCard）
    4) StoryChoices 剧情互动选项的 NPC 差异化回应（StoryView）
    """
    path = os.path.join(ROOT, "Sources", "Engine", "TownLife.swift")
    if not os.path.exists(path):
        return []
    src = open(path, encoding="utf-8").read()
    pairs = []

    # 1) TownSchedule: "nid": [ ... Line("ja", ...) ... ]
    sched_m = re.search(r"let table: \[String: \[DayPhase: NPCPhaseStatus\]\] = \[(.*?)if let hit = table", src, re.S)
    if sched_m:
        for bm in re.finditer(r'"(\w+)":\s*\[(.*?)\n\s*\],', sched_m.group(1), re.S):
            nid = bm.group(1)
            if nid not in NPC_SPECS:
                continue
            for ja in re.findall(r'Line\(\s*' + _SWIFT_STR, bm.group(2)):
                pairs.append((nid, ja))

    # 2) TownLife.cameos: CameoLine(speakerId: "nid", ja: "...")
    for nid, ja in re.findall(r'CameoLine\(speakerId:\s*"(\w+)",\s*ja:\s*' + _SWIFT_STR, src):
        if nid in NPC_SPECS:
            pairs.append((nid, ja))

    # 3) TownLife.bulletins: TownBulletin(... senderId: "nid" ... ja: "...")
    for body in re.split(r'TownBulletin\(', src)[1:]:
        body = body.split("\n        ),", 1)[0]
        sm = re.search(r'senderId:\s*"(\w+)"', body)
        jm = re.search(r'\bja:\s*' + _SWIFT_STR, body)
        if sm and jm and sm.group(1) in NPC_SPECS:
            pairs.append((sm.group(1), jm.group(1)))

    # 4a) StoryChoices.canonicalReplies: case "nid": return [ ("ja", "zh"), ... ]
    canon_m = re.search(r"private static func canonicalReplies\(.*?\n    \}", src, re.S)
    if canon_m:
        for bm in re.finditer(r'case "(\w+)":(.*?)(?=case "|default:|\n        \})', canon_m.group(0), re.S):
            nid = bm.group(1)
            if nid not in NPC_SPECS:
                continue
            for ja in re.findall(r'\(\s*' + _SWIFT_STR + r',\s*(?:L10n\.tr\("[^"]*",\s*)?"[^"]+"\)?\)', bm.group(2)):
                pairs.append((nid, ja))

    # 4b) StoryChoices.alternativePairs: case "nid": ... reply: "ja"
    alt_m = re.search(r"private static func alternativePairs\(.*?\n    \}", src, re.S)
    if alt_m:
        for bm in re.finditer(r'case "(\w+)":(.*?)(?=case "|default:|\n        \})', alt_m.group(0), re.S):
            nid = bm.group(1)
            if nid not in NPC_SPECS:
                continue
            for ja in re.findall(r'reply:\s*' + _SWIFT_STR, bm.group(2)):
                pairs.append((nid, ja))

    return pairs


def npc_jobs():
    src = open(os.path.join(ROOT, "Sources", "Engine", "Cast.swift"), encoding="utf-8").read()
    jobs = {}
    names = {}

    def add_npc(nid, ja):
        c = npc_clean(ja)
        if nid in NPC_SPECS and c:
            jobs.setdefault(f"v_{nid}_{sha16(nid + '|' + c)}", (nid, c))

    for block in re.split(r"static let \w+ = Townie\(", src)[1:]:
        m = re.search(r'id:\s*"(\w+)",\s*name:\s*' + _SWIFT_STR, block)
        if not m:
            continue
        nid, name = m.group(1), m.group(2)
        names[name] = nid
        for ja in re.findall(r'Line\(\s*' + _SWIFT_STR, block):
            add_npc(nid, ja)
    for ep in json.load(open(os.path.join(CONTENT, "story.json"), encoding="utf-8")):
        for sc in ep["scenes"]:
            nid = names.get(sc["speaker"])
            if nid:
                add_npc(nid, sc["text"])
    for nid, ja in townlife_npc_jobs():
        add_npc(nid, ja)
    # 通用 NPC 台词（例如 QuestionView 跳过口语题时的回应）
    for nid in NPC_SPECS:
        for ja in ["了解！また今度な"]:
            add_npc(nid, ja)
    return jobs


def azure_key():
    k = os.environ.get("AZURE_SPEECH_KEY")
    if k:
        return k
    return subprocess.run(["security", "find-generic-password", "-s", "app.kotonoha.n2", "-a", "azure", "-w"],
                          check=True, capture_output=True, text=True).stdout.strip()


KEY = None
lock = threading.Lock()


def synth(spec, text):
    voice, style, pitch, rate = spec
    inner = f"<prosody pitch='{pitch}' rate='{rate}'>{escape(text)}</prosody>"
    if style:
        inner = f"<mstts:express-as style='{style}'>{inner}</mstts:express-as>"
    ssml = ("<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xmlns:mstts='https://www.w3.org/2001/mstts' "
            f"xml:lang='ja-JP'><voice name='{voice}'>{inner}</voice></speak>")
    req = urllib.request.Request(f"https://{REGION}.tts.speech.microsoft.com/cognitiveservices/v1", data=ssml.encode("utf-8"),
                                 method="POST", headers={"Ocp-Apim-Subscription-Key": KEY, "Content-Type": "application/ssml+xml",
                                                         "X-Microsoft-OutputFormat": "riff-24khz-16bit-mono-pcm",
                                                         "User-Agent": "kotonoha-voices"})
    delay = 2
    for attempt in range(8):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                data = r.read()
            if len(data) < 2000:
                raise RuntimeError("empty audio")
            return data
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 502, 503, 504):
                time.sleep(int(e.headers.get("Retry-After") or delay)); delay = min(delay * 2, 60); continue
            raise RuntimeError(f"HTTP {e.code}")
        except (urllib.error.URLError, http.client.HTTPException, TimeoutError, OSError, RuntimeError):
            time.sleep(delay); delay = min(delay * 2, 60)
    raise RuntimeError("giving up")


def render(key, spec, text, sig, manifest):
    out = os.path.join(OUT, key + ".m4a")
    wav = synth(spec, text)
    with tempfile.TemporaryDirectory() as td:
        w = os.path.join(td, "a.wav")
        open(w, "wb").write(wav)
        tmp = out + ".part"
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "40000", "-c", "1", w, tmp], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        os.replace(tmp, out)
    with lock:
        manifest[key] = sig


def load_manifest():
    try:
        return json.load(open(MANIFEST, encoding="utf-8"))
    except Exception:
        return {}


def save_manifest(m):
    tmp = MANIFEST + ".tmp"
    json.dump(m, open(tmp, "w", encoding="utf-8"), ensure_ascii=False, sort_keys=True, indent=0)
    os.replace(tmp, MANIFEST)


def main():
    global KEY
    clean_only = "--clean-only" in sys.argv
    limit = int(sys.argv[sys.argv.index("--limit") + 1]) if "--limit" in sys.argv else None
    workers = int(sys.argv[sys.argv.index("--workers") + 1]) if "--workers" in sys.argv else 6
    os.makedirs(OUT, exist_ok=True)
    specs = npc_specs()
    specs_all = all_specs()
    assert len(specs) >= 8, specs
    work = []
    for k, (nid, text) in npc_jobs().items():
        work.append((k, specs[nid], text))
    for k, (cls, text) in speech_jobs().items():
        work.append((k, specs_all[cls], text))
    wanted = {w[0] + ".m4a" for w in work}
    removed = 0
    for f in os.listdir(OUT):
        if (f.endswith(".m4a") and f not in wanted) or f.endswith(".part"):
            os.remove(os.path.join(OUT, f))
            removed += 1
    old_manifest = load_manifest()
    manifest = {k: v for k, v in old_manifest.items() if k + ".m4a" in wanted}
    if removed > 0 or len(manifest) != len(old_manifest):
        save_manifest(manifest)
    sig = lambda spec: "|".join(x or "" for x in spec)
    todo = [w for w in work if manifest.get(w[0]) != sig(w[1]) or not os.path.exists(os.path.join(OUT, w[0] + ".m4a"))]
    if limit:
        todo = todo[:limit]
    print(f"removed {removed} unused, total {len(work)} clips, {len(todo)} to render, {sum(len(w[2]) for w in todo)} chars", flush=True)
    if clean_only or not todo:
        return
    KEY = azure_key()
    done, failed = 0, []

    def job(w):
        try:
            render(w[0], w[1], w[2], sig(w[1]), manifest)
            return None
        except Exception as e:
            return (w[0], str(e))

    with ThreadPoolExecutor(max_workers=workers) as ex:
        for r in ex.map(job, todo):
            done += 1
            if r:
                failed.append(r)
            if done % 200 == 0:
                with lock:
                    save_manifest(manifest)
                print(f"{done}/{len(todo)} failed {len(failed)}", flush=True)
    save_manifest(manifest)
    print(f"done, failed {len(failed)}", flush=True)
    for f in failed[:20]:
        print("FAILED", *f)


if __name__ == "__main__":
    main()
