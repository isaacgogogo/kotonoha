import Foundation
import SwiftUI

// MARK: - NPC 时段作息

struct NPCPhaseStatus {
    let badge: String       // 例如 "🍙 摆饭团中"
    let line: Line          // 该时段的招呼/近况
}

enum TownSchedule {
    /// 按真实时间返回当前时段（不受深色模式影响）
    static func realPhase(date: Date = Date()) -> DayPhase {
        DayPhase.now(dark: false, date: date)
    }

    static func phaseLabel(_ phase: DayPhase) -> String {
        switch phase {
        case .dawn: return L10n.tr("townLife.7f15523f", "清晨")
        case .day: return L10n.tr("townLife.9dd6c2d4", "白天")
        case .dusk: return L10n.tr("townLife.5ef2d60e", "傍晚")
        case .night: return L10n.tr("townLife.640265ca", "夜晚")
        }
    }

    static func status(for townie: Townie, date: Date = Date()) -> NPCPhaseStatus {
        let phase = realPhase(date: date)
        let table: [String: [DayPhase: NPCPhaseStatus]] = [
            "kotone": [
                .dawn:  NPCPhaseStatus(badge: L10n.tr("townLife.5c176073", "🍳 煎玉子烧中"), line: Line("おはよ！朝ごはんできたで、冷めんうちに食べや", L10n.tr("townLife.22584012", "早安！早饭做好啦，趁热吃吧"))),
                .day:   NPCPhaseStatus(badge: L10n.tr("townLife.fde53fdd", "🧺 晒被子中"),   line: Line("ええ天気やなぁ。洗濯物もすぐ乾きそうやわ", L10n.tr("townLife.b806d1b5", "天气真好呀，洗好的衣服很快就能干"))),
                .dusk:  NPCPhaseStatus(badge: L10n.tr("townLife.0d39370c", "🛒 买晚饭菜中"), line: Line("おかえり！今晩は肉じゃがにしよか思うてんねん", L10n.tr("townLife.50bb310d", "回来啦！今晚打算做土豆炖肉哦"))),
                .night: NPCPhaseStatus(badge: L10n.tr("townLife.be0a3165", "🍵 泡焙茶中"),   line: Line("今日も一日お疲れさん。ちょっとだけ復習して寝よな", L10n.tr("townLife.44283c2d", "今天一天辛苦啦，稍微复习一下就睡吧"))),
            ],
            "chiyo": [
                .dawn:  NPCPhaseStatus(badge: L10n.tr("townLife.f9ce8657", "🪴 浇花中"),     line: Line("あら、早起きね。朝顔がきれいに咲いたのよ", L10n.tr("townLife.31811a1a", "哎呀起得真早呢，牵牛花开得可好看了"))),
                .day:   NPCPhaseStatus(badge: L10n.tr("townLife.82d02de4", "📋 整理回览板"), line: Line("こんにちは。町内会のお知らせ、見ておいてね", L10n.tr("townLife.19820cdb", "你好呀，町内会的通知记得看一下哦"))),
                .dusk:  NPCPhaseStatus(badge: L10n.tr("townLife.052d7f3a", "🍡 烤仙贝中"),   line: Line("夕方になると涼しいわね。お茶でも飲んでいく？", L10n.tr("townLife.78fe3c9f", "傍晚凉快多了呢，要不要喝杯茶再走？"))),
                .night: NPCPhaseStatus(badge: L10n.tr("townLife.85c30598", "🧶 织毛衣中"),   line: Line("夜は冷えるから、無理せず暖かくしてね", L10n.tr("townLife.da4c5c4a", "夜里凉，别太勉强，注意保暖哦"))),
            ],
            "shiraishi": [
                .dawn:  NPCPhaseStatus(badge: L10n.tr("townLife.5994677c", "☕️ 备课中"),     line: Line("おはようございます。朝の頭が一番記憶に残りますよ", L10n.tr("townLife.c90d7b7e", "早上好，清晨头脑最清醒，记东西最牢"))),
                .day:   NPCPhaseStatus(badge: L10n.tr("townLife.896c4839", "📖 讲课中"),     line: Line("ちょうどいいタイミングです。今日の単元に入りましょう", L10n.tr("townLife.efaff556", "来得正好，我们进入今天的单元吧"))),
                .dusk:  NPCPhaseStatus(badge: L10n.tr("townLife.9fd68e69", "🖍 批作业中"),   line: Line("放課後ですね。分からない所があれば職員室へどうぞ", L10n.tr("townLife.7259198e", "放学了呢，有不懂的地方随时来教员室"))),
                .night: NPCPhaseStatus(badge: L10n.tr("townLife.84d488c6", "📚 整理讲义"),   line: Line("夜遅くまで熱心ですね。あと一単元で終わりにしましょう", L10n.tr("townLife.78cc158f", "这么晚还这么用功，再学一个单元就休息吧"))),
            ],
            "haru": [
                .dawn:  NPCPhaseStatus(badge: L10n.tr("townLife.c75bf79b", "🍙 摆饭团中"),   line: Line("おはようっす！できたてのツナマヨ、今並べたとこ！", L10n.tr("townLife.4bd7a2ce", "早呀！刚到的金枪鱼蛋黄酱饭团刚摆上架！"))),
                .day:   NPCPhaseStatus(badge: L10n.tr("townLife.85fb2eec", "📦 补货中"),     line: Line("いらっしゃいませー！昼の弁当ラッシュ終わったぜ", L10n.tr("townLife.d0d3a294", "欢迎光临！午间便当高峰刚忙完"))),
                .dusk:  NPCPhaseStatus(badge: L10n.tr("townLife.bc4f5f7a", "🍗 炸鸡块中"),   line: Line("お疲れっす！夕方の揚げ物、今ちょうど揚がったよ", L10n.tr("townLife.1f146e9e", "辛苦啦！傍晚的炸鸡块刚出锅哦"))),
                .night: NPCPhaseStatus(badge: L10n.tr("townLife.30f0dc55", "🌙 夜班值守"),   line: Line("おっ、夜食買いに来た？俺もこれから夜勤がんばるぜ", L10n.tr("townLife.33b04e4e", "哦，来买夜宵的？我夜班也要加油啦"))),
            ],
            "gen": [
                .dawn:  NPCPhaseStatus(badge: L10n.tr("townLife.a8db1097", "🐟 市场进货中"), line: Line("おはようさん！今朝はいい鯖が入ったぜ", L10n.tr("townLife.5083d494", "早啊！今早进到了好鲭鱼"))),
                .day:   NPCPhaseStatus(badge: L10n.tr("townLife.314881ec", "🍜 午市备料"),   line: Line("らっしゃい！昼定食、ご飯おかわり自由だぞ", L10n.tr("townLife.ddf206f9", "欢迎！午市定食米饭免费续哦"))),
                .dusk:  NPCPhaseStatus(badge: L10n.tr("townLife.737360b1", "🏮 挂暖帘中"),   line: Line("ちょうど夜の部を開けるとこだ。寄ってけよ", L10n.tr("townLife.1ea71d11", "正准备开晚市呢，进来坐坐吧"))),
                .night: NPCPhaseStatus(badge: L10n.tr("townLife.786e8760", "🍶 擦吧台中"),   line: Line("今日もよく頑張ったな。あったかい味噌汁でも飲むか", L10n.tr("townLife.df733a16", "今天也挺努力嘛，喝碗热味噌汤不？"))),
            ],
            "sakurai": [
                .dawn:  NPCPhaseStatus(badge: L10n.tr("townLife.5a6cdf2f", "🗂 整理窗口"),   line: Line("おはようございます。開庁前の準備をしていますよ", L10n.tr("townLife.65e2d8f4", "早上好，正在做开门前的准备工作哦"))),
                .day:   NPCPhaseStatus(badge: L10n.tr("townLife.8bcbf926", "🪪 窗口受理中"), line: Line("こんにちは。本日のお手続き、丁寧にご案内しますね", L10n.tr("townLife.cc4f7025", "您好，今天的手续我来为您细心指引"))),
                .dusk:  NPCPhaseStatus(badge: L10n.tr("townLife.9e669e7d", "📝 归档文件中"), line: Line("窓口もそろそろ落ち着く時間です。お疲れさまでした", L10n.tr("townLife.7274b8dd", "窗口也快清闲下来了，您辛苦了"))),
                .night: NPCPhaseStatus(badge: L10n.tr("townLife.bdda898d", "🏡 下班散步"),   line: Line("こんばんは。帰りに駅前で本を買ってきたんですよ", L10n.tr("townLife.7f620412", "晚上好，下班顺路在车站前买了本书呢"))),
            ],
            "gonda": [
                .dawn:  NPCPhaseStatus(badge: L10n.tr("townLife.acdaf597", "🚃 通勤看报"),   line: Line("おはよう！満員電車を乗り切っただけで立派な社会人だ", L10n.tr("townLife.618b47ce", "早！能挤过早高峰电车就已经是合格的社会人了"))),
                .day:   NPCPhaseStatus(badge: L10n.tr("townLife.c25ab70f", "📊 开晨会中"),   line: Line("よし、今日も報連相をビシッと決めていこう！", L10n.tr("townLife.d1f0f539", "好，今天也要把报联商干脆利落地做好！"))),
                .dusk:  NPCPhaseStatus(badge: L10n.tr("townLife.6a96c03c", "🍻 约烧鸟中"),   line: Line("定時だ！一仕事終えたら、軽く一杯どうだ？", L10n.tr("townLife.e02685a5", "下班时间到！忙完这一阵去喝一杯怎么样？"))),
                .night: NPCPhaseStatus(badge: L10n.tr("townLife.c5df2dca", "👔 熨衬衫中"),   line: Line("おお、夜まで勉強とは感心だな。明日に響かん程度にな", L10n.tr("townLife.0bd5d138", "哦，学到这么晚真让人佩服，别影响明天精神就行"))),
            ],
            "minami": [
                .dawn:  NPCPhaseStatus(badge: L10n.tr("townLife.ce759866", "✨ 整理橱窗"),   line: Line("おはよ☆開店前にディスプレイ替えてるんだ〜", L10n.tr("townLife.bd3fc59d", "早安☆开店前正在换橱窗陈列呢～"))),
                .day:   NPCPhaseStatus(badge: L10n.tr("townLife.125bb327", "🛍 接待顾客中"), line: Line("いらっしゃいませ☆今日の新作、めっちゃ可愛いよ！", L10n.tr("townLife.bc90aa10", "欢迎光临☆今天的新款超可爱哦！"))),
                .dusk:  NPCPhaseStatus(badge: L10n.tr("townLife.e73b7851", "🏷 换特价签"),   line: Line("夕方のタイムセール始まるよ☆一緒にチェックしよ！", L10n.tr("townLife.3f33c2d6", "傍晚限时特卖开始啦☆一起来看看！"))),
                .night: NPCPhaseStatus(badge: L10n.tr("townLife.a2e62055", "📱 刷穿搭中"),   line: Line("こんばんは☆寝る前にちょっとだけ単語見よっか", L10n.tr("townLife.72ade7c9", "晚上好☆睡前稍微看几个单词吧"))),
            ],
            "shizuku": [
                .dawn:  NPCPhaseStatus(badge: L10n.tr("townLife.49e5ac21", "🩺 交接早班"),   line: Line("…おはよう。朝はちゃんと水分とった？", L10n.tr("townLife.bfa0da76", "…早安。早上好好喝水了吗？"))),
                .day:   NPCPhaseStatus(badge: L10n.tr("townLife.46195504", "💉 门诊值班中"), line: Line("午前診の合間よ。今のうちに少し進めておきましょう", L10n.tr("townLife.d4ed5d40", "上午门诊的空档，趁现在推进一点吧"))),
                .dusk:  NPCPhaseStatus(badge: L10n.tr("townLife.6fb5df40", "📋 核对病历"),   line: Line("夕方ね。目が疲れたら、少し遠くを見るといいわ", L10n.tr("townLife.1dbded69", "傍晚了呢，眼睛累了就看看远处"))),
                .night: NPCPhaseStatus(badge: L10n.tr("townLife.df6afbc0", "🌙 夜班巡房"),   line: Line("…まだ起きてるの？夜更かしは体に毒よ。ほどほどにね", L10n.tr("townLife.58c15133", "…还没睡吗？熬夜伤身，适可而止哦"))),
            ],
        ]
        if let hit = table[townie.id]?[phase] { return hit }
        return NPCPhaseStatus(badge: L10n.tr("townLife.a7059699", "🏮 在镇上"), line: townie.greet.first ?? Line("こんにちは", L10n.tr("townLife.440ee085", "你好")))
    }
}

// MARK: - 跨场景串门彩蛋

struct CameoLine: Hashable {
    let speakerId: String
    let ja: String
    let zh: String
}

struct CameoEvent: Identifiable, Hashable {
    let id: String
    let scene: Int          // 发生在哪个场景（1–9）
    let visitorId: String   // 串门来的 NPC
    let title: String       // 小标题
    let lines: [CameoLine]
}

// MARK: - 每日町内回览板

struct TownBulletin: Identifiable, Hashable {
    let id: String
    let scene: Int          // 关联场景 1–9
    let senderId: String    // 发帖 NPC
    let tag: String         // 分类标签
    let title: String
    let ja: String          // 日文短通知
    let zh: String          // 中文大意
    let phrase: String      // 今日实用表达
    let phraseZh: String
}

// MARK: - 言の葉手账（生活票根 / 印章）

enum TicketTier: Int, CaseIterable {
    case visit = 1      // 场景进度 ≥ 10%
    case regular = 2    // 场景进度 ≥ 50%
    case graduate = 3   // 场景结业考通关

    var label: String {
        switch self {
        case .visit: return L10n.tr("townLife.807c5f73", "初访")
        case .regular: return L10n.tr("townLife.4a1a23f8", "常客")
        case .graduate: return L10n.tr("townLife.873a2965", "结业")
        }
    }
    var stamp: String {
        switch self {
        case .visit: return L10n.tr("townLife.79d0330e", "初訪")
        case .regular: return L10n.tr("townLife.8a2e7605", "常連")
        case .graduate: return L10n.tr("townLife.a4069b50", "結業")
        }
    }
    var hint: String {
        switch self {
        case .visit: return L10n.tr("townLife.86563562", "该场景学习进度达到 10%")
        case .regular: return L10n.tr("townLife.bf827e1a", "该场景学习进度达到 50%")
        case .graduate: return L10n.tr("townLife.a9ac62a8", "通过该场景的结业考")
        }
    }
}

struct TownTicket: Identifiable, Hashable {
    let id: String          // 例如 "s1-visit"
    let scene: Int          // 1–9
    let tier: TicketTier
    let emoji: String
    let titleJa: String
    let titleZh: String
    let serial: String
    let memo: String
}

// MARK: - TownLife 引擎

enum TownLife {
    static let maxCameosPerDay = 2
    static let bulletinRewardXP = 5

    // MARK: 18 条跨场景串门彩蛋（覆盖全部 9 个场景，每场景 2 条）

    static let cameos: [CameoEvent] = [
        // 1 家庭 (kotone)
        CameoEvent(id: "c1a", scene: 1, visitorId: "chiyo", title: L10n.tr("townLife.ee1ce0c0", "隔壁送来的手作大福"), lines: [
            CameoLine(speakerId: "chiyo", ja: L10n.tr("townLife.1a71b502", "コトネちゃん、豆大福を作りすぎちゃってね。おすそ分けよ。"), zh: L10n.tr("townLife.b8379a36", "琴音呀，豆大福做多了，分你们一点。")),
            CameoLine(speakerId: "kotone", ja: "わあ、千代さんありがとう！ちょうどお茶淹れたとこやねん。", zh: L10n.tr("townLife.96229cd0", "哇，谢谢千代奶奶！正好刚泡好茶呢。")),
            CameoLine(speakerId: "chiyo", ja: "勉強の合間に食べてね。甘いものは頭にいいのよ。", zh: L10n.tr("townLife.9421b8ae", "学习间隙吃吧，甜食对脑子好哦。")),
        ]),
        CameoEvent(id: "c1b", scene: 1, visitorId: "haru", title: L10n.tr("townLife.5e9461e0", "顺路送来的便利店新品"), lines: [
            CameoLine(speakerId: "haru", ja: "コトネさん、バイト帰りに新作プリン持ってきたっす！", zh: L10n.tr("townLife.e9bbb4f0", "琴音姐，打工回来的路上带了新款布丁！")),
            CameoLine(speakerId: "kotone", ja: L10n.tr("townLife.1f5e5e1b", "気が利くやんハル！冷蔵庫入れとくから、あんたも食べてき。"), zh: L10n.tr("townLife.c08a3d6c", "阳翔真机灵！我放冰箱了，你也吃一个再走。")),
        ]),

        // 2 邻居 (chiyo)
        CameoEvent(id: "c2a", scene: 2, visitorId: "sakurai", title: L10n.tr("townLife.ded2836b", "町内会与市役所の联络"), lines: [
            CameoLine(speakerId: "sakurai", ja: "千代さん、来月の防災訓練のチラシをお持ちしました。", zh: L10n.tr("townLife.9f0c0047", "千代奶奶，我把下个月防灾演练的传单送来了。")),
            CameoLine(speakerId: "chiyo", ja: L10n.tr("townLife.221e8c4c", "まあご丁寧にありがとう。すぐ回覧板に挟んでおくわね。"), zh: L10n.tr("townLife.e71842f4", "哎呀真周到，谢谢你。我马上夹进回览板里。")),
        ]),
        CameoEvent(id: "c2b", scene: 2, visitorId: "gen", title: L10n.tr("townLife.32732eea", "源大叔送来的大根"), lines: [
            CameoLine(speakerId: "gen", ja: L10n.tr("townLife.13f4dc51", "千代さん、仕入れで大根が余っちまってな。煮物にでも使いな。"), zh: L10n.tr("townLife.87813496", "千代奶奶，进货时白萝卜多出来了，拿去炖菜吧。")),
            CameoLine(speakerId: "chiyo", ja: "立派な大根ね！今夜はぶり大根にしようかしら。", zh: L10n.tr("townLife.9cdbb3d0", "好水灵的萝卜！今晚就做鰤鱼炖萝卜吧。")),
        ]),

        // 3 学校 (shiraishi)
        CameoEvent(id: "c3a", scene: 3, visitorId: "gonda", title: L10n.tr("townLife.961a1a84", "权田部长的职场讲座邀请"), lines: [
            CameoLine(speakerId: "gonda", ja: "白石先生！来週のビジネスマナー講座、ワシに任せてくれ！", zh: L10n.tr("townLife.f5e654aa", "白石老师！下周的商务礼仪讲座就交给我吧！")),
            CameoLine(speakerId: "shiraishi", ja: L10n.tr("townLife.83a9d1c9", "ありがたいのですが…ダジャレは三回までにしてくださいね。"), zh: L10n.tr("townLife.3e35cd8b", "非常感谢…但冷笑话请控制在三次以内。")),
            CameoLine(speakerId: "gonda", ja: L10n.tr("townLife.23e03718", "ははは、三回も言っていいのか！腕が鳴るな！"), zh: L10n.tr("townLife.a25e40bd", "哈哈哈，居然可以说三次！我手痒啦！")),
        ]),
        CameoEvent(id: "c3b", scene: 3, visitorId: "minami", title: L10n.tr("townLife.0cb69a3d", "路过校门的美波"), lines: [
            CameoLine(speakerId: "minami", ja: "あ、白石先生！校庭の桜、もうつぼみが膨らんでるね☆", zh: L10n.tr("townLife.dbd509a2", "啊，白石老师！操场的樱花已经鼓花苞啦☆")),
            CameoLine(speakerId: "shiraishi", ja: "よく気づきましたね。季節の言葉も一緒に覚えておきましょう。", zh: L10n.tr("townLife.3607a229", "观察得很细心嘛。顺便把季节相关的词汇也记住吧。")),
        ]),

        // 4 便利店 (haru)
        CameoEvent(id: "c4a", scene: 4, visitorId: "shizuku", title: L10n.tr("townLife.560bcea1", "夜班前的咖啡补给"), lines: [
            CameoLine(speakerId: "shizuku", ja: "…ブラックコーヒーを一つ。これから夜勤なの。", zh: L10n.tr("townLife.e0e9af25", "…要一杯黑咖啡。等会儿上夜班。")),
            CameoLine(speakerId: "haru", ja: "雫さんお疲れっす！ホットですね、あったかい肉まんもどうすか？", zh: L10n.tr("townLife.907ebd7d", "雫姐辛苦啦！热的吧，要不要再来个热肉包？")),
            CameoLine(speakerId: "shizuku", ja: "…じゃあ、一つだけ。ありがとう。", zh: L10n.tr("townLife.9a401d75", "…那就来一个吧。谢谢。")),
        ]),
        CameoEvent(id: "c4b", scene: 4, visitorId: "gonda", title: L10n.tr("townLife.2dfbb8ab", "下班顺路买杂志的部长"), lines: [
            CameoLine(speakerId: "gonda", ja: "ハルくん、このビジネス誌と缶コーヒーを頼むよ。", zh: L10n.tr("townLife.3fcafa64", "阳翔，帮我结一下这本商业杂志和罐装咖啡。")),
            CameoLine(speakerId: "haru", ja: L10n.tr("townLife.19899d90", "毎度ありっす！袋はご利用になりますか？"), zh: L10n.tr("townLife.e05b0b37", "承蒙惠顾！请问需要购物袋吗？")),
        ]),

        // 5 餐厅 (gen)
        CameoEvent(id: "c5a", scene: 5, visitorId: "gonda", title: L10n.tr("townLife.daf9eca4", "午休常客权田部长"), lines: [
            CameoLine(speakerId: "gonda", ja: L10n.tr("townLife.a3a9fb71", "源さん、いつもの生姜焼き定食！ご飯は普通盛りでな。"), zh: L10n.tr("townLife.87c8a3db", "源大叔，老样子姜汁烧肉定食！米饭中份就行。")),
            CameoLine(speakerId: "gen", ja: "あいよ！健康診断が近いんだろ、野菜も多めに盛っとくぜ。", zh: L10n.tr("townLife.65951c87", "好咧！快体检了吧，蔬菜给你多添点。")),
        ]),
        CameoEvent(id: "c5b", scene: 5, visitorId: "kotone", title: L10n.tr("townLife.2a4b2fdf", "来偷师秘诀的琴音"), lines: [
            CameoLine(speakerId: "kotone", ja: L10n.tr("townLife.48549d67", "源さん、ここの出汁って昆布と鰹節どっちが多めなん？"), zh: L10n.tr("townLife.0c791ef9", "源大叔，你家高汤是昆布放得多还是木鱼花多呀？")),
            CameoLine(speakerId: "gen", ja: "へっ、企業秘密だ。…まあ、強火で煮立たせないのがコツだな。", zh: L10n.tr("townLife.bfe8e613", "嘿，商业机密。…不过诀窍是别开大火煮沸。")),
        ]),

        // 6 役所 (sakurai)
        CameoEvent(id: "c6a", scene: 6, visitorId: "haru", title: L10n.tr("townLife.90d34f2a", "第一次办住民票的阳翔"), lines: [
            CameoLine(speakerId: "haru", ja: L10n.tr("townLife.f7eb153e", "あの、バイト先に提出する住民票ってここで取れますか？"), zh: L10n.tr("townLife.ea0f3f62", "那个，要交给打工地方的住民票是在这儿办吗？")),
            CameoLine(speakerId: "sakurai", ja: L10n.tr("townLife.846eb02b", "はい、こちらの申請書にご記入くださいね。すぐお出しできますよ。"), zh: L10n.tr("townLife.faf0260f", "是的，请填写这张申请表，很快就能办好哦。")),
        ]),
        CameoEvent(id: "c6b", scene: 6, visitorId: "minami", title: L10n.tr("townLife.8243bcb0", "来问市民讲座的美波"), lines: [
            CameoLine(speakerId: "minami", ja: L10n.tr("townLife.a7b6f858", "桜井さん、市民ホールの展示会って申し込みまだ間に合う？☆"), zh: L10n.tr("townLife.dc02d28c", "樱井小姐，市民大厅的展览会现在报名还来得及吗？☆")),
            CameoLine(speakerId: "sakurai", ja: L10n.tr("townLife.a4802e49", "はい、今週の金曜日まで受け付けていますよ。ご案内しますね。"), zh: L10n.tr("townLife.95aeff0e", "来得及，本周五前都可以受理，我来帮您办理吧。")),
        ]),

        // 7 公司 (gonda)
        CameoEvent(id: "c7a", scene: 7, visitorId: "shiraishi", title: L10n.tr("townLife.c0249a85", "来访的日语顾问白石老师"), lines: [
            CameoLine(speakerId: "shiraishi", ja: L10n.tr("townLife.c95f64e1", "権田部長、海外支社向けの案内文、表現を整えておきました。"), zh: L10n.tr("townLife.291dea96", "权田部长，发往海外分公司的通知文案我已经润色好了。")),
            CameoLine(speakerId: "gonda", ja: "おお、助かるよ先生！さすがプロの日本語だな。", zh: L10n.tr("townLife.6178d44e", "哦，帮大忙了老师！不愧是专业日语水准。")),
        ]),
        CameoEvent(id: "c7b", scene: 7, visitorId: "sakurai", title: L10n.tr("townLife.25affe0a", "市役所的地域合作拜访"), lines: [
            CameoLine(speakerId: "sakurai", ja: "権田部長、商店街イベントの協賛の件でご相談に伺いました。", zh: L10n.tr("townLife.4df5d1a2", "权田部长，关于商店街活动赞助的事特来拜访。")),
            CameoLine(speakerId: "gonda", ja: "もちろん協力するとも！言の葉町のためなら一肌脱ぐぞ！", zh: L10n.tr("townLife.c29dbdfe", "当然配合！为了言の葉町我义不容辞！")),
        ]),

        // 8 商场 (minami)
        CameoEvent(id: "c8a", scene: 8, visitorId: "kotone", title: L10n.tr("townLife.a9e80cdb", "陪逛换季外套的琴音"), lines: [
            CameoLine(speakerId: "kotone", ja: "ミナミちゃん、軽くて動きやすい春コートある？", zh: L10n.tr("townLife.3f8877f7", "美波，有没有轻便好活动的春装外套呀？")),
            CameoLine(speakerId: "minami", ja: "あるよ〜☆このベージュ、コトネさんの雰囲気に絶対似合う！", zh: L10n.tr("townLife.c092a740", "有哦～☆这件米色的绝对超配琴音姐的气质！")),
        ]),
        CameoEvent(id: "c8b", scene: 8, visitorId: "shizuku", title: L10n.tr("townLife.eba6174c", "难得休假逛街的雫"), lines: [
            CameoLine(speakerId: "shizuku", ja: "…静かな色のカーディガンを探してるんだけど。", zh: L10n.tr("townLife.a616bff2", "…我想找一件素色一点的开衫。")),
            CameoLine(speakerId: "minami", ja: "雫さんいらっしゃい☆肌触りバツグンのネイビーがあるよ！", zh: L10n.tr("townLife.5f2245b7", "雫姐欢迎☆有件手感超棒的藏青色哦！")),
        ]),

        // 9 医院 (shizuku)
        CameoEvent(id: "c9a", scene: 9, visitorId: "chiyo", title: L10n.tr("townLife.411fdaeb", "来做定期体检的千代奶奶"), lines: [
            CameoLine(speakerId: "chiyo", ja: "雫さん、今日も血圧測ってもらおうと思って来たわ。", zh: L10n.tr("townLife.679ba34c", "雫呀，我今天又来请你帮我量血压啦。")),
            CameoLine(speakerId: "shizuku", ja: L10n.tr("townLife.ec677efb", "はい、座って楽にして。…数値も安定してて問題ないわよ。"), zh: L10n.tr("townLife.d535e70e", "好，请坐下放松。…数值很稳，没问题。")),
        ]),
        CameoEvent(id: "c9b", scene: 9, visitorId: "gen", title: L10n.tr("townLife.aed2ea54", "来拿健检报告的源大叔"), lines: [
            CameoLine(speakerId: "gen", ja: "雫ちゃん、検査の結果どうだった？俺はまだ現役だろ？", zh: L10n.tr("townLife.96bc26bf", "小雫，体检结果咋样？我身子骨还硬朗吧？")),
            CameoLine(speakerId: "shizuku", ja: L10n.tr("townLife.06ae2497", "…塩分だけ少し控えめにね。お店の味見のしすぎよ。"), zh: L10n.tr("townLife.532aafb3", "…盐分稍微控制一下就好，店里试菜别试太多。")),
        ]),
    ]

    /// 关末尝试抽取一条本场景的串门彩蛋（每天最多 2 次）
    @MainActor
    static func pickCameo(scene: Int) -> CameoEvent? {
        let store = UserStore.shared
        let today = UserStore.todayKey
        let count = store.state.cameoDay == today ? store.state.cameoCount : 0
        guard count < maxCameosPerDay else { return nil }
        let pool = cameos.filter { $0.scene == scene }
        guard !pool.isEmpty else { return nil }
        let dayNum = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        let chosen = pool[(dayNum + count) % pool.count]
        store.update {
            $0.cameoDay = today
            $0.cameoCount = count + 1
        }
        return chosen
    }

    // MARK: 36 条每日「町内回览板」（9 场景 × 4 条，按日轮换）

    static let bulletins: [TownBulletin] = [
        // 家庭
        TownBulletin(id: "b01", scene: 1, senderId: "kotone", tag: "家事メモ", title: L10n.tr("townLife.86125083", "换季晒被子好天气"),
                     ja: L10n.tr("townLife.5972f1de", "今日は湿度が低くて絶好の布団干し日和やで。午前中のうちにベランダへ！"),
                     zh: L10n.tr("townLife.ecdd7bd9", "今天湿度低，正是晒被子的绝佳天气，趁上午搬去阳台吧！"),
                     phrase: L10n.tr("townLife.2503c61f", "〜日和（びより）"), phraseZh: L10n.tr("townLife.da7cc365", "适合做……的好天气")),
        TownBulletin(id: "b02", scene: 1, senderId: "kotone", tag: "晩ごはん", title: L10n.tr("townLife.56e4bd74", "今晚的关西风味菜单"),
                     ja: "スーパーで安い牛すじ見つけたから、今夜はどて焼きにするで。お楽しみに！",
                     zh: L10n.tr("townLife.701c36c4", "在超市买到了便宜牛筋，今晚做关西风味噌炖牛筋，敬请期待！"),
                     phrase: "お楽しみに", phraseZh: L10n.tr("townLife.814cf854", "敬请期待")),
        TownBulletin(id: "b03", scene: 1, senderId: "kotone", tag: "暮らしの知恵", title: L10n.tr("townLife.1722a57b", "电费账单小提醒"),
                     ja: L10n.tr("townLife.e2281c45", "エアコンのフィルター掃除したら効きが全然ちゃうで。月に一回やっとこな。"),
                     zh: L10n.tr("townLife.0b04a360", "清完空调滤网效果完全不一样，每个月记得清一次哦。"),
                     phrase: "効きが違う", phraseZh: L10n.tr("townLife.7d57de12", "效果截然不同")),
        TownBulletin(id: "b04", scene: 1, senderId: "kotone", tag: L10n.tr("townLife.48020cd4", "週末予定"), title: L10n.tr("townLife.d9bdf827", "周末大扫除宣言"),
                     ja: "日曜の朝はみんなで玄関と台所をサッと片付けよな。終わったらケーキやで！",
                     zh: L10n.tr("townLife.18203933", "周日早上大家一起快速收拾玄关和厨房，干完吃蛋糕！"),
                     phrase: "サッと片付ける", phraseZh: L10n.tr("townLife.a31063ac", "利索地收拾好")),

        // 邻居
        TownBulletin(id: "b05", scene: 2, senderId: "chiyo", tag: "町内お知らせ", title: L10n.tr("townLife.06c3aae4", "可燃垃圾投放提醒"),
                     ja: L10n.tr("townLife.b9d13549", "燃えるゴミは朝8時までに集積所へお出しくださいね。カラスよけネットも忘れずに。"),
                     zh: L10n.tr("townLife.b4e7b46b", "可燃垃圾请在早上8点前放到投放点，别忘了盖防乌鸦网哦。"),
                     phrase: "〜までに", phraseZh: L10n.tr("townLife.433acb7b", "在……（期限）之前")),
        TownBulletin(id: "b06", scene: 2, senderId: "chiyo", tag: "季節の便り", title: L10n.tr("townLife.f5d0e52b", "公园紫阳花开了"),
                     ja: "駅前公園の紫陽花が見頃を迎えましたよ。お散歩がてら眺めてみてくださいね。",
                     zh: L10n.tr("townLife.64c9ca2d", "车站前公园的绣球花进入最佳观赏期啦，散步顺便去看看吧。"),
                     phrase: "見頃を迎える", phraseZh: L10n.tr("townLife.ec53f0f9", "迎来最佳观赏期")),
        TownBulletin(id: "b07", scene: 2, senderId: "chiyo", tag: L10n.tr("townLife.3e5b7b64", "防災連絡"), title: L10n.tr("townLife.f3294cfd", "防灾水粮定期检查"),
                     ja: L10n.tr("townLife.7e00ed91", "非常用の水と懐中電灯の電池、半年に一度は点検しておくと安心ですよ。"),
                     zh: L10n.tr("townLife.2e6368bb", "应急饮用水和手电筒电池每半年检查一次更安心哦。"),
                     phrase: "〜ておくと安心", phraseZh: L10n.tr("townLife.fa49b359", "提前做好……就放心了")),
        TownBulletin(id: "b08", scene: 2, senderId: "chiyo", tag: L10n.tr("townLife.b8bb6a5a", "町内会"), title: L10n.tr("townLife.4392eb83", "月底社区茶话会"),
                     ja: L10n.tr("townLife.be9f3ad1", "今月末の午後、公民館でお茶会を開きます。新しい方も気兼ねなくどうぞ。"),
                     zh: L10n.tr("townLife.7472455c", "本月底下午在公民馆开茶话会，新搬来的朋友也请随意来玩。"),
                     phrase: "気兼ねなく", phraseZh: L10n.tr("townLife.32699d4f", "不必拘束、随意")),

        // 学校
        TownBulletin(id: "b09", scene: 3, senderId: "shiraishi", tag: L10n.tr("townLife.2bf7c7ff", "学習メモ"), title: L10n.tr("townLife.4aec09dd", "听写小习惯"),
                     ja: L10n.tr("townLife.aee71df9", "毎日3分でも声に出して読むと、耳と口が同時に日本語に慣れてきますよ。"),
                     zh: L10n.tr("townLife.d473f2b0", "哪怕每天出声读3分钟，耳朵和嘴巴也会同时习惯日语哦。"),
                     phrase: L10n.tr("townLife.11a8413b", "声に出して読む"), phraseZh: L10n.tr("townLife.91f0ac2c", "出声朗读")),
        TownBulletin(id: "b10", scene: 3, senderId: "shiraishi", tag: L10n.tr("townLife.fb58d45d", "学園だより"), title: L10n.tr("townLife.7295ff52", "图书馆新到读物"),
                     ja: L10n.tr("townLife.bc45b89a", "図書室にやさしい日本語の短編集が入荷しました。多読の練習にぜひ活用してください。"),
                     zh: L10n.tr("townLife.af3ec9c6", "图书室新进了简明日语短篇集，欢迎拿来做多读练习。"),
                     phrase: L10n.tr("townLife.e336016e", "ぜひ活用してください"), phraseZh: L10n.tr("townLife.4c717b18", "请务必加以利用")),
        TownBulletin(id: "b11", scene: 3, senderId: "shiraishi", tag: L10n.tr("townLife.b75b6cab", "試験対策"), title: L10n.tr("townLife.d0248c80", "易混助词小贴士"),
                     ja: L10n.tr("townLife.ca6019fa", "「に」と「で」で迷ったら、動作が行われる場所かどうかを考えてみましょう。"),
                     zh: L10n.tr("townLife.3ef42827", "在「に」和「で」之间犹豫时，先想想是不是动作发生的场所。"),
                     phrase: "〜で迷ったら", phraseZh: L10n.tr("townLife.955f20de", "如果在……上犹豫的话")),
        TownBulletin(id: "b12", scene: 3, senderId: "shiraishi", tag: L10n.tr("townLife.ffd0739c", "連絡事項"), title: L10n.tr("townLife.ab87e603", "自习室延长开放"),
                     ja: L10n.tr("townLife.ba501198", "今週は自習室を夜8時まで開放しています。集中したい時に使ってください。"),
                     zh: L10n.tr("townLife.dc6f5dfa", "本周自习室延长开放至晚上8点，想专心学习时欢迎来用。"),
                     phrase: "〜まで開放する", phraseZh: L10n.tr("townLife.b815dc83", "开放至……")),

        // 便利店
        TownBulletin(id: "b13", scene: 4, senderId: "haru", tag: L10n.tr("townLife.f5d5d9f4", "新商品"), title: L10n.tr("townLife.b81832ff", "季节限定抹茶甜点"),
                     ja: "宇治抹茶シュークリームが本日から発売っす！売り切れ前にチェックしてね。",
                     zh: L10n.tr("townLife.234aaf18", "宇治抹茶泡芙今天发售！卖完之前快来看看哦。"),
                     phrase: "売り切れ前に", phraseZh: L10n.tr("townLife.19920041", "在售罄之前")),
        TownBulletin(id: "b14", scene: 4, senderId: "haru", tag: L10n.tr("townLife.2d67571a", "お得情報"), title: L10n.tr("townLife.d6b01248", "积分双倍日"),
                     ja: L10n.tr("townLife.f8bd051e", "今日はアプリ会員ポイント2倍デー！おにぎりとお茶のセットがお得っすよ。"),
                     zh: L10n.tr("townLife.85ad26bf", "今天是会员双倍积分日！饭团配茶套餐超划算。"),
                     phrase: "お得（おとく）", phraseZh: L10n.tr("townLife.b796d15a", "划算、实惠")),
        TownBulletin(id: "b15", scene: 4, senderId: "haru", tag: L10n.tr("townLife.499d06ec", "サービス案内"), title: L10n.tr("townLife.002304db", "便利店也能寄快递"),
                     ja: "宅急便の発送もレジで24時間受付中！送り状の書き方もサポートしますぜ。",
                     zh: L10n.tr("townLife.0a903525", "收银台24小时受理快递寄件！快递单怎么写也可以帮你看。"),
                     phrase: L10n.tr("townLife.e0061526", "24時間受付中"), phraseZh: L10n.tr("townLife.a29739e7", "24小时受理中")),
        TownBulletin(id: "b16", scene: 4, senderId: "haru", tag: "深夜便り", title: L10n.tr("townLife.6af22af9", "热乎乎关东煮回归"),
                     ja: "夕方から冷えてきたんで、おでん鍋を仕込みました！大根とたまごがイチオシっす。",
                     zh: L10n.tr("townLife.b33dfdb9", "傍晚变凉了，关东煮锅已经备好！最推荐萝卜和鸡蛋。"),
                     phrase: "イチオシ", phraseZh: L10n.tr("townLife.bc85b426", "最推荐、头号推荐")),

        // 餐厅
        TownBulletin(id: "b17", scene: 5, senderId: "gen", tag: "本日のおすすめ", title: L10n.tr("townLife.71f272f3", "今日限定味噌煮鲭鱼"),
                     ja: "脂の乗った鯖をじっくり煮込んだぜ。白飯が止まらなくなる味だ！",
                     zh: L10n.tr("townLife.032e5987", "肥美的鲭鱼慢火焖煮，下饭到停不下来！"),
                     phrase: "脂が乗る", phraseZh: L10n.tr("townLife.b9de3f1f", "（鱼肉）肥美多汁")),
        TownBulletin(id: "b18", scene: 5, senderId: "gen", tag: L10n.tr("townLife.8cdfa7b2", "店の案内"), title: L10n.tr("townLife.e9af4fd9", "午市大份免费"),
                     ja: "平日ランチはご飯の大盛り無料だ。遠慮せず「大盛りで」と言ってくれな。",
                     zh: L10n.tr("townLife.4ae1cd1a", "工作日午市米饭免费加大份，别客气直接说「大盛りで」！"),
                     phrase: "遠慮せず", phraseZh: L10n.tr("townLife.7ee7dafa", "不要客气")),
        TownBulletin(id: "b19", scene: 5, senderId: "gen", tag: L10n.tr("townLife.ab6c58d7", "料理の小話"), title: L10n.tr("townLife.7b40eb3e", "忌口请随时说明"),
                     ja: L10n.tr("townLife.d3a5b3f8", "苦手な食材やアレルギーがあれば、注文のときに一言伝えてくれよな。"),
                     zh: L10n.tr("townLife.002e4a49", "有不吃的食材或过敏的话，点单时说一声就行。"),
                     phrase: "一言伝える", phraseZh: L10n.tr("townLife.21fa8a3b", "说一声、交代一句")),
        TownBulletin(id: "b20", scene: 5, senderId: "gen", tag: L10n.tr("townLife.df73f137", "定休日連絡"), title: L10n.tr("townLife.36becfeb", "本周三照常营业"),
                     ja: "今週は水曜も休まず営業するぜ。仕事帰りに腹が減ったら寄ってけよ。",
                     zh: L10n.tr("townLife.45eef297", "本周三也不休息照常营业，下班饿了就进来吃口热的。"),
                     phrase: "休まず営業する", phraseZh: L10n.tr("townLife.3c164ac5", "照常营业、不休业")),

        // 役所
        TownBulletin(id: "b21", scene: 6, senderId: "sakurai", tag: L10n.tr("townLife.8dee736d", "手続き案内"), title: L10n.tr("townLife.530860b3", "住民票也可便利店打印"),
                     ja: L10n.tr("townLife.aba878fe", "マイナンバーカードがあれば、コンビニのマルチコピー機でも住民票が発行できますよ。"),
                     zh: L10n.tr("townLife.0bd18084", "有个人编号卡的话，在便利店多功能复印机也能直接打印住民票哦。"),
                     phrase: "発行できる", phraseZh: L10n.tr("townLife.5ba99dc1", "可以开具、签发")),
        TownBulletin(id: "b22", scene: 6, senderId: "sakurai", tag: L10n.tr("townLife.3bf02143", "窓口混雑情報"), title: L10n.tr("townLife.10e40af7", "周二周四上午最顺畅"),
                     ja: "月曜と金曜は窓口が混み合います。お急ぎでなければ火・木の午前中がおすすめです。",
                     zh: L10n.tr("townLife.803b6832", "周一和周五窗口较忙，不着急的话推荐周二或周四上午来。"),
                     phrase: "混み合う", phraseZh: L10n.tr("townLife.d3353698", "拥挤、排队人多")),
        TownBulletin(id: "b23", scene: 6, senderId: "sakurai", tag: "暮らしの支援", title: L10n.tr("townLife.1cd7d005", "多语种生活指南册"),
                     ja: L10n.tr("townLife.3480f844", "市民課カウンターに生活ガイドブックをご用意しています。ご自由にお持ちください。"),
                     zh: L10n.tr("townLife.bdf69b65", "市民课柜台备有生活指南手册，欢迎免费取阅。"),
                     phrase: L10n.tr("townLife.12284f18", "ご自由にお持ちください"), phraseZh: L10n.tr("townLife.48775058", "请自由取阅")),
        TownBulletin(id: "b24", scene: 6, senderId: "sakurai", tag: L10n.tr("townLife.21f5f795", "健康情報"), title: L10n.tr("townLife.7f7f2a3f", "市民体检预约开放"),
                     ja: L10n.tr("townLife.c31bf169", "今年度の市民健康診断の予約受付が始まりました。同封の受診券をご確認くださいね。"),
                     zh: L10n.tr("townLife.14bcc30f", "本年度市民体检预约开始了，请确认信封里的体检券哦。"),
                     phrase: "予約受付が始まる", phraseZh: L10n.tr("townLife.788701f8", "开始接受预约")),

        // 公司
        TownBulletin(id: "b25", scene: 7, senderId: "gonda", tag: "職場メモ", title: L10n.tr("townLife.07114a5e", "报联商黄金法则"),
                     ja: L10n.tr("townLife.e2de820d", "悪い報告ほど早めに上げるのが鉄則だ。早ければ早いほど手は打てるからな！"),
                     zh: L10n.tr("townLife.c9e746b7", "坏消息越早汇报越是铁律，越早说越有办法补救！"),
                     phrase: L10n.tr("townLife.c326a757", "手を打つ"), phraseZh: L10n.tr("townLife.1ec613f1", "采取对策、补救")),
        TownBulletin(id: "b26", scene: 7, senderId: "gonda", tag: "敬語ワンポイント", title: L10n.tr("townLife.e2c124f4", "邮件开头万能句"),
                     ja: "社外メールは「いつも大変お世話になっております」で始めればまず間違いないぞ。",
                     zh: L10n.tr("townLife.45b56323", "对外商务邮件用「いつも大変お世話になっております」开头基本不会错。"),
                     phrase: "お世話になっております", phraseZh: L10n.tr("townLife.e569a4d3", "承蒙关照（商务问候）")),
        TownBulletin(id: "b27", scene: 7, senderId: "gonda", tag: L10n.tr("townLife.0eb24e55", "社内連絡"), title: L10n.tr("townLife.5a342af8", "周五准时下班日"),
                     ja: L10n.tr("townLife.6e8a7aa5", "今週金曜はノー残業デーだ！定時で切り上げて、自分の時間を大事にな。"),
                     zh: L10n.tr("townLife.fcde365b", "本周五是无加班日！到点就收工，好好享受自己的时间。"),
                     phrase: L10n.tr("townLife.3935e546", "定時で切り上げる"), phraseZh: L10n.tr("townLife.8f31a45e", "到点准时收工")),
        TownBulletin(id: "b28", scene: 7, senderId: "gonda", tag: "商談のコツ", title: L10n.tr("townLife.7db06ace", "复述确认防误会"),
                     ja: L10n.tr("townLife.73d68024", "日時と金額は最後に復唱して確認するんだ。これだけでトラブルは半減するぞ。"),
                     zh: L10n.tr("townLife.f1ec5247", "时间和金额最后复述确认一遍，光这一招就能把麻烦减半。"),
                     phrase: "復唱して確認する", phraseZh: L10n.tr("townLife.cdd11753", "复述确认")),

        // 商场
        TownBulletin(id: "b29", scene: 8, senderId: "minami", tag: L10n.tr("townLife.dd045dfa", "セール情報"), title: L10n.tr("townLife.cb7d3126", "换季清仓特卖开启"),
                     ja: L10n.tr("townLife.efe45c70", "今週末は全館クリアランスセール☆対象アイテムが最大30%オフになるよ！"),
                     zh: L10n.tr("townLife.f7f7b846", "本周末全馆换季特卖☆指定商品最高七折哦！"),
                     phrase: L10n.tr("townLife.f640c018", "最大〜オフ"), phraseZh: L10n.tr("townLife.8aada1a7", "最高优惠……（折扣）")),
        TownBulletin(id: "b30", scene: 8, senderId: "minami", tag: "買い物ヒント", title: L10n.tr("townLife.947e1dd6", "试穿尺码随时问"),
                     ja: L10n.tr("townLife.1ee4fec5", "サイズ違いや色違い、在庫があればすぐお持ちするから遠慮なく声をかけてね☆"),
                     zh: L10n.tr("townLife.19b6e5c3", "不同尺码或颜色只要有库存都能马上拿来，别客气随时叫店员哦☆"),
                     phrase: "声をかける", phraseZh: L10n.tr("townLife.2a93e09f", "打招呼、叫人")),
        TownBulletin(id: "b31", scene: 8, senderId: "minami", tag: L10n.tr("townLife.9651c2ef", "免税案内"), title: L10n.tr("townLife.121d2c43", "退换货请保留小票"),
                     ja: L10n.tr("townLife.5447e0f0", "サイズ交換はレシートとタグがあれば7日以内OKだよ！お買い物の参考にね☆"),
                     zh: L10n.tr("townLife.c6f0559e", "保留小票和吊牌的话7天内可以换尺码哦，购物时记住呀☆"),
                     phrase: "〜以内OK", phraseZh: L10n.tr("townLife.1fb9128a", "在……期限内可以")),
        TownBulletin(id: "b32", scene: 8, senderId: "minami", tag: L10n.tr("townLife.aa354085", "新作入荷"), title: L10n.tr("townLife.75988455", "轻便折叠伞上架"),
                     ja: L10n.tr("townLife.e270a496", "急な雨にも安心な超軽量折りたたみ傘が入荷したよ☆バッグに入れっぱなしでOK！"),
                     zh: L10n.tr("townLife.384413e9", "突然下雨也不怕的超轻折叠伞上架啦☆一直放包里就行！"),
                     phrase: "〜っぱなし", phraseZh: L10n.tr("townLife.43de9761", "一直保持……状态")),

        // 医院
        TownBulletin(id: "b33", scene: 9, senderId: "shizuku", tag: L10n.tr("townLife.ff0515ca", "診療案内"), title: L10n.tr("townLife.4372adf8", "初诊记得带保险证"),
                     ja: L10n.tr("townLife.3f004d17", "受診の際は健康保険証とお薬手帳を忘れずに。受付がスムーズに済むわよ。"),
                     zh: L10n.tr("townLife.748e13d9", "看病时别忘了带健康保险证和用药手册，挂号会顺利很多。"),
                     phrase: "スムーズに済む", phraseZh: L10n.tr("townLife.c0d749c5", "顺利办完")),
        TownBulletin(id: "b34", scene: 9, senderId: "shizuku", tag: "健康メモ", title: L10n.tr("townLife.ff89bf66", "换季护嗓小贴士"),
                     ja: L10n.tr("townLife.5a925fc7", "乾燥する季節はこまめなうがいと水分補給が一番の予防よ。無理は禁物ね。"),
                     zh: L10n.tr("townLife.0fd59069", "干燥季节勤漱口和补水是最好的预防，切忌勉强自己。"),
                     phrase: "こまめに", phraseZh: L10n.tr("townLife.92fb04a0", "勤快地、时不时地")),
        TownBulletin(id: "b35", scene: 9, senderId: "shizuku", tag: "症状の伝え方", title: L10n.tr("townLife.7ed3273f", "说清时间更有帮助"),
                     ja: L10n.tr("townLife.a25d43d0", "「いつから」「どこが」「どう痛むか」の3つをメモしておくと診察が的確になるわ。"),
                     zh: L10n.tr("townLife.f22beee5", "提前记下「从何时」「哪里」「怎么痛」这三点，问诊会更准确。"),
                     phrase: "メモしておく", phraseZh: L10n.tr("townLife.1aca01ff", "提前记下来")),
        TownBulletin(id: "b36", scene: 9, senderId: "shizuku", tag: "お薬メモ", title: L10n.tr("townLife.a5d875b8", "按时服药不擅停"),
                     ja: L10n.tr("townLife.3771a2fd", "処方された薬は、症状が軽くなっても自己判断で止めずに飲み切ってね。"),
                     zh: L10n.tr("townLife.d90f3e29", "医生开的药即使症状减轻也别自行停药，要按医嘱吃完哦。"),
                     phrase: L10n.tr("townLife.fa63d156", "自己判断で〜ない"), phraseZh: L10n.tr("townLife.0d8de77b", "不要自行判断而……")),
    ]

    static func todayBulletin(date: Date = Date()) -> TownBulletin {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 0
        let year = Calendar.current.component(.year, from: date)
        return bulletins[(year * 31 + day) % bulletins.count]
    }

    @MainActor
    static func isBulletinReadToday() -> Bool {
        UserStore.shared.state.bulletinReadDay == UserStore.todayKey
    }

    @MainActor
    @discardableResult
    static func markBulletinRead() -> Int {
        let store = UserStore.shared
        guard store.state.bulletinReadDay != UserStore.todayKey else { return 0 }
        store.update { $0.bulletinReadDay = UserStore.todayKey }
        SFX.play(.seal)
        return store.gainXP(bulletinRewardXP)
    }

    // MARK: 27 张「言の葉手账」生活票根 / 印章（9 场景 × 3 档）

    static let tickets: [TownTicket] = [
        // 1 家庭
        TownTicket(id: "s1-visit",    scene: 1, tier: .visit,    emoji: "🔑", titleJa: "言の葉ハウスの合鍵タグ", titleZh: L10n.tr("townLife.aca8dfe8", "寄宿家庭备用钥匙牌"), serial: "01-A", memo: "コトネ「今日からここがあんたの家やで！」"),
        TownTicket(id: "s1-regular",  scene: 1, tier: .regular,  emoji: "🍳", titleJa: "コトネ特製・レシピメモ", titleZh: L10n.tr("townLife.c31756cc", "琴音手写家常菜谱卡"), serial: "01-B", memo: "コトネ「そろそろ一緒に晩ごはん作れるな！」"),
        TownTicket(id: "s1-graduate", scene: 1, tier: .graduate, emoji: "🏡", titleJa: L10n.tr("townLife.7253bc2e", "家族認定・団らんスタンプ"), titleZh: L10n.tr("townLife.1f60647b", "家庭篇结业纪念印章"), serial: "01-★", memo: "コトネ「もうすっかりうちの家族やん！」"),

        // 2 邻居
        TownTicket(id: "s2-visit",    scene: 2, tier: .visit,    emoji: "📋", titleJa: L10n.tr("townLife.1f9bbe97", "町内会・回覧板サイン券"), titleZh: L10n.tr("townLife.ff774ee1", "町内会回览板签收卡"), serial: "02-A", memo: "千代さん「これからよろしくね、お隣さん」"),
        TownTicket(id: "s2-regular",  scene: 2, tier: .regular,  emoji: "🍡", titleJa: L10n.tr("townLife.6531f876", "千代さんのお茶会招待券"), titleZh: L10n.tr("townLife.6c89a909", "千代奶奶茶话会邀请卡"), serial: "02-B", memo: "千代さん「いつでもお饅頭食べにいらっしゃい」"),
        TownTicket(id: "s2-graduate", scene: 2, tier: .graduate, emoji: "🌸", titleJa: "言の葉町・ご近所名人印", titleZh: L10n.tr("townLife.44ff7704", "邻里篇结业纪念印章"), serial: "02-★", memo: "千代さん「町のみんながあなたのファンよ」"),

        // 3 学校
        TownTicket(id: "s3-visit",    scene: 3, tier: .visit,    emoji: "🎒", titleJa: L10n.tr("townLife.5dd94feb", "言の葉学園・聴講生証"), titleZh: L10n.tr("townLife.981abaad", "言の葉学园旁听证"), serial: "03-A", memo: L10n.tr("townLife.da0f7178", "白石先生「毎日の積み重ねが力になります」")),
        TownTicket(id: "s3-regular",  scene: 3, tier: .regular,  emoji: "📚", titleJa: L10n.tr("townLife.9d84b65a", "図書室・貸出スタンプカード"), titleZh: L10n.tr("townLife.792d7647", "学园图书室借书印章卡"), serial: "03-B", memo: "白石先生「ずいぶん表現の幅が広がりましたね」"),
        TownTicket(id: "s3-graduate", scene: 3, tier: .graduate, emoji: "🎓", titleJa: L10n.tr("townLife.15fdcf79", "言の葉学園・修了証書印"), titleZh: L10n.tr("townLife.216fa06e", "学校篇结业纪念印章"), serial: "03-★", memo: L10n.tr("townLife.d0ff47d4", "白石先生「文句なしの花丸です！」")),

        // 4 便利店
        TownTicket(id: "s4-visit",    scene: 4, tier: .visit,    emoji: "🧾", titleJa: "コトノハマート初レシート", titleZh: L10n.tr("townLife.fd36804f", "便利店首张购物小票"), serial: "04-A", memo: "ハル「いらっしゃいませー！また来てね！」"),
        TownTicket(id: "s4-regular",  scene: 4, tier: .regular,  emoji: "☕️", titleJa: L10n.tr("townLife.063651d0", "淹れたてコーヒー回数券"), titleZh: L10n.tr("townLife.360b7d2d", "现磨咖啡常客集点卡"), serial: "04-B", memo: "ハル「常連さんだ！温めもバッチリっす」"),
        TownTicket(id: "s4-graduate", scene: 4, tier: .graduate, emoji: "🏪", titleJa: L10n.tr("townLife.3d68c6e2", "名誉シフト・常連認定印"), titleZh: L10n.tr("townLife.758f3a7b", "便利店篇结业纪念印章"), serial: "04-★", memo: "ハル「もう店長より詳しいんじゃね！？」"),

        // 5 餐厅
        TownTicket(id: "s5-visit",    scene: 5, tier: .visit,    emoji: "🥢", titleJa: L10n.tr("townLife.f833e698", "定食屋「源」箸袋メモ"), titleZh: L10n.tr("townLife.e0fadcaa", "定食屋「源」筷套纪念"), serial: "05-A", memo: "源さん「おう、腹いっぱい食ってきな！」"),
        TownTicket(id: "s5-regular",  scene: 5, tier: .regular,  emoji: "🍜", titleJa: "大盛り無料・常連木札", titleZh: L10n.tr("townLife.6a82e6c3", "大份免费常客木牌"), serial: "05-B", memo: "源さん「もう『いつもの』で通じるな」"),
        TownTicket(id: "s5-graduate", scene: 5, tier: .graduate, emoji: "🏮", titleJa: "のれん公認・食いしん坊印", titleZh: L10n.tr("townLife.b8232975", "餐厅篇结业纪念印章"), serial: "05-★", memo: L10n.tr("townLife.b0f934ff", "源さん「注文の腕前、文句なしの満点だ！」")),

        // 6 役所
        TownTicket(id: "s6-visit",    scene: 6, tier: .visit,    emoji: "🎫", titleJa: L10n.tr("townLife.8fe3eb5d", "市民課・窓口番号札 #001"), titleZh: L10n.tr("townLife.121b26db", "市役所窗口号码牌 #001"), serial: "06-A", memo: L10n.tr("townLife.a5c72d98", "桜井さん「初めての手続き、無事完了ですね」")),
        TownTicket(id: "s6-regular",  scene: 6, tier: .regular,  emoji: "🪪", titleJa: L10n.tr("townLife.927cd3f3", "手続きマスター受付控え"), titleZh: L10n.tr("townLife.e34aca97", "手续受理回执纪念卡"), serial: "06-B", memo: L10n.tr("townLife.74341d28", "桜井さん「書類の記入もとてもお上手です」")),
        TownTicket(id: "s6-graduate", scene: 6, tier: .graduate, emoji: "🏛️", titleJa: L10n.tr("townLife.8765bfa7", "言の葉市・名誉市民スタンプ"), titleZh: L10n.tr("townLife.8e954fe0", "役所篇结业纪念印章"), serial: "06-★", memo: L10n.tr("townLife.3be14d0a", "桜井さん「もうお一人でも手続き安心ですね」")),

        // 7 公司
        TownTicket(id: "s7-visit",    scene: 7, tier: .visit,    emoji: "🪪", titleJa: L10n.tr("townLife.e8530fc0", "さくら商事・来客入館証"), titleZh: L10n.tr("townLife.10d8f347", "樱花商事访客通行证"), serial: "07-A", memo: "権田部長「よし、まずは名刺交換からだ！」"),
        TownTicket(id: "s7-regular",  scene: 7, tier: .regular,  emoji: "💼", titleJa: "営業部・報連相メモ帳", titleZh: L10n.tr("townLife.22b11037", "营业部报联商便签本"), serial: "07-B", memo: "権田部長「敬語が板についてきたな！」"),
        TownTicket(id: "s7-graduate", scene: 7, tier: .graduate, emoji: "🏆", titleJa: "さくら商事・優秀社員印", titleZh: L10n.tr("townLife.667052a4", "公司篇结业纪念印章"), serial: "07-★", memo: "権田部長「今夜は焼き鳥で祝杯だ！」"),

        // 8 商场
        TownTicket(id: "s8-visit",    scene: 8, tier: .visit,    emoji: "🛍️", titleJa: L10n.tr("townLife.4ab8b179", "コトノハモール会員カード"), titleZh: L10n.tr("townLife.72550b22", "言の葉商场会员卡"), serial: "08-A", memo: "ミナミ「お買い物の旅、スタートだよ☆」"),
        TownTicket(id: "s8-regular",  scene: 8, tier: .regular,  emoji: "🏷️", titleJa: "VIPタイムセール招待券", titleZh: L10n.tr("townLife.7b07dc4d", "VIP限时特卖邀请券"), serial: "08-B", memo: "ミナミ「センス抜群！試着もバッチリ☆」"),
        TownTicket(id: "s8-graduate", scene: 8, tier: .graduate, emoji: "✨", titleJa: "ショッピング達人スタンプ", titleZh: L10n.tr("townLife.b5670bb7", "商场篇结业纪念印章"), serial: "08-★", memo: L10n.tr("townLife.da904468", "ミナミ「最高のお買い物マスターだね☆」")),

        // 9 医院
        TownTicket(id: "s9-visit",    scene: 9, tier: .visit,    emoji: "🩺", titleJa: "ひだまり病院・診察券", titleZh: L10n.tr("townLife.e9a4ae55", "向阳医院初诊卡"), serial: "09-A", memo: "雫「…ちゃんと症状を伝えられたわね」"),
        TownTicket(id: "s9-regular",  scene: 9, tier: .regular,  emoji: "💊", titleJa: L10n.tr("townLife.6b4b4904", "お薬手帳・健康シール"), titleZh: L10n.tr("townLife.44a9e6ed", "用药手册健康贴纸"), serial: "09-B", memo: "雫「無理しすぎないようにね。約束よ」"),
        TownTicket(id: "s9-graduate", scene: 9, tier: .graduate, emoji: "💚", titleJa: "ひだまり病院・健康花丸印", titleZh: L10n.tr("townLife.7cbb28c6", "医院篇结业纪念印章"), serial: "09-★", memo: "雫「…いざという時も、もう大丈夫ね」"),
    ]

    /// 根据当前学习进度自动补发/解锁票根，返回本次新解锁的票根列表
    @MainActor
    @discardableResult
    static func syncTickets() -> [TownTicket] {
        let store = UserStore.shared
        var unlocked: [TownTicket] = []
        let now = Date()
        for t in tickets where store.state.tickets[t.id] == nil {
            let earned: Bool
            switch t.tier {
            case .visit:    earned = Planner.sceneProgress(t.scene) >= 0.10
            case .regular:  earned = Planner.sceneProgress(t.scene) >= 0.50
            case .graduate: earned = store.state.bossCleared.contains(t.scene)
            }
            if earned {
                unlocked.append(t)
            }
        }
        if !unlocked.isEmpty {
            store.update { s in
                for t in unlocked { s.tickets[t.id] = now }
            }
        }
        return unlocked
    }

    @MainActor
    static func unlockedCount() -> Int {
        let keys = Set(tickets.map(\.id))
        return UserStore.shared.state.tickets.keys.filter { keys.contains($0) }.count
    }
}

// MARK: - 剧情互动选项（玩家选择不同回复，NPC 给出不同性格回应，不影响主线走向）

enum StoryChoices {
    /// 为剧情中「私」的发言生成 3 个自然选项：第 1 项为原台词，后 2 项为同语境不同风格的回应
    /// 同一话剧情中出现多处玩家选择时，按本话内选择序号递增偏移，确保每一处的选项与 NPC 回应各不相同
    static func options(for scene: StoryScene, episode: StoryEpisode, sceneIndex: Int, responder: Townie) -> [StoryChoice] {
        if let custom = scene.choices, !custom.isEmpty {
            return custom
        }
        let choiceOrdinal = episode.scenes.prefix(sceneIndex).filter {
            $0.speaker == "私" || $0.speaker == "わたし"
        }.count
        let epSeed = abs(episode.week * 17 + episode.ep * 31 + episode.day * 7)

        let canonReplies = canonicalReplies(for: responder.id)
        let canon = canonReplies[(epSeed + choiceOrdinal) % canonReplies.count]
        let first = StoryChoice(text: scene.text, zh: scene.zh, reply: canon.0, replyZh: canon.1)

        let alts = alternativePairs(for: responder.id)
        let pair = alts[(epSeed + choiceOrdinal) % alts.count]
        return [first, pair.0, pair.1]
    }

    /// 玩家选原台词时，各 NPC 贴合自身口吻的自然承接（每人 4 条，同话内不重复）
    private static func canonicalReplies(for npcId: String) -> [(String, String)] {
        switch npcId {
        case "kotone":
            return [
                ("うん、それでええで！さすがやな。", L10n.tr("townLife.5d5845df", "嗯，这样就挺好！真有你的。")),
                (L10n.tr("townLife.e6d572c7", "おっ、ええ返事やん！その調子やで。"), L10n.tr("townLife.738bd642", "哦，回答得不错嘛！保持这个状态。")),
                ("ふふ、頼もしくなってきたやんか。", L10n.tr("townLife.e2d7bab7", "呵呵，越来越可靠啦。")),
                ("ほんま？そう言うてくれて嬉しいわ！", L10n.tr("townLife.bfb01d67", "真的吗？听你这么说我真开心！")),
            ]
        case "chiyo":
            return [
                (L10n.tr("townLife.dce84aab", "まあ、お上手ね。ちゃんと伝わったわよ。"), L10n.tr("townLife.4ae0786f", "哎呀说得真好，意思完全传达到了呢。")),
                ("ええ、その通りよ。落ち着いていて素敵ね。", L10n.tr("townLife.7f2c2fbc", "嗯，正是如此。稳重得体真不错呢。")),
                ("ふふ、すっかりこの町に馴染んだわね。", L10n.tr("townLife.2ddca3ac", "呵呵，你已经完全融入这个小镇啦。")),
                ("まあ嬉しいわ。その気持ちが何より大事なのよ。", L10n.tr("townLife.8e7615c0", "哎呀真让人高兴，这份心意比什么都重要哦。")),
            ]
        case "shiraishi":
            return [
                (L10n.tr("townLife.3065da8a", "はい、とても自然な表現ですね。よくできました。"), L10n.tr("townLife.f3c85033", "是的，非常自然的表达。做得很好。")),
                ("その言い方で完璧です。しっかり身についていますね。", L10n.tr("townLife.88072d18", "那样说很完美，确实掌握扎实了呢。")),
                (L10n.tr("townLife.502f3ea0", "なるほど、的確な受け答えですね。"), L10n.tr("townLife.d34b044a", "原来如此，应对得很准确呢。")),
                (L10n.tr("townLife.5ff30743", "素晴らしい着眼点ですね。その調子で続けましょう。"), L10n.tr("townLife.4c8684c4", "很棒的着眼点，继续保持这个状态吧。")),
            ]
        case "haru":
            return [
                (L10n.tr("townLife.a8ca12cb", "おっ、バッチリっす！めっちゃ自然じゃん！"), L10n.tr("townLife.cc4c0ef5", "哦，完美！说得超自然的！")),
                (L10n.tr("townLife.3a4cea22", "いいねー！なんか常連っぽい感じ出てきたぜ。"), L10n.tr("townLife.618a2472", "赞哦！越来越有熟客范儿啦。")),
                (L10n.tr("townLife.515ddb96", "了解っす！さすが話が早いね！"), L10n.tr("townLife.bfd5a967", "收到！沟通就是爽快！")),
                ("おー、ナイス反応！こっちもテンション上がるわ！", L10n.tr("townLife.33457b7f", "哦，反应超棒！我这边也来劲啦！")),
            ]
        case "gen":
            return [
                (L10n.tr("townLife.c09eae17", "おう、いい返事だ！気に入ったぜ。"), L10n.tr("townLife.2924d238", "噢，回答得痛快！我喜欢。")),
                (L10n.tr("townLife.064c8cf6", "へっ、分かってきたじゃねえか。"), L10n.tr("townLife.da5c2811", "嘿，越来越上道了嘛。")),
                ("よし、それで決まりだな！", L10n.tr("townLife.6a5d2a06", "好，那就这么定了！")),
                ("がはっ、威勢がよくて気持ちいいな！", L10n.tr("townLife.e3cbb7ab", "哈哈，这么有精神听着真舒坦！")),
            ]
        case "sakurai":
            return [
                (L10n.tr("townLife.4728c543", "はい、承知いたしました。とても丁寧で分かりやすいです。"), L10n.tr("townLife.26dcac45", "好的，明白了。您说得非常礼貌清晰。")),
                ("ありがとうございます。スムーズに進みそうですね。", L10n.tr("townLife.125e1339", "谢谢您，看来能很顺利地办好呢。")),
                ("はい、バッチリ確認できましたよ。", L10n.tr("townLife.56cb0d6c", "好的，已经准确确认完毕了哦。")),
                (L10n.tr("townLife.0fd1d27d", "ご丁寧なご回答、ありがとうございます。助かります。"), L10n.tr("townLife.c8e8bedd", "感谢您如此细致的答复，帮了大忙。")),
            ]
        case "gonda":
            return [
                ("よし、ハキハキしていて気持ちいいな！", L10n.tr("townLife.fb1669df", "好，干脆利落听着真舒服！")),
                ("ほう、なかなか堂々としたもんだ。見直したぞ！", L10n.tr("townLife.b4d38551", "哦，挺大方从容的嘛，刮目相看！")),
                (L10n.tr("townLife.ea0de1c7", "うむ、その意気だ！ビジネスでも通用するぞ。"), L10n.tr("townLife.507e3f97", "嗯，就是这股劲！放在职场上也完全过关。")),
                (L10n.tr("townLife.d3c6ffa0", "なるほど、要点がはっきりしていて分かりやすいな！"), L10n.tr("townLife.cbe8eee1", "原来如此，要点明确很好懂嘛！")),
            ]
        case "minami":
            return [
                ("わあ、めっちゃいい感じ☆その調子だよ！", L10n.tr("townLife.d54f6cb9", "哇，感觉超棒☆保持这样哦！")),
                (L10n.tr("townLife.25b437c6", "うんうん、すごく自然！センスいいよね☆"), L10n.tr("townLife.5c27b1f2", "嗯嗯，好自然！品味真不错呢☆")),
                ("オッケー☆ばっちり伝わったよ〜！", L10n.tr("townLife.56ee732e", "OK☆完全明白啦～！")),
                ("きゃー、息ぴったりじゃん☆楽しいね！", L10n.tr("townLife.c0982572", "呀，默契满分嘛☆好开心！")),
            ]
        case "shizuku":
            return [
                ("…うん、ちゃんと伝わったわ。大丈夫よ。", L10n.tr("townLife.c4f9a7b3", "…嗯，我听明白了。没问题。")),
                ("…落ち着いた言い方ね。いいと思うわ。", L10n.tr("townLife.3737626f", "…语气很稳重呢，挺好的。")),
                (L10n.tr("townLife.fab0ba9e", "…はい、了解。そのまま進めましょう。"), L10n.tr("townLife.1618d589", "…好，了解。就照这样继续吧。")),
                ("…そう、無理のない範囲でね。ちゃんと見てるから。", L10n.tr("townLife.23d28b1d", "…嗯，量力而行就好，我会留意着的。")),
            ]
        default:
            return [
                (L10n.tr("townLife.ce69adaf", "なるほど、分かりました！"), L10n.tr("townLife.d69d5497", "原来如此，明白了！")),
                ("いいですね、それで進めましょう。", L10n.tr("townLife.8654784d", "很好，那就这么继续吧。")),
                ("たしかに、その通りですね。", L10n.tr("townLife.87e7bf61", "确实，正是那样呢。")),
                ("ありがとうございます、助かります。", L10n.tr("townLife.778e5a2e", "谢谢您，帮大忙了。")),
            ]
        }
    }

    /// 两个不同风格的替代选项 + NPC 差异化回应（每人 4 组，保证同话多处选择绝不重复）
    private static func alternativePairs(for npcId: String) -> [(StoryChoice, StoryChoice)] {
        switch npcId {
        case "kotone":
            return [
                (
                    StoryChoice(
                        text: "ありがとう、コトネのおかげで助かってるよ！",
                        zh: L10n.tr("townLife.7fdb049f", "谢谢，多亏了琴音帮了我大忙！"),
                        reply: "もう、急にそんなん言わんといてや〜。照れるやん！",
                        replyZh: L10n.tr("townLife.95dd2e37", "哎呀别突然这么说啦～怪不好意思的！")
                    ),
                    StoryChoice(
                        text: "ちょっとドキドキするけど、やってみるね。",
                        zh: L10n.tr("townLife.cefd8403", "虽然有点紧张，但我试试看。"),
                        reply: "大丈夫やって！失敗してもウチがついてるから安心し。",
                        replyZh: L10n.tr("townLife.28a1e749", "没事啦！就算出错也有我罩着，放心吧。")
                    )
                ),
                (
                    StoryChoice(
                        text: "なるほど！メモしとくわ、忘れないように。",
                        zh: L10n.tr("townLife.87e0abe6", "原来如此！我记下来免得忘了。"),
                        reply: "おっ、関西弁ちょっと混ざってへん？ええ感じやで！",
                        replyZh: L10n.tr("townLife.76c1aa50", "哦，是不是混了点关西腔？挺带感的嘛！")
                    ),
                    StoryChoice(
                        text: "へえ、日本の暮らしって奥が深いね。",
                        zh: L10n.tr("townLife.ed9bed9b", "诶，日本的生活还挺有讲究的呢。"),
                        reply: "せやろ？毎日ちょっとずつ覚えていったらええねん。",
                        replyZh: L10n.tr("townLife.1eb8d127", "是吧？每天一点点记住就好啦。")
                    )
                ),
                (
                    StoryChoice(
                        text: "次も一緒にやっていい？なんだか楽しくなってきた！",
                        zh: L10n.tr("townLife.a0c564c7", "下次也能一起吗？感觉越来越有意思了！"),
                        reply: "もちろんやん！二人でやったら何でもあっという間やで。",
                        replyZh: L10n.tr("townLife.b308d801", "那当然啦！两个人一起干什么都一会儿就搞定。")
                    ),
                    StoryChoice(
                        text: "もし間違えたら、遠慮なくツッコんでね。",
                        zh: L10n.tr("townLife.1b74ad8d", "如果我弄错了，别客气尽管吐槽我。"),
                        reply: "はは、任しとき！愛のあるツッコミ入れさせてもらうわ。",
                        replyZh: L10n.tr("townLife.09c2f2f3", "哈哈，包在我身上！我会带着爱狠狠吐槽的。")
                    )
                ),
                (
                    StoryChoice(
                        text: "この家に来てから、毎日が新鮮だよ。",
                        zh: L10n.tr("townLife.3325fdcc", "来到这个家之后，每天都很新鲜呢。"),
                        reply: "そら良かったわ〜！これからも楽しいこといっぱいあるで。",
                        replyZh: L10n.tr("townLife.3cb67177", "那就太好啦～！以后好玩的事还多着呢。")
                    ),
                    StoryChoice(
                        text: "自分でも何か手伝えることがあれば言ってね。",
                        zh: L10n.tr("townLife.5181eac4", "我自己有什么能帮上忙的也尽管说哦。"),
                        reply: "気が利くなぁ！じゃあ今度、晩ごはんの下ごしらえ頼もかな。",
                        replyZh: L10n.tr("townLife.007e4fe2", "真贴心呀！那下次晚饭备菜就拜托你咯。")
                    )
                ),
            ]
        case "chiyo":
            return [
                (
                    StoryChoice(
                        text: "いつも親切に教えてくださって、ありがとうございます。",
                        zh: L10n.tr("townLife.287b7031", "谢谢您平时总是这么热心地教我。"),
                        reply: "まあ、そんなにお礼を言われると照れちゃうわ。困った時はいつでも言ってね。",
                        replyZh: L10n.tr("townLife.0ad2d70c", "哎呀被你这么道谢怪不好意思的，有困难随时说哦。")
                    ),
                    StoryChoice(
                        text: "少しずつですが、ご近所のことも分かってきました。",
                        zh: L10n.tr("townLife.9027da53", "虽然是一点一点来，但我渐渐了解附近的事了。"),
                        reply: "それは嬉しいわね。ご近所づきあいは焦らずゆっくりが一番よ。",
                        replyZh: L10n.tr("townLife.2e828380", "那可真让人高兴。邻里相处不着急，慢慢来最好。")
                    )
                ),
                (
                    StoryChoice(
                        text: "千代さんは本当に町のことをよくご存じですね。",
                        zh: L10n.tr("townLife.eddb4254", "千代奶奶您真是对小镇的事了如指掌呢。"),
                        reply: "ふふ、ここに長く住んでるからね。何でも聞いてちょうだい。",
                        replyZh: L10n.tr("townLife.963b023e", "呵呵，在这儿住得久了嘛，什么都可以问我。")
                    ),
                    StoryChoice(
                        text: "失敗しないか少し心配ですが、頑張ります。",
                        zh: L10n.tr("townLife.f319179c", "虽然有点担心出错，但我会加油的。"),
                        reply: "大丈夫よ、みんな優しい人ばかりだから。堂々としていていいのよ。",
                        replyZh: L10n.tr("townLife.ea19938a", "没关系的，大家都是很友善的人，大大方方就好。")
                    )
                ),
                (
                    StoryChoice(
                        text: "町内のみなさんにも、きちんと挨拶したいです。",
                        zh: L10n.tr("townLife.4cf8e30c", "我也想好好向町内的大家打招呼。"),
                        reply: "まあ感心ね！笑顔で挨拶すれば、すぐ仲良くなれるわよ。",
                        replyZh: L10n.tr("townLife.0930c5d7", "哎呀真懂事！笑着打招呼的话很快就能熟络起来哦。")
                    ),
                    StoryChoice(
                        text: "日本の地域のルールって、とても温かいですね。",
                        zh: L10n.tr("townLife.66d3262b", "日本社区的规矩感觉好温暖呀。"),
                        reply: "そう言ってもらえると嬉しいわ。お互い様で支え合うのが一番なのよ。",
                        replyZh: L10n.tr("townLife.c54e98ac", "听你这么说真开心，邻里之间互相照应是最好的。")
                    )
                ),
                (
                    StoryChoice(
                        text: "今度、お茶を飲みながらまたお話を聞かせてください。",
                        zh: L10n.tr("townLife.2b030989", "下次请一边喝茶一边再多给我讲讲吧。"),
                        reply: "ええ、喜んで！美味しいお饅頭を用意して待ってるわね。",
                        replyZh: L10n.tr("townLife.2bad7c84", "好呀，求之不得！我备好美味的馒头等你哦。")
                    ),
                    StoryChoice(
                        text: "忘れないように、手帳に書き留めておきます。",
                        zh: L10n.tr("townLife.be908861", "为了不忘记，我记在手账本上。"),
                        reply: "几帳面ね、感心だわ。そうしておけばいざという時も安心よ。",
                        replyZh: L10n.tr("townLife.e0cb5dc9", "真细致呀，真让人佩服，记下来关键时刻就放心了。")
                    )
                ),
            ]
        case "shiraishi":
            return [
                (
                    StoryChoice(
                        text: "今の表現、とても勉強になりました！",
                        zh: L10n.tr("townLife.4dbb9936", "刚才这个表达让我学到很多！"),
                        reply: "そう言ってもらえると教師冥利に尽きます。ぜひ今日の会話でも使ってみてください。",
                        replyZh: L10n.tr("townLife.d600651e", "听你这么说真不枉我当老师，今天的对话里也试着用用看吧。")
                    ),
                    StoryChoice(
                        text: "少し難しいですが、もう一度整理してみます。",
                        zh: L10n.tr("townLife.51076baf", "虽然有点难，但我再梳理一下。"),
                        reply: "焦らなくて大丈夫ですよ。疑問をそのままにしない姿勢が素晴らしいです。",
                        replyZh: L10n.tr("townLife.e82ba3f3", "不用着急，不放过疑问的态度非常棒。")
                    )
                ),
                (
                    StoryChoice(
                        text: "なるほど、場面によって使い分けるんですね。",
                        zh: L10n.tr("townLife.4b742f52", "原来如此，要根据场合区分使用呀。"),
                        reply: "ええ、まさにそこが日本語の面白さであり、大切なポイントです。",
                        replyZh: L10n.tr("townLife.f13276bd", "是的，那正是日语有趣又关键的地方。")
                    ),
                    StoryChoice(
                        text: "先生のおかげで、少しずつ自信がついてきました。",
                        zh: L10n.tr("townLife.c8aec3cc", "多亏了老师，我渐渐有信心了。"),
                        reply: "それは何よりです。毎日の積み重ねがちゃんと結果に出ていますよ。",
                        replyZh: L10n.tr("townLife.d836d6e3", "那再好不过了，每天的积累都实实在在体现在成果里了。")
                    )
                ),
                (
                    StoryChoice(
                        text: "例文があると、ニュアンスがぐっと分かりやすいです。",
                        zh: L10n.tr("townLife.83612b61", "有了例句之后，语感一下子就好懂多了。"),
                        reply: "いい気づきですね。言葉は文脈とセットで覚えるのが一番定着しますよ。",
                        replyZh: L10n.tr("townLife.ef42a8fc", "很好的体会，词汇结合语境一起记最牢固哦。")
                    ),
                    StoryChoice(
                        text: "家に帰ったら、声に出して練習してみます。",
                        zh: L10n.tr("townLife.4263697a", "回家之后我出声多练习几遍。"),
                        reply: "素晴らしい習慣です！口を動かすと、とっさの会話でも自然に出てきますよ。",
                        replyZh: L10n.tr("townLife.e2d4db72", "非常棒的习惯！多开口练，临时对话时也能脱口而出。")
                    )
                ),
                (
                    StoryChoice(
                        text: "クラスのみんなとも、この言い方を使ってみますね。",
                        zh: L10n.tr("townLife.39db7ede", "我也和班上的同学试着用用这个说法。"),
                        reply: "ぜひそうしてください。実際に誰かに伝えてこそ生きた日本語になります。",
                        replyZh: L10n.tr("townLife.d242a8b2", "请务必试试，真正用来交流才会变成活的日语。")
                    ),
                    StoryChoice(
                        text: "次はもっとスムーズに答えられるように頑張ります。",
                        zh: L10n.tr("townLife.f37c118c", "下次我会努力回答得更流畅。"),
                        reply: "その前向きさが何よりの武器ですよ。期待しています。",
                        replyZh: L10n.tr("townLife.218f1504", "这份积极心态就是最好的武器，我很期待。")
                    )
                ),
            ]
        case "haru":
            return [
                (
                    StoryChoice(
                        text: "ハルくん、いつも元気でこっちまで楽しくなるよ！",
                        zh: L10n.tr("townLife.30831d75", "阳翔你总是这么有活力，连我都开心起来了！"),
                        reply: "マジっすか！？へへ、そう言われるとシフト頑張れちゃうなー！",
                        replyZh: L10n.tr("townLife.e8e58a5a", "真的假的！？嘿嘿，被你这么夸我打工更有干劲啦！")
                    ),
                    StoryChoice(
                        text: "コンビニって意外と覚えるフレーズが多いね。",
                        zh: L10n.tr("townLife.025489c6", "便利店意外地有很多要记的常用语呢。"),
                        reply: "ね！でも一回慣れちゃえば、どこの店でも使えるから超便利っすよ！",
                        replyZh: L10n.tr("townLife.4e3aa558", "对吧！不过习惯一次之后去哪家店都能用，超方便的！")
                    )
                ),
                (
                    StoryChoice(
                        text: "おすすめがあったら、また教えてね。",
                        zh: L10n.tr("townLife.81f84fb0", "有推荐的新品记得再告诉我哦。"),
                        reply: "任せてください！新作入ったら真っ先に教えますぜ！",
                        replyZh: L10n.tr("townLife.b3a82874", "包在我身上！一上新品我第一时间告诉你！")
                    ),
                    StoryChoice(
                        text: "よし、次からは迷わず言えそう！",
                        zh: L10n.tr("townLife.1bcf3c1e", "好，下次应该能毫不犹豫地说出来了！"),
                        reply: "その意気っす！レジ前でもうビビらなくて大丈夫だね！",
                        replyZh: L10n.tr("townLife.7bde5ac8", "就是这股劲！以后在收银台前再也不用发怵啦！")
                    )
                ),
                (
                    StoryChoice(
                        text: "店員さんのスピードについていくの、ちょっと面白いね。",
                        zh: L10n.tr("townLife.487a76bb", "跟上店员的语速节奏，其实还挺有意思的。"),
                        reply: "おおっ、それ楽しめるならもう上級者っすよ！リズム感バッチリ！",
                        replyZh: L10n.tr("townLife.a708829d", "哦哦，能享受这个节奏的话已经是高手啦！节奏感满分！")
                    ),
                    StoryChoice(
                        text: "バイトの裏話とかも、今度聞かせてよ。",
                        zh: L10n.tr("townLife.ea13fb90", "下次也跟我讲讲便利店打工的幕后趣事吧。"),
                        reply: "いいっすよー！深夜シフトの面白い話、山ほどありますぜ！",
                        replyZh: L10n.tr("townLife.591fa81e", "好呀！深夜班的趣事我有一大堆呢！")
                    )
                ),
                (
                    StoryChoice(
                        text: "困った時にハルくんがいると心強いな。",
                        zh: L10n.tr("townLife.56353175", "遇到不懂的时候有阳翔在真让人踏实。"),
                        reply: "へへ、そう言ってもらえるのが一番嬉しいっす！いつでも寄ってね！",
                        replyZh: L10n.tr("townLife.f78c5708", "嘿嘿，听你这么说最开心了！随时过来逛哦！")
                    ),
                    StoryChoice(
                        text: "日本のコンビニ、本当に何でもできてすごいね。",
                        zh: L10n.tr("townLife.9d39c9b1", "日本的便利店真的什么都能办，太厉害了。"),
                        reply: "でしょ！？使いこなせたら生活レベル一気に上がるっすよ！",
                        replyZh: L10n.tr("townLife.ca9780c8", "是吧！？摸熟了的话生活便利度瞬间飙升！")
                    )
                ),
            ]
        case "gen":
            return [
                (
                    StoryChoice(
                        text: "源さんのお店の雰囲気、すごく落ち着きます。",
                        zh: L10n.tr("townLife.02d61b79", "源大叔店里的氛围让人感觉特别安心。"),
                        reply: "ははっ、そいつは何よりだ。腹が減ったらいつでも帰ってきな。",
                        replyZh: L10n.tr("townLife.2fe6dd6b", "哈哈，那比什么都好。饿了随时回来吃。")
                    ),
                    StoryChoice(
                        text: "メニューの名前、やっと少しずつ読めてきました！",
                        zh: L10n.tr("townLife.4985e98b", "菜单上的菜名，总算一点点能看懂了！"),
                        reply: "おう、食い物の名前から覚えるのが一番早いんだぜ。",
                        replyZh: L10n.tr("townLife.5e033f9c", "噢，从吃的名字开始记是最快的嘛。")
                    )
                ),
                (
                    StoryChoice(
                        text: "今度、常連さんみたいに注文してみたいです。",
                        zh: L10n.tr("townLife.2da64539", "下次我想像老顾客一样帅气地点单。"),
                        reply: "いいじゃねえか！その時は俺もとびきりの一品を出してやるよ。",
                        replyZh: L10n.tr("townLife.d51c6542", "挺好啊！到时候我也给你端上最拿手的一道菜。")
                    ),
                    StoryChoice(
                        text: "日本の定食って、本当に奥が深いですね。",
                        zh: L10n.tr("townLife.3b15783c", "日本的定食文化真讲究呀。"),
                        reply: "だろ？一汁三菜ってやつは、毎日食っても飽きねえんだ。",
                        replyZh: L10n.tr("townLife.557a4e11", "是吧？一汤三菜这东西，天天吃也吃不腻。")
                    )
                ),
                (
                    StoryChoice(
                        text: "いい匂いがして、お腹が空いてきました。",
                        zh: L10n.tr("townLife.e4bffa43", "闻到好香的味道，肚子都饿起来了。"),
                        reply: "へっ、腹が減るのは元気な証拠だ。たっぷり食ってきな！",
                        replyZh: L10n.tr("townLife.ae50d710", "嘿，会饿说明身子硬朗，尽管敞开吃！")
                    ),
                    StoryChoice(
                        text: "苦手な食材の伝え方も、ちゃんと覚えておきたいです。",
                        zh: L10n.tr("townLife.bd7a9bc1", "怎么表达忌口我也想好好记住。"),
                        reply: "そりゃ大事だ。遠慮せず言ってくれた方が、作る側も助かるんだぜ。",
                        replyZh: L10n.tr("townLife.e6724f4c", "那可重要，别客气直说出来，做菜的人也省心。")
                    )
                ),
                (
                    StoryChoice(
                        text: "源さんの料理、どれも本当に美味しいです！",
                        zh: L10n.tr("townLife.043acc4b", "源大叔做的菜每道都真的超好吃！"),
                        reply: "照れるじゃねえか…よし、味噌汁もう一杯サービスだ！",
                        replyZh: L10n.tr("townLife.fbf516a9", "怪让人不好意思的…行，再送你一碗味噌汤！")
                    ),
                    StoryChoice(
                        text: "次は友達も連れてきていいですか？",
                        zh: L10n.tr("townLife.cb9f2312", "下次能带朋友一起来吃吗？"),
                        reply: "おう、大歓迎だ！賑やかな方が飯もうまいからな。",
                        replyZh: L10n.tr("townLife.d5cb6e0a", "噢，热烈欢迎！热热闹闹的吃饭才更香嘛。")
                    )
                ),
            ]
        case "sakurai":
            return [
                (
                    StoryChoice(
                        text: "分かりやすく案内していただき、ありがとうございます。",
                        zh: L10n.tr("townLife.894c93ad", "非常感谢您这么清楚的指引。"),
                        reply: "いえいえ、とんでもないです。初めての手続きは誰でも緊張しますからね。",
                        replyZh: L10n.tr("townLife.42456ebb", "哪里哪里，别客气。第一次办手续谁都会紧张的。")
                    ),
                    StoryChoice(
                        text: "書類の言葉は少し難しいですが、勉強になります。",
                        zh: L10n.tr("townLife.06bbace5", "虽然文件的用词有点难，但学到不少东西。"),
                        reply: "お役所言葉は堅いですものね。分からない所はいつでも噛み砕いて説明しますよ。",
                        replyZh: L10n.tr("townLife.e12335f6", "公文用语确实比较生硬呢，不懂的地方随时我来给您拆开讲。")
                    )
                ),
                (
                    StoryChoice(
                        text: "おかげで安心して手続きできそうです。",
                        zh: L10n.tr("townLife.7d79c61d", "多亏了您，感觉能放心办完手续了。"),
                        reply: "よかったです。不備がないよう一緒に確認しながら進めましょうね。",
                        replyZh: L10n.tr("townLife.2024da6e", "太好了，为了不出遗漏，我们一起核对着办吧。")
                    ),
                    StoryChoice(
                        text: "念のため、必要な持ち物をメモしておきますね。",
                        zh: L10n.tr("townLife.83501a25", "为了保险起见，我把要带的东西记下来。"),
                        reply: "素晴らしい心がけですね！準備万端なら窓口もすぐ終わりますよ。",
                        replyZh: L10n.tr("townLife.fa04279c", "这个习惯真好！准备充分的话窗口很快就能办完哦。")
                    )
                ),
                (
                    StoryChoice(
                        text: "記入例があると、迷わずに書けて助かります。",
                        zh: L10n.tr("townLife.edf08e05", "有填写范例的话不会写错，帮大忙了。"),
                        reply: "ええ、窓口にも見本を置いていますので、いつでも見比べながら書いてくださいね。",
                        replyZh: L10n.tr("townLife.2cdf7de1", "是的，窗口也都放着样本，您随时对照着填就好。")
                    ),
                    StoryChoice(
                        text: "次からは一人でも手続きできそうな気がしてきました。",
                        zh: L10n.tr("townLife.d3b1439c", "感觉下次自己一个人也能来办手续了。"),
                        reply: "頼もしいですね！もし迷われたら、いつでもまた窓口へお越しください。",
                        replyZh: L10n.tr("townLife.a8bfac9f", "真可靠呢！万一拿不准，随时再来窗口找我们就行。")
                    )
                ),
                (
                    StoryChoice(
                        text: "桜井さんが丁寧に対応してくれて心強いです。",
                        zh: L10n.tr("townLife.0413bf38", "有樱井小姐这么耐心地接待，心里踏实多了。"),
                        reply: "そう言っていただけて嬉しいです。安心して暮らせるよう応援していますね。",
                        replyZh: L10n.tr("townLife.c1ee57e6", "听到您这么说我真开心，祝您在这里生活得安心顺利。")
                    ),
                    StoryChoice(
                        text: "期限がある手続きは、早めに済ませるようにします。",
                        zh: L10n.tr("townLife.176bcbee", "有期限的手续我会尽量早点办完。"),
                        reply: "はい、余裕を持って動かれるのが一番安心ですよ。お見事です。",
                        replyZh: L10n.tr("townLife.1a3cd641", "是的，留出余量去办最安心了，考虑得很周到。")
                    )
                ),
            ]
        case "gonda":
            return [
                (
                    StoryChoice(
                        text: "勉強になります！さっそく実践してみます。",
                        zh: L10n.tr("townLife.b378925e", "受教了！我马上付诸实践。"),
                        reply: "がはは！その行動力、まさに即戦力だな！期待してるぞ！",
                        replyZh: L10n.tr("townLife.c55a496c", "嘎哈哈！这行动力简直是即战力啊！看好你！")
                    ),
                    StoryChoice(
                        text: "敬語はまだ少し緊張しますが、気をつけます。",
                        zh: L10n.tr("townLife.233c8de6", "敬语我还是有点紧张，但我会注意的。"),
                        reply: "最初は誰でも噛むもんだ！大事なのは相手を敬う気持ちだからな。",
                        replyZh: L10n.tr("townLife.3b2bbe7e", "一开始谁都会咬舌头！重要的是尊敬对方的心意。")
                    )
                ),
                (
                    StoryChoice(
                        text: "部長のアドバイス、いつも具体的で助かります。",
                        zh: L10n.tr("townLife.1b6a2cbb", "部长的建议总是很具体，帮了大忙。"),
                        reply: "おう、現場の知恵ってやつだ！困ったらワシに相談しろよ！",
                        replyZh: L10n.tr("townLife.04926810", "噢，这叫一线经验！遇到困难尽管找我商量！")
                    ),
                    StoryChoice(
                        text: "なるほど、日本の職場のルールが見えてきました。",
                        zh: L10n.tr("townLife.85efc0e1", "原来如此，渐渐摸清日本职场的规矩了。"),
                        reply: "よしよし、コツさえ掴めばこっちのもんだ！",
                        replyZh: L10n.tr("townLife.c26a1906", "很好很好，只要抓住窍门就稳了！")
                    )
                ),
                (
                    StoryChoice(
                        text: "報連相のタイミング、しっかり意識していきます。",
                        zh: L10n.tr("townLife.7f48aae4", "我会牢牢注意报联商的时机的。"),
                        reply: "うむ、それができれば一人前だ！周囲からの信頼もグッと上がるぞ。",
                        replyZh: L10n.tr("townLife.ff74e963", "嗯，做到这点就算独当一面了！周围对你的信任也会直线上升。")
                    ),
                    StoryChoice(
                        text: "確認を怠らないように気を引き締めます。",
                        zh: L10n.tr("townLife.804fd35a", "我会打起精神，绝不疏忽确认环节。"),
                        reply: "いい姿勢だ！念には念を入れるのがデキる社会人の鉄則だな。",
                        replyZh: L10n.tr("townLife.0f8d7c11", "态度端正！慎之又慎正是靠谱职场人的铁律。")
                    )
                ),
                (
                    StoryChoice(
                        text: "部長のダジャレ、実はちょっと元気が出ます。",
                        zh: L10n.tr("townLife.b26b77e2", "部长的冷笑话，其实听完还挺提神的。"),
                        reply: "おおっ、分かるか！？よし、今度とっておきの新作を聞かせてやろう！",
                        replyZh: L10n.tr("townLife.73348204", "哦哦，你懂欣赏嘛！？好，下次讲个压箱底的新段子给你听！")
                    ),
                    StoryChoice(
                        text: "先輩方のやり方も見ながら、早く慣れたいです。",
                        zh: L10n.tr("townLife.ebd2672f", "我也想多看前辈们的做法，早点适应。"),
                        reply: "その向上心が素晴らしい！焦らず一歩ずつ力をつけていけよ！",
                        replyZh: L10n.tr("townLife.0503117d", "这份上进心太棒了！别急，一步一个脚印积累实力吧！")
                    )
                ),
            ]
        case "minami":
            return [
                (
                    StoryChoice(
                        text: "ミナミさんの提案、すごく参考になるよ！",
                        zh: L10n.tr("townLife.02136f12", "美波你的建议超有参考价值的！"),
                        reply: "えへへ、やったぁ☆買い物って一緒に選ぶと何倍も楽しいよね！",
                        replyZh: L10n.tr("townLife.fcad705e", "嘿嘿，太好啦☆买东西一起挑真的快乐翻倍呢！")
                    ),
                    StoryChoice(
                        text: "店員さんと話すの、前より緊張しなくなってきたかも。",
                        zh: L10n.tr("townLife.e60419ec", "跟店员说话，好像没以前那么紧张了。"),
                        reply: "おおっ、レベルアップじゃん☆その調子でどんどん話しかけちゃお！",
                        replyZh: L10n.tr("townLife.66f7b3eb", "哦哦，升级了嘛☆保持这势头多多开口搭话吧！")
                    )
                ),
                (
                    StoryChoice(
                        text: "お店でよく聞く表現、ちゃんと覚えておきたいな。",
                        zh: L10n.tr("townLife.4bff599e", "我想把店里常听到的表达好好记住。"),
                        reply: "いい心がけ〜☆知ってるとセールでも損しないからねっ！",
                        replyZh: L10n.tr("townLife.f284a1fc", "觉悟很高哦～☆懂这些的话打折季也不会吃亏！")
                    ),
                    StoryChoice(
                        text: "ちょっと迷うけど、じっくり選んでみるね。",
                        zh: L10n.tr("townLife.d6767833", "虽然有点纠结，但我仔细挑挑看。"),
                        reply: "うんうん、納得いくまで見てってね☆試着も大歓迎だよ〜！",
                        replyZh: L10n.tr("townLife.99d6c0d5", "嗯嗯，慢慢挑到满意为止☆试穿也超级欢迎哦～！")
                    )
                ),
                (
                    StoryChoice(
                        text: "色違いも気になってきちゃったな。",
                        zh: L10n.tr("townLife.a0cf7efb", "突然对其他颜色也有点心动了呢。"),
                        reply: "分かる〜！並べると全部可愛く見えちゃうよね☆鏡で合わせてみよ！",
                        replyZh: L10n.tr("townLife.c7e8885f", "我懂～！摆在一起每个都好好看☆拿去镜子前比比看吧！")
                    ),
                    StoryChoice(
                        text: "サイズ感って実際に着てみないと分からないね。",
                        zh: L10n.tr("townLife.eca71487", "尺码合不合身果然要亲自试穿才知道呢。"),
                        reply: "そうそう！ブランドによって違うから、試着室どんどん使ってね☆",
                        replyZh: L10n.tr("townLife.8d86fd16", "对对！不同牌子版型不一样，试衣间尽管随便用哦☆")
                    )
                ),
                (
                    StoryChoice(
                        text: "ミナミさんと話すと、ショッピングがもっと楽しくなるよ。",
                        zh: L10n.tr("townLife.ae135e00", "和美波聊天，逛街变得更开心了。"),
                        reply: "きゃー嬉しい☆またいつでも遊びに来てね、待ってるよ〜！",
                        replyZh: L10n.tr("townLife.e895c52d", "呀好开心☆以后随时再来玩哦，我等着你～！")
                    ),
                    StoryChoice(
                        text: "予算も考えながら、賢くお買い物したいな。",
                        zh: L10n.tr("townLife.8cd9b277", "我想兼顾预算，精明地买东西。"),
                        reply: "えらいっ☆ポイントカードとセールを組み合わせるのが最強だよ！",
                        replyZh: L10n.tr("townLife.8f534685", "真棒☆积分卡加上打折季组合起来才是最强攻略哦！")
                    )
                ),
            ]
        case "shizuku":
            return [
                (
                    StoryChoice(
                        text: "丁寧に聞いてくれて、少しホッとしました。",
                        zh: L10n.tr("townLife.0f5596c9", "听你这么耐心询问，我稍微松了口气。"),
                        reply: "…よかった。無理に我慢しないで、辛い時はすぐ伝えてね。",
                        replyZh: L10n.tr("townLife.b7206ac2", "…那就好。别硬撑，难受的时候马上说出来。")
                    ),
                    StoryChoice(
                        text: "体のことを日本語で説明するの、大事ですね。",
                        zh: L10n.tr("townLife.488ebeb2", "用日语说清楚身体状况真的很重要呢。"),
                        reply: "…ええ、いざという時の安心につながるわ。少しずつ覚えておきましょう。",
                        replyZh: L10n.tr("townLife.c0052f21", "…嗯，关键时刻能让人安心。一点点记住吧。")
                    )
                ),
                (
                    StoryChoice(
                        text: "雫さんがいると、病院でも安心できます。",
                        zh: L10n.tr("townLife.57d89167", "有雫在的话，来医院也能安心不少。"),
                        reply: "…大げさね。でも、そう思ってもらえるなら嬉しいわ。",
                        replyZh: L10n.tr("townLife.5e3a9740", "…真夸张。不过，你能这么想我挺高兴的。")
                    ),
                    StoryChoice(
                        text: "ちゃんと体調管理にも気をつけますね。",
                        zh: L10n.tr("townLife.7c132f49", "我也会好好注意身体健康管理的。"),
                        reply: "…その言葉、忘れないでね。休むのも勉強のうちよ。",
                        replyZh: L10n.tr("townLife.74a03a88", "…别忘了你说的这话。好好休息也是学习的一部分。")
                    )
                ),
                (
                    StoryChoice(
                        text: "薬の飲み方も、間違えないよう確認しておきます。",
                        zh: L10n.tr("townLife.d30992b6", "吃药的方法我也会确认清楚不搞错。"),
                        reply: "…ええ、それが一番大切。分からない時は薬局でも遠慮なく聞いてね。",
                        replyZh: L10n.tr("townLife.75518e9a", "…嗯，那是最重要的。有不懂的在药房也别客气直接问。")
                    ),
                    StoryChoice(
                        text: "症状をメモしてくると、落ち着いて話せますね。",
                        zh: L10n.tr("townLife.3d4ce6f7", "提前把症状记下来，说的时候就能更镇定呢。"),
                        reply: "…賢いやり方ね。緊張すると忘れがちだから、とても助かるわ。",
                        replyZh: L10n.tr("townLife.82c2b057", "…很聪明的做法。一紧张就容易忘，这样帮大忙了。")
                    )
                ),
                (
                    StoryChoice(
                        text: "おかげで病院への不安がずいぶん減りました。",
                        zh: L10n.tr("townLife.4c200c35", "多亏了您，对去医院的不安减少了很多。"),
                        reply: "…そう。健康が一番だけど、何かあったらいつでも頼っていいのよ。",
                        replyZh: L10n.tr("townLife.702321ac", "…这样啊。健康当然最重要，但有事随时可以来找我。")
                    ),
                    StoryChoice(
                        text: "今日は早めに帰ってゆっくり休みます。",
                        zh: L10n.tr("townLife.98c7e470", "今天早点回去好好休息。"),
                        reply: "…それが一番の薬よ。お大事にね。",
                        replyZh: L10n.tr("townLife.6afb98f6", "…那就是最好的良药，多保重。")
                    )
                ),
            ]
        default:
            return [
                (
                    StoryChoice(
                        text: "ありがとう、とても分かりやすいです！",
                        zh: L10n.tr("townLife.d6b11244", "谢谢，非常清楚易懂！"),
                        reply: "どういたしまして！また何でも聞いてくださいね。",
                        replyZh: L10n.tr("townLife.8a629e4d", "不客气！有什么问题随时问哦。")
                    ),
                    StoryChoice(
                        text: "少しずつ慣れていきたいです。",
                        zh: L10n.tr("townLife.c4df51cb", "我想一点点习惯起来。"),
                        reply: "ええ、そのペースで大丈夫ですよ。",
                        replyZh: L10n.tr("townLife.b0f52512", "嗯，按这个节奏就很好哦。")
                    )
                ),
                (
                    StoryChoice(
                        text: "メモしておきます、助かりました。",
                        zh: L10n.tr("townLife.0468f6e3", "我记下来，帮大忙了。"),
                        reply: "お役に立ててよかったです！",
                        replyZh: L10n.tr("townLife.6eab1658", "能帮上忙太好了！")
                    ),
                    StoryChoice(
                        text: "なるほど、いい勉強になりました。",
                        zh: L10n.tr("townLife.5f1dce77", "原来如此，学到了不少。"),
                        reply: "またいつでも話しましょうね。",
                        replyZh: L10n.tr("townLife.fdf5d47d", "以后随时再聊哦。")
                    )
                ),
            ]
        }
    }
}
