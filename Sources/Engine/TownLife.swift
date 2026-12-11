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
        case .dawn: return "清晨"
        case .day: return "白天"
        case .dusk: return "傍晚"
        case .night: return "夜晚"
        }
    }

    static func status(for townie: Townie, date: Date = Date()) -> NPCPhaseStatus {
        let phase = realPhase(date: date)
        let table: [String: [DayPhase: NPCPhaseStatus]] = [
            "kotone": [
                .dawn:  NPCPhaseStatus(badge: "🍳 煎玉子烧中", line: Line("おはよ！朝ごはんできたで、冷めんうちに食べや", "早安！早饭做好啦，趁热吃吧")),
                .day:   NPCPhaseStatus(badge: "🧺 晒被子中",   line: Line("ええ天気やなぁ。洗濯物もすぐ乾きそうやわ", "天气真好呀，洗好的衣服很快就能干")),
                .dusk:  NPCPhaseStatus(badge: "🛒 买晚饭菜中", line: Line("おかえり！今晩は肉じゃがにしよか思うてんねん", "回来啦！今晚打算做土豆炖肉哦")),
                .night: NPCPhaseStatus(badge: "🍵 泡焙茶中",   line: Line("今日も一日お疲れさん。ちょっとだけ復習して寝よな", "今天一天辛苦啦，稍微复习一下就睡吧")),
            ],
            "chiyo": [
                .dawn:  NPCPhaseStatus(badge: "🪴 浇花中",     line: Line("あら、早起きね。朝顔がきれいに咲いたのよ", "哎呀起得真早呢，牵牛花开得可好看了")),
                .day:   NPCPhaseStatus(badge: "📋 整理回览板", line: Line("こんにちは。町内会のお知らせ、見ておいてね", "你好呀，町内会的通知记得看一下哦")),
                .dusk:  NPCPhaseStatus(badge: "🍡 烤仙贝中",   line: Line("夕方になると涼しいわね。お茶でも飲んでいく？", "傍晚凉快多了呢，要不要喝杯茶再走？")),
                .night: NPCPhaseStatus(badge: "🧶 织毛衣中",   line: Line("夜は冷えるから、無理せず暖かくしてね", "夜里凉，别太勉强，注意保暖哦")),
            ],
            "shiraishi": [
                .dawn:  NPCPhaseStatus(badge: "☕️ 备课中",     line: Line("おはようございます。朝の頭が一番記憶に残りますよ", "早上好，清晨头脑最清醒，记东西最牢")),
                .day:   NPCPhaseStatus(badge: "📖 讲课中",     line: Line("ちょうどいいタイミングです。今日の単元に入りましょう", "来得正好，我们进入今天的单元吧")),
                .dusk:  NPCPhaseStatus(badge: "🖍 批作业中",   line: Line("放課後ですね。分からない所があれば職員室へどうぞ", "放学了呢，有不懂的地方随时来教员室")),
                .night: NPCPhaseStatus(badge: "📚 整理讲义",   line: Line("夜遅くまで熱心ですね。あと一単元で終わりにしましょう", "这么晚还这么用功，再学一个单元就休息吧")),
            ],
            "haru": [
                .dawn:  NPCPhaseStatus(badge: "🍙 摆饭团中",   line: Line("おはようっす！できたてのツナマヨ、今並べたとこ！", "早呀！刚到的金枪鱼蛋黄酱饭团刚摆上架！")),
                .day:   NPCPhaseStatus(badge: "📦 补货中",     line: Line("いらっしゃいませー！昼の弁当ラッシュ終わったぜ", "欢迎光临！午间便当高峰刚忙完")),
                .dusk:  NPCPhaseStatus(badge: "🍗 炸鸡块中",   line: Line("お疲れっす！夕方の揚げ物、今ちょうど揚がったよ", "辛苦啦！傍晚的炸鸡块刚出锅哦")),
                .night: NPCPhaseStatus(badge: "🌙 夜班值守",   line: Line("おっ、夜食買いに来た？俺もこれから夜勤がんばるぜ", "哦，来买夜宵的？我夜班也要加油啦")),
            ],
            "gen": [
                .dawn:  NPCPhaseStatus(badge: "🐟 市场进货中", line: Line("おはようさん！今朝はいい鯖が入ったぜ", "早啊！今早进到了好鲭鱼")),
                .day:   NPCPhaseStatus(badge: "🍜 午市备料",   line: Line("らっしゃい！昼定食、ご飯おかわり自由だぞ", "欢迎！午市定食米饭免费续哦")),
                .dusk:  NPCPhaseStatus(badge: "🏮 挂暖帘中",   line: Line("ちょうど夜の部を開けるとこだ。寄ってけよ", "正准备开晚市呢，进来坐坐吧")),
                .night: NPCPhaseStatus(badge: "🍶 擦吧台中",   line: Line("今日もよく頑張ったな。あったかい味噌汁でも飲むか", "今天也挺努力嘛，喝碗热味噌汤不？")),
            ],
            "sakurai": [
                .dawn:  NPCPhaseStatus(badge: "🗂 整理窗口",   line: Line("おはようございます。開庁前の準備をしていますよ", "早上好，正在做开门前的准备工作哦")),
                .day:   NPCPhaseStatus(badge: "🪪 窗口受理中", line: Line("こんにちは。本日のお手続き、丁寧にご案内しますね", "您好，今天的手续我来为您细心指引")),
                .dusk:  NPCPhaseStatus(badge: "📝 归档文件中", line: Line("窓口もそろそろ落ち着く時間です。お疲れさまでした", "窗口也快清闲下来了，您辛苦了")),
                .night: NPCPhaseStatus(badge: "🏡 下班散步",   line: Line("こんばんは。帰りに駅前で本を買ってきたんですよ", "晚上好，下班顺路在车站前买了本书呢")),
            ],
            "gonda": [
                .dawn:  NPCPhaseStatus(badge: "🚃 通勤看报",   line: Line("おはよう！満員電車を乗り切っただけで立派な社会人だ", "早！能挤过早高峰电车就已经是合格的社会人了")),
                .day:   NPCPhaseStatus(badge: "📊 开晨会中",   line: Line("よし、今日も報連相をビシッと決めていこう！", "好，今天也要把报联商干脆利落地做好！")),
                .dusk:  NPCPhaseStatus(badge: "🍻 约烧鸟中",   line: Line("定時だ！一仕事終えたら、軽く一杯どうだ？", "下班时间到！忙完这一阵去喝一杯怎么样？")),
                .night: NPCPhaseStatus(badge: "👔 熨衬衫中",   line: Line("おお、夜まで勉強とは感心だな。明日に響かん程度にな", "哦，学到这么晚真让人佩服，别影响明天精神就行")),
            ],
            "minami": [
                .dawn:  NPCPhaseStatus(badge: "✨ 整理橱窗",   line: Line("おはよ☆開店前にディスプレイ替えてるんだ〜", "早安☆开店前正在换橱窗陈列呢～")),
                .day:   NPCPhaseStatus(badge: "🛍 接待顾客中", line: Line("いらっしゃいませ☆今日の新作、めっちゃ可愛いよ！", "欢迎光临☆今天的新款超可爱哦！")),
                .dusk:  NPCPhaseStatus(badge: "🏷 换特价签",   line: Line("夕方のタイムセール始まるよ☆一緒にチェックしよ！", "傍晚限时特卖开始啦☆一起来看看！")),
                .night: NPCPhaseStatus(badge: "📱 刷穿搭中",   line: Line("こんばんは☆寝る前にちょっとだけ単語見よっか", "晚上好☆睡前稍微看几个单词吧")),
            ],
            "shizuku": [
                .dawn:  NPCPhaseStatus(badge: "🩺 交接早班",   line: Line("…おはよう。朝はちゃんと水分とった？", "…早安。早上好好喝水了吗？")),
                .day:   NPCPhaseStatus(badge: "💉 门诊值班中", line: Line("午前診の合間よ。今のうちに少し進めておきましょう", "上午门诊的空档，趁现在推进一点吧")),
                .dusk:  NPCPhaseStatus(badge: "📋 核对病历",   line: Line("夕方ね。目が疲れたら、少し遠くを見るといいわ", "傍晚了呢，眼睛累了就看看远处")),
                .night: NPCPhaseStatus(badge: "🌙 夜班巡房",   line: Line("…まだ起きてるの？夜更かしは体に毒よ。ほどほどにね", "…还没睡吗？熬夜伤身，适可而止哦")),
            ],
        ]
        if let hit = table[townie.id]?[phase] { return hit }
        return NPCPhaseStatus(badge: "🏮 在镇上", line: townie.greet.first ?? Line("こんにちは", "你好"))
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
        case .visit: return "初访"
        case .regular: return "常客"
        case .graduate: return "结业"
        }
    }
    var stamp: String {
        switch self {
        case .visit: return "初訪"
        case .regular: return "常連"
        case .graduate: return "結業"
        }
    }
    var hint: String {
        switch self {
        case .visit: return "该场景学习进度达到 10%"
        case .regular: return "该场景学习进度达到 50%"
        case .graduate: return "通过该场景的结业考"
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
        CameoEvent(id: "c1a", scene: 1, visitorId: "chiyo", title: "隔壁送来的手作大福", lines: [
            CameoLine(speakerId: "chiyo", ja: "コトネちゃん、豆大福を作りすぎちゃってね。おすそ分けよ。", zh: "琴音呀，豆大福做多了，分你们一点。"),
            CameoLine(speakerId: "kotone", ja: "わあ、千代さんありがとう！ちょうどお茶淹れたとこやねん。", zh: "哇，谢谢千代奶奶！正好刚泡好茶呢。"),
            CameoLine(speakerId: "chiyo", ja: "勉強の合間に食べてね。甘いものは頭にいいのよ。", zh: "学习间隙吃吧，甜食对脑子好哦。"),
        ]),
        CameoEvent(id: "c1b", scene: 1, visitorId: "haru", title: "顺路送来的便利店新品", lines: [
            CameoLine(speakerId: "haru", ja: "コトネさん、バイト帰りに新作プリン持ってきたっす！", zh: "琴音姐，打工回来的路上带了新款布丁！"),
            CameoLine(speakerId: "kotone", ja: "気が利くやんハル！冷蔵庫入れとくから、あんたも食べてき。", zh: "阳翔真机灵！我放冰箱了，你也吃一个再走。"),
        ]),

        // 2 邻居 (chiyo)
        CameoEvent(id: "c2a", scene: 2, visitorId: "sakurai", title: "町内会与市役所の联络", lines: [
            CameoLine(speakerId: "sakurai", ja: "千代さん、来月の防災訓練のチラシをお持ちしました。", zh: "千代奶奶，我把下个月防灾演练的传单送来了。"),
            CameoLine(speakerId: "chiyo", ja: "まあご丁寧にありがとう。すぐ回覧板に挟んでおくわね。", zh: "哎呀真周到，谢谢你。我马上夹进回览板里。"),
        ]),
        CameoEvent(id: "c2b", scene: 2, visitorId: "gen", title: "源大叔送来的大根", lines: [
            CameoLine(speakerId: "gen", ja: "千代さん、仕入れで大根が余っちまってな。煮物にでも使いな。", zh: "千代奶奶，进货时白萝卜多出来了，拿去炖菜吧。"),
            CameoLine(speakerId: "chiyo", ja: "立派な大根ね！今夜はぶり大根にしようかしら。", zh: "好水灵的萝卜！今晚就做鰤鱼炖萝卜吧。"),
        ]),

        // 3 学校 (shiraishi)
        CameoEvent(id: "c3a", scene: 3, visitorId: "gonda", title: "权田部长的职场讲座邀请", lines: [
            CameoLine(speakerId: "gonda", ja: "白石先生！来週のビジネスマナー講座、ワシに任せてくれ！", zh: "白石老师！下周的商务礼仪讲座就交给我吧！"),
            CameoLine(speakerId: "shiraishi", ja: "ありがたいのですが…ダジャレは三回までにしてくださいね。", zh: "非常感谢…但冷笑话请控制在三次以内。"),
            CameoLine(speakerId: "gonda", ja: "ははは、三回も言っていいのか！腕が鳴るな！", zh: "哈哈哈，居然可以说三次！我手痒啦！"),
        ]),
        CameoEvent(id: "c3b", scene: 3, visitorId: "minami", title: "路过校门的美波", lines: [
            CameoLine(speakerId: "minami", ja: "あ、白石先生！校庭の桜、もうつぼみが膨らんでるね☆", zh: "啊，白石老师！操场的樱花已经鼓花苞啦☆"),
            CameoLine(speakerId: "shiraishi", ja: "よく気づきましたね。季節の言葉も一緒に覚えておきましょう。", zh: "观察得很细心嘛。顺便把季节相关的词汇也记住吧。"),
        ]),

        // 4 便利店 (haru)
        CameoEvent(id: "c4a", scene: 4, visitorId: "shizuku", title: "夜班前的咖啡补给", lines: [
            CameoLine(speakerId: "shizuku", ja: "…ブラックコーヒーを一つ。これから夜勤なの。", zh: "…要一杯黑咖啡。等会儿上夜班。"),
            CameoLine(speakerId: "haru", ja: "雫さんお疲れっす！ホットですね、あったかい肉まんもどうすか？", zh: "雫姐辛苦啦！热的吧，要不要再来个热肉包？"),
            CameoLine(speakerId: "shizuku", ja: "…じゃあ、一つだけ。ありがとう。", zh: "…那就来一个吧。谢谢。"),
        ]),
        CameoEvent(id: "c4b", scene: 4, visitorId: "gonda", title: "下班顺路买杂志的部长", lines: [
            CameoLine(speakerId: "gonda", ja: "ハルくん、このビジネス誌と缶コーヒーを頼むよ。", zh: "阳翔，帮我结一下这本商业杂志和罐装咖啡。"),
            CameoLine(speakerId: "haru", ja: "毎度ありっす！袋はご利用になりますか？", zh: "承蒙惠顾！请问需要购物袋吗？"),
        ]),

        // 5 餐厅 (gen)
        CameoEvent(id: "c5a", scene: 5, visitorId: "gonda", title: "午休常客权田部长", lines: [
            CameoLine(speakerId: "gonda", ja: "源さん、いつもの生姜焼き定食！ご飯は普通盛りでな。", zh: "源大叔，老样子姜汁烧肉定食！米饭中份就行。"),
            CameoLine(speakerId: "gen", ja: "あいよ！健康診断が近いんだろ、野菜も多めに盛っとくぜ。", zh: "好咧！快体检了吧，蔬菜给你多添点。"),
        ]),
        CameoEvent(id: "c5b", scene: 5, visitorId: "kotone", title: "来偷师秘诀的琴音", lines: [
            CameoLine(speakerId: "kotone", ja: "源さん、ここの出汁って昆布と鰹節どっちが多めなん？", zh: "源大叔，你家高汤是昆布放得多还是木鱼花多呀？"),
            CameoLine(speakerId: "gen", ja: "へっ、企業秘密だ。…まあ、強火で煮立たせないのがコツだな。", zh: "嘿，商业机密。…不过诀窍是别开大火煮沸。"),
        ]),

        // 6 役所 (sakurai)
        CameoEvent(id: "c6a", scene: 6, visitorId: "haru", title: "第一次办住民票的阳翔", lines: [
            CameoLine(speakerId: "haru", ja: "あの、バイト先に提出する住民票ってここで取れますか？", zh: "那个，要交给打工地方的住民票是在这儿办吗？"),
            CameoLine(speakerId: "sakurai", ja: "はい、こちらの申請書にご記入くださいね。すぐお出しできますよ。", zh: "是的，请填写这张申请表，很快就能办好哦。"),
        ]),
        CameoEvent(id: "c6b", scene: 6, visitorId: "minami", title: "来问市民讲座的美波", lines: [
            CameoLine(speakerId: "minami", ja: "桜井さん、市民ホールの展示会って申し込みまだ間に合う？☆", zh: "樱井小姐，市民大厅的展览会现在报名还来得及吗？☆"),
            CameoLine(speakerId: "sakurai", ja: "はい、今週の金曜日まで受け付けていますよ。ご案内しますね。", zh: "来得及，本周五前都可以受理，我来帮您办理吧。"),
        ]),

        // 7 公司 (gonda)
        CameoEvent(id: "c7a", scene: 7, visitorId: "shiraishi", title: "来访的日语顾问白石老师", lines: [
            CameoLine(speakerId: "shiraishi", ja: "権田部長、海外支社向けの案内文、表現を整えておきました。", zh: "权田部长，发往海外分公司的通知文案我已经润色好了。"),
            CameoLine(speakerId: "gonda", ja: "おお、助かるよ先生！さすがプロの日本語だな。", zh: "哦，帮大忙了老师！不愧是专业日语水准。"),
        ]),
        CameoEvent(id: "c7b", scene: 7, visitorId: "sakurai", title: "市役所的地域合作拜访", lines: [
            CameoLine(speakerId: "sakurai", ja: "権田部長、商店街イベントの協賛の件でご相談に伺いました。", zh: "权田部长，关于商店街活动赞助的事特来拜访。"),
            CameoLine(speakerId: "gonda", ja: "もちろん協力するとも！言の葉町のためなら一肌脱ぐぞ！", zh: "当然配合！为了言の葉町我义不容辞！"),
        ]),

        // 8 商场 (minami)
        CameoEvent(id: "c8a", scene: 8, visitorId: "kotone", title: "陪逛换季外套的琴音", lines: [
            CameoLine(speakerId: "kotone", ja: "ミナミちゃん、軽くて動きやすい春コートある？", zh: "美波，有没有轻便好活动的春装外套呀？"),
            CameoLine(speakerId: "minami", ja: "あるよ〜☆このベージュ、コトネさんの雰囲気に絶対似合う！", zh: "有哦～☆这件米色的绝对超配琴音姐的气质！"),
        ]),
        CameoEvent(id: "c8b", scene: 8, visitorId: "shizuku", title: "难得休假逛街的雫", lines: [
            CameoLine(speakerId: "shizuku", ja: "…静かな色のカーディガンを探してるんだけど。", zh: "…我想找一件素色一点的开衫。"),
            CameoLine(speakerId: "minami", ja: "雫さんいらっしゃい☆肌触りバツグンのネイビーがあるよ！", zh: "雫姐欢迎☆有件手感超棒的藏青色哦！"),
        ]),

        // 9 医院 (shizuku)
        CameoEvent(id: "c9a", scene: 9, visitorId: "chiyo", title: "来做定期体检的千代奶奶", lines: [
            CameoLine(speakerId: "chiyo", ja: "雫さん、今日も血圧測ってもらおうと思って来たわ。", zh: "雫呀，我今天又来请你帮我量血压啦。"),
            CameoLine(speakerId: "shizuku", ja: "はい、座って楽にして。…数値も安定してて問題ないわよ。", zh: "好，请坐下放松。…数值很稳，没问题。"),
        ]),
        CameoEvent(id: "c9b", scene: 9, visitorId: "gen", title: "来拿健检报告的源大叔", lines: [
            CameoLine(speakerId: "gen", ja: "雫ちゃん、検査の結果どうだった？俺はまだ現役だろ？", zh: "小雫，体检结果咋样？我身子骨还硬朗吧？"),
            CameoLine(speakerId: "shizuku", ja: "…塩分だけ少し控えめにね。お店の味見のしすぎよ。", zh: "…盐分稍微控制一下就好，店里试菜别试太多。"),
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
        TownBulletin(id: "b01", scene: 1, senderId: "kotone", tag: "家事メモ", title: "换季晒被子好天气",
                     ja: "今日は湿度が低くて絶好の布団干し日和やで。午前中のうちにベランダへ！",
                     zh: "今天湿度低，正是晒被子的绝佳天气，趁上午搬去阳台吧！",
                     phrase: "〜日和（びより）", phraseZh: "适合做……的好天气"),
        TownBulletin(id: "b02", scene: 1, senderId: "kotone", tag: "晩ごはん", title: "今晚的关西风味菜单",
                     ja: "スーパーで安い牛すじ見つけたから、今夜はどて焼きにするで。お楽しみに！",
                     zh: "在超市买到了便宜牛筋，今晚做关西风味噌炖牛筋，敬请期待！",
                     phrase: "お楽しみに", phraseZh: "敬请期待"),
        TownBulletin(id: "b03", scene: 1, senderId: "kotone", tag: "暮らしの知恵", title: "电费账单小提醒",
                     ja: "エアコンのフィルター掃除したら効きが全然ちゃうで。月に一回やっとこな。",
                     zh: "清完空调滤网效果完全不一样，每个月记得清一次哦。",
                     phrase: "効きが違う", phraseZh: "效果截然不同"),
        TownBulletin(id: "b04", scene: 1, senderId: "kotone", tag: "週末予定", title: "周末大扫除宣言",
                     ja: "日曜の朝はみんなで玄関と台所をサッと片付けよな。終わったらケーキやで！",
                     zh: "周日早上大家一起快速收拾玄关和厨房，干完吃蛋糕！",
                     phrase: "サッと片付ける", phraseZh: "利索地收拾好"),

        // 邻居
        TownBulletin(id: "b05", scene: 2, senderId: "chiyo", tag: "町内お知らせ", title: "可燃垃圾投放提醒",
                     ja: "燃えるゴミは朝8時までに集積所へお出しくださいね。カラスよけネットも忘れずに。",
                     zh: "可燃垃圾请在早上8点前放到投放点，别忘了盖防乌鸦网哦。",
                     phrase: "〜までに", phraseZh: "在……（期限）之前"),
        TownBulletin(id: "b06", scene: 2, senderId: "chiyo", tag: "季節の便り", title: "公园紫阳花开了",
                     ja: "駅前公園の紫陽花が見頃を迎えましたよ。お散歩がてら眺めてみてくださいね。",
                     zh: "车站前公园的绣球花进入最佳观赏期啦，散步顺便去看看吧。",
                     phrase: "見頃を迎える", phraseZh: "迎来最佳观赏期"),
        TownBulletin(id: "b07", scene: 2, senderId: "chiyo", tag: "防災連絡", title: "防灾水粮定期检查",
                     ja: "非常用の水と懐中電灯の電池、半年に一度は点検しておくと安心ですよ。",
                     zh: "应急饮用水和手电筒电池每半年检查一次更安心哦。",
                     phrase: "〜ておくと安心", phraseZh: "提前做好……就放心了"),
        TownBulletin(id: "b08", scene: 2, senderId: "chiyo", tag: "町内会", title: "月底社区茶话会",
                     ja: "今月末の午後、公民館でお茶会を開きます。新しい方も気兼ねなくどうぞ。",
                     zh: "本月底下午在公民馆开茶话会，新搬来的朋友也请随意来玩。",
                     phrase: "気兼ねなく", phraseZh: "不必拘束、随意"),

        // 学校
        TownBulletin(id: "b09", scene: 3, senderId: "shiraishi", tag: "学習メモ", title: "听写小习惯",
                     ja: "毎日3分でも声に出して読むと、耳と口が同時に日本語に慣れてきますよ。",
                     zh: "哪怕每天出声读3分钟，耳朵和嘴巴也会同时习惯日语哦。",
                     phrase: "声に出して読む", phraseZh: "出声朗读"),
        TownBulletin(id: "b10", scene: 3, senderId: "shiraishi", tag: "学園だより", title: "图书馆新到读物",
                     ja: "図書室にやさしい日本語の短編集が入荷しました。多読の練習にぜひ活用してください。",
                     zh: "图书室新进了简明日语短篇集，欢迎拿来做多读练习。",
                     phrase: "ぜひ活用してください", phraseZh: "请务必加以利用"),
        TownBulletin(id: "b11", scene: 3, senderId: "shiraishi", tag: "試験対策", title: "易混助词小贴士",
                     ja: "「に」と「で」で迷ったら、動作が行われる場所かどうかを考えてみましょう。",
                     zh: "在「に」和「で」之间犹豫时，先想想是不是动作发生的场所。",
                     phrase: "〜で迷ったら", phraseZh: "如果在……上犹豫的话"),
        TownBulletin(id: "b12", scene: 3, senderId: "shiraishi", tag: "連絡事項", title: "自习室延长开放",
                     ja: "今週は自習室を夜8時まで開放しています。集中したい時に使ってください。",
                     zh: "本周自习室延长开放至晚上8点，想专心学习时欢迎来用。",
                     phrase: "〜まで開放する", phraseZh: "开放至……"),

        // 便利店
        TownBulletin(id: "b13", scene: 4, senderId: "haru", tag: "新商品", title: "季节限定抹茶甜点",
                     ja: "宇治抹茶シュークリームが本日から発売っす！売り切れ前にチェックしてね。",
                     zh: "宇治抹茶泡芙今天发售！卖完之前快来看看哦。",
                     phrase: "売り切れ前に", phraseZh: "在售罄之前"),
        TownBulletin(id: "b14", scene: 4, senderId: "haru", tag: "お得情報", title: "积分双倍日",
                     ja: "今日はアプリ会員ポイント2倍デー！おにぎりとお茶のセットがお得っすよ。",
                     zh: "今天是会员双倍积分日！饭团配茶套餐超划算。",
                     phrase: "お得（おとく）", phraseZh: "划算、实惠"),
        TownBulletin(id: "b15", scene: 4, senderId: "haru", tag: "サービス案内", title: "便利店也能寄快递",
                     ja: "宅急便の発送もレジで24時間受付中！送り状の書き方もサポートしますぜ。",
                     zh: "收银台24小时受理快递寄件！快递单怎么写也可以帮你看。",
                     phrase: "24時間受付中", phraseZh: "24小时受理中"),
        TownBulletin(id: "b16", scene: 4, senderId: "haru", tag: "深夜便り", title: "热乎乎关东煮回归",
                     ja: "夕方から冷えてきたんで、おでん鍋を仕込みました！大根とたまごがイチオシっす。",
                     zh: "傍晚变凉了，关东煮锅已经备好！最推荐萝卜和鸡蛋。",
                     phrase: "イチオシ", phraseZh: "最推荐、头号推荐"),

        // 餐厅
        TownBulletin(id: "b17", scene: 5, senderId: "gen", tag: "本日のおすすめ", title: "今日限定味噌煮鲭鱼",
                     ja: "脂の乗った鯖をじっくり煮込んだぜ。白飯が止まらなくなる味だ！",
                     zh: "肥美的鲭鱼慢火焖煮，下饭到停不下来！",
                     phrase: "脂が乗る", phraseZh: "（鱼肉）肥美多汁"),
        TownBulletin(id: "b18", scene: 5, senderId: "gen", tag: "店の案内", title: "午市大份免费",
                     ja: "平日ランチはご飯の大盛り無料だ。遠慮せず「大盛りで」と言ってくれな。",
                     zh: "工作日午市米饭免费加大份，别客气直接说「大盛りで」！",
                     phrase: "遠慮せず", phraseZh: "不要客气"),
        TownBulletin(id: "b19", scene: 5, senderId: "gen", tag: "料理の小話", title: "忌口请随时说明",
                     ja: "苦手な食材やアレルギーがあれば、注文のときに一言伝えてくれよな。",
                     zh: "有不吃的食材或过敏的话，点单时说一声就行。",
                     phrase: "一言伝える", phraseZh: "说一声、交代一句"),
        TownBulletin(id: "b20", scene: 5, senderId: "gen", tag: "定休日連絡", title: "本周三照常营业",
                     ja: "今週は水曜も休まず営業するぜ。仕事帰りに腹が減ったら寄ってけよ。",
                     zh: "本周三也不休息照常营业，下班饿了就进来吃口热的。",
                     phrase: "休まず営業する", phraseZh: "照常营业、不休业"),

        // 役所
        TownBulletin(id: "b21", scene: 6, senderId: "sakurai", tag: "手続き案内", title: "住民票也可便利店打印",
                     ja: "マイナンバーカードがあれば、コンビニのマルチコピー機でも住民票が発行できますよ。",
                     zh: "有个人编号卡的话，在便利店多功能复印机也能直接打印住民票哦。",
                     phrase: "発行できる", phraseZh: "可以开具、签发"),
        TownBulletin(id: "b22", scene: 6, senderId: "sakurai", tag: "窓口混雑情報", title: "周二周四上午最顺畅",
                     ja: "月曜と金曜は窓口が混み合います。お急ぎでなければ火・木の午前中がおすすめです。",
                     zh: "周一和周五窗口较忙，不着急的话推荐周二或周四上午来。",
                     phrase: "混み合う", phraseZh: "拥挤、排队人多"),
        TownBulletin(id: "b23", scene: 6, senderId: "sakurai", tag: "暮らしの支援", title: "多语种生活指南册",
                     ja: "市民課カウンターに生活ガイドブックをご用意しています。ご自由にお持ちください。",
                     zh: "市民课柜台备有生活指南手册，欢迎免费取阅。",
                     phrase: "ご自由にお持ちください", phraseZh: "请自由取阅"),
        TownBulletin(id: "b24", scene: 6, senderId: "sakurai", tag: "健康情報", title: "市民体检预约开放",
                     ja: "今年度の市民健康診断の予約受付が始まりました。同封の受診券をご確認くださいね。",
                     zh: "本年度市民体检预约开始了，请确认信封里的体检券哦。",
                     phrase: "予約受付が始まる", phraseZh: "开始接受预约"),

        // 公司
        TownBulletin(id: "b25", scene: 7, senderId: "gonda", tag: "職場メモ", title: "报联商黄金法则",
                     ja: "悪い報告ほど早めに上げるのが鉄則だ。早ければ早いほど手は打てるからな！",
                     zh: "坏消息越早汇报越是铁律，越早说越有办法补救！",
                     phrase: "手を打つ", phraseZh: "采取对策、补救"),
        TownBulletin(id: "b26", scene: 7, senderId: "gonda", tag: "敬語ワンポイント", title: "邮件开头万能句",
                     ja: "社外メールは「いつも大変お世話になっております」で始めればまず間違いないぞ。",
                     zh: "对外商务邮件用「いつも大変お世話になっております」开头基本不会错。",
                     phrase: "お世話になっております", phraseZh: "承蒙关照（商务问候）"),
        TownBulletin(id: "b27", scene: 7, senderId: "gonda", tag: "社内連絡", title: "周五准时下班日",
                     ja: "今週金曜はノー残業デーだ！定時で切り上げて、自分の時間を大事にな。",
                     zh: "本周五是无加班日！到点就收工，好好享受自己的时间。",
                     phrase: "定時で切り上げる", phraseZh: "到点准时收工"),
        TownBulletin(id: "b28", scene: 7, senderId: "gonda", tag: "商談のコツ", title: "复述确认防误会",
                     ja: "日時と金額は最後に復唱して確認するんだ。これだけでトラブルは半減するぞ。",
                     zh: "时间和金额最后复述确认一遍，光这一招就能把麻烦减半。",
                     phrase: "復唱して確認する", phraseZh: "复述确认"),

        // 商场
        TownBulletin(id: "b29", scene: 8, senderId: "minami", tag: "セール情報", title: "换季清仓特卖开启",
                     ja: "今週末は全館クリアランスセール☆対象アイテムが最大30%オフになるよ！",
                     zh: "本周末全馆换季特卖☆指定商品最高七折哦！",
                     phrase: "最大〜オフ", phraseZh: "最高优惠……（折扣）"),
        TownBulletin(id: "b30", scene: 8, senderId: "minami", tag: "買い物ヒント", title: "试穿尺码随时问",
                     ja: "サイズ違いや色違い、在庫があればすぐお持ちするから遠慮なく声をかけてね☆",
                     zh: "不同尺码或颜色只要有库存都能马上拿来，别客气随时叫店员哦☆",
                     phrase: "声をかける", phraseZh: "打招呼、叫人"),
        TownBulletin(id: "b31", scene: 8, senderId: "minami", tag: "免税案内", title: "退换货请保留小票",
                     ja: "サイズ交換はレシートとタグがあれば7日以内OKだよ！お買い物の参考にね☆",
                     zh: "保留小票和吊牌的话7天内可以换尺码哦，购物时记住呀☆",
                     phrase: "〜以内OK", phraseZh: "在……期限内可以"),
        TownBulletin(id: "b32", scene: 8, senderId: "minami", tag: "新作入荷", title: "轻便折叠伞上架",
                     ja: "急な雨にも安心な超軽量折りたたみ傘が入荷したよ☆バッグに入れっぱなしでOK！",
                     zh: "突然下雨也不怕的超轻折叠伞上架啦☆一直放包里就行！",
                     phrase: "〜っぱなし", phraseZh: "一直保持……状态"),

        // 医院
        TownBulletin(id: "b33", scene: 9, senderId: "shizuku", tag: "診療案内", title: "初诊记得带保险证",
                     ja: "受診の際は健康保険証とお薬手帳を忘れずに。受付がスムーズに済むわよ。",
                     zh: "看病时别忘了带健康保险证和用药手册，挂号会顺利很多。",
                     phrase: "スムーズに済む", phraseZh: "顺利办完"),
        TownBulletin(id: "b34", scene: 9, senderId: "shizuku", tag: "健康メモ", title: "换季护嗓小贴士",
                     ja: "乾燥する季節はこまめなうがいと水分補給が一番の予防よ。無理は禁物ね。",
                     zh: "干燥季节勤漱口和补水是最好的预防，切忌勉强自己。",
                     phrase: "こまめに", phraseZh: "勤快地、时不时地"),
        TownBulletin(id: "b35", scene: 9, senderId: "shizuku", tag: "症状の伝え方", title: "说清时间更有帮助",
                     ja: "「いつから」「どこが」「どう痛むか」の3つをメモしておくと診察が的確になるわ。",
                     zh: "提前记下「从何时」「哪里」「怎么痛」这三点，问诊会更准确。",
                     phrase: "メモしておく", phraseZh: "提前记下来"),
        TownBulletin(id: "b36", scene: 9, senderId: "shizuku", tag: "お薬メモ", title: "按时服药不擅停",
                     ja: "処方された薬は、症状が軽くなっても自己判断で止めずに飲み切ってね。",
                     zh: "医生开的药即使症状减轻也别自行停药，要按医嘱吃完哦。",
                     phrase: "自己判断で〜ない", phraseZh: "不要自行判断而……"),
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
        TownTicket(id: "s1-visit",    scene: 1, tier: .visit,    emoji: "🔑", titleJa: "言の葉ハウスの合鍵タグ", titleZh: "寄宿家庭备用钥匙牌", serial: "01-A", memo: "コトネ「今日からここがあんたの家やで！」"),
        TownTicket(id: "s1-regular",  scene: 1, tier: .regular,  emoji: "🍳", titleJa: "コトネ特製・レシピメモ", titleZh: "琴音手写家常菜谱卡", serial: "01-B", memo: "コトネ「そろそろ一緒に晩ごはん作れるな！」"),
        TownTicket(id: "s1-graduate", scene: 1, tier: .graduate, emoji: "🏡", titleJa: "家族認定・団らんスタンプ", titleZh: "家庭篇结业纪念印章", serial: "01-★", memo: "コトネ「もうすっかりうちの家族やん！」"),

        // 2 邻居
        TownTicket(id: "s2-visit",    scene: 2, tier: .visit,    emoji: "📋", titleJa: "町内会・回覧板サイン券", titleZh: "町内会回览板签收卡", serial: "02-A", memo: "千代さん「これからよろしくね、お隣さん」"),
        TownTicket(id: "s2-regular",  scene: 2, tier: .regular,  emoji: "🍡", titleJa: "千代さんのお茶会招待券", titleZh: "千代奶奶茶话会邀请卡", serial: "02-B", memo: "千代さん「いつでもお饅頭食べにいらっしゃい」"),
        TownTicket(id: "s2-graduate", scene: 2, tier: .graduate, emoji: "🌸", titleJa: "言の葉町・ご近所名人印", titleZh: "邻里篇结业纪念印章", serial: "02-★", memo: "千代さん「町のみんながあなたのファンよ」"),

        // 3 学校
        TownTicket(id: "s3-visit",    scene: 3, tier: .visit,    emoji: "🎒", titleJa: "言の葉学園・聴講生証", titleZh: "言の葉学园旁听证", serial: "03-A", memo: "白石先生「毎日の積み重ねが力になります」"),
        TownTicket(id: "s3-regular",  scene: 3, tier: .regular,  emoji: "📚", titleJa: "図書室・貸出スタンプカード", titleZh: "学园图书室借书印章卡", serial: "03-B", memo: "白石先生「ずいぶん表現の幅が広がりましたね」"),
        TownTicket(id: "s3-graduate", scene: 3, tier: .graduate, emoji: "🎓", titleJa: "言の葉学園・修了証書印", titleZh: "学校篇结业纪念印章", serial: "03-★", memo: "白石先生「文句なしの花丸です！」"),

        // 4 便利店
        TownTicket(id: "s4-visit",    scene: 4, tier: .visit,    emoji: "🧾", titleJa: "コトノハマート初レシート", titleZh: "便利店首张购物小票", serial: "04-A", memo: "ハル「いらっしゃいませー！また来てね！」"),
        TownTicket(id: "s4-regular",  scene: 4, tier: .regular,  emoji: "☕️", titleJa: "淹れたてコーヒー回数券", titleZh: "现磨咖啡常客集点卡", serial: "04-B", memo: "ハル「常連さんだ！温めもバッチリっす」"),
        TownTicket(id: "s4-graduate", scene: 4, tier: .graduate, emoji: "🏪", titleJa: "名誉シフト・常連認定印", titleZh: "便利店篇结业纪念印章", serial: "04-★", memo: "ハル「もう店長より詳しいんじゃね！？」"),

        // 5 餐厅
        TownTicket(id: "s5-visit",    scene: 5, tier: .visit,    emoji: "🥢", titleJa: "定食屋「源」箸袋メモ", titleZh: "定食屋「源」筷套纪念", serial: "05-A", memo: "源さん「おう、腹いっぱい食ってきな！」"),
        TownTicket(id: "s5-regular",  scene: 5, tier: .regular,  emoji: "🍜", titleJa: "大盛り無料・常連木札", titleZh: "大份免费常客木牌", serial: "05-B", memo: "源さん「もう『いつもの』で通じるな」"),
        TownTicket(id: "s5-graduate", scene: 5, tier: .graduate, emoji: "🏮", titleJa: "のれん公認・食いしん坊印", titleZh: "餐厅篇结业纪念印章", serial: "05-★", memo: "源さん「注文の腕前、文句なしの満点だ！」"),

        // 6 役所
        TownTicket(id: "s6-visit",    scene: 6, tier: .visit,    emoji: "🎫", titleJa: "市民課・窓口番号札 #001", titleZh: "市役所窗口号码牌 #001", serial: "06-A", memo: "桜井さん「初めての手続き、無事完了ですね」"),
        TownTicket(id: "s6-regular",  scene: 6, tier: .regular,  emoji: "🪪", titleJa: "手続きマスター受付控え", titleZh: "手续受理回执纪念卡", serial: "06-B", memo: "桜井さん「書類の記入もとてもお上手です」"),
        TownTicket(id: "s6-graduate", scene: 6, tier: .graduate, emoji: "🏛️", titleJa: "言の葉市・名誉市民スタンプ", titleZh: "役所篇结业纪念印章", serial: "06-★", memo: "桜井さん「もうお一人でも手続き安心ですね」"),

        // 7 公司
        TownTicket(id: "s7-visit",    scene: 7, tier: .visit,    emoji: "🪪", titleJa: "さくら商事・来客入館証", titleZh: "樱花商事访客通行证", serial: "07-A", memo: "権田部長「よし、まずは名刺交換からだ！」"),
        TownTicket(id: "s7-regular",  scene: 7, tier: .regular,  emoji: "💼", titleJa: "営業部・報連相メモ帳", titleZh: "营业部报联商便签本", serial: "07-B", memo: "権田部長「敬語が板についてきたな！」"),
        TownTicket(id: "s7-graduate", scene: 7, tier: .graduate, emoji: "🏆", titleJa: "さくら商事・優秀社員印", titleZh: "公司篇结业纪念印章", serial: "07-★", memo: "権田部長「今夜は焼き鳥で祝杯だ！」"),

        // 8 商场
        TownTicket(id: "s8-visit",    scene: 8, tier: .visit,    emoji: "🛍️", titleJa: "コトノハモール会員カード", titleZh: "言の葉商场会员卡", serial: "08-A", memo: "ミナミ「お買い物の旅、スタートだよ☆」"),
        TownTicket(id: "s8-regular",  scene: 8, tier: .regular,  emoji: "🏷️", titleJa: "VIPタイムセール招待券", titleZh: "VIP限时特卖邀请券", serial: "08-B", memo: "ミナミ「センス抜群！試着もバッチリ☆」"),
        TownTicket(id: "s8-graduate", scene: 8, tier: .graduate, emoji: "✨", titleJa: "ショッピング達人スタンプ", titleZh: "商场篇结业纪念印章", serial: "08-★", memo: "ミナミ「最高のお買い物マスターだね☆」"),

        // 9 医院
        TownTicket(id: "s9-visit",    scene: 9, tier: .visit,    emoji: "🩺", titleJa: "ひだまり病院・診察券", titleZh: "向阳医院初诊卡", serial: "09-A", memo: "雫「…ちゃんと症状を伝えられたわね」"),
        TownTicket(id: "s9-regular",  scene: 9, tier: .regular,  emoji: "💊", titleJa: "お薬手帳・健康シール", titleZh: "用药手册健康贴纸", serial: "09-B", memo: "雫「無理しすぎないようにね。約束よ」"),
        TownTicket(id: "s9-graduate", scene: 9, tier: .graduate, emoji: "💚", titleJa: "ひだまり病院・健康花丸印", titleZh: "医院篇结业纪念印章", serial: "09-★", memo: "雫「…いざという時も、もう大丈夫ね」"),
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
    static func options(for scene: StoryScene, episode: StoryEpisode, sceneIndex: Int, responder: Townie) -> [StoryChoice] {
        if let custom = scene.choices, !custom.isEmpty {
            return custom
        }
        let seed = abs(episode.day * 31 + sceneIndex * 13)
        let canonReplies = canonicalReplies(for: responder.id)
        let canon = canonReplies[seed % canonReplies.count]
        let first = StoryChoice(text: scene.text, zh: scene.zh, reply: canon.0, replyZh: canon.1)

        let alts = alternativePairs(for: responder.id)
        let pair = alts[seed % alts.count]
        return [first, pair.0, pair.1]
    }

    /// 玩家选原台词时，各 NPC 贴合自身口吻的自然承接
    private static func canonicalReplies(for npcId: String) -> [(String, String)] {
        switch npcId {
        case "kotone":
            return [
                ("うん、それでええで！さすがやな。", "嗯，这样就挺好！真有你的。"),
                ("おっ、ええ返事やん！その調子やで。", "哦，回答得不错嘛！保持这个状态。"),
                ("ふふ、頼もしくなってきたやんか。", "呵呵，越来越可靠啦。"),
            ]
        case "chiyo":
            return [
                ("まあ、お上手ね。ちゃんと伝わったわよ。", "哎呀说得真好，意思完全传达到了呢。"),
                ("ええ、その通りよ。落ち着いていて素敵ね。", "嗯，正是如此。稳重得体真不错呢。"),
                ("ふふ、すっかりこの町に馴染んだわね。", "呵呵，你已经完全融入这个小镇啦。"),
            ]
        case "shiraishi":
            return [
                ("はい、とても自然な表現ですね。よくできました。", "是的，非常自然的表达。做得很好。"),
                ("その言い方で完璧です。しっかり身についていますね。", "那样说很完美，确实掌握扎实了呢。"),
                ("なるほど、的確な受け答えですね。", "原来如此，应对得很准确呢。"),
            ]
        case "haru":
            return [
                ("おっ、バッチリっす！めっちゃ自然じゃん！", "哦，完美！说得超自然的！"),
                ("いいねー！なんか常連っぽい感じ出てきたぜ。", "赞哦！越来越有熟客范儿啦。"),
                ("了解っす！さすが話が早いね！", "收到！沟通就是爽快！"),
            ]
        case "gen":
            return [
                ("おう、いい返事だ！気に入ったぜ。", "噢，回答得痛快！我喜欢。"),
                ("へっ、分かってきたじゃねえか。", "嘿，越来越上道了嘛。"),
                ("よし、それで決まりだな！", "好，那就这么定了！"),
            ]
        case "sakurai":
            return [
                ("はい、承知いたしました。とても丁寧で分かりやすいです。", "好的，明白了。您说得非常礼貌清晰。"),
                ("ありがとうございます。スムーズに進みそうですね。", "谢谢您，看来能很顺利地办好呢。"),
                ("はい、バッチリ確認できましたよ。", "好的，已经准确确认完毕了哦。"),
            ]
        case "gonda":
            return [
                ("よし、ハキハキしていて気持ちいいな！", "好，干脆利落听着真舒服！"),
                ("ほう、なかなか堂々としたもんだ。見直したぞ！", "哦，挺大方从容的嘛，刮目相看！"),
                ("うむ、その意気だ！ビジネスでも通用するぞ。", "嗯，就是这股劲！放在职场上也完全过关。"),
            ]
        case "minami":
            return [
                ("わあ、めっちゃいい感じ☆その調子だよ！", "哇，感觉超棒☆保持这样哦！"),
                ("うんうん、すごく自然！センスいいよね☆", "嗯嗯，好自然！品味真不错呢☆"),
                ("オッケー☆ばっちり伝わったよ〜！", "OK☆完全明白啦～！"),
            ]
        case "shizuku":
            return [
                ("…うん、ちゃんと伝わったわ。大丈夫よ。", "…嗯，我听明白了。没问题。"),
                ("…落ち着いた言い方ね。いいと思うわ。", "…语气很稳重呢，挺好的。"),
                ("…はい、了解。そのまま進めましょう。", "…好，了解。就照这样继续吧。"),
            ]
        default:
            return [
                ("なるほど、分かりました！", "原来如此，明白了！"),
                ("いいですね、それで進めましょう。", "很好，那就这么继续吧。"),
            ]
        }
    }

    /// 两个不同风格的替代选项 + NPC 差异化回应
    private static func alternativePairs(for npcId: String) -> [(StoryChoice, StoryChoice)] {
        switch npcId {
        case "kotone":
            return [
                (
                    StoryChoice(
                        text: "ありがとう、コトネのおかげで助かってるよ！",
                        zh: "谢谢，多亏了琴音帮了我大忙！",
                        reply: "もう、急にそんなん言わんといてや〜。照れるやん！",
                        replyZh: "哎呀别突然这么说啦～怪不好意思的！"
                    ),
                    StoryChoice(
                        text: "ちょっとドキドキするけど、やってみるね。",
                        zh: "虽然有点紧张，但我试试看。",
                        reply: "大丈夫やって！失敗してもウチがついてるから安心し。",
                        replyZh: "没事啦！就算出错也有我罩着，放心吧。"
                    )
                ),
                (
                    StoryChoice(
                        text: "なるほど！メモしとくわ、忘れないように。",
                        zh: "原来如此！我记下来免得忘了。",
                        reply: "おっ、関西弁ちょっと混ざってへん？ええ感じやで！",
                        replyZh: "哦，是不是混了点关西腔？挺带感的嘛！"
                    ),
                    StoryChoice(
                        text: "へえ、日本の暮らしって奥が深いね。",
                        zh: "诶，日本的生活还挺有讲究的呢。",
                        reply: "せやろ？毎日ちょっとずつ覚えていったらええねん。",
                        replyZh: "是吧？每天一点点记住就好啦。"
                    )
                ),
            ]
        case "chiyo":
            return [
                (
                    StoryChoice(
                        text: "いつも親切に教えてくださって、ありがとうございます。",
                        zh: "谢谢您平时总是这么热心地教我。",
                        reply: "まあ、そんなにお礼を言われると照れちゃうわ。困った時はいつでも言ってね。",
                        replyZh: "哎呀被你这么道谢怪不好意思的，有困难随时说哦。"
                    ),
                    StoryChoice(
                        text: "少しずつですが、ご近所のことも分かってきました。",
                        zh: "虽然是一点一点来，但我渐渐了解附近的事了。",
                        reply: "それは嬉しいわね。ご近所づきあいは焦らずゆっくりが一番よ。",
                        replyZh: "那可真让人高兴。邻里相处不着急，慢慢来最好。"
                    )
                ),
                (
                    StoryChoice(
                        text: "千代さんは本当に町のことをよくご存じですね。",
                        zh: "千代奶奶您真是对小镇的事了如指掌呢。",
                        reply: "ふふ、ここに長く住んでるからね。何でも聞いてちょうだい。",
                        replyZh: "呵呵，在这儿住得久了嘛，什么都可以问我。"
                    ),
                    StoryChoice(
                        text: "失敗しないか少し心配ですが、頑張ります。",
                        zh: "虽然有点担心出错，但我会加油的。",
                        reply: "大丈夫よ、みんな優しい人ばかりだから。堂々としていていいのよ。",
                        replyZh: "没关系的，大家都是很友善的人，大大方方就好。"
                    )
                ),
            ]
        case "shiraishi":
            return [
                (
                    StoryChoice(
                        text: "今の表現、とても勉強になりました！",
                        zh: "刚才这个表达让我学到很多！",
                        reply: "そう言ってもらえると教師冥利に尽きます。ぜひ今日の会話でも使ってみてください。",
                        replyZh: "听你这么说真不枉我当老师，今天的对话里也试着用用看吧。"
                    ),
                    StoryChoice(
                        text: "少し難しいですが、もう一度整理してみます。",
                        zh: "虽然有点难，但我再梳理一下。",
                        reply: "焦らなくて大丈夫ですよ。疑問をそのままにしない姿勢が素晴らしいです。",
                        replyZh: "不用着急，不放过疑问的态度非常棒。"
                    )
                ),
                (
                    StoryChoice(
                        text: "なるほど、場面によって使い分けるんですね。",
                        zh: "原来如此，要根据场合区分使用呀。",
                        reply: "ええ、まさにそこが日本語の面白さであり、大切なポイントです。",
                        replyZh: "是的，那正是日语有趣又关键的地方。"
                    ),
                    StoryChoice(
                        text: "先生のおかげで、少しずつ自信がついてきました。",
                        zh: "多亏了老师，我渐渐有信心了。",
                        reply: "それは何よりです。毎日の積み重ねがちゃんと結果に出ていますよ。",
                        replyZh: "那再好不过了，每天的积累都实实在在体现在成果里了。"
                    )
                ),
            ]
        case "haru":
            return [
                (
                    StoryChoice(
                        text: "ハルくん、いつも元気でこっちまで楽しくなるよ！",
                        zh: "阳翔你总是这么有活力，连我都开心起来了！",
                        reply: "マジっすか！？へへ、そう言われるとシフト頑張れちゃうなー！",
                        replyZh: "真的假的！？嘿嘿，被你这么夸我打工更有干劲啦！"
                    ),
                    StoryChoice(
                        text: "コンビニって意外と覚えるフレーズが多いね。",
                        zh: "便利店意外地有很多要记的常用语呢。",
                        reply: "ね！でも一回慣れちゃえば、どこの店でも使えるから超便利っすよ！",
                        replyZh: "对吧！不过习惯一次之后去哪家店都能用，超方便的！"
                    )
                ),
                (
                    StoryChoice(
                        text: "おすすめがあったら、また教えてね。",
                        zh: "有推荐的新品记得再告诉我哦。",
                        reply: "任せてください！新作入ったら真っ先に教えますぜ！",
                        replyZh: "包在我身上！一上新品我第一时间告诉你！"
                    ),
                    StoryChoice(
                        text: "よし、次からは迷わず言えそう！",
                        zh: "好，下次应该能毫不犹豫地说出来了！",
                        reply: "その意気っす！レジ前でもうビビらなくて大丈夫だね！",
                        replyZh: "就是这股劲！以后在收银台前再也不用发怵啦！"
                    )
                ),
            ]
        case "gen":
            return [
                (
                    StoryChoice(
                        text: "源さんのお店の雰囲気、すごく落ち着きます。",
                        zh: "源大叔店里的氛围让人感觉特别安心。",
                        reply: "ははっ、そいつは何よりだ。腹が減ったらいつでも帰ってきな。",
                        replyZh: "哈哈，那比什么都好。饿了随时回来吃。"
                    ),
                    StoryChoice(
                        text: "メニューの名前、やっと少しずつ読めてきました！",
                        zh: "菜单上的菜名，总算一点点能看懂了！",
                        reply: "おう、食い物の名前から覚えるのが一番早いんだぜ。",
                        replyZh: "噢，从吃的名字开始记是最快的嘛。"
                    )
                ),
                (
                    StoryChoice(
                        text: "今度、常連さんみたいに注文してみたいです。",
                        zh: "下次我想像老顾客一样帅气地点单。",
                        reply: "いいじゃねえか！その時は俺もとびきりの一品を出してやるよ。",
                        replyZh: "挺好啊！到时候我也给你端上最拿手的一道菜。"
                    ),
                    StoryChoice(
                        text: "日本の定食って、本当に奥が深いですね。",
                        zh: "日本的定食文化真讲究呀。",
                        reply: "だろ？一汁三菜ってやつは、毎日食っても飽きねえんだ。",
                        replyZh: "是吧？一汤三菜这东西，天天吃也吃不腻。"
                    )
                ),
            ]
        case "sakurai":
            return [
                (
                    StoryChoice(
                        text: "分かりやすく案内していただき、ありがとうございます。",
                        zh: "非常感谢您这么清楚的指引。",
                        reply: "いえいえ、とんでもないです。初めての手続きは誰でも緊張しますからね。",
                        replyZh: "哪里哪里，别客气。第一次办手续谁都会紧张的。"
                    ),
                    StoryChoice(
                        text: "書類の言葉は少し難しいですが、勉強になります。",
                        zh: "虽然文件的用词有点难，但学到不少东西。",
                        reply: "お役所言葉は堅いですものね。分からない所はいつでも噛み砕いて説明しますよ。",
                        replyZh: "公文用语确实比较生硬呢，不懂的地方随时我来给您拆开讲。"
                    )
                ),
                (
                    StoryChoice(
                        text: "おかげで安心して手続きできそうです。",
                        zh: "多亏了您，感觉能放心办完手续了。",
                        reply: "よかったです。不備がないよう一緒に確認しながら進めましょうね。",
                        replyZh: "太好了，为了不出遗漏，我们一起核对着办吧。"
                    ),
                    StoryChoice(
                        text: "念のため、必要な持ち物をメモしておきますね。",
                        zh: "为了保险起见，我把要带的东西记下来。",
                        reply: "素晴らしい心がけですね！準備万端なら窓口もすぐ終わりますよ。",
                        replyZh: "这个习惯真好！准备充分的话窗口很快就能办完哦。"
                    )
                ),
            ]
        case "gonda":
            return [
                (
                    StoryChoice(
                        text: "勉強になります！さっそく実践してみます。",
                        zh: "受教了！我马上付诸实践。",
                        reply: "がはは！その行動力、まさに即戦力だな！期待してるぞ！",
                        replyZh: "嘎哈哈！这行动力简直是即战力啊！看好你！"
                    ),
                    StoryChoice(
                        text: "敬語はまだ少し緊張しますが、気をつけます。",
                        zh: "敬语我还是有点紧张，但我会注意的。",
                        reply: "最初は誰でも噛むもんだ！大事なのは相手を敬う気持ちだからな。",
                        replyZh: "一开始谁都会咬舌头！重要的是尊敬对方的心意。"
                    )
                ),
                (
                    StoryChoice(
                        text: "部長のアドバイス、いつも具体的で助かります。",
                        zh: "部长的建议总是很具体，帮了大忙。",
                        reply: "おう、現場の知恵ってやつだ！困ったらワシに相談しろよ！",
                        replyZh: "噢，这叫一线经验！遇到困难尽管找我商量！"
                    ),
                    StoryChoice(
                        text: "なるほど、日本の職場のルールが見えてきました。",
                        zh: "原来如此，渐渐摸清日本职场的规矩了。",
                        reply: "よしよし、コツさえ掴めばこっちのもんだ！",
                        replyZh: "很好很好，只要抓住窍门就稳了！"
                    )
                ),
            ]
        case "minami":
            return [
                (
                    StoryChoice(
                        text: "ミナミさんの提案、すごく参考になるよ！",
                        zh: "美波你的建议超有参考价值的！",
                        reply: "えへへ、やったぁ☆買い物って一緒に選ぶと何倍も楽しいよね！",
                        replyZh: "嘿嘿，太好啦☆买东西一起挑真的快乐翻倍呢！"
                    ),
                    StoryChoice(
                        text: "店員さんと話すの、前より緊張しなくなってきたかも。",
                        zh: "跟店员说话，好像没以前那么紧张了。",
                        reply: "おおっ、レベルアップじゃん☆その調子でどんどん話しかけちゃお！",
                        replyZh: "哦哦，升级了嘛☆保持这势头多多开口搭话吧！"
                    )
                ),
                (
                    StoryChoice(
                        text: "お店でよく聞く表現、ちゃんと覚えておきたいな。",
                        zh: "我想把店里常听到的表达好好记住。",
                        reply: "いい心がけ〜☆知ってるとセールでも損しないからねっ！",
                        replyZh: "觉悟很高哦～☆懂这些的话打折季也不会吃亏！"
                    ),
                    StoryChoice(
                        text: "ちょっと迷うけど、じっくり選んでみるね。",
                        zh: "虽然有点纠结，但我仔细挑挑看。",
                        reply: "うんうん、納得いくまで見てってね☆試着も大歓迎だよ〜！",
                        replyZh: "嗯嗯，慢慢挑到满意为止☆试穿也超级欢迎哦～！"
                    )
                ),
            ]
        case "shizuku":
            return [
                (
                    StoryChoice(
                        text: "丁寧に聞いてくれて、少しホッとしました。",
                        zh: "听你这么耐心询问，我稍微松了口气。",
                        reply: "…よかった。無理に我慢しないで、辛い時はすぐ伝えてね。",
                        replyZh: "…那就好。别硬撑，难受的时候马上说出来。"
                    ),
                    StoryChoice(
                        text: "体のことを日本語で説明するの、大事ですね。",
                        zh: "用日语说清楚身体状况真的很重要呢。",
                        reply: "…ええ、いざという時の安心につながるわ。少しずつ覚えておきましょう。",
                        replyZh: "…嗯，关键时刻能让人安心。一点点记住吧。"
                    )
                ),
                (
                    StoryChoice(
                        text: "雫さんがいると、病院でも安心できます。",
                        zh: "有雫在的话，来医院也能安心不少。",
                        reply: "…大げさね。でも、そう思ってもらえるなら嬉しいわ。",
                        replyZh: "…真夸张。不过，你能这么想我挺高兴的。"
                    ),
                    StoryChoice(
                        text: "ちゃんと体調管理にも気をつけますね。",
                        zh: "我也会好好注意身体健康管理的。",
                        reply: "…その言葉、忘れないでね。休むのも勉強のうちよ。",
                        replyZh: "…别忘了你说的这话。好好休息也是学习的一部分。"
                    )
                ),
            ]
        default:
            return [
                (
                    StoryChoice(
                        text: "ありがとう、とても分かりやすいです！",
                        zh: "谢谢，非常清楚易懂！",
                        reply: "どういたしまして！また何でも聞いてくださいね。",
                        replyZh: "不客气！有什么问题随时问哦。"
                    ),
                    StoryChoice(
                        text: "少しずつ慣れていきたいです。",
                        zh: "我想一点点习惯起来。",
                        reply: "ええ、そのペースで大丈夫ですよ。",
                        replyZh: "嗯，按这个节奏就很好哦。"
                    )
                ),
            ]
        }
    }
}
