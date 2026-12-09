import Foundation

enum JapaneseText {
    /// 片假名 → 平假名
    static func toHiragana(_ s: String) -> String {
        s.applyingTransform(.hiraganaToKatakana, reverse: true) ?? s
    }

    /// 答案规范化：去空白、标点，全角→半角，片假名→平假名，统一长音
    static func normalize(_ s: String) -> String {
        var t = s.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? s
        t = toHiragana(t).lowercased()
        let drop = CharacterSet(charactersIn: " 　、。，,.!！?？「」『』（）()・…〜~ー-―\"'“”‘’：:；;\n\t")
        t = String(t.unicodeScalars.filter { !drop.contains($0) })
        return t
    }

    static func isKana(_ s: String) -> Bool {
        s.unicodeScalars.allSatisfy { (0x3040...0x30FF).contains($0.value) || $0 == "ー" }
    }

    static func containsKana(_ s: String) -> Bool {
        s.unicodeScalars.contains { (0x3041...0x30FA).contains($0.value) }
    }

    /// 简体中文专用字（日语里不会出现），用来识别没有假名的中文句子
    private static let zhOnly = Set("们这么吗呢吧个让给说过还对时为啥哪样该从问题词语读听选择")

    /// 看起来是中文（不含假名，且有中文标点或简体专用字）：不标注音假名、不朗读
    static func looksChinese(_ s: String) -> Bool {
        guard containsKanji(s), !containsKana(s) else { return false }
        return s.contains { zhOnly.contains($0) || "，？！：；“”".contains($0) }
    }

    static func containsKanji(_ s: String) -> Bool {
        s.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) || (0x3400...0x4DBF).contains($0.value) }
    }

    /// 罗马字输入兜底：若用户用罗马字输入，转成平假名
    static func romajiToHiragana(_ s: String) -> String {
        guard s.range(of: "^[a-zA-Z' -]+$", options: .regularExpression) != nil else { return s }
        return s.applyingTransform(.latinToHiragana, reverse: false) ?? s
    }

    /// 按句号等切分句子（保留标点）
    static func splitSentences(_ text: String) -> [String] {
        var out: [String] = []
        var cur = ""
        for ch in text {
            cur.append(ch)
            if "。！？!?\n".contains(ch) {
                let t = cur.trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty { out.append(t) }
                cur = ""
            }
        }
        let t = cur.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { out.append(t) }
        return out
    }

    /// 分词（系统分词器）
    static func tokenize(_ s: String) -> [String] {
        let cf = s as CFString
        let range = CFRangeMake(0, CFStringGetLength(cf))
        let tok = CFStringTokenizerCreate(nil, cf, range, kCFStringTokenizerUnitWordBoundary, Locale(identifier: "ja_JP") as CFLocale)
        var out: [String] = []
        var t = CFStringTokenizerAdvanceToNextToken(tok)
        while t.rawValue != 0 {
            let r = CFStringTokenizerGetCurrentTokenRange(tok)
            let ns = s as NSString
            out.append(ns.substring(with: NSRange(location: r.location, length: r.length)))
            t = CFStringTokenizerAdvanceToNextToken(tok)
        }
        // 分词器会跳过部分字符，用覆盖检查兜底
        if out.joined() != s { return s.map { String($0) } }
        return out
    }

    /// 粘在前一个词后面的助词、助动词、活用词尾
    private static let attachable: Set<String> = ["は", "が", "を", "に", "で", "と", "へ", "の", "も", "や", "か", "から", "まで", "より",
        "た", "だ", "て", "です", "ます", "ました", "ない", "ば", "ね", "よ", "な", "し", "けど", "のに", "ので", "った", "んだ",
        "ている", "てい", "る", "れ", "られ", "せ", "させ", "う", "よう", "たい", "そう", "ように", "には", "では", "とは", "にも", "でも", "へは"]

    /// 粗略的文节切分：实词 + 后面的助词/词尾（「晴れた」「日に」「布団を」「干す」）。
    /// 用来比较译文：语序可以不同，但助词、活用错了就对不上
    static func phraseChunks(_ s: String) -> [String] {
        let punct = CharacterSet(charactersIn: " 　、。，,.!！?？「」『』（）()・…")
        var out: [String] = []
        for t in tokenize(s) {
            let w = t.trimmingCharacters(in: punct)
            if w.isEmpty { continue }
            if !out.isEmpty && isKana(w) && (w.count == 1 || attachable.contains(w)) { out[out.count - 1] += w }
            else { out.append(w) }
        }
        return out
    }

    /// 文节匹配的 F1（0–1）：按读音比较，与顺序无关
    static func chunkF1(_ a: String, _ b: String) -> (score: Double, missing: [String]) {
        let ca = phraseChunks(a), cb = phraseChunks(b)
        guard !ca.isEmpty, !cb.isEmpty else { return (0, cb) }
        let key: (String) -> String = { normalize(reading(of: $0)) }
        var pool = ca.map(key)
        var hit = 0
        var missing: [String] = []
        for c in cb {
            if let i = pool.firstIndex(of: key(c)) { hit += 1; pool.remove(at: i) } else { missing.append(c) }
        }
        let p = Double(hit) / Double(ca.count), r = Double(hit) / Double(cb.count)
        return (p + r == 0 ? 0 : 2 * p * r / (p + r), missing)
    }

    // MARK: 读音 / 振假名

    /// 振假名片段：text 为原文，ruby 为其上方读音（仅汉字部分），key 为对应词汇卡（若是 N2 词汇）
    struct RubySeg: Hashable { let text: String; let ruby: String?; let key: String? }

    /// 词汇表读音优先于系统分词器（系统会把「上品」读成じょうぼん等）
    nonisolated(unsafe) static var lexicon: [String: (reading: String, key: String?)] = [:]
    /// 带送假名的词：汉字词干 → 词干读音（深い → 深:ふか）
    nonisolated(unsafe) static var stems: [String: (reading: String, key: String?)] = [:]
    nonisolated(unsafe) private static var maxStem = 1

    /// 分词器常读错、但在本题库里读法固定的词
    static let readingFixes: [(word: String, reading: String, key: String?)] = [
        ("私", "わたし", nil), ("日本", "にほん", nil), ("日本人", "にほんじん", nil), ("日本語", "にほんご", nil), ("出生", "しゅっせい", nil),
        ("何時", "なんじ", nil), ("何人", "なんにん", nil), ("何日", "なんにち", nil), ("何回", "なんかい", nil), ("何曜日", "なんようび", nil),
        ("化", "か", nil), ("未", "み", nil), ("証", "しょう", nil), ("源", "げん", nil), ("今日", "きょう", nil), ("明日", "あした", nil),
        ("昨日", "きのう", nil), ("一人", "ひとり", nil), ("二人", "ふたり", nil), ("大人", "おとな", nil), ("上手", "じょうず", nil),
        ("下手", "へた", nil), ("好き", "すき", nil), ("好きな", "すきな", nil), ("今年", "ことし", nil), ("今朝", "けさ", nil), ("千代", "ちよ", nil), ("八百屋", "やおや", nil), ("一日中", "いちにちじゅう", nil),
    ]

    static func configureLexicon(_ entries: [(word: String, reading: String, key: String?)]) {
        var lx: [String: (String, String?)] = [:], st: [String: (String, String?)] = [:]
        for f in readingFixes { lx[f.word] = (f.reading, nil) }
        for e in entries where containsKanji(e.word) && !e.reading.isEmpty {
            let r = toHiragana(e.reading)
            if lx[e.word] == nil || e.key != nil { lx[e.word] = (r, e.key) }
            // 去掉共同的假名词尾得到词干
            var w = Array(e.word), rr = Array(r)
            while let a = w.last, let b = rr.last, isKana(String(a)), toHiragana(String(a)) == String(b) { w.removeLast(); rr.removeLast() }
            if w.count < e.word.count, !w.isEmpty, !rr.isEmpty, w.allSatisfy({ !isKana(String($0)) }) {
                let stem = String(w)
                if st[stem] == nil || e.key != nil { st[stem] = (String(rr), e.key) }
            }
        }
        lexicon = lx.mapValues { (reading: $0.0, key: $0.1) }
        stems = st.mapValues { (reading: $0.0, key: $0.1) }
        maxStem = stems.keys.map(\.count).max() ?? 1
        maxLex = lexicon.keys.map(\.count).max() ?? 1
        rubyCache.removeAll()
    }
    nonisolated(unsafe) private static var maxLex = 1

    /// 分词并给出每个词的读音
    private static func wordTokens(_ s: String) -> [(text: String, reading: String?)] {
        let cf = s as CFString
        let ns = s as NSString
        let tok = CFStringTokenizerCreate(nil, cf, CFRangeMake(0, CFStringGetLength(cf)), kCFStringTokenizerUnitWord, Locale(identifier: "ja_JP") as CFLocale)
        var out: [(String, String?)] = []
        var pos = 0
        var t = CFStringTokenizerAdvanceToNextToken(tok)
        while t.rawValue != 0 {
            let r = CFStringTokenizerGetCurrentTokenRange(tok)
            if r.location > pos { out.append((ns.substring(with: NSRange(location: pos, length: r.location - pos)), nil)) }
            let text = ns.substring(with: NSRange(location: r.location, length: r.length))
            var reading: String? = nil
            if let latin = CFStringTokenizerCopyCurrentTokenAttribute(tok, kCFStringTokenizerAttributeLatinTranscription) as? String {
                reading = latin.applyingTransform(.latinToHiragana, reverse: false)
            }
            out.append((text, reading))
            pos = r.location + r.length
            t = CFStringTokenizerAdvanceToNextToken(tok)
        }
        if pos < ns.length { out.append((ns.substring(from: pos), nil)) }
        return out
    }

    /// 单个含汉字词的读音：词汇表 > 词干 + 假名 > 分词器
    private static func lookup(_ token: String, fallback: String?) -> (reading: String?, key: String?) {
        if let e = lexicon[token] { return (e.reading, e.key) }
        let chars = Array(token)
        for n in stride(from: min(maxStem, chars.count), through: 1, by: -1) {
            let stem = String(chars[0..<n]), rest = String(chars[n...])
            if let e = stems[stem], rest.isEmpty || isKana(rest) {
                // 同一个汉字词干可能有不同读法（好み=この-み / 好き=す-き）：分词器给出的读音对不上这个词干时，信分词器
                if let f = fallback, isHiraganaReading(f), !f.hasPrefix(e.reading) { continue }
                return (e.reading + toHiragana(rest), e.key)
            }
        }
        return (fallback, nil)
    }

    /// 文中出现的词汇卡 key（不走缓存，可在后台线程调用；用于统计词频）
    static func lexiconKeys(in s: String) -> [String] {
        wordTokens(s).compactMap { t in
            guard containsKanji(t.text) else { return nil }
            return lookup(t.text, fallback: t.reading).key
        }
    }

    /// 振假名计算较耗时（分词器），按原文缓存；词库重载时清空
    nonisolated(unsafe) private static var rubyCache: [String: [RubySeg]] = [:]

    static func rubySegments(_ s: String) -> [RubySeg] {
        if let c = rubyCache[s] { return c }
        let r = computeRubySegments(s)
        if rubyCache.count > 20000 { rubyCache.removeAll(keepingCapacity: true) }
        rubyCache[s] = r
        return r
    }

    private static func computeRubySegments(_ s: String) -> [RubySeg] {
        // 先按词汇表做最长匹配（复合词如「運動不足」不被分词器拆开），其余部分交给分词器
        let chars = Array(s)
        var out: [RubySeg] = []
        var buffer = ""
        var i = 0
        while i < chars.count {
            if NumberReading.isNumeral(chars[i]), i == 0 || (!NumberReading.isNumeral(chars[i - 1]) && !NumberReading.blocksBefore(chars[i - 1])) {
                let sub = Substring(String(chars[i...]))
                if let m = NumberReading.match(sub, prev: i > 0 ? chars[i - 1] : nil), m.range.lowerBound == sub.startIndex {
                    if !buffer.isEmpty { out += tokenSegments(buffer); buffer = "" }
                    let text = String(sub[m.range])
                    out += split(text, reading: m.reading, key: nil)
                    i += text.count
                    continue
                }
            }
            var hit: (len: Int, reading: String, key: String?)? = nil
            if containsKanji(String(chars[i])) || (i + 1 < chars.count && containsKanji(String(chars[i + 1]))) {
                for n in stride(from: min(maxLex, chars.count - i), through: 2, by: -1) {
                    let w = String(chars[i..<(i + n)])
                    if let e = lexicon[w] { hit = (n, e.reading, e.key); break }
                }
            }
            if let h = hit {
                if !buffer.isEmpty { out += tokenSegments(buffer); buffer = "" }
                out += split(String(chars[i..<(i + h.len)]), reading: h.reading, key: h.key)
                i += h.len
            } else {
                buffer.append(chars[i]); i += 1
            }
        }
        if !buffer.isEmpty { out += tokenSegments(buffer) }
        return fixSuffixes(fixNani(out))
    }

    /// 接在汉字名词后的单字后缀读音读：参加者→しゃ、午前中→ちゅう、時間外→がい、土曜日→び、災害時→じ
    static let suffixOn: [String: String] = ["者": "しゃ", "中": "ちゅう", "外": "がい", "内": "ない", "力": "りょく", "間": "かん",
                                             "所": "しょ", "日": "び", "時": "じ", "物": "ぶつ", "国": "こく"]
    private static func fixSuffixes(_ segs: [RubySeg]) -> [RubySeg] {
        var out = segs
        for i in out.indices.dropFirst() where out[i].key == nil {
            // 动词/形容词后的「時」是“…的时候”
            if out[i].text == "時", let l = out[i - 1].text.last, ("ぁ"..."ん").contains(String(l)) {
                out[i] = RubySeg(text: "時", ruby: "とき", key: nil); continue
            }
            guard let on = suffixOn[out[i].text] else { continue }
            let prev = out[i - 1].text
            guard !prev.isEmpty, prev.allSatisfy({ containsKanji(String($0)) }), out[i - 1].ruby != nil else { continue }
            var r = on
            if out[i].text == "中", let l = prev.last, "年日".contains(l) { r = "じゅう" }
            if out[i].text == "日", !(prev.hasSuffix("曜") || prev.count >= 2) { continue }
            out[i] = RubySeg(text: out[i].text, ruby: r, key: nil)
        }
        return out
    }

    /// 「何」：后接を・が・も・か・に・より・気… 读なに，其余（何度・何の・何と・何です）读なん
    private static func fixNani(_ segs: [RubySeg]) -> [RubySeg] {
        var out = segs
        for i in out.indices where out[i].text == "何" {
            var next = ""
            for j in (i + 1)..<out.count { next += out[j].text; if next.count >= 2 { break } }
            let nani = ["を", "が", "も", "か", "に", "より", "気", "あ", "や", "し", "げ", "一", "ひと", "ら"].contains { next.hasPrefix($0) }
            out[i] = RubySeg(text: "何", ruby: nani ? "なに" : "なん", key: out[i].key)
        }
        return out
    }

    /// 分词器对“日時：十月十五日（土）”这类告示体会误判成中文、给出拼音。
    /// 所以先按标点切成短片，数字＋量词交给 NumberReading，剩下的再分词；读音不是纯假名的丢弃
    private static let breakers: Set<Character> = Set("：:（）()～〜　 ・/／【】「」『』、。，,！？!?\n→")
    private static func tokenSegments(_ s: String) -> [RubySeg] {
        var out: [RubySeg] = []
        var piece = ""
        func flush() {
            guard !piece.isEmpty else { return }
            // 告示里单独的「（土）」「月～金」是星期几
            if piece.count == 1, let r = weekdays[piece] { out.append(RubySeg(text: piece, ruby: r, key: nil)) } else { out += numberAware(piece) }
            piece = ""
        }
        for ch in s {
            if breakers.contains(ch) { flush(); out.append(RubySeg(text: String(ch), ruby: nil, key: nil)) } else { piece.append(ch) }
        }
        flush()
        return out
    }

    static let weekdays = ["月": "げつ", "火": "か", "水": "すい", "木": "もく", "金": "きん", "土": "ど", "日": "にち", "祝": "しゅく"]

    private static func numberAware(_ s: String) -> [RubySeg] {
        var out: [RubySeg] = []
        var rest = Substring(s)
        while !rest.isEmpty {
            if let m = NumberReading.match(rest) {
                let before = rest[rest.startIndex..<m.range.lowerBound]
                if !before.isEmpty { out += plainTokens(String(before)) }
                out += split(String(rest[m.range]), reading: m.reading, key: nil)
                rest = rest[m.range.upperBound...]
            } else { out += plainTokens(String(rest)); break }
        }
        return out
    }

    private static func isHiraganaReading(_ r: String) -> Bool {
        !r.isEmpty && r.unicodeScalars.allSatisfy { (0x3041...0x309F).contains($0.value) || $0 == "ー" }
    }

    private static func plainTokens(_ s: String) -> [RubySeg] {
        var out: [RubySeg] = []
        for (text, tr0) in wordTokens(s) {
            var tr = tr0
            if let r = tr, !isHiraganaReading(r) {
                // 被当成中文：单独再分一次（前面垫个假名让它按日语处理），还不行就不标
                let again = wordTokens("の" + text).dropFirst().compactMap(\.reading).joined()
                tr = isHiraganaReading(again) ? again : nil
            }
            guard containsKanji(text) else { out.append(RubySeg(text: text, ruby: nil, key: nil)); continue }
            let (r0, key) = lookup(text, fallback: tr)
            guard let r = r0, !r.isEmpty else { out.append(RubySeg(text: text, ruby: nil, key: key)); continue }
            out += split(text, reading: r, key: key)
        }
        return out
    }

    /// 剥离首尾与读音相同的假名，只在汉字部分标注；词中间夹着假名时（食い違う）逐段对齐：食[く]い違[ちが]う
    private static func split(_ text: String, reading r: String, key: String?) -> [RubySeg] {
        if let aligned = align(text, reading: r, key: key) { return aligned }
        return splitEnds(text, reading: r, key: key)
    }

    /// 把词切成“汉字段 / 假名段”，假名段必须在读音里原样出现，汉字段各自分到读音
    static func align(_ text: String, reading r: String, key: String?) -> [RubySeg]? {
        var runs: [(String, Bool)] = []   // (文字, 是否假名)
        for ch in text {
            let k = isKana(String(ch))
            if let last = runs.last, last.1 == k { runs[runs.count - 1].0.append(ch) } else { runs.append((String(ch), k)) }
        }
        // 至少有一段汉字被假名隔开才需要对齐
        guard runs.filter({ !$0.1 }).count >= 2 else { return nil }
        var pattern = "^"
        for (t, kana) in runs {
            pattern += kana ? NSRegularExpression.escapedPattern(for: toHiragana(t)) : "(.+?)"
        }
        pattern += "$"
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: r, range: NSRange(r.startIndex..., in: r)) else { return nil }
        var out: [RubySeg] = []
        var g = 1
        for (t, kana) in runs {
            if kana { out.append(RubySeg(text: t, ruby: nil, key: nil)); continue }
            guard let range = Range(m.range(at: g), in: r) else { return nil }
            out.append(RubySeg(text: t, ruby: String(r[range]), key: key)); g += 1
        }
        return out
    }

    private static func splitEnds(_ text: String, reading r: String, key: String?) -> [RubySeg] {
        var w = Array(text), rr = Array(r)
        var head = "", tail = ""
        while let a = w.first, let b = rr.first, isKana(String(a)), toHiragana(String(a)) == String(b), w.count > 1 { head.append(a); w.removeFirst(); rr.removeFirst() }
        while let a = w.last, let b = rr.last, isKana(String(a)), toHiragana(String(a)) == String(b), w.count > 1 { tail.insert(a, at: tail.startIndex); w.removeLast(); rr.removeLast() }
        var out: [RubySeg] = []
        if !head.isEmpty { out.append(RubySeg(text: head, ruby: nil, key: nil)) }
        out.append(RubySeg(text: String(w), ruby: rr.isEmpty ? nil : String(rr), key: key))
        if !tail.isEmpty { out.append(RubySeg(text: tail, ruby: nil, key: nil)) }
        return out
    }

    /// 读音（平假名）。标点等非日文字符被略去。
    static func reading(of s: String) -> String {
        var out = ""
        for seg in rubySegments(s) {
            if let r = seg.ruby { out += r; continue }
            if containsKanji(seg.text) { out += seg.text; continue }   // 无读音信息时保留原文
            for ch in seg.text {
                let c = String(ch)
                if isKana(c) { out += toHiragana(c) }
                else if ch.isLetter || ch.isNumber { out += c }
            }
        }
        return out
    }

    /// 将句子切成 n 块用于排序题（以分词为基础合并）
    static func chunks(_ sentence: String, target: Int = 5, keep: String? = nil) -> [String] {
        fixPunctuation(rawChunks(sentence, target: target, keep: keep))
    }

    /// 词块不能以「、」开头（否则会暴露顺序）：把它挪到前一块的末尾；纯标点块并入前一块
    private static func fixPunctuation(_ ch: [String]) -> [String] {
        var out: [String] = []
        for var c in ch {
            while let f = c.first, "、，,".contains(f), !out.isEmpty {
                out[out.count - 1].append(f); c.removeFirst()
            }
            if c.isEmpty { continue }
            if c.allSatisfy({ "、。，！？".contains($0) }), !out.isEmpty { out[out.count - 1] += c } else { out.append(c) }
        }
        return out
    }

    private static func rawChunks(_ sentence: String, target: Int = 5, keep: String? = nil) -> [String] {
        var body = sentence
        var tail = ""
        if let last = body.last, "。！？".contains(last) { tail = String(last); body.removeLast() }
        var toks = tokenize(body)
        // 合并助词/助动词到前一个词，避免碎片
        var merged: [String] = []
        for t in toks {
            if let l = merged.last, (isKana(t) && t.count <= 2 && !l.isEmpty) || t == "、" {
                merged[merged.count - 1] = l + t
            } else { merged.append(t) }
        }
        toks = merged
        // 若有需保留完整的语法片段，先整体合并
        if let k = keep, let r = body.range(of: k) {
            let before = String(body[..<r.lowerBound]), after = String(body[r.upperBound...])
            let b = before.isEmpty ? [] : rawChunks(before, target: max(2, target / 2))
            let a = after.isEmpty ? [] : rawChunks(after, target: max(1, target / 2))
            var res = b + [k] + a
            if !tail.isEmpty, !res.isEmpty { res[res.count - 1] += tail }
            return res.filter { !$0.isEmpty }
        }
        while toks.count > target {
            // 合并最短的相邻两块
            var best = 0, bestLen = Int.max
            for i in 0..<(toks.count - 1) {
                let l = toks[i].count + toks[i + 1].count
                if l < bestLen { bestLen = l; best = i }
            }
            toks[best] = toks[best] + toks[best + 1]
            toks.remove(at: best + 1)
        }
        if !tail.isEmpty, !toks.isEmpty { toks[toks.count - 1] += tail }
        return toks
    }

    /// 字符级相似度（0–1），用于离线评估翻译
    static func similarity(_ a: String, _ b: String) -> Double {
        let x = Array(normalize(a)), y = Array(normalize(b))
        if x.isEmpty || y.isEmpty { return 0 }
        var prev = Array(0...y.count)
        for i in 1...x.count {
            var cur = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count {
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
            }
            prev = cur
        }
        return 1 - Double(prev[y.count]) / Double(max(x.count, y.count))
    }

    /// 汉字字数（阅读速度统计）
    static func charCount(_ s: String) -> Int {
        s.filter { !$0.isWhitespace && !"、。「」".contains($0) }.count
    }
}
