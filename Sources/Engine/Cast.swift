import SwiftUI

// MARK: - 言の葉町的陪学伙伴（原创角色）：每个人负责一类关卡，有自己的性格、台词和羁绊故事

struct Line: Hashable {
    let ja: String
    let zh: String
    init(_ ja: String, _ zh: String) { self.ja = ja; self.zh = zh }
}

enum HairStyle { case cat, spiky, long, combover, bun, twintails, ponytail }
enum Glasses { case none, round, square }

struct Look {
    var skin: Color
    var hair: Color
    var style: HairStyle
    var outfit: Color
    var glasses: Glasses = .none
    var accent: Color = .red      // 头带 / 发夹 / 项圈
}

struct Townie: Identifiable {
    let id: String
    let name: String        // 日文名
    let zhName: String      // 中文称呼
    let role: String        // 身份
    let bio: String         // 性格介绍
    let teaches: String     // 负责的关卡
    let look: Look
    let intro: [Line]       // 出题时
    let correct: [Line]
    let wrong: [Line]
    let combo: [Line]
    let perfect: [Line]     // 三星通关
    let okay: [Line]        // 一两星通关
    let greet: [Line]       // 首页打招呼
    let taunt: [Line]       // 联赛里在你前面时
    let stories: [Line]     // 羁绊 Lv2〜6 解锁
}

enum Cast {
    static let kotone = Townie(
        id: "kotone", name: "コトネ", zhName: "琴音", role: "神社家的高二女生 · 小镇向导",
        bio: "从大阪搬来的高二女生，家里是镇上的神社。关西腔，嘴上爱吐槽，其实比谁都关心你。负责每天的晨间复习和故事。",
        teaches: "朝の復習 · 今日の物語",
        look: Look(skin: Color(red: 0.99, green: 0.87, blue: 0.78), hair: Color(red: 0.62, green: 0.34, blue: 0.20), style: .ponytail, outfit: Color(red: 0.30, green: 0.42, blue: 0.80), accent: Color(red: 0.90, green: 0.22, blue: 0.30)),
        intro: [Line("ほな、いくで！", "那就开始咯！"), Line("サクッといこか", "麻利点搞定吧"), Line("集中しいや〜", "专心点哦～"), Line("これ、覚えとる？", "这个还记得吗？")],
        correct: [Line("せやせや！", "对对对！"), Line("やるやん！", "可以啊你！"), Line("ええ感じや！", "感觉不错！"), Line("天才ちゃう？", "你是天才吧？")],
        wrong: [Line("あちゃ〜", "哎呀～"), Line("ドンマイドンマイ", "没事没事"), Line("惜しいなぁ", "好可惜啊"), Line("ほら、ここ覚えとき", "喏，这里记住")],
        combo: [Line("止まらへんな！", "停不下来了啊！"), Line("ノリノリやん！", "状态火热啊！"), Line("今日キレッキレやで！", "今天超犀利！")],
        perfect: [Line("満点やん！ウチも鼻が高いわ", "满分！我都跟着骄傲了"), Line("完璧や！うちの神社の御利益やな", "完美！是我家神社保佑吧")],
        okay: [Line("まぁまぁやな。次は星3つ狙お", "还行吧，下次冲三星"), Line("ようやった。でも間違えたとこは妖怪になって戻ってくるで", "干得好。不过错的地方会变成妖怪回来哦")],
        greet: [Line("今日もウチと一緒に頑張ろな", "今天也和我一起加油吧"), Line("サボったらツッコミ入れるで", "敢偷懒我可要吐槽你了"), Line("毎日ちょっとずつが一番強いんや", "每天一点点才是最强的")],
        taunt: [Line("ウチを抜かすなんて百年早いで", "想超过我还早一百年呢")],
        stories: [
            Line("ウチ、中学まで大阪におってん。せやから関西弁が抜けへんのよ", "我初中前都在大阪，所以关西腔改不掉"),
            Line("転校してきた時、方言で笑われてな…しばらく誰とも喋られへんかった", "刚转学来时，因为方言被笑话…有段时间谁都不敢搭话"),
            Line("せやから、言葉で困ってる人見ると放っとかれへんねん。あんたが来てくれて、ほんまに嬉しいんや", "所以看到因为语言犯难的人就没法不管。你来了，我真的很开心"),
            Line("言葉ってな、人と人をつなぐ糸なんやで。あんたはもう何本も持っとる", "语言啊，是连接人和人的线。你已经握着好多根了"),
            Line("N2受かったら、一緒にたこ焼きパーティーしよな。約束やで", "等你过了 N2，一起开章鱼烧派对吧。说好了哦"),
        ])

    static let haru = Townie(
        id: "haru", name: "ハル", zhName: "阳翔", role: "隔壁的高中生 · 足球部",
        bio: "热血笨蛋，口头禅「よっしゃ！」。把记单词当成足球训练，永远比你还兴奋。负责新单词。",
        teaches: "今日の言葉",
        look: Look(skin: Color(red: 0.98, green: 0.84, blue: 0.70), hair: Color(red: 0.95, green: 0.5, blue: 0.15), style: .spiky, outfit: Color(red: 0.15, green: 0.45, blue: 0.85), accent: .red),
        intro: [Line("よっしゃ、単語ダッシュだ！", "好，单词冲刺！"), Line("ウォーミングアップいくぞ！", "热身开始！"), Line("全力でいこうぜ！", "全力上吧！"), Line("パス回すぞ、受け取れ！", "传球了，接住！")],
        correct: [Line("ナイス！", "漂亮！"), Line("よっしゃー！", "好耶！"), Line("その調子だ！", "就是这个状态！"), Line("ゴール決まった！", "进球了！")],
        wrong: [Line("どんまい！次取り返そうぜ", "没事！下一个扳回来"), Line("くっ…でも諦めるな！", "可恶…但别放弃！"), Line("ファウルだ！もう一回！", "犯规！再来！")],
        combo: [Line("連続ゴール！ハットトリックだ！", "连续进球！帽子戏法！"), Line("燃えてきたぁ！", "燃起来了！"), Line("お前、エースだな！", "你是王牌啊！")],
        perfect: [Line("完封勝利！最高のチームメイトだぜ！", "完封胜利！你是最棒的队友！")],
        okay: [Line("いい試合だった！次はもっと上を目指そう", "比赛不错！下次目标更高"), Line("練習あるのみ！明日も朝練な！", "只有练习！明天也来晨练！")],
        greet: [Line("朝練行く？単語の！", "去晨练吗？单词的！"), Line("今日も勝ちに行こうぜ！", "今天也去赢吧！"), Line("昨日の単語、覚えてるか？", "昨天的单词还记得吗？")],
        taunt: [Line("抜かせるもんなら抜いてみな！", "有本事就超过我！"), Line("俺、今週は本気だからな！", "我这周可是认真的！")],
        stories: [
            Line("俺、サッカー部なんだけど国語は赤点ギリギリでさ…", "我是足球部的，但国语差点不及格…"),
            Line("お前が頑張ってるの見て、俺も漢字ドリル始めたんだ！", "看你这么努力，我也开始做汉字练习了！"),
            Line("実は留学生の友達がいて、そいつともっと話したくて英語も勉強中", "其实我有个留学生朋友，为了和他多聊聊在学英语"),
            Line("言葉を覚えるのって筋トレと一緒だな！毎日やるのが一番大事！", "记单词和健身一样！每天坚持最重要！"),
            Line("試験の日、応援に行くからな！絶対だぞ！", "考试那天我去给你加油！说定了！"),
        ])

    static let shizuku = Townie(
        id: "shizuku", name: "雫", zhName: "雫", role: "图书馆打工的文学系大学生",
        bio: "面无表情、说话带刺的书虫。很少夸人，夸了反而让人心跳加速。负责语法和阅读。",
        teaches: "文法道場 · 読解クエスト",
        look: Look(skin: Color(red: 0.99, green: 0.89, blue: 0.80), hair: Color(red: 0.30, green: 0.32, blue: 0.55), style: .long, outfit: Color(red: 0.40, green: 0.50, blue: 0.85), glasses: .round, accent: .white),
        intro: [Line("…始めるわよ。", "…开始吧。"), Line("文法は嘘をつかないわ", "语法不会说谎"), Line("静かに。集中して", "安静。集中"), Line("ちゃんと読んでから答えなさい", "好好读完再回答")],
        correct: [Line("…正解。悪くないわね", "…正确。还不错嘛"), Line("ふーん、わかってるじゃない", "哼，你懂嘛"), Line("当然ね", "理所当然")],
        wrong: [Line("…違うわ。もう一度読み直して", "…不对。再读一遍"), Line("文脈を見なさい", "看上下文"), Line("はぁ…想定内よ", "唉…在预料之中")],
        combo: [Line("…ちょっと、やるじゃない", "…喂，挺厉害嘛"), Line("その集中力、褒めてあげる", "这份专注力，表扬你一下")],
        perfect: [Line("満点…べ、別に驚いてないわよ", "满分…我、我才没惊讶")],
        okay: [Line("及第点ね。次はもっと丁寧に", "及格吧。下次更仔细点")],
        greet: [Line("本は逃げないけど、試験は待ってくれないわよ", "书不会跑，可考试不会等你"), Line("今日の一冊、もう読んだ？", "今天的书读了吗？"), Line("…別に、待ってたわけじゃないから", "…我、我才没在等你")],
        taunt: [Line("…私に勝てると思ってるの？", "…你以为能赢我吗？")],
        stories: [
            Line("私が無表情なのは…人と話すのが苦手だからよ", "我面无表情…是因为不擅长和人说话"),
            Line("本の中の言葉は、いつも私の味方だったの", "书里的文字一直站在我这边"),
            Line("あなたと話すのは…まぁ、嫌いじゃないわ", "和你说话…嗯，不讨厌"),
            Line("将来は翻訳家になりたいの。言葉の橋をかける仕事", "我将来想当翻译家，架起语言之桥的工作"),
            Line("合格したら、私のおすすめの小説、貸してあげる。…特別よ", "合格了，借你我推荐的小说。…是特别待遇哦"),
        ])

    static let gonda = Townie(
        id: "gonda", name: "権田部長", zhName: "权田部长", role: "你公司的部长",
        bio: "爱讲冷笑话（おやじギャグ）的中年上司，讲完自己笑得最大声。年轻时外派过上海。负责翻译和敬语。",
        teaches: "翻訳工房",
        look: Look(skin: Color(red: 0.96, green: 0.80, blue: 0.66), hair: Color(red: 0.42, green: 0.36, blue: 0.32), style: .combover, outfit: Color(red: 0.45, green: 0.50, blue: 0.62), glasses: .square, accent: Color(red: 0.8, green: 0.15, blue: 0.2)),
        intro: [Line("では会議を始めよう！…翻訳の会議をな！", "那么开会吧！…翻译的会！"), Line("敬語は社会人の名刺だぞ", "敬语就是社会人的名片"), Line("ビシッといこう、ビシッと！", "干脆利落地来！")],
        correct: [Line("素晴らしい！ボーナス査定アップだ！", "太棒了！奖金考核加分！"), Line("うむ、見事！", "嗯，漂亮！"), Line("正解！せいかい…世界が広がるな！ガハハ", "正解！世界都变宽了！哈哈哈")],
        wrong: [Line("おっと、取引先なら大事故だぞ", "哎呀，要是对客户就出大事了"), Line("ミスは誰にでもある。ワシなんか毎日だ！", "谁都会犯错。我每天都犯！"), Line("ドンマイ…ドンと構えて、マイペースでな！", "别在意…稳住，按自己节奏！")],
        combo: [Line("連続正解！昇進待ったなしだ！", "连续正确！升职指日可待！"), Line("ワシの若い頃にそっくりだ！", "简直像我年轻的时候！")],
        perfect: [Line("満点！今夜は焼き鳥で祝杯だ！", "满分！今晚吃烤串庆祝！")],
        okay: [Line("まずまずの成果だ。次の四半期に期待しとるぞ", "成果尚可。期待你下个季度")],
        greet: [Line("おはよう！今日の調子は…ちょうしいいかね？", "早！今天状态还好吧？（自己笑了）"), Line("報連相を忘れずにな！ほうれん草じゃないぞ！", "别忘了报联商！不是菠菜哦！"), Line("布団が吹っ飛んだ！…さ、勉強だ", "被子飞走了！…好，学习吧")],
        taunt: [Line("部下に負けるわけにはいかんのだ！", "我可不能输给下属！")],
        stories: [
            Line("実はワシも若い頃、上海に駐在しとったんだ", "其实我年轻时派驻过上海"),
            Line("中国語は全然ダメでな、身振り手振りで乗り切った", "中文完全不行，全靠比划过来的"),
            Line("だから君の努力がよくわかる。本当に偉いぞ", "所以我很懂你的努力。真的了不起"),
            Line("親父ギャグはな…みんなの緊張をほぐす、ワシなりの気遣いなんだ", "冷笑话啊…是我缓解大家紧张的一点心意"),
            Line("N2取ったら、うちの部署で正式に通訳を頼みたい", "等你拿了 N2，想正式请你给我们部门当翻译"),
        ])

    static let chiyo = Townie(
        id: "chiyo", name: "千代さん", zhName: "千代奶奶", role: "温泉旅馆的老板娘",
        bio: "温柔的老奶奶，总想塞零食给你。错了也只会说「大丈夫」。负责汉字和 N2 题型练习。",
        teaches: "漢字 · 語彙力チェック",
        look: Look(skin: Color(red: 0.97, green: 0.85, blue: 0.75), hair: Color(red: 0.82, green: 0.82, blue: 0.85), style: .bun, outfit: Color(red: 0.55, green: 0.3, blue: 0.5), accent: Color(red: 0.9, green: 0.5, blue: 0.6)),
        intro: [Line("ゆっくりでいいのよ", "慢慢来就好"), Line("お茶でも飲みながら、ね", "边喝茶边来吧"), Line("さあ、一緒にやりましょうね", "来，一起做吧")],
        correct: [Line("まあ、お上手！", "哎呀，真棒！"), Line("よくできました", "做得很好"), Line("偉いわねぇ", "真了不起呀")],
        wrong: [Line("大丈夫、大丈夫", "没事，没事"), Line("間違えて覚えるのよ", "就是在错误中记住的"), Line("焦らなくていいのよ", "不用着急")],
        combo: [Line("あらあら、止まらないわね", "哎呀呀，停不下来了"), Line("おばあちゃん、嬉しくて涙が出そう", "奶奶高兴得要哭了")],
        perfect: [Line("花丸よ！お饅頭をあげましょうね", "满分小红花！给你个馒头吃")],
        okay: [Line("よく頑張ったわね。少し休んでいきなさい", "辛苦了。休息一下吧")],
        greet: [Line("毎日来てくれて、ありがとうね", "谢谢你每天都来"), Line("寒くなってきたから、温かくしてね", "天冷了，注意保暖"), Line("お饅頭、取っておいたわよ", "给你留了馒头哦")],
        taunt: [Line("あらあら、おばあちゃんも負けないわよ", "哎呀呀，奶奶也不会输哦")],
        stories: [
            Line("この旅館はね、もう百年続いているのよ", "这家旅馆已经开了一百年了"),
            Line("昔、外国から来たお客さんに日本語を教えたことがあるの", "以前我教过外国来的客人日语"),
            Line("その人もね、あなたみたいに毎日コツコツ頑張っていたわ", "那个人也像你一样，每天一点点努力"),
            Line("言葉はね、心を込めれば必ず伝わるのよ", "语言啊，只要用心一定能传达"),
            Line("合格したら、一番いいお部屋でお祝いしましょうね", "合格了，就在最好的房间庆祝吧"),
        ])

    static let minami = Townie(
        id: "minami", name: "ミナミ", zhName: "美波", role: "商店街的打工店员 · 偶像志愿",
        bio: "自恋又夸张的偶像预备役，句尾总带☆。其实试镜落选了十次还在坚持。负责听力。",
        teaches: "聴解ラジオ",
        look: Look(skin: Color(red: 1.0, green: 0.88, blue: 0.82), hair: Color(red: 0.98, green: 0.55, blue: 0.75), style: .twintails, outfit: Color(red: 0.98, green: 0.85, blue: 0.3), accent: Color(red: 1.0, green: 0.85, blue: 0.2)),
        intro: [Line("ミナミのリスニングライブ、始まるよ☆", "美波的听力演唱会开始啦☆"), Line("耳をすませて♪", "竖起耳朵♪"), Line("ミナミの声、ちゃんと聞いてね！", "要好好听美波的声音哦！")],
        correct: [Line("きゃー！完璧☆", "呀！完美☆"), Line("さすがミナミのファン！", "不愧是美波的粉丝！"), Line("センターはあなたよ！", "C 位就是你！")],
        wrong: [Line("えーん、ちゃんと聞いてた？", "呜呜，有好好听吗？"), Line("リハーサルだと思って！もう一回！", "就当彩排！再来一次！"), Line("ドンマイ☆失敗も可愛いよ", "没关系☆失败也很可爱")],
        combo: [Line("アンコール！アンコール！", "安可！安可！"), Line("会場が揺れてる〜！", "会场在震动～！")],
        perfect: [Line("ミナミと同じくらい輝いてる☆", "和美波一样闪闪发光☆")],
        okay: [Line("いいステージだった！次はもっとキラキラしよ", "很棒的舞台！下次更闪亮吧")],
        greet: [Line("今日もミナミに会いに来てくれたの？", "今天也来见美波了吗？"), Line("推し活と勉強、両立しよ☆", "追星和学习，两不误☆")],
        taunt: [Line("ランキング1位はミナミの指定席☆", "第一名是美波的专座☆")],
        stories: [
            Line("実はね、オーディション10回落ちてるの…", "其实我试镜落选了 10 次…"),
            Line("でも毎日発声練習してるんだ。あなたの単語練習と同じ！", "但我每天练发声，和你练单词一样！"),
            Line("いつか海外でもライブしたい。だから中国語も勉強中なの", "总有一天想去海外开演唱会，所以在学中文"),
            Line("あなたが頑張ってるの、ちゃんと見てるからね", "你的努力，我都有好好看着哦"),
            Line("合格したら、あなただけのためにライブするね☆", "合格了，就为你一个人开演唱会☆"),
        ])

    static let all: [Townie] = [kotone, haru, shizuku, gonda, chiyo, minami]
    static func by(_ id: String) -> Townie? { all.first { $0.id == id } }
    static func byName(_ name: String) -> Townie? { all.first { $0.name == name } }

    static func host(for kind: LessonKind) -> Townie {
        switch kind {
        case .review, .story, .tower: return kotone
        case .words: return haru
        case .kanji, .jlpt: return chiyo
        case .grammar, .reading: return shizuku
        case .listening: return minami
        case .translate: return gonda
        }
    }
    static func host(for skill: Skill) -> Townie {
        switch skill {
        case .vocab: return haru
        case .kanji: return chiyo
        case .grammar, .reading: return shizuku
        case .listening: return minami
        case .translation: return gonda
        }
    }

    // MARK: 羁绊（和谁一起学得越多，羁绊越深，解锁身世故事）

    static let affinityLevels = [0, 60, 200, 450, 800, 1300]   // Lv1〜Lv6
    static func affinityLevel(_ xp: Int) -> Int { affinityLevels.filter { xp >= $0 }.count }
    static func affinityProgress(_ xp: Int) -> (cur: Int, need: Int)? {
        let l = affinityLevel(xp)
        guard l < affinityLevels.count else { return nil }
        return (xp - affinityLevels[l - 1], affinityLevels[l] - affinityLevels[l - 1])
    }
}

private struct HostKey: EnvironmentKey { static let defaultValue: Townie? = nil }
extension EnvironmentValues {
    /// 当前学习会话的主持角色
    var host: Townie? {
        get { self[HostKey.self] }
        set { self[HostKey.self] = newValue }
    }
}

extension UserStore {
    /// 增加羁绊值，返回升到的新等级（没升级返回 nil）
    @discardableResult
    func addAffinity(_ id: String, _ n: Int) -> Int? {
        guard n > 0 else { return nil }
        let before = Cast.affinityLevel(state.affinity[id] ?? 0)
        state.affinity[id, default: 0] += n
        save()
        let after = Cast.affinityLevel(state.affinity[id] ?? 0)
        return after > before ? after : nil
    }
}
