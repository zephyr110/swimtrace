# 泳迹 SwimTrace

一款游泳记录 iOS App，视觉语言对齐 iPhone 自带健身（Fitness）App：纯黑背景、三环配色、青色主色、大号等宽数字。

## 功能

- **训练记录**：手动录入（100 / 50 / 25 米分段或总用时）＋ 从 Apple 健康导入游泳训练（自动跳过已导入）；泳池长度支持 25 / 50 米与自定义；泳姿可多选（自由泳 / 蛙泳 / 仰泳 / 蝶泳 / 浮板 / 混合泳），单泳姿标题写成“泳池游泳 · 自由泳”，多泳姿时标题只留类别、泳姿另起一行用按泳姿着色的胶囊逐个列出，胶囊带该泳姿米数（录入多泳姿时逐种填米数，默认按总距离均分，合计须等于总距离）；详情页标题区另显示时段、泳池长度与城市（泳池训练取游泳馆地址里的城市，公开水域按轨迹中点反查）；泳池训练可选填游泳馆（搜索名称或使用当前位置），详情页展示游泳馆地图定位卡片，轻触在系统地图中打开
- **公开水域**：GPS 实时记录（地图轨迹、距离/用时/配速、暂停继续、锁屏后台记录；进入即自动定位、地图有回到当前位置按钮并跟随，起/终标记可拖动修正端点，距离随之重算），保存后按轨迹中位点向 Open-Meteo（免费、无需 key）补当时当地气温与海表温度（内陆湖泊海温为空则只填气温）；详情页展示真实地图轨迹；支持手动录入公开水域训练与从 Apple 健康导入（公开水域无泳池长度与分段，不参与泳池个人最速）
- **日历视图**：按月或全年（12 个迷你月历）查看记录，有训练的日子显示里程柱 / 圆点，点选某天查看当天训练
- **里程目标**：周 / 月 / 年目标（米），摘要页三环居中、下方周 / 月 / 年三列（当前里程、目标与百分比、还差 X 米 / 已达成、剩 N 天；周从周一开始）
- **横渡海峡**：摘要页以真实海峡地图为背景显示“相当于横渡 XX 海峡 N 次”，卡片左上角下拉在“本周 / 本月 / 今年”间切换（默认今年，未达最小海峡宽度的周期置灰），轻触卡片展开全屏大图（可拖动缩放并分享）；底图用 Esri Dark Gray Canvas 并擦除瓦片上的地名（署名 © Esri · © OpenStreetMap）；14 座真实海峡，按最窄处宽度取能完整横渡的最宽一座，次数保留一位小数，横渡线取底图上两岸最窄处、两端贴在海岸线上
- **耗能评级**：摘要页按周 / 月 / 年把动态千卡折成日均来评档，轻松 / 适中 / 困难 / 竭尽全力 4 级别各 3 档共 12 档（每 143 千卡/天升一级）；轻触卡片展开 12 档面板手动改档（按周期记住，可一键恢复按数据自动评定）；周期内没有千卡数据则整张卡不显示
- **进阶指标**：训练详情展示划水次数、划水频率、SWOLF、平均心率、动态千卡、水温（公开水域另有气温），有逐点心率时另画心率曲线（点选某一刻读数）；Apple 健康导入自动读取划水总数、心率均值、动态千卡、逐点心率与 Apple Watch Ultra 游泳时记录的水温（训练窗口内样本），手动录入可选填划水次数、心率、千卡、水温（公开水域可填气温），划水频率与 SWOLF 由划水次数与用时推算
- **摘要**：本周概览（里程 / 次数 / 时长 / 平均配速 / 训练天数 / 连续训练周数，页脚列出较上周增减）、横渡海峡、耗能评级与最近训练；顶栏右侧更多菜单收进添加训练、记录公开水域与分享摘要
- **数据**：累计概览、50 / 100 米平均配速折线图（越快越靠上，支持时间范围与口径切换）、平均心率折线图（时间范围可切换、点选读数）、每周里程柱状图、今年累计阶梯面积图（设了年度目标时画目标虚线）、泳姿分布
- **个人最速**：50 / 100 / 200 / 400 / 800 / 1000 / 1500 / 2000 / 3000 / 3800 米，从分段滚动窗口自动计算（best effort，取累计距离恰好等于目标距离的最快连续窗口），附刷新时间线与纪录走势（标准距离附男子长池自由泳世界纪录参考线）；训练详情会标出本次刷新的纪录
- **分段与自动组合**：分段支持 100 / 50 / 25 米三种粒度。手动录入自选粒度（切换时已填用时按新粒度合并或均分）；详情页分段卡可随时切换 /100米、/50米、/25米（比记录时更细的粒度按用时均分拆细，拆不整的粒度置灰），柱状图、最快段与对比平均随之重算，分享海报沿用记录时的粒度；休息达到 10 秒视为长休息，详情页按长休息切出“自动组合”卡片（每组距离 / 用时 / 配速 / 组后休息与分段 chips，同样支持 100 / 50 / 25 米切换），至少两组才显示
- **休息处理**：从 Apple 健康导入的相邻趟之间空档 ≥ 0.5 秒记为段前休息；分段合计与记录总用时的差额记为收尾休息
- **分享**：四个 tab 页顶栏把整页内容离屏渲染成一张长图（摘要 / 历史 / 数据 / 纪录，屏外内容一并收进）；训练详情生成屏宽长图海报，模块与详情页同序（页头、全部指标、分段图表与明细、自动组合、心率曲线、地图 / 场馆与天气、备注），地图用 MKMapSnapshotter 出深色静态底图；预览后调起系统分享面板
- **存储**：SwiftData 本机存储，启用 CloudKit 时自动 iCloud 同步
- **条款与隐私**：设置页“关于”内置使用条款与隐私政策（数据仅本机 / 私人 iCloud，健康数据只读，定位只用于公开水域记录与选择游泳馆，天气请求只发轨迹中位点经纬度与时间）

## 技术栈

- SwiftUI + SwiftData（iOS 18.0+），Swift Charts
- HealthKit 读取（`HKWorkout` .swimming、lap 事件保留原生趟长 25 / 50 / 100 米并记趟间休息、关联统计取划水总数 / 心率均值 / 动态千卡）
- 工程由 [xcodegen](https://github.com/yonaskolb/XcodeGen) 从 `project.yml` 生成

## 界面规范

- 大号重体数字统一走 `Font.metric(_:)`（等宽重体）：页内 hero 44–46、横渡卡与耗能卡 36、数据页指标网格 30；配套单位约取字号一半、加粗
- 小节标题 `.title3.weight(.bold)`，卡头眉标 `.footnote.weight(.semibold)`；次要文字统一 `.secondary`，不手写 white.opacity
- 图表坐标轴、图例与点选读数的数字都加 `monospacedDigit()`，拖动时不抖动

## 目录结构

```
project.yml                 xcodegen 工程描述（Info.plist / entitlements 也由它生成）
SwimTrace/
  Model/                    SwiftData 模型：SwimWorkout、SwimGoals、SwimSplit、SwimStroke、WorkoutSnapshot
  Core/                     纯计算逻辑：配速 / 最速（滚动窗口）/ 目标区间 / 月历网格 / 进阶指标 / 横渡海峡 / 耗能评级 / 中文格式化
  Persistence/              ModelContainer（CloudKit 失败时回落本机）
  Health/                   HealthKit 导入与纯映射逻辑
  Debug/                    演示数据种子（仅 DEBUG，由启动参数触发）
  Views/                    四个 Tab（摘要 / 历史 / 数据 / 纪录）+ 详情、表单、设置
SwimTraceTests/               单元测试（计算器、月历、健康数据映射）
Scripts/make_icon.swift     App 图标生成脚本
```

## 构建与运行

```bash
# 1. 生成工程（*.xcodeproj 不入库）
xcodegen generate

# 2. 构建（模拟器）
xcodebuild -project SwimTrace.xcodeproj -scheme SwimTrace \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath build build

# 3. 安装并启动（附带演示数据）
xcrun simctl install booted build/Build/Products/Debug-iphonesimulator/SwimTrace.app
xcrun simctl launch booted com.zephyr.swimtrace -seedDemoData
```

也可以直接用 Xcode 打开 `SwimTrace.xcodeproj` 运行。

## 测试

```bash
xcodebuild -project SwimTrace.xcodeproj -scheme SwimTrace \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath build test
```

覆盖：个人最速滚动窗口、配速计算与格式化、分段粒度换算（100 / 50 / 25 米合并、拆细、尾段、休息边界、可用性）、自动组合切组、目标区间（周一起始、左闭右开）、周汇总与活跃天数、月历网格与按天聚合、进阶指标推算（划水频率 / SWOLF）、多泳姿存储与摘要与分泳姿米数、游泳馆位置存储、城市名解析、健康数据（泳姿 / 分趟→原生 25 / 50 / 100 米分段与休息 / 划水心率热量 / 水温均值 / 心率曲线窗口过滤与降采样）映射、公开水域天气取数与解析、海峡横渡换算、耗能评级（12 档边界、周期日均、手动覆盖持久化）、无标注瓦片地名擦除。

## 调试启动参数（仅 DEBUG）

| 参数 | 作用 |
| --- | --- |
| `-seedDemoData` | 清空后写入约 30 条确定性演示训练 + 周/月/年目标 |
| `-eraseAllData` | 清空全部数据 |
| `-tab N` | 启动后切到第 N 个 Tab（0 摘要 / 1 历史 / 2 数据 / 3 纪录） |
| `-showAddWorkout` | 直接弹出添加训练表单 |
| `-openSettings` | 直接弹出设置页 |
| `-legal <terms\|privacy>` | 配合 `-openSettings`：设置页直接推入使用条款 / 隐私政策 |
| `-historyYear` | 历史页以年视图启动（12 个迷你月历） |
| `-recordDetail <米>` | 深链到某个距离的纪录详情，如 `-recordDetail 100` |
| `-historyDetail <UUID>` | 深链到某条训练详情（配合种子数据的固定 id） |
| `-sharePoster` | 配合 `-historyDetail`：进入详情后自动弹出分享预览 |
| `-openWaterRecord` | 摘要页启动后直接打开公开水域记录页 |
| `-openWaterStart` | 配合 `-openWaterRecord`：进入记录页后自动开始 GPS 记录（模拟器可配合 `xcrun simctl location booted set <lat>,<lon>` 喂点） |
| `-openMap` | 自动弹出地图大窗：摘要页开横渡海峡地图、训练详情开公开水域轨迹地图 |
| `-crossingPeriod <week\|month\|year>` | 摘要页横渡卡初始选中的周期（默认今年） |
| `-energyPeriod <week\|month\|year>` | 摘要页耗能评级卡初始选中的周期（默认本周） |
| `-achievements` | 纪录页自动推入成就徽章页 |
| `-achievementDetail <id>` | 配合 `-achievements`：推入后自动弹出该徽章的详情 |

## HealthKit 与 iCloud 说明

- 真机运行需在 Xcode 中为 SwimTrace target 选择自己的 Team，并在开发者账号里启用 HealthKit 与 iCloud（CloudKit）能力；`project.yml` 已声明 `iCloud.com.zephyr.swimtrace` 容器与 HealthKit entitlement。
- 未登录 iCloud 或容器不可用时，`Persistence` 会自动回落为本机存储，设置页显示“未启用 · 仅本机存储”。
- 健康导入会创建系统授权弹窗，需用户允许读取“体能训练”“游泳距离”“划水次数”“心率”“动态千卡”与“水温”。分段由 lap 事件换算：25 / 50 / 100 米趟一趟一段，保留原生粒度；其他趟长退回 50 米口径（更短的趟整趟合并、更长的趟拆多段）；公开水域（泳池位置元数据 = openWater）导入后无分段、无泳池长度。划水次数取训练关联的划水总数、平均心率取心率均值、动态千卡取活动能量总和；水温取训练时间窗口 `[开始, 结束)` 内 `waterTemperature` 样本（Apple Watch Ultra 游泳时自动记录，系补充数据，读不到不影响导入）的均值；逐点心率取同一窗口内的 `heartRate` 样本，按相对训练开始的秒数保存（30–230 次/分之外的读数丢弃，超过 240 点按桶取均值降采样）。
- 公开水域记录需要定位权限（`NSLocationWhenInUseUsageDescription`）；`UIBackgroundModes` 声明了 `location`，锁屏后轨迹仍会继续记录。种子数据含一条带合成环湖轨迹的公开水域训练（id 末尾 `…0099`）与一条六种泳姿全选的多泳姿训练（id 末尾 `…0098`）。
- 游泳馆选择器：按关键词调用 `MKLocalSearch`（有定位时偏置到当前位置 40 公里内）；“使用当前位置”按坐标反查场馆名与地址（iOS 26 起用 `MKReverseGeocodingRequest`，之前退回 `CLGeocoder`）。场馆（名称、地址、坐标）存在 `SwimWorkout.poolVenue`。
