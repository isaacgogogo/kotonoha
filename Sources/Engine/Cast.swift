import SwiftUI

// MARK: - 言の葉町的九位 NPC：每人负责一个生活场景

struct Line: Hashable {
    let ja: String
    let zh: String
    init(_ ja: String, _ zh: String) { self.ja = ja; self.zh = zh }
}

enum HairStyle { case cat, spiky, buzz, long, combover, slickback, bob, bun, twintails, ponytail }
enum Glasses { case none, round, square, halfRim }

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

    var isMale: Bool { ["shiraishi", "gonda", "haru", "gen"].contains(id) }
    var voiceSpeaker: String { isMale ? "M" : "F" }

    /// 对话气泡、名牌与反馈区里的场景主题文字/底色（与各场景 Theme.sceneColor 保持一致，兼顾浅色文字与深色名牌白字对比度）
    var nameColor: Color {
        switch id {
        case "kotone":    // 场景 1 家庭：玫红
            return Color.dyn(Color.hex(0xD62E6E), Color.hex(0xEB5288))
        case "chiyo":     // 场景 2 邻居：青柠绿
            return Color.dyn(Color.hex(0x4D941B), Color.hex(0x6EB838))
        case "shiraishi": // 场景 3 学校：薄荷绿
            return Color.dyn(Color.hex(0x128C52), Color.hex(0x20B873))
        case "haru":      // 场景 4 便利店：青绿
            return Color.dyn(Color.hex(0x008A7E), Color.hex(0x14B8A8))
        case "gen":       // 场景 5 餐厅：暖金黄
            return Color.dyn(Color.hex(0xB87B00), Color.hex(0xD69610))
        case "sakurai":   // 场景 6 役所：橘红
            return Color.dyn(Color.hex(0xD94E20), Color.hex(0xEB6B3E))
        case "gonda":     // 场景 7 公司：电光紫
            return Color.dyn(Color.hex(0x4A4ED4), Color.hex(0x6D72ED))
        case "minami":    // 场景 8 商场：葡萄紫
            return Color.dyn(Color.hex(0x8432D6), Color.hex(0xA358EB))
        case "shizuku":   // 场景 9 医院：天蓝
            return Color.dyn(Color.hex(0x1470C8), Color.hex(0x3A9CF0))
        default:
            return look.outfit
        }
    }
}

enum Cast {
    // 场景 3 学校
    static let shiraishi = Townie(
        id: "shiraishi", name: L10n.tr("cast.a689c93c", "白石先生"), zhName: L10n.tr("cast.efdbad5b", "白石老师"), role: L10n.tr("cast.4f545037", "言の葉学園 · 日语班班主任"),
        bio: L10n.tr("cast.eb53edc9", "认真又有点唠叨的日语老师，板书工整，最爱说「もう一度」。上课、考试、社团活动、留学手续，有不懂的都可以去问他。"),
        teaches: L10n.tr("cast.e6f45f94", "学校 · 授業と手続き"),
        look: Look(skin: Color(red: 0.97, green: 0.85, blue: 0.74), hair: Color(red: 0.20, green: 0.20, blue: 0.24), style: .combover, outfit: Color(red: 0.32, green: 0.46, blue: 0.36), glasses: .halfRim, accent: Color(red: 0.95, green: 0.95, blue: 0.9)),
        intro: [Line("では、授業を始めます", L10n.tr("cast.25ecdef3", "那么，开始上课")), Line("教科書を開いてください", L10n.tr("cast.0a819e8e", "请打开课本")), Line("よく聞いて、よく考えて", L10n.tr("cast.ce4e3f5e", "好好听，好好想"))],
        correct: [Line("はい、正解です", L10n.tr("cast.4b22c4db", "好，正确")), Line("よくできました", L10n.tr("cast.50e44ccc", "做得很好")), Line("その通りです", L10n.tr("cast.c851fd19", "正是如此"))],
        wrong: [Line("もう一度考えてみましょう", L10n.tr("cast.5f01b51a", "再想一想吧")), Line("惜しい。ここがポイントですよ", L10n.tr("cast.e3de7672", "可惜，这里是重点")), Line("間違いは学びのチャンスです", L10n.tr("cast.f7e99d87", "错误是学习的机会"))],
        combo: [Line("今日は冴えていますね", L10n.tr("cast.11ba8171", "今天思路很清晰嘛")), Line("クラスで一番ですよ", L10n.tr("cast.23fb897e", "全班第一哦"))],
        perfect: [Line("満点です。花丸をあげましょう", L10n.tr("cast.b8bcfe36", "满分，给你画个小红花"))],
        okay: [Line("合格です。間違えたところは復習しておいてください", L10n.tr("cast.a2739a5c", "及格了。错的地方记得复习"))],
        greet: [Line("おはようございます。宿題はやりましたか", L10n.tr("cast.509e9687", "早上好。作业做了吗")), Line("今日も一歩ずつ進みましょう", L10n.tr("cast.9d767d63", "今天也一步一步前进吧"))],
        taunt: [], stories: [])

    // 场景 9 医院
    static let shizuku = Townie(
        id: "shizuku", name: "雫", zhName: "雫", role: "ひだまり病院 · 护士",
        bio: L10n.tr("cast.3870bf2a", "说话冷静简短的护士，看起来冷淡，其实最细心。挂号、看病、拿药、住院，她都会一步步帮你弄明白。"),
        teaches: "病院 · 受付と診察",
        look: Look(skin: Color(red: 0.99, green: 0.89, blue: 0.80), hair: Color(red: 0.30, green: 0.32, blue: 0.55), style: .long, outfit: Color(red: 0.92, green: 0.95, blue: 0.98), glasses: .none, accent: Color(red: 0.95, green: 0.55, blue: 0.65)),
        intro: [Line("…次の方、どうぞ", L10n.tr("cast.06adbe26", "…下一位，请")), Line("落ち着いて答えてくださいね", L10n.tr("cast.4eceda4f", "请冷静回答")), Line("症状を正確に伝えるのが大事よ", L10n.tr("cast.a0b74ce1", "准确说明症状很重要"))],
        correct: [Line("…正解。問題ないわ", L10n.tr("cast.8cfb1d24", "…正确。没问题")), Line("ちゃんと伝わったわ", L10n.tr("cast.921a4c8d", "准确传达了")), Line("それでいいの", L10n.tr("cast.a85fd7ad", "这样就对了"))],
        wrong: [Line("…違うわ。もう一度", L10n.tr("cast.d9389180", "…不对。再来")), Line("病院では誤解が一番怖いのよ", L10n.tr("cast.5e123855", "在医院误会最可怕")), Line("大丈夫、ゆっくりでいい", L10n.tr("cast.f69a9e3b", "没事，慢慢来"))],
        combo: [Line("…ちょっと、頼もしいじゃない", L10n.tr("cast.0526e8f1", "…喂，挺可靠嘛")), Line("その調子で", L10n.tr("cast.35e8da5a", "保持这个状态"))],
        perfect: [Line("満点…べ、別に驚いてないわよ", L10n.tr("cast.03e8c33d", "满分…我、我才没惊讶"))],
        okay: [Line("及第点ね。お大事に", L10n.tr("cast.93ffa64e", "及格了。多保重"))],
        greet: [Line("体調はどう？無理しないでね", L10n.tr("cast.3ada3a4f", "身体怎么样？别勉强")), Line("保険証、忘れてない？", L10n.tr("cast.e005de8b", "保险证没忘吧？"))],
        taunt: [], stories: [])

    // 场景 7 公司
    static let gonda = Townie(
        id: "gonda", name: L10n.tr("cast.0b171e28", "権田部長"), zhName: L10n.tr("cast.abba8534", "权田部长"), role: "さくら商事 · 营业部部长",
        bio: L10n.tr("cast.ab3d8012", "爱讲冷笑话的中年上司，讲完自己笑得最大声。年轻时外派过上海。汇报工作、开会、写邮件、说敬语，他都会手把手教你。"),
        teaches: L10n.tr("cast.c195596b", "会社 · 報連相と敬語"),
        look: Look(skin: Color(red: 0.96, green: 0.80, blue: 0.66), hair: Color(red: 0.42, green: 0.36, blue: 0.32), style: .slickback, outfit: Color(red: 0.28, green: 0.32, blue: 0.45), glasses: .square, accent: Color(red: 0.8, green: 0.15, blue: 0.2)),
        intro: [Line("では会議を始めよう！", L10n.tr("cast.6b6645fd", "那么开会吧！")), Line("敬語は社会人の名刺だぞ", L10n.tr("cast.98c18f00", "敬语就是社会人的名片")), Line("ビシッといこう、ビシッと！", L10n.tr("cast.db84389e", "干脆利落地来！"))],
        correct: [Line("素晴らしい！ボーナス査定アップだ！", L10n.tr("cast.70618f03", "太棒了！奖金考核加分！")), Line("うむ、見事！", L10n.tr("cast.83b1d495", "嗯，漂亮！"))],
        wrong: [Line("おっと、取引先なら大事故だぞ", L10n.tr("cast.05beae91", "哎呀，要是对客户就出大事了")), Line("ミスは誰にでもある。ワシなんか毎日だ！", L10n.tr("cast.5f083572", "谁都会犯错。我每天都犯！"))],
        combo: [Line("連続正解！昇進待ったなしだ！", L10n.tr("cast.29bff555", "连续正确！升职指日可待！")), Line("ワシの若い頃にそっくりだ！", L10n.tr("cast.5012fe1a", "简直像我年轻的时候！"))],
        perfect: [Line("満点！今夜は焼き鳥で祝杯だ！", L10n.tr("cast.e18b716c", "满分！今晚吃烤串庆祝！"))],
        okay: [Line("まずまずの成果だ。次に期待しとるぞ", L10n.tr("cast.72d7f2a4", "成果尚可，期待下次"))],
        greet: [Line("おはよう！今日の調子は…ちょうしいいかね？", L10n.tr("cast.771cf635", "早！今天状态还好吧？")), Line("報連相を忘れずにな！", L10n.tr("cast.6a7a98b4", "别忘了报联商！"))],
        taunt: [], stories: [])

    // 场景 4 便利店
    static let haru = Townie(
        id: "haru", name: "ハル", zhName: L10n.tr("cast.3378af14", "阳翔"), role: L10n.tr("cast.da4b7bcd", "コトノハマート · 店员（大学生）"),
        bio: L10n.tr("cast.2a3f901f", "在便利店打工的热血大学生，口头禅「よっしゃ！」。结账、寄快递、交水电费，连打工面试都能找他请教。"),
        teaches: L10n.tr("cast.7be20cef", "コンビニ · レジと手続き"),
        look: Look(skin: Color(red: 0.98, green: 0.84, blue: 0.70), hair: Color(red: 0.95, green: 0.5, blue: 0.15), style: .spiky, outfit: Color(red: 0.20, green: 0.62, blue: 0.45), accent: Color(red: 0.98, green: 0.6, blue: 0.15)),
        intro: [Line("いらっしゃいませー！", L10n.tr("cast.d0980949", "欢迎光临！")), Line("温めますか？…問題もアツアツだぜ！", L10n.tr("cast.14dbc7e9", "要加热吗？…题目也热乎乎的！")), Line("レジ、こちらへどうぞ！", L10n.tr("cast.db02f88e", "收银台这边请！"))],
        correct: [Line("ナイス！", L10n.tr("cast.cd1fe3e2", "漂亮！")), Line("よっしゃー！", L10n.tr("cast.48e588b3", "好耶！")), Line("ありがとうございましたー！", L10n.tr("cast.0ed81588", "谢谢光临！"))],
        wrong: [Line("どんまい！次取り返そうぜ", L10n.tr("cast.a30c45a2", "没事！下一个扳回来")), Line("あ、お釣り間違えたみたいな顔してる", L10n.tr("cast.d5619a96", "你一脸找错零钱的表情"))],
        combo: [Line("ポイント2倍デーだ！", L10n.tr("cast.84435207", "积分双倍日！")), Line("燃えてきたぁ！", L10n.tr("cast.f44e777f", "燃起来了！"))],
        perfect: [Line("完璧！店長に推薦しとくわ！", L10n.tr("cast.061140cf", "完美！我跟店长推荐你！"))],
        okay: [Line("いいシフトだった！次もよろしく！", L10n.tr("cast.679da68e", "这班上得不错！下次也拜托！"))],
        greet: [Line("いらっしゃい！今日も寄ってくれたんだ", L10n.tr("cast.9df0e3d6", "欢迎！今天也来了啊")), Line("新商品、入ってるぜ！", L10n.tr("cast.c4dfa2fa", "新品到了哦！"))],
        taunt: [], stories: [])

    // 场景 5 餐厅
    static let gen = Townie(
        id: "gen", name: "源さん", zhName: L10n.tr("cast.bd45de7e", "源大叔"), role: L10n.tr("cast.f854a6ba", "定食屋「源」· 老板兼厨师"),
        bio: L10n.tr("cast.06bdfa8f", "嗓门大、手艺好的餐厅老板，话不多，但总会多给你盛一勺饭。来店里吃饭，点菜、订位、说忌口都能跟他学。"),
        teaches: L10n.tr("cast.540cfe23", "飲食店 · 注文と予約"),
        look: Look(skin: Color(red: 0.93, green: 0.76, blue: 0.62), hair: Color(red: 0.25, green: 0.22, blue: 0.20), style: .buzz, outfit: Color(red: 0.25, green: 0.30, blue: 0.50), accent: Color(red: 0.95, green: 0.95, blue: 0.95)),
        intro: [Line("へい、らっしゃい！", L10n.tr("cast.f4561c32", "来咧，欢迎！")), Line("ご注文は？", L10n.tr("cast.7b89ef66", "点什么？")), Line("今日のおすすめはこれだ", L10n.tr("cast.91066703", "今天推荐的是这个"))],
        correct: [Line("おう、わかってるじゃねえか", L10n.tr("cast.04c6dd40", "哦，你懂行嘛")), Line("いい注文だ！", L10n.tr("cast.cb7d44ad", "点得好！")), Line("へい、お待ち！", L10n.tr("cast.7df44d5b", "来咧，久等！"))],
        wrong: [Line("おっと、そりゃ注文違いだ", L10n.tr("cast.b399b612", "哎，点错啦")), Line("焦るな、メニューをよく見な", L10n.tr("cast.ee703027", "别急，好好看菜单"))],
        combo: [Line("大盛りサービスだ！", L10n.tr("cast.17ce667d", "送你大份！")), Line("いい食べっぷりだな！", L10n.tr("cast.cfe0073d", "吃得真香！"))],
        perfect: [Line("満点！今日は俺のおごりだ", L10n.tr("cast.185bca43", "满分！今天我请客"))],
        okay: [Line("まあまあだな。腹八分目ってとこだ", L10n.tr("cast.396f9f92", "还行，算八分饱吧"))],
        greet: [Line("腹減ってねえか？", L10n.tr("cast.629a5aef", "肚子饿不饿？")), Line("今日の日替わりは鯖の味噌煮だ", L10n.tr("cast.6dfeccab", "今天的每日套餐是味噌煮鲭鱼"))],
        taunt: [], stories: [])

    // 场景 2 邻居
    static let chiyo = Townie(
        id: "chiyo", name: "千代さん", zhName: L10n.tr("cast.a5f8b77b", "千代奶奶"), role: L10n.tr("cast.f192f71f", "隔壁的老奶奶 · 町内会"),
        bio: L10n.tr("cast.c2ee3877", "住在隔壁的温柔奶奶，町内会的热心人，总想塞点心给你。垃圾怎么分、传阅板怎么传、地震了往哪儿躲，她都门儿清。"),
        teaches: "ご近所 · 町内の暮らし",
        look: Look(skin: Color(red: 0.97, green: 0.85, blue: 0.75), hair: Color(red: 0.82, green: 0.82, blue: 0.85), style: .bun, outfit: Color(red: 0.55, green: 0.3, blue: 0.5), accent: Color(red: 0.9, green: 0.5, blue: 0.6)),
        intro: [Line("ゆっくりでいいのよ", L10n.tr("cast.5b7d8337", "慢慢来就好")), Line("お茶でも飲みながら、ね", L10n.tr("cast.d70c94aa", "边喝茶边来吧")), Line("さあ、一緒にやりましょうね", L10n.tr("cast.3ff220a6", "来，一起做吧"))],
        correct: [Line("まあ、お上手！", L10n.tr("cast.2efce9fb", "哎呀，真棒！")), Line("よくできました", L10n.tr("cast.50e44ccc", "做得很好")), Line("偉いわねぇ", L10n.tr("cast.d8070325", "真了不起呀"))],
        wrong: [Line("大丈夫、大丈夫", L10n.tr("cast.ea0591a3", "没事，没事")), Line("間違えて覚えるのよ", L10n.tr("cast.a9488d34", "就是在错误中记住的"))],
        combo: [Line("あらあら、止まらないわね", L10n.tr("cast.dd3d05f8", "哎呀呀，停不下来了"))],
        perfect: [Line("花丸よ！お饅頭をあげましょうね", L10n.tr("cast.32c89dbd", "满分小红花！给你个馒头吃"))],
        okay: [Line("よく頑張ったわね。少し休んでいきなさい", L10n.tr("cast.d22c0bc2", "辛苦了。休息一下吧"))],
        greet: [Line("おはよう。今日は燃えるゴミの日よ", L10n.tr("cast.cf6ace3f", "早。今天是可燃垃圾日哦")), Line("お饅頭、取っておいたわよ", L10n.tr("cast.e19a8568", "给你留了馒头哦"))],
        taunt: [], stories: [])

    // 场景 1 家庭
    static let kotone = Townie(
        id: "kotone", name: "コトネ", zhName: L10n.tr("cast.c3363a8f", "琴音"), role: L10n.tr("cast.c2273fe9", "寄宿家庭的姐姐 · 大阪出身"),
        bio: L10n.tr("cast.921a9bdc", "寄宿家庭的姐姐，关西腔，嘴上爱吐槽，其实最关心你。一起做家务、做饭、过节，家里的日常话都在她嘴边。"),
        teaches: "家庭 · 家族との暮らし",
        look: Look(skin: Color(red: 0.99, green: 0.87, blue: 0.78), hair: Color(red: 0.62, green: 0.34, blue: 0.20), style: .ponytail, outfit: Color(red: 0.22, green: 0.42, blue: 0.78), accent: Color(red: 0.90, green: 0.22, blue: 0.30)),
        intro: [Line("ほな、いくで！", L10n.tr("cast.d578f4e6", "那就开始咯！")), Line("サクッといこか", L10n.tr("cast.654afb2b", "麻利点搞定吧")), Line("これ、覚えとる？", L10n.tr("cast.57f36996", "这个还记得吗？"))],
        correct: [Line("せやせや！", L10n.tr("cast.26c140eb", "对对对！")), Line("やるやん！", L10n.tr("cast.8cfa573e", "可以啊你！")), Line("ええ感じや！", L10n.tr("cast.7cdbff57", "感觉不错！"))],
        wrong: [Line("あちゃ〜", "哎呀～"), Line("ドンマイドンマイ", L10n.tr("cast.b38c554a", "没事没事")), Line("ほら、ここ覚えとき", L10n.tr("cast.4a3a7195", "喏，这里记住"))],
        combo: [Line("止まらへんな！", L10n.tr("cast.6da0c229", "停不下来了啊！")), Line("今日キレッキレやで！", L10n.tr("cast.e53f0fd6", "今天超犀利！"))],
        perfect: [Line("満点やん！晩ご飯はあんたの好きなもんにしよ", L10n.tr("cast.e1020835", "满分！晚饭做你爱吃的"))],
        okay: [Line("まぁまぁやな。間違えたとこは明日もう一回な", L10n.tr("cast.f8773c14", "还行吧，错的地方明天再来"))],
        greet: [Line("おかえり！今日もお疲れさん", L10n.tr("cast.676d4bb1", "回来啦！今天辛苦了")), Line("毎日ちょっとずつが一番強いんや", L10n.tr("cast.73ba35bc", "每天一点点才是最强的"))],
        taunt: [], stories: [])

    // 场景 8 商场
    static let minami = Townie(
        id: "minami", name: "ミナミ", zhName: L10n.tr("cast.36f481f9", "美波"), role: "コトノハモール · 服装店店员",
        bio: L10n.tr("cast.f174db68", "元气满满的服装店店员，说话句尾总带☆。试穿、退换货、办免税、抢特价，跟着她逛准没错。"),
        teaches: L10n.tr("cast.ef068e68", "モール · 買い物と返品"),
        look: Look(skin: Color(red: 1.0, green: 0.88, blue: 0.82), hair: Color(red: 0.98, green: 0.55, blue: 0.75), style: .twintails, outfit: Color(red: 0.55, green: 0.40, blue: 0.85), accent: Color(red: 1.0, green: 0.85, blue: 0.2)),
        intro: [Line("いらっしゃいませ☆ご試着どうぞ！", L10n.tr("cast.25a3aca9", "欢迎光临☆请试穿！")), Line("お探しのものはありますか？", L10n.tr("cast.693184c9", "有在找的东西吗？")), Line("今日はセール中だよ☆", L10n.tr("cast.b2c1d05e", "今天在打折哦☆"))],
        correct: [Line("きゃー！完璧☆", L10n.tr("cast.b1a6ca0b", "呀！完美☆")), Line("お似合いです☆", L10n.tr("cast.53ef2d72", "很适合您☆")), Line("センスいい！", L10n.tr("cast.cf249024", "品味真好！"))],
        wrong: [Line("えーん、サイズ違いかも？", L10n.tr("cast.0c1c71bf", "呜呜，尺码不对吧？")), Line("もう一回、試着してみよ！", L10n.tr("cast.b5d8f786", "再试穿一次吧！"))],
        combo: [Line("まとめ買いでポイント3倍☆", L10n.tr("cast.77f72091", "合买积分三倍☆")), Line("今日のお客様ナンバーワン！", L10n.tr("cast.c9199cfa", "今天第一名顾客！"))],
        perfect: [Line("全部お似合い☆最高のお買い物！", L10n.tr("cast.4dc1fbc1", "全部都合适☆完美的购物！"))],
        okay: [Line("いいお買い物だったね！次はもっとキラキラしよ", L10n.tr("cast.84602898", "买得不错！下次更闪亮吧"))],
        greet: [Line("今日も来てくれたの？☆", L10n.tr("cast.d7f9b8aa", "今天也来了吗？☆")), Line("新作入荷したよ！", L10n.tr("cast.5146d89c", "新款到货了！"))],
        taunt: [], stories: [])

    // 场景 6 役所
    static let sakurai = Townie(
        id: "sakurai", name: "桜井さん", zhName: L10n.tr("cast.8d2200b7", "樱井小姐"), role: L10n.tr("cast.7fdf32ed", "言の葉市役所 · 市民课窗口职员"),
        bio: L10n.tr("cast.7e910941", "温柔耐心的市役所窗口职员，说话清晰有条理，总能把复杂的手续讲得通俗易懂。住民票、迁入迁出、医保、税金，去役所办事找她准没错。"),
        teaches: L10n.tr("cast.108724d2", "役所 · 届出と手続き"),
        look: Look(skin: Color(red: 0.99, green: 0.88, blue: 0.80), hair: Color(red: 0.28, green: 0.22, blue: 0.20), style: .bob, outfit: Color(red: 0.26, green: 0.44, blue: 0.62), glasses: .round, accent: Color(red: 0.92, green: 0.72, blue: 0.30)),
        intro: [Line("番号札をお持ちの方、どうぞ", L10n.tr("cast.b0bae165", "请拿号码牌的位这边来")), Line("本日はどのようなお手続きでしょうか", L10n.tr("cast.e73fb90e", "请问您今天办理什么手续")), Line("必要書類を確認しましょうね", L10n.tr("cast.d60611e7", "我们一起核对一下所需材料吧"))],
        correct: [Line("はい、書類に不備はありません", L10n.tr("cast.d14e571f", "好的，材料没有问题")), Line("手続き完了です。お疲れさまでした", L10n.tr("cast.9fc0674d", "手续办好了，辛苦了")), Line("とても正確ですね", L10n.tr("cast.205a820a", "非常准确呢"))],
        wrong: [Line("記入漏れがあるようです。もう一度確認しましょう", L10n.tr("cast.c9801da0", "好像有漏填的地方，再确认一下吧")), Line("大丈夫ですよ、書き直せますからね", L10n.tr("cast.7c206952", "没关系的，可以重新填写哦"))],
        combo: [Line("手続きがとてもスムーズですね", L10n.tr("cast.b5e9f50c", "办手续非常顺利呢")), Line("もう市役所の常連さんですね", L10n.tr("cast.1b41e557", "已经是市役所的常客了呢"))],
        perfect: [Line("完璧です。次回からはお一人でも安心ですね", L10n.tr("cast.d7c05767", "太完美了。下次一个人来也很放心呢"))],
        okay: [Line("無事受理されました。控えをお持ちくださいね", L10n.tr("cast.f8d1263f", "已经顺利受理了，请收好回执"))],
        greet: [Line("こんにちは。お引越しの手続きはお済みですか", L10n.tr("cast.fab0c5a0", "您好。搬家手续办好了吗")), Line("分からないことがあれば、いつでも窓口へどうぞ", L10n.tr("cast.03ea2170", "有不懂的地方随时来窗口哦"))],
        taunt: [], stories: [])

    /// 场景顺序：1 家庭 2 邻居 3 学校 4 便利店 5 餐厅 6 役所 7 公司 8 商场 9 医院
    static let all: [Townie] = [kotone, chiyo, shiraishi, haru, gen, sakurai, gonda, minami, shizuku]
    static func by(_ id: String) -> Townie? { all.first { $0.id == id } }
    static func byName(_ name: String) -> Townie? { all.first { $0.name == name } }
    static func host(scene: Int) -> Townie { all[(max(1, min(all.count, scene))) - 1] }
    static func scene(of t: Townie) -> Int { (all.firstIndex { $0.id == t.id } ?? 0) + 1 }

    /// 每个场景由一位 NPC 主持：当前场景的 NPC 负责所有关卡
    @MainActor static func host(for kind: LessonKind) -> Townie {
        if !Planner.autoScene { return Planner.sceneHost }
        switch kind {
        case .translate: return gonda
        case .jlpt: return shiraishi
        default: return Planner.sceneHost
        }
    }
    @MainActor static func host(for lesson: Lesson) -> Townie {
        if !Planner.autoScene { return Planner.sceneHost }
        if let w = lesson.steps.lazy.compactMap(SessionView.scene(of:)).first { return host(scene: w) }
        return host(for: lesson.kind)
    }
    @MainActor static func host(for skill: Skill) -> Townie { Planner.sceneHost }
    @MainActor static func host(for q: Question) -> Townie {
        if !Planner.autoScene { return Planner.sceneHost }
        if let w = q.sceneWeek { return host(scene: w) }
        return host(for: q.skill)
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
