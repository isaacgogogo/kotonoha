import Foundation

/// 汉字数字 + 量词的读音（分词器常读错：四月→よんがつ、一日三回→ついたち、三十分→さんじゅうぶん）
enum NumberReading {
    static let digits: [Character: Int] = ["〇": 0, "零": 0, "一": 1, "二": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9]
    static let units: [Character: Int] = ["十": 10, "百": 100, "千": 1000, "万": 10000]
    /// 量词，长的放前面（最长匹配）
    static let counters = ["週間", "日間", "時間", "か月", "ヶ月", "カ月", "か所", "年間", "分間", "番目", "月", "日", "時", "分", "人", "回", "歳", "才", "年", "階", "個", "本", "枚", "冊", "匹", "杯", "円", "週", "名", "台", "度", "倍", "点", "つ", "割", "秒", "号", "番", "軒", "部", "着", "足", "泊", "錠", "皿", "品", "組", "件", "社", "キロ", "メートル", "センチ", "パーセント"]

    struct Match { let range: Range<Substring.Index>; let reading: String }

    /// 在 s 里找第一个“数字(+量词)”；整段都是纯量词前缀的情况交给分词器
    static func match(_ s: Substring, prev: Character? = nil) -> Match? {
        var i = s.startIndex
        while i < s.endIndex {
            if isNumeral(s[i]), !(i > s.startIndex && blocksBefore(s[s.index(before: i)])) {
                var j = i
                while j < s.endIndex, isNumeral(s[j]) { j = s.index(after: j) }
                let numStr = String(s[i..<j])
                guard let n = value(numStr) else { i = j; continue }
                let after = s[j...]
                // 「十分」后接な・に・だ 等是“充分”
                if numStr == "十", after.hasPrefix("分"), sufficientFollows(after.dropFirst()) { i = j; continue }
                // 「一」单独出现多半是词的一部分（一番・一緒・一人で…交给分词器/词库）
                if exceptions.contains(where: { s[i...].hasPrefix($0) }) { i = j; continue }
                var counter: String? = nil
                for c in counters where after.hasPrefix(c) { counter = c; break }
                // 没有量词时：只读多位数，且后面不能紧跟汉字（百貨店・八百屋・千代・三十代 交给词库/分词器）
                if counter == nil {
                    if numStr.count < 2 || (after.first.map { JapaneseText.containsKanji(String($0)) } ?? false) { i = j; continue }
                }
                let end = counter.map { after.index(after.startIndex, offsetBy: $0.count) } ?? j
                // 「一日」后面不接数量时是“一天”；前面是「月」时是日期
                let pc: Character? = i > s.startIndex ? s[s.index(before: i)] : prev
                let prevIsMonth = pc == "月"
                if counter == "分", pc == "度" {
                    return Match(range: i..<end, reading: plain(n) + "ぶ")
                }
                guard let r = read(n, counter: counter, date: prevIsMonth) else { i = j; continue }
                return Match(range: i..<end, reading: r)
            }
            i = s.index(after: i)
        }
        return nil
    }

    /// 以数字开头、但不是“数字＋量词”的词
    static let exceptions = ["万一", "一通り", "一人前", "一人っ子", "一層", "一斉", "一石", "一途", "一体", "一旦", "八百屋", "千代", "一日中"]

    static func isNumeral(_ c: Character) -> Bool { digits[c] != nil || units[c] != nil }
    /// 前面是这些字时，数字是词的一部分（唯一、統一、不十分、万一…）
    static func blocksBefore(_ c: Character) -> Bool { "唯統不万第同単均画逐".contains(c) }
    static func sufficientFollows(_ s: Substring) -> Bool {
        ["な", "に", "だ", "や", "すぎ", "とは", "。", "である"].contains { s.hasPrefix($0) }
    }

    static func value(_ s: String) -> Int? {
        var total = 0, section = 0, cur = 0, any = false
        for ch in s {
            if let d = digits[ch] { cur = cur * 10 + d; any = true }
            else if let u = units[ch] {
                if u == 10000 { section = (section + (cur == 0 ? 1 : cur)); total += section * 10000; section = 0; cur = 0 }
                else { section += (cur == 0 ? 1 : cur) * u; cur = 0 }
                any = true
            }
        }
        return any ? total + section + cur : nil
    }

    // MARK: 基本读法

    static let ones = ["", "いち", "に", "さん", "よん", "ご", "ろく", "なな", "はち", "きゅう"]
    static func plain(_ n: Int) -> String {
        if n == 0 { return "れい" }
        var out = ""
        var n = n
        if n >= 10000 { out += plain(n / 10000) + "まん"; n %= 10000 }
        if n >= 1000 {
            let d = n / 1000
            out += [1: "せん", 3: "さんぜん", 8: "はっせん"][d] ?? (ones[d] + "せん"); n %= 1000
        }
        if n >= 100 {
            let d = n / 100
            out += [1: "ひゃく", 3: "さんびゃく", 6: "ろっぴゃく", 8: "はっぴゃく"][d] ?? (ones[d] + "ひゃく"); n %= 100
        }
        if n >= 10 { let d = n / 10; out += (d == 1 ? "" : ones[d]) + "じゅう"; n %= 10 }
        out += ones[n]
        return out
    }

    /// 末位促音化：いち→いっ、はち→はっ、じゅう→じゅっ、ろく→ろっ
    static func geminate(_ n: Int, _ head: String, small: Set<Int>) -> String {
        let base = plain(n)
        let last = n % 10 == 0 ? (n % 100 == 0 ? -1 : 10) : n % 10
        guard small.contains(last) || (last == 10 && small.contains(10)) else { return base + head }
        for (a, b) in [("いち", "いっ"), ("はち", "はっ"), ("じゅう", "じゅっ"), ("ろく", "ろっ")] where base.hasSuffix(a) {
            return String(base.dropLast(a.count)) + b + head
        }
        return base + head
    }

    static let days = [1: "ついたち", 2: "ふつか", 3: "みっか", 4: "よっか", 5: "いつか", 6: "むいか", 7: "なのか", 8: "ようか",
                       9: "ここのか", 10: "とおか", 14: "じゅうよっか", 20: "はつか", 24: "にじゅうよっか"]
    static let tsu = [1: "ひとつ", 2: "ふたつ", 3: "みっつ", 4: "よっつ", 5: "いつつ", 6: "むっつ", 7: "ななつ", 8: "やっつ", 9: "ここのつ", 10: "とお"]
    static let months = [4: "しがつ", 7: "しちがつ", 9: "くがつ"]

    static func read(_ n: Int, counter: String?, date: Bool) -> String? {
        let last = n % 10, p = plain(n)
        func swapLast(_ table: [Int: String], _ suffix: String) -> String {
            // 只改末位：二十四時 → にじゅうよじ
            if let t = table[last], n % 10 != 0 { return (n == last ? "" : plain(n - last)) + t } else { return p + suffix }
        }
        guard let c = counter else { return p }
        switch c {
        case "月": return n <= 12 ? (months[n] ?? p + "がつ") : nil
        case "日":
            if n == 1 { return date ? "ついたち" : "いちにち" }
            if let d = days[n] { return d }
            if last == 4, n > 10 { return plain(n - 4) + "よっか" }
            return p + "にち"
        case "日間": return (n == 1 ? "いちにち" : (days[n] ?? p + "にち")) + "かん"
        case "時": return swapLast([4: "よじ", 7: "しちじ", 9: "くじ"], "じ")
        case "時間": return swapLast([4: "よじかん", 7: "ななじかん", 9: "くじかん"], "じかん")
        case "分", "分間":
            let s = c == "分間" ? "かん" : ""
            if n % 10 == 0 { return geminate(n, "ぷん", small: [10]) + s }
            let m: [Int: String] = [1: "いっぷん", 2: "にふん", 3: "さんぷん", 4: "よんぷん", 5: "ごふん", 6: "ろっぷん", 7: "ななふん", 8: "はっぷん", 9: "きゅうふん"]
            return (n == last ? "" : plain(n - last)) + m[last]! + s
        case "人", "名":
            if c == "人" { if n == 1 { return "ひとり" }; if n == 2 { return "ふたり" } }
            return swapLast([4: "よ" + (c == "人" ? "にん" : "めい")], c == "人" ? "にん" : "めい")
        case "回", "階", "か月", "ヶ月", "カ月", "か所", "個", "軒", "件", "社", "冊", "通", "皿", "品", "着", "足":
            let head: String = ["回": "かい", "階": "かい", "か月": "かげつ", "ヶ月": "かげつ", "カ月": "かげつ", "か所": "かしょ", "個": "こ",
                                "軒": "けん", "件": "けん", "社": "しゃ", "冊": "さつ", "通": "つう", "皿": "さら", "品": "ぴん", "着": "ちゃく", "足": "そく"][c]!
            if c == "階" && last == 3 && n % 10 != 0 { return plain(n) + "がい" }
            if c == "軒" && last == 3 && n % 10 != 0 { return plain(n) + "げん" }
            if c == "足" && last == 3 && n % 10 != 0 { return plain(n) + "ぞく" }
            if c == "品" { return n == 1 ? "いっぴん" : (last == 3 && n % 10 != 0 ? plain(n) + "ぴん" : geminate(n, "ひん", small: [6, 8, 10]).replacingOccurrences(of: "っひん", with: "っぴん")) }
            if c == "皿" { return n == 1 ? "ひとさら" : n == 2 ? "ふたさら" : p + "さら" }
            return geminate(n, head, small: c == "回" || c == "階" || c == "か月" || c == "ヶ月" || c == "カ月" || c == "か所" || c == "個" || c == "件" || c == "軒" ? [1, 6, 8, 10] : [1, 8, 10])
        case "歳", "才": return n == 20 ? "はたち" : geminate(n, "さい", small: [1, 8, 10])
        case "年": return swapLast([4: "よねん", 9: "きゅうねん"], "ねん")
        case "年間": return swapLast([4: "よねんかん"], "ねんかん")
        case "週", "週間": return geminate(n, "しゅう", small: [1, 8, 10]) + (c == "週間" ? "かん" : "")
        case "本", "匹", "杯":
            let (h, b, pp): (String, String, String) = c == "本" ? ("ほん", "ぼん", "ぽん") : c == "匹" ? ("ひき", "びき", "ぴき") : ("はい", "ばい", "ぱい")
            if n % 10 == 3 { return plain(n) + b }
            if n == 100 || n % 100 == 0 { return plain(n) + pp }
            if [1, 6, 8].contains(last) || n % 10 == 0 { return geminate(n, pp, small: [1, 6, 8, 10]) }
            return plain(n) + h
        case "枚": return p + "まい"
        case "台": return p + "だい"
        case "度": return p + "ど"
        case "倍": return p + "ばい"
        case "点": return geminate(n, "てん", small: [1, 6, 8, 10])
        case "つ": return tsu[n]
        case "割": return swapLast([4: "よんわり"], "わり")
        case "秒": return p + "びょう"
        case "号": return swapLast([4: "よんごう"], "ごう")
        case "番", "番目": return p + (c == "番" ? "ばん" : "ばんめ")
        case "泊": return n == 1 ? "いっぱく" : n == 3 ? "さんぱく" : n == 4 ? "よんぱく" : geminate(n, "はく", small: [6, 8, 10]).replacingOccurrences(of: "っはく", with: "っぱく")
        case "錠": return p + "じょう"
        case "部": return p + "ぶ"
        case "組": return n == 1 ? "ひとくみ" : n == 2 ? "ふたくみ" : p + "くみ"
        case "円": return swapLast([4: "よえん"], "えん")
        case "キロ", "メートル", "センチ", "パーセント":
            if c == "パーセント" { return geminate(n, "ぱーせんと", small: [1, 6, 8, 10]) }
            return p + JapaneseText.toHiragana(c)
        default: return p
        }
    }
}
