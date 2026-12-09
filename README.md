# 言の葉町（Kotonoha）

一款 macOS 原生的日语学习 App，面向**已有 N3 水平的中文母语者**，目标是每天约 1 小时、连续 90 天，达到 **JLPT N2**。

整个学习过程包装成"在日本小镇言の葉町生活 90 天"：每天接镇上居民的委托（闯关），有 6 个性格鲜明的小镇伙伴陪你学，答错的知识点会变成妖怪回来找你。设计思路参考多邻国：关卡路线、连胜、周联赛、每日任务、成就、角色陪伴、语音和口语跟读。

> 完整的产品设计见上级目录的 [策划案.md](../策划案.md)。

---

## 功能一览

### 每日学习
- **今日委托（闯关路线）**：每天的学习按"晨间复习 → 新单词 → 汉字 → N2 题型 → 语法 → 阅读 → 听力 → 翻译 → 故事"拆成若干关，走 Z 字形路线一关关通关。每关按正确率给 1–3 星，全部通关额外 +50 XP。
- **间隔重复**：用 FSRS 算法安排复习，到期的知识点自动进入晨间复习，错题回流。
- **生活力**：用日语在日本生活的能力（0〜100，6 个居民等级）。8 个生活场景各有 3 条「能做到」（如餐厅：点餐结账 → 订位说明过敏 → 和老板聊饮食文化），按学习进度逐条点亮。

### 动力机制（多邻国式）
- **连胜**：每天学习延续连胜，里程碑奖励"御守"（断签保护，最多 3 个）。
- **周联赛**：每周一开赛，20 人一组，前 7 名升段、后 5 名降段，共 10 个段位（青铜 → 钻石）。对手强度会按你最近的学习量自动校准。
- **每日任务**：每天 3 个任务，全部完成得 15 分钟双倍 XP；每月完成 40 个任务得当月徽章。
- **成就**：14 种成就，每种分多个等级。
- App 里没有金币之类的虚拟货币，奖励只有 XP、双倍 XP 和断签保护。

### 小镇伙伴（角色陪伴）
6 个原创角色，每类关卡由一人主持。他们会出题、对你答对答错有反应、连击时夸你、结算时评价你，用 Azure 神经语音说话。

| 角色 | 身份 | 负责 |
|---|---|---|
| コトネ（琴音） | 神社家的高二女生，关西腔，爱吐槽 | 晨间复习、故事 |
| ハル（阳翔） | 足球部的热血高中生 | 新单词 |
| 雫 | 面无表情、说话带刺的文学系大学生 | 语法、阅读 |
| 権田部長 | 爱讲冷笑话的大叔上司 | 翻译、敬语 |
| 千代さん | 温泉旅馆的老板娘奶奶 | 汉字、N2 题型 |
| ミナミ（美波） | 偶像志愿的商店街店员 | 听力 |

- **羁绊**：和谁一起学，拿到的 XP 就加到和谁的羁绊上。羁绊共 6 级，每升一级解锁一段身世故事。
- 他们也会出现在联赛里和你抢名次，排在你前面时还会挑衅你。
- 头像用 SwiftUI Canvas 绘制，有 6 种表情，会眨眼、呼吸、开心时会跳。

### 题型
- 选择、输入（读音 / 汉字 / 填空 / 敬语）、句子重组、连连看、汉译日、日译汉、改错、听力选择、听写。
- **单词库**：输入题可以改用点选词块作答（多邻国式），也可以切换成键盘输入。
- **口语跟读**：按麦克风读出句子，由 Azure 发音评测给出综合、发音、流利、完整四项分数，每个词按准确度标颜色。70 分及格。可以点「现在不方便说话」跳过，1 小时内不再出口语题。
- **JLPT N2 正式题型**：漢字読み、表記、文脈規定、言い換え、用法等。

### 其他页面
| 分组 | 页面 |
|---|---|
| 学习 | 今日、联赛排行、小镇地图（12 个区域，每区有 Boss 战）、N3 补强 |
| 收集 | 小镇伙伴、成就、妖怪图鉴（封印错题妖怪）、汉字卡牌 |
| 资料 | 词汇本、语法辞典 |
| 专项练习 | 多读、记单词、排列句子、格助词、阅读训练、听力训练、翻译工坊、NPC 对话、周作文、模考中心、小游戏 |
| 其他 | 学习统计、设置 |

---

## 内容量

| 内容 | 数量 | 文件 |
|---|---|---|
| N2 词汇 | 约 1800 | `Resources/Content/vocab.tsv` |
| N3 词汇 | 约 1000 | `Resources/Content/n3_vocab.tsv` |
| N2 语法 | 208 | `grammar.json` |
| N3 语法 | 142 | `n3_grammar.json` |
| N2 / N3 汉字 | 341 / 329 | `kanji.json` / `n3_kanji.json` |
| 阅读文章 | 200 | `reading.json` |
| 听力材料 | 100 | `listening.json` |
| 剧情 | 36 集 | `story.json` |
| 敬语 | 30 组 | `keigo.json` |
| 伙伴语音 | 181 句 | `Resources/Voices/*.mp3` |

---

## 构建与运行

环境要求：macOS 14+、Xcode 15+、[XcodeGen](https://github.com/yonaskolb/XcodeGen)。

```bash
cd Kotonoha
xcodegen generate
xcodebuild -project Kotonoha.xcodeproj -scheme Kotonoha -configuration Debug -derivedDataPath build build
open build/Build/Products/Debug/Kotonoha.app
```

- 工程文件由 `project.yml` 生成。**新增 Swift 文件或资源后要重新运行 `xcodegen generate`**，否则编译时找不到新文件。
- 安装到"应用程序"文件夹：

```bash
ditto build/Build/Products/Debug/Kotonoha.app /Applications/Kotonoha.app
```

---

## 可选的在线服务

不配置也能完整使用，配置后体验更好。都在 App 的「设置」里填写，密钥存在系统钥匙串里。

| 服务 | 用途 | 不配置时 |
|---|---|---|
| **Azure 语音**（Speech 资源的 Key + 区域，如 `japaneast`） | 自然的神经语音朗读；口语题的发音评测（逐词打分）；补录伙伴台词 | 用 macOS 系统语音朗读；口语题改用系统语音识别判分，没有逐词打分 |
| **Claude API** | 翻译和作文的 AI 批改、"我不服，问 AI 为什么"、NPC 对话、多读文章生成 | 翻译题用离线相似度评估；NPC 对话等 AI 功能不可用 |

口语题第一次录音时，macOS 会请求麦克风权限。如果没有弹窗或者点了拒绝，可以去 系统设置 → 隐私与安全性 → 麦克风 里打开「言の葉町」。

---

## 数据存放位置

| 内容 | 路径 |
|---|---|
| 学习进度（全部状态） | `~/Library/Application Support/Kotonoha/state.json` |
| 朗读音频缓存 | `~/Library/Application Support/Kotonoha/AudioCache/` |
| 补录的伙伴语音 | `~/Library/Application Support/Kotonoha/Voices/` |
| API 密钥 | 钥匙串，服务名 `app.kotonoha.n2` |
| 部分开关（口语题、伙伴语音等） | `defaults read app.kotonoha.n2` |

`state.json` 读取时容错，新版本增加的字段在旧存档里缺失也能正常读取，升级不会丢进度。**替换安装前建议先备份这个文件。**

---

## 代码结构

```
Kotonoha/
├── project.yml              XcodeGen 配置
├── Sources/
│   ├── App/                 入口、通用小组件（JPText、SpeakButton 等）
│   ├── Models/              内容数据模型、用户存档 UserStore
│   ├── Engine/              学习引擎（无界面）
│   │   ├── FSRS.swift         间隔重复算法
│   │   ├── Planner.swift      每日学习计划
│   │   ├── Lessons.swift      把计划拆成关卡、星级
│   │   ├── Questions.swift    出题工厂与判分（另有 MoreQuestions / JLPTQuestions）
│   │   ├── WordBank.swift     单词库词块生成
│   │   ├── League.swift       周联赛
│   │   ├── Motivation.swift   每日任务、成就、连胜
│   │   ├── Cast.swift         小镇伙伴：设定、台词、羁绊
│   │   └── JapaneseText.swift 假名/罗马字转换、读音、相似度
│   ├── Services/
│   │   ├── SpeechService.swift   朗读（Azure / 系统语音）
│   │   ├── TownieVoice.swift     伙伴语音：录制、本地缓存、播放
│   │   ├── SpeakingCoach.swift   口语题：录音 + 发音评测
│   │   ├── ClaudeService.swift   AI 批改与对话
│   │   └── Reminders.swift       学习提醒通知
│   └── Views/               各页面与组件
│       ├── RootView / HomeView         侧边栏与首页
│       ├── SessionView                 学习会话（做题流程、连击、结算）
│       ├── QuestionView                单道题（含单词库、口语题作答区）
│       ├── LessonViews / ResultViews   闯关路线、关卡结算
│       ├── MotivationViews             联赛、成就、首页卡片
│       ├── TownieAvatar / CastView     角色绘制、小镇伙伴页
│       └── GameFX                      按钮样式、抖动、彩纸等动效
├── Resources/
│   ├── Content/             学习内容（JSON / TSV）
│   ├── Voices/              伙伴语音（预先录好的 mp3）
│   └── Sounds/              音效
└── Tools/                   内容生成脚本（build_n3.py 等）、图标生成
```

---

## 开发备忘

### 新增或修改角色台词
1. 在 `Sources/Engine/Cast.swift` 里改台词。
2. 运行 App。如果配置了 Azure，启动时会在后台把缺的台词补录到 `~/Library/Application Support/Kotonoha/Voices/`。
3. 想把新录音打包进 App，就把这些 mp3 复制到 `Resources/Voices/`，然后重新构建。

语音文件名由"角色 id + 台词"的哈希决定，台词一改就会自动重新录。各角色的声音设定在 `TownieVoice.specs`。

### 调试用启动参数（仅 Debug 构建）
- `-speakDemo`：启动后直接进入两道口语题，用来看界面。
- `-speakTest <wav> <参考文本> <输出文件>`：用现成的录音文件跑一遍发音评分，把结果写到输出文件，不需要麦克风。录音要求 16kHz、单声道、16 位 WAV，可以用 `afconvert -f WAVE -d LEI16@16000 -c 1 in.mp3 out.wav` 转换。

```bash
build/Build/Products/Debug/Kotonoha.app/Contents/MacOS/Kotonoha -speakTest /tmp/t.wav "文法は嘘をつかないわ" /tmp/result.txt
```
