#!/usr/bin/env python3
"""把 Tools/scenes/src 下的场景题库编译成 Resources/Content 里 App 读取的文件。
用法：python3 Tools/scenes/build.py [--check]
"""
import json, os, re, sys, glob, collections

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'Tools/scenes/src')
BASE = os.path.join(ROOT, 'Tools/scenes/base')
OUT = os.path.join(ROOT, 'Resources/Content')
CHECK = '--check' in sys.argv
errors = []

def err(msg):
    errors.append(msg)

def files(sub, pat):
    return sorted(glob.glob(os.path.join(SRC, sub, pat)), key=lambda p: (len(p), p))

# 源文件编号(1学校 2医院 3公司 4便利店 5餐厅 6邻居 7家庭 8商场 9役所) -> 新场景顺序(1家庭 2邻居 3学校 4便利店 5餐厅 6役所 7公司 8商场 9医院)
NEW_WEEK = {7: 1, 6: 2, 1: 3, 4: 4, 5: 5, 9: 6, 3: 7, 8: 8, 2: 9}
def map_week(sc):
    return NEW_WEEK.get(int(sc), int(sc))

def scene_of(path):
    m = re.search(r'(\d+)\.(txt|tsv)$', path)
    return int(m.group(1)) if m else 0

# ---------------- vocab ----------------
vocab = []
seen_words = {}
scene_n = {}      # 同一场景的编号跨文件连续（extra_N.tsv 接在 N.tsv 后面）
for p in files('vocab', '*.tsv'):
    sc = scene_of(p)
    for ln, line in enumerate(open(p, encoding='utf-8'), 1):
        line = line.rstrip('\n')
        if not line.strip() or line.startswith('#'):
            continue
        c = line.split('\t')
        if len(c) != 7:
            err(f'{p}:{ln} 列数 {len(c)}'); continue
        lv, word, reading, zh, pos, exja, exzh = [x.strip() for x in c]
        if lv not in '12345' or len(lv) != 1:
            err(f'{p}:{ln} 级别 {lv}'); continue
        if word in seen_words:
            # 同一个词只保留第一次出现的场景
            continue
        wk = map_week(sc)
        seen_words[word] = wk
        scene_n[sc] = n = scene_n.get(sc, 0) + 1
        vocab.append(dict(id=f's{sc}-{n:04d}', word=word, reading=reading, meaning=zh, week=wk, pos=pos,
                          exJa=exja, exZh=exzh, level=int(lv)))


def masu_forms(a):
    """敬语答案的ます形也算对：参る→参ります、いらっしゃる→いらっしゃいます、存じている→存じております"""
    out = []
    if a.endswith('ます') or a.endswith('です'):
        return out
    if a.endswith('ている'):
        out += [a[:-2] + 'います', a[:-3] + 'ております']
    elif a.endswith('だ'):
        out.append(a[:-1] + 'です')
    elif a.endswith('する'):
        out.append(a[:-2] + 'します')
    elif any(a.endswith(x) for x in ('いらっしゃる', 'おっしゃる', 'なさる', 'くださる', 'ござる')):
        out.append(a[:-1] + 'います')
    elif a.endswith('れる') or a.endswith('上げる') or a.endswith('える'):
        out.append(a[:-1] + 'ます')
    elif a[-1] in 'うくぐすつぬぶむる':
        out.append(a[:-1] + 'いきぎしちにびみり'['うくぐすつぬぶむる'.index(a[-1])] + 'ます')
    return out

# ---------------- grammar ----------------
grammar = []
base_g = {}
for f, lv in [('grammar_n3.json', 3), ('grammar_n2.json', 2)]:
    for g in json.load(open(os.path.join(BASE, f), encoding='utf-8')):
        g['level'] = lv
        base_g[g['id']] = g

def parse_ex(s, where):
    parts = [x.strip() for x in s.split('||')]
    if len(parts) != 3:
        err(f'{where} 例句格式'); return None
    ja, zh, hit = parts
    if hit not in ja:
        err(f'{where} 命中片段「{hit}」不在例句里：{ja}')
    return dict(ja=ja, zh=zh, hit=hit)

used = set()
for p in files('grammar', 'reuse*.txt'):
    for ln, line in enumerate(open(p, encoding='utf-8'), 1):
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        c = [x.strip() for x in line.split(' | ')]
        if len(c) != 4:
            err(f'{p}:{ln} 段数 {len(c)}'); continue
        gid, sc, e1, e2 = c
        if gid not in base_g:
            err(f'{p}:{ln} 未知语法 {gid}'); continue
        if gid in used:
            err(f'{p}:{ln} 重复 {gid}'); continue
        used.add(gid)
        g = dict(base_g[gid])
        g['week'] = map_week(int(sc))
        exs = [parse_ex(e1, f'{p}:{ln}'), parse_ex(e2, f'{p}:{ln}')]
        g['examples'] = [e for e in exs if e]
        grammar.append(g)

newn = collections.Counter()
for p in files('grammar', 'new*.txt'):
    sc = scene_of(p)
    cur = None
    for ln, line in enumerate(open(p, encoding='utf-8'), 1):
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        if line.startswith('@'):
            c = [x.strip() for x in line[1:].split(' | ')]
            if len(c) != 6:
                err(f'{p}:{ln} 语法头段数 {len(c)}'); cur = None; continue
            lv, pat, zh, conn, nuance, group = c
            newn[lv] += 1
            cur = dict(id=f'n{lv}-{sc}{newn[lv]:03d}', pattern=pat, meaning=zh, connection=conn, nuance=nuance,
                       week=map_week(sc), group=group, examples=[], mistake=None, level=int(lv))
            grammar.append(cur)
        elif line.startswith('!'):
            if cur is None: continue
            parts = [x.strip() for x in line[1:].split('||')]
            if len(parts) == 3:
                cur['mistake'] = dict(wrong=parts[0], right=parts[1], note=parts[2])
        else:
            if cur is None: continue
            e = parse_ex(line, f'{p}:{ln}')
            if e: cur['examples'].append(e)

missing = [k for k in base_g if k not in used]
if missing:
    print(f'⚠️ 还有 {len(missing)} 个旧语法点没换场景例句（不收录）: {" ".join(missing[:30])}…')

# ---------------- kanji：沿用字形资料，例词换成场景词 ----------------
kanji = []
vocab_by_char = collections.defaultdict(list)
for v in vocab:
    for ch in v['word']:
        vocab_by_char[ch].append(v)
for f, lv in [('kanji_n3.json', 3), ('kanji_n2.json', 2)]:
    for k in json.load(open(os.path.join(BASE, f), encoding='utf-8')):
        if any(x['char'] == k['char'] for x in kanji):
            continue
        vs = vocab_by_char.get(k['char'], [])
        if vs:
            cnt = collections.Counter(v['week'] for v in vs)
            sc = cnt.most_common(1)[0][0]
            pick = sorted(vs, key=lambda v: (v['week'] != sc, -v['level'], len(v['word'])))[:3]
            words = [dict(word=v['word'], reading=v['reading'], meaning=v['meaning']) for v in pick]
            if len(words) < 2:
                words += [w for w in k['words'] if w['word'] not in [x['word'] for x in words]][:2 - len(words)]
        else:
            sc = (abs(hash(k['char'])) % 8) + 1 if False else (ord(k['char']) % 9) + 1
            words = k['words']
        k = dict(k); k['week'] = sc; k['words'] = words; k['level'] = lv
        kanji.append(k)

# ---------------- reading ----------------
readings = []
rq = 0
for p in files('reading', '*.txt'):
    sc = scene_of(p)
    cur = None; n = 0
    def close():
        if cur is not None:
            cur['text'] = '\n'.join(x for x in cur.pop('_lines')).strip()
            cur['text'] = re.sub(r'\n{3,}', '\n\n', cur['text'])
            if not cur['questions']:
                err(f'{p} 「{cur["title"]}」没有题')
            readings.append(cur)
    for ln, line in enumerate(open(p, encoding='utf-8'), 1):
        line = line.rstrip('\n')
        if line.startswith('# '):
            close()
            c = [x.strip() for x in line[2:].split(' | ')]
            if len(c) != 4:
                err(f'{p}:{ln} 阅读头段数'); cur = None; continue
            n += 1
            cur = dict(id=f'r{sc}-{n:03d}', title=c[1], week=map_week(sc), kind=c[2], text='', questions=[], summaryHint=c[3],
                       level=int(c[0]), _lines=[])
        elif line.startswith('? '):
            if cur is None: continue
            c = [x.strip() for x in line[2:].split(' | ')]
            if len(c) < 5:
                err(f'{p}:{ln} 问题段数'); continue
            q, *rest = c
            ans, ex = rest[-2], rest[-1]
            ch = rest[:-2]
            try:
                a = int(ans) - 1
                assert 0 <= a < len(ch)
            except Exception:
                err(f'{p}:{ln} 答案序号 {ans}'); continue
            cur['questions'].append(dict(q=q, choices=ch, answer=a, evidence=None, explain=ex)); rq += 1
        else:
            if cur is not None:
                cur['_lines'].append(line.strip())
    close()

# ---------------- listening ----------------
listening = []
for p in files('listening', '*.txt'):
    sc = scene_of(p)
    cur = None; n = 0
    for ln, line in enumerate(open(p, encoding='utf-8'), 1):
        line = line.strip()
        if not line: continue
        if line.startswith('# '):
            c = [x.strip() for x in line[2:].split(' | ')]
            if len(c) != 3:
                err(f'{p}:{ln} 听力头段数'); cur = None; continue
            n += 1
            cur = dict(id=f'l{sc}-{n:03d}', title=c[1], week=map_week(sc), kind=c[2], lines=[], question='', choices=[],
                       answer=0, explain='', translation='', level=int(c[0]))
            listening.append(cur)
        elif cur is None:
            continue
        elif re.match(r'^[NMF][:：]', line):
            cur['lines'].append(dict(speaker=line[0], text=line[2:].strip()))
        elif line.startswith('? '):
            c = [x.strip() for x in line[2:].split(' | ')]
            q, *rest = c
            try:
                a = int(rest[-2]) - 1
                ch = rest[:-2]
                assert 0 <= a < len(ch)
            except Exception:
                err(f'{p}:{ln} 听力答案'); continue
            cur.update(question=q, choices=ch, answer=a, explain=rest[-1])
        elif line.startswith('= '):
            cur['translation'] = line[2:].strip()
for l in listening:
    if not l['choices'] or not l['lines']:
        err(f'听力 {l["id"]} {l["title"]} 不完整')

# ---------------- story ----------------
stories = []
day = 0
for p in files('story', '*.txt'):
    cur = None
    for ln, line in enumerate(open(p, encoding='utf-8'), 1):
        line = line.strip()
        if not line: continue
        if line.startswith('# '):
            day += 1
            cur = dict(day=day, title=line[2:].strip(), scenes=[])
            stories.append(cur)
        elif cur is not None:
            m = re.match(r'^([^:：]+)[:：](.*)$', line)
            if not m: err(f'{p}:{ln} 故事行'); continue
            parts = [x.strip() for x in m.group(2).split('||')]
            if len(parts) != 2: err(f'{p}:{ln} 故事中文'); continue
            cur['scenes'].append(dict(speaker=m.group(1).strip(), text=parts[0], zh=parts[1]))

# ---------------- jlpt ----------------
jv = dict(goukei=[], iikae=[], youhou=[])
n3 = dict(iikae=[], youhou=[], bunshou=[])
bn = 0
for p in files('jlpt', '*.txt'):
    cur = None
    for ln, line in enumerate(open(p, encoding='utf-8'), 1):
        line = line.strip()
        if not line or line.startswith('#'): continue
        c = [x.strip() for x in line.split('|')]
        t = c[0]
        try:
            if t in ('G', 'I'):
                _, lv, s, a, cs, ex = c
                cs = [x.strip() for x in re.split('[,，]', cs)]
                assert a in cs and len(cs) == 4, 'answer not in choices'
                item = dict(s=s, a=a, c=cs, ex=ex)
                if t == 'G': jv['goukei'].append(item)
                elif lv == '3': n3['iikae'].append(item)
                else: jv['iikae'].append(item)
            elif t == 'U':
                _, lv, w, r, a, ss, ex = c
                ss = [x.strip() for x in ss.split(';;')]
                assert len(ss) == 4
                item = dict(w=w, r=r, c=ss, a=int(a) - 1, ex=ex)
                (n3 if lv == '3' else jv)['youhou'].append(item)
            elif t == 'B':
                bn += 1
                cur = dict(id=f'b{bn:02d}', title=c[1], text=c[2].replace('\\n', '\n'), blanks=[])
                n3['bunshou'].append(cur)
            elif t == 'b':
                _, c1, c2, c3, c4, a, ex = c
                cur['blanks'].append(dict(choices=[c1, c2, c3, c4], answer=int(a) - 1, explain=ex))
            else:
                err(f'{p}:{ln} 未知类型 {t}')
        except Exception as e:
            err(f'{p}:{ln} {e}')

# ---------------- keigo ----------------
keigo = []
kp = os.path.join(SRC, 'keigo.txt')
if os.path.exists(kp):
    for ln, line in enumerate(open(kp, encoding='utf-8'), 1):
        line = line.strip()
        if not line or line.startswith('#'): continue
        c = [x.strip() for x in line.split(' | ')]
        if len(c) != 4: err(f'keigo:{ln}'); continue
        ans = [x.strip() for x in c[2].split('/')]
        keigo.append(dict(plain=c[0], target=c[1], answers=ans + [v for a in ans for v in masu_forms(a) if v not in ans], note=c[3]))



# ---------------- 证据句：按句号切分后，找与正确选项字符重合最多的句子 ----------------
def split_sent(text):
    out, cur = [], ''
    for ch in text:
        cur += ch
        if ch in '。！？!?\n':
            t = cur.strip()
            if t: out.append(t)
            cur = ''
    if cur.strip(): out.append(cur.strip())
    return out
for r in readings:
    ss = split_sent(r['text'])
    for q in r['questions']:
        ans = q['choices'][q['answer']]
        grams = {ans[i:i+2] for i in range(len(ans) - 1)} or {ans}
        best, bi = 0, None
        for i, s_ in enumerate(ss):
            sc = sum(1 for g in grams if g in s_)
            if sc > best: best, bi = sc, i
        q['evidence'] = bi if best >= 2 else None
# 自动匹配不准的个别题，人工指定证据句（篇章 id, 题号）→ 句子下标
EVIDENCE_FIX = {('r1-009', 1): 5, ('r2-034', 0): 2, ('r2-034', 1): 3, ('r5-008', 0): 1,
                ('r8-002', 0): 2, ('r6-023', 2): 6, ('r1-032', 1): 5}
for r in readings:
    for i, q in enumerate(r['questions']):
        if (r['id'], i) in EVIDENCE_FIX: q['evidence'] = EVIDENCE_FIX[(r['id'], i)]

# ---------------- 场景（1 家庭 2 邻居 3 学校 4 便利店 5 餐厅 6 役所 7 公司 8 商场 9 医院）----------------
areas = [
 dict(week=1, name='家庭', nameJa='コトネの家', emoji='🏠', theme='家务、家人、育儿、护理与家庭活动', npc='コトネ（寄宿家庭的姐姐）', boss='家族会議', chatScenario='你住在寄宿家庭，向琴音商量周末想请朋友来家里吃饭，并询问需要帮忙准备什么。', essayTopic='家族と過ごす時間の大切さ'),
 dict(week=2, name='邻居', nameJa='ひだまり町内', emoji='🏘️', theme='搬家问候、垃圾分类、噪音、社区与防灾', npc='千代さん（隔壁奶奶）', boss='町内会の集まり', chatScenario='你刚搬进公寓，向隔壁的千代奶奶打招呼，询问垃圾分类规则和社区防灾演练的时间。', essayTopic='近所付き合いは必要か'),
 dict(week=3, name='学校', nameJa='言の葉学園', emoji='🏫', theme='上课、考试、社团、升学与留学生活', npc='白石先生（班主任）', boss='期末テスト', chatScenario='你是日本语学校的留学生，向班主任白石老师说明下周想请假去参加大学的说明会，并询问作业怎么补交。', essayTopic='日本の学校と自分の国の学校の違い'),
 dict(week=4, name='便利店', nameJa='コトノハマート', emoji='🏪', theme='买东西、快递、缴费、打工与夜班', npc='ハル（便利店店员）', boss='深夜のレジ', chatScenario='你在便利店想寄快递到大阪并缴电费，向店员阿晴询问手续、费用和到达时间。', essayTopic='コンビニは私たちの生活をどう変えたか'),
 dict(week=5, name='餐厅', nameJa='定食屋 源', emoji='🍱', theme='订位、点餐、过敏、结账与日本饮食文化', npc='源さん（定食屋大将）', boss='満席のランチタイム', chatScenario='你在定食屋点餐，告诉源老板你对虾过敏，请他推荐不含虾的菜，并询问能否用卡结账。', essayTopic='忘れられない食事の思い出'),
 dict(week=6, name='役所', nameJa='言の葉市役所', emoji='🏛️', theme='住民票、迁入迁出、医保、年金与税金手续', npc='桜井さん（市民课窗口职员）', boss='転入届と保険手続き', chatScenario='你刚搬到言之叶市，在市役所市民课窗口向樱井小姐办理迁入申报、国民健康保险，并询问如何开具住民票。', essayTopic='行政手続きのオンライン化についてどう思うか'),
 dict(week=7, name='公司', nameJa='さくら商事', emoji='🏢', theme='会议、邮件、报联商、商务敬语与客户', npc='権田部長（部长）', boss='取引先との商談', chatScenario='你是新员工，向权田部长报告和客户的会谈结果，并请示下周去大阪出差的安排。', essayTopic='理想の職場とはどんなところか'),
 dict(week=8, name='商场', nameJa='コトノハモール', emoji='🛍️', theme='试穿、退换、打折、礼品与消费生活', npc='ミナミ（服装店店员）', boss='年末大セール', chatScenario='你在商场的服装店想给母亲买生日礼物，请店员美波推荐并帮忙包装，还想确认能不能退换。', essayTopic='ネットショッピングと店での買い物、どちらがいいか'),
 dict(week=9, name='医院', nameJa='ひだまり病院', emoji='🏥', theme='挂号、问诊、服药、住院与健康管理', npc='雫（护士）', boss='健康診断', chatScenario='你从昨天开始发烧咳嗽，在医院挂号处向护士雫说明症状，并询问药的吃法和能不能去上班。', essayTopic='健康のために心がけていること'),
]

# ---------------- 唯一性检查：App 里用 id 当字典键，重复会崩溃 ----------------
for name, xs, key in [('词汇', vocab, 'id'), ('语法', grammar, 'id'), ('汉字', kanji, 'char'),
                      ('阅读', readings, 'id'), ('听力', listening, 'id')]:
    dup = [k for k, c in collections.Counter(x[key] for x in xs).items() if c > 1]
    if dup:
        err(f'{name} {key} 重复 {len(dup)} 个：{dup[:5]}')

# ---------------- 报告 ----------------
def lvcount(xs):
    c = collections.Counter(x['level'] for x in xs)
    return ' '.join(f'N{k}:{c[k]}' for k in sorted(c, reverse=True))
def sccount(xs):
    c = collections.Counter(x['week'] for x in xs)
    return ' '.join(f'{k}:{c[k]}' for k in sorted(c))
print(f'词汇 {len(vocab)}  [{lvcount(vocab)}]  场景[{sccount(vocab)}]')
print(f'语法 {len(grammar)}  [{lvcount(grammar)}]  场景[{sccount(grammar)}]')
print(f'汉字 {len(kanji)}  场景[{sccount(kanji)}]')
print(f'阅读 {len(readings)} 篇 {rq} 题  [{lvcount(readings)}]  场景[{sccount(readings)}]')
print(f'听力 {len(listening)}  [{lvcount(listening)}]  场景[{sccount(listening)}]')
print(f'故事 {len(stories)}  敬语 {len(keigo)}  证据句 {sum(1 for r in readings for q in r["questions"] if q["evidence"] is not None)}/{rq}')
print(f'N2题型 語形成{len(jv["goukei"])} 言い換え{len(jv["iikae"])} 用法{len(jv["youhou"])} · N3题型 言い換え{len(n3["iikae"])} 用法{len(n3["youhou"])} 文章{len(n3["bunshou"])}')
if errors:
    print(f'\n❌ {len(errors)} 个错误：')
    for e in errors[:80]: print('  ', e)
if CHECK:
    sys.exit(1 if errors else 0)

def dump(name, obj):
    with open(os.path.join(OUT, name), 'w', encoding='utf-8') as f:
        json.dump(obj, f, ensure_ascii=False, indent=1)

with open(os.path.join(OUT, 'vocab.tsv'), 'w', encoding='utf-8') as f:
    f.write('# id\tword\treading\tmeaning\tscene\tpos\texJa\texZh\tlevel\n')
    for v in vocab:
        f.write('\t'.join([v['id'], v['word'], v['reading'], v['meaning'], str(v['week']), v['pos'], v['exJa'], v['exZh'], str(v['level'])]) + '\n')
dump('grammar.json', grammar)
dump('kanji.json', kanji)
dump('reading.json', readings)
dump('listening.json', listening)
if stories: dump('story.json', stories)
if keigo: dump('keigo.json', keigo)
dump('jlpt_vocab.json', jv)
dump('areas.json', areas)
dump('n3_jlpt.json', n3)
print('✅ 已写入 Resources/Content')
sys.exit(1 if errors else 0)
