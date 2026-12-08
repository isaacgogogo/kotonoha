#!/usr/bin/env python3
"""题库结构检查：答案下标、选项重复、例句里是否含目标词/语法等。用法：python3 Tools/scenes/audit.py"""
import csv, json, os, re, collections
C = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'Resources', 'Content')
L = lambda n: json.load(open(os.path.join(C, n), encoding='utf-8'))
issues = []
def bad(where, msg): issues.append(f'{where}: {msg}')
KANA = re.compile(r'^[ぁ-んァ-ヶー・ 　]+$')

def stem(w):
    # 动词/形容词去掉词尾，用于判断例句里是否出现了该词的活用形
    if w.endswith('する') and len(w) > 2: return w[:-2]
    if w.endswith('ない') and len(w) > 3: return w[:-2]
    if len(w) >= 2 and w[-1] in 'うくぐすつぬぶむるい': return w[:-1]
    return w

for r in csv.reader(open(os.path.join(C, 'vocab.tsv'), encoding='utf-8'), delimiter='\t'):
    if not r or r[0].startswith('#'): continue
    vid, w, rd, zh, sc, pos, exja, exzh, lv = r
    if not KANA.match(rd): bad(vid, f'读音含非假名：{rd}')
    if not zh.strip(): bad(vid, '缺中文释义')
    if exja and stem(w) not in exja and stem(rd) not in exja and w not in exja: bad(vid, f'例句里没有「{w}」：{exja}')
    if exja and not exzh: bad(vid, '例句缺翻译')
    if exja and exja[-1] not in '。！？」': bad(vid, f'例句结尾无句号：{exja}')

for g in L('grammar.json'):
    for i, ex in enumerate(g['examples']):
        if not ex['hit'] or ex['hit'] not in ex['ja']: bad(g['id'], f'例句{i}不含 hit「{ex["hit"]}」：{ex["ja"]}')
        if not ex['zh']: bad(g['id'], f'例句{i}缺翻译')
    if len(g['examples']) < 2: bad(g['id'], f'例句只有 {len(g["examples"])} 个')
    m = g.get('mistake')
    if m and m['wrong'] == m['right']: bad(g['id'], '改错题 wrong==right')

def choice_check(where, cs, a):
    if not isinstance(a, int) or not 0 <= a < len(cs): bad(where, f'答案下标 {a} 越界'); return
    if len(set(cs)) != len(cs): bad(where, f'选项重复：{cs}')
    if any(not c.strip() for c in cs): bad(where, '有空选项')

for p in L('reading.json'):
    if not p['questions']: bad(p['id'], '没有题目')
    for i, q in enumerate(p['questions']):
        choice_check(f'{p["id"]}#{i}', q['choices'], q['answer'])
for l in L('listening.json'):
    choice_check(l['id'], l['choices'], l['answer'])
    for ln in l['lines']:
        if ln['speaker'] not in ('F', 'M', 'N'): bad(l['id'], f'说话人 {ln["speaker"]}')

for name in ('jlpt_vocab.json', 'n3_jlpt.json'):
    j = L(name)
    for k in ('goukei', 'iikae'):
        for i, q in enumerate(j.get(k, [])):
            w = f'{name}:{k}#{i}'
            if q['a'] not in q['c']: bad(w, f'答案「{q["a"]}」不在选项里')
            if len(set(q['c'])) != 4: bad(w, f'选项数/重复：{q["c"]}')
            if k == 'iikae' and not re.search('【.+】', q['s']): bad(w, '句子缺【】')
            if k == 'goukei' and '（' not in q['s']: bad(w, '句子缺空格')
    for i, q in enumerate(j.get('youhou', [])):
        w = f'{name}:youhou#{i}'
        choice_check(w, q['c'], q['a'])
        for c in q['c']:
            if q['w'] not in c and stem(q['w']) not in c and q['w'][:-1] not in c: bad(w, f'选项里没有「{q["w"]}」：{c}')
    for b in j.get('bunshou', []):
        n = len(re.findall(r'（\d）', b['text']))
        if n != len(b['blanks']): bad(b['id'], f'空格 {n} 个，题目 {len(b["blanks"])} 个')
        for i, q in enumerate(b['blanks']): choice_check(f'{b["id"]}#{i+1}', q['choices'], q['answer'])

for i, k in enumerate(L('keigo.json')):
    if not k['answers']: bad(f'keigo#{i}', '没有答案')

for e in L('story.json'):
    for s in e['scenes']:
        if not s['text'] or not s['zh']: bad(f'story{e["day"]}', '台词或翻译为空')

print('\n'.join(issues) if issues else '结构检查通过')
print(f'— 共 {len(issues)} 处')
