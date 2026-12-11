# 言の葉町（Kotonoha）

一款原生 SwiftUI 日语学习 App（显示名 **言の葉町**），支持 **macOS 14+**、**iOS 17+** 与 **iPadOS 17+**，面向中文母语者，覆盖 **JLPT N5–N1**。

整个学习过程包装成“在言の葉町的 9 个真实日本生活场景里日常闯关”：每天按自己的时间预算完成复习与新学，由 9 位性格鲜明的小镇伙伴分别主持对应场景，搭配间隔重复（FSRS）、多邻国式连胜与周联赛、错题封印、JLPT 模考与 1.4 万余条内置神经语音，开箱即可完整离线使用。

---

## 功能一览

### 每日学习与间隔重复
- **入学诊断与等级起点**：首次进入可做约 5 分钟、覆盖 N5–N1 的诊断题（约 20 题），自动定位起点；已会内容直接转入复习，后续也可在设置中调整起点级别。
- **动态学习负载**：每天首次打开询问当日学习时长；基于 **FSRS** 间隔重复算法，按每日复习时间预算与目标记忆率（80%–92%）自动反推新学量，避免复习雪崩。
- **场景化闯关路线**：今日委托按“复习 → 词汇 → 汉字 → 语法 → 阅读 → 听力 → 翻译 → 剧情”拆成若干关，按正确率给 1–3 星；界面主题色与场景背景随当前所在场景自动切换。
- **错题本与封印机制**：答错的题目自动记入错题本并生成待封印条目，连续答对 3 次即可封印；支持按错因分类统计（助词、活用・接续、汉字读写、语法辨析等）。

### 9 大生活场景与小镇伙伴
每个生活场景对应一位原创 NPC、专属主题色、场景背景图、Boss 战、NPC 对话任务与作文题目，支持角色羁绊（Lv1–Lv6）、串门彩蛋与町内回览板：

| 场景 | 地点 | 主持伙伴 | Boss 战 | 主题 |
|---|---|---|---|---|
| 1. 家庭 | コトネの家 | コトネ（琴音 · 寄宿家庭姐姐） | 家族会議 | 家务、家人、育儿、护理与家庭活动 |
| 2. 邻居 | ひだまり町内 | 千代さん（千代奶奶 · 隔壁邻居） | 町内会の集まり | 搬家问候、垃圾分类、噪音、社区与防灾 |
| 3. 学校 | 言の葉学園 | 白石先生（白石老师 · 班主任） | 期末テスト | 上课、考试、社团、升学与留学生活 |
| 4. 便利店 | コトノハマート | ハル（阳翔 · 便利店店员） | 深夜のレジ | 买东西、快递、缴费、打工与夜班 |
| 5. 餐厅 | 定食屋 源 | 源さん（源大叔 · 餐厅老板） | 満席のランチタイム | 订位、点餐、过敏、结账与日本饮食文化 |
| 6. 役所 | 言の葉市役所 | 桜井さん（樱井小姐 · 市民课职员） | 転入届と保険手続き | 住民票、迁入迁出、医保、年金与税金手续 |
| 7. 公司 | さくら商事 | 権田部長（权田部长 · 营业部长） | 取引先との商談 | 会议、邮件、报联商、商务敬语与客户 |
| 8. 商场 | コトノハモール | ミナミ（美波 · 服装店店员） | 年末大セール | 试穿、退换、打折、礼品与消费生活 |
| 9. 医院 | ひだまり病院 | 雫（护士） | 健康診断 | 挂号、问诊、服药、住院与健康管理 |

### 题型、语音与多端体验
- **丰富题型**：选择、键盘输入 / 词块点选（WordBank）、句子重组、连连看、汉译日（离线按文节比对）、日译汉、改错、听力选择、听写、口语跟读，以及 JLPT 正式题型（漢字読み、表記、文脈規定、言い換え、用法、文章文法等）。
- **开箱即用的离线语音**：内置 **14,108 条**离线神经语音（`Speech/*.m4a`），未内置文本自动回退至系统日语语音（`AVSpeechSynthesizer`）。
- **口语跟读**：录音后使用系统日语语音识别（`SFSpeechRecognizer`）按读音相似度打分；支持“现在不方便说话 / 听语音”一键跳过 1 小时，顶部栏也可随时全局静音。
- **动力与收集**：连胜（含里程碑“御守”断签保护）、周联赛、每日任务与双倍 XP、月度徽章、成就、生活力进度、阅读摘句与「言の葉手账」票根印章收集。
- **macOS & iOS 适配**：macOS 提供侧边栏导航、快捷键（`⌘1`–`⌘9`）与菜单栏快速复习（`MenuBarExtra`）；iPhone / iPad 适配底部标签栏与紧凑布局。

### 页面一览
| 分组 | 页面 |
|---|---|
| 每日闯关 | 今日、场景地图、错题本 |
| 模拟考试 | JLPT 模考（支持 N5–N1 合格线与整套仿真试卷） |
| 资料库 | 词汇本、语法辞典 |
| 专项训练 | 记单词、排列句子、格助词、阅读训练、多读、听力训练、翻译工坊 |
| 我的 | 言の葉手账、学习统计、设置 |

---

## 内置内容量

| 内容 | 数量 | 位置 |
|---|---|---|
| 词汇（N5–N1） | 3,295 条 | `Resources/Content/vocab.tsv` |
| 语法 | 652 条 | `Resources/Content/grammar.json` |
| 汉字 | 670 个 | `Resources/Content/kanji.json` |
| 阅读文章 | 293 篇 | `Resources/Content/reading.json` |
| 听力材料 | 191 段 | `Resources/Content/listening.json` |
| 剧情 | 90 集（每场景 10 集） | `Resources/Content/story.json` |
| 多读故事 | 12 篇 | `Resources/Content/tadoku.json` |
| 敬语 | 32 组 | `Resources/Content/keigo.json` |
| JLPT 专项题库 | N2 115 题 / N3 112 题 | `jlpt_vocab.json` / `n3_jlpt.json` |
| 生活场景 | 9 个 | `Resources/Content/areas.json` |
| 内置离线语音 | 14,108 条 | `Speech/*.m4a` |
| 交互音效 | 12 个 | `Resources/Sounds/*.wav` |

---

## 多设备 iCloud 同步

支持在 macOS、iPhone 与 iPad 之间通过 **iCloud Documents**（容器 `iCloud.com.isaac.kotonoha`）同步学习进度与设置：
- 每台设备独立写入 `Sync/state-<设备ID>.json`，由 `StateMerge` 自动合并其它设备的数据，避免写入冲突（含删除墓碑与时间戳裁决）。
- iOS 端支持切换同步模式：**始终同步 / 仅 Wi-Fi / 关闭**。
- 默认配置关闭 iCloud（开箱即可本地编译运行）。如需开启，请编辑 `Config/Signing.xcconfig` 或新建本地覆盖文件 `Config/Signing.local.xcconfig`（已在 `.gitignore` 中）：

```xcconfig
DEVELOPMENT_TEAM = 你的团队ID
KOTONOHA_ICLOUD = YES
```

修改后重新运行 `xcodegen generate`，在 Xcode 中编译一次即可自动配置 iCloud 容器。

---

## 可选 AI 服务（自带 API Key）

不配置 API Key 也能完整离线使用所有核心学习、语音与模考功能；在「设置 → AI 老师」中配置后，可解锁以下进阶能力：

- 翻译题 / 改错题的 AI 评分与修改建议（未配置时使用离线文节相似度评估）
- 场景作文批改（300–400 字说明/议论文打分与逐条纠错）
- 9 大场景 NPC 角色扮演对话与实时纠错
- 错题追问解析与句子精解
- AI 生成原创阅读文章、听力对话、词汇与多读故事

**支持的 AI 服务商**：Claude（Anthropic）、OpenAI（ChatGPT）、Gemini（Google）、智谱 GLM、DeepSeek、通义千问（阿里云百炼）、Kimi（Moonshot）、豆包（火山方舟）、Grok（xAI），以及任意兼容 OpenAI `/v1/chat/completions` 的自定义接口。

API Key 存储在系统钥匙串（服务名 `app.kotonoha.n2`），开启 iCloud 同步后也会随同步状态在个人设备间共享。

---

## 构建与运行

### 环境要求
- macOS 14+ / iOS 17+ / iPadOS 17+
- Xcode 15+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)

### macOS 构建
```bash
cd Kotonoha
xcodegen generate
xcodebuild -project Kotonoha.xcodeproj -scheme Kotonoha -configuration Debug -derivedDataPath build build
open build/Build/Products/Debug/Kotonoha.app
```

安装到“应用程序”文件夹：
```bash
ditto build/Build/Products/Debug/Kotonoha.app /Applications/Kotonoha.app
```

### iOS / iPadOS 构建
运行 `xcodegen generate` 后用 Xcode 打开 `Kotonoha.xcodeproj`，选择 `KotonohaiOS` scheme 并在真机或模拟器中运行。

> **注意**：工程文件由 `project.yml` 生成，新增或移动 Swift 文件与资源后需要重新运行 `xcodegen generate`。

---

## 数据存放位置

| 内容 | 路径 / 说明 |
|---|---|
| 本地学习进度 | `~/Library/Application Support/Kotonoha/state.json`（iOS 位于 App 沙盒 `Application Support/Kotonoha/state.json`） |
| iCloud 同步文件 | iCloud 容器 `iCloud.com.isaac.kotonoha` 下的 `Sync/state-<设备ID>.json` |
| API 密钥 | 系统钥匙串，服务名 `app.kotonoha.n2` |
| 本机开关与语言覆盖 | `UserDefaults`（如语音/口语暂缓时间、同步模式、`appLanguage` 等） |

`state.json` 采用容错解码，版本升级或新增字段时旧存档可平滑迁移；替换安装或手动编辑前建议先备份。

---

## 目录结构

```text
Kotonoha/
├── project.yml                  XcodeGen 工程配置（macOS + iOS 双目标）
├── Config/                      签名配置（Signing.xcconfig）、iCloud Entitlements、App Store 导出配置
├── Sources/
│   ├── App/                     应用入口（KotonohaApp）、跨平台适配（Platform）、本地化（L10n）
│   ├── Models/                  内容库模型（Content）、用户存档与状态（UserData）
│   ├── Engine/                  学习引擎：FSRS、StudyLoad、Planner、Lessons、Questions、MoreQuestions、
│   │                            JLPTQuestions、MockPaper、WordBank、Particles、Tadoku、N3、
│   │                            Cast、TownLife、LifeSkill、League、Motivation、JapaneseText、NumberReading
│   ├── Services/                SpeechService、TownieVoice、SpeakingCoach、ClaudeService、
│   │                            CloudSync、StateMerge、Reminders
│   └── Views/                   RootView、HomeView、MobileNav、SessionView、QuestionView、
│                                LessonViews、ResultViews、ReadingStepView、TadokuView、
│                                PracticeViews、DrillViews、LibraryViews、NotebookView、
│                                LoadViews、DailyGoalView、CastView、TownieAvatar、
│                                SceneBackdrop、ExtraViews、GameFX
├── Resources/
│   ├── Content/                 场景、词汇、语法、汉字、阅读、听力、剧情、多读、敬语、模考题库
│   ├── Sounds/                  交互音效（wav）
│   ├── Assets.xcassets/         应用图标、9 大场景与地图配图
│   └── Localizable.xcstrings    字符串目录（当前源语言 zh-Hans，共 1,916 条文案）
├── Speech/                      内置离线神经语音（14,108 条 m4a）
└── Tools/
    ├── scenes/                  场景化题库构建与校验脚本（build.py、audit.py、FORMAT.md）
    ├── voices/                  离线神经语音生成脚本（build_voices.py）
    ├── extract_l10n.py          本地化文案提取脚本
    ├── build_n3.py              N3 题库构建脚本
    └── make_icon.swift          应用图标生成脚本
```

---

## 开发备忘

### 题库、语音与本地化脚本
- **题库构建与校验**：修改 `Tools/scenes/src/` 下的源文本后，运行 `Tools/scenes/build.py` 生成 `Resources/Content/`，并用 `Tools/scenes/audit.py` 校验。
- **离线语音生成**：新增或修改台词/例句后，可通过 `Tools/voices/build_voices.py` 增量生成 `.m4a` 音频到 `Speech/` 目录。
- **本地化提取**：源码文案统一通过 `L10n.tr` 读取，可使用 `Tools/extract_l10n.py` 同步到 `Resources/Localizable.xcstrings`。

### Debug 调试启动参数
仅在 Debug 构建下生效，可直接在 Xcode Scheme 或命令行传参：
- `-skipPlacement`：跳过入学诊断
- `-nav <页面>`：直接打开指定页面（如 `home`、`map`、`mock`、`yokai`、`vocab`、`grammar`、`tadoku`、`notebook`、`stats`、`settings` 等）
- `-forceDark` / `-forceLight`：macOS 强制深色或浅色外观
- `-questionDemo` / `-resultDemo` / `-lessonResultDemo` / `-lightningDemo` / `-speakDemo`：直接预览对应答题、结算、闪电战或口语演示界面
- `-speakTest <wav> <参考文本> <输出文件>`：使用本地 16kHz 单声道 16 位 WAV 音频离线测试口语评分（可用 `afconvert -f WAVE -d LEI16@16000 -c 1 in.mp3 out.wav` 转换）
