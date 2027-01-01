# 泳迹 SwimTrace

[English](README.md) | 简体中文

一款游泳记录 iOS App，视觉对齐 iPhone 健身 App：纯黑背景、三环配色、青色主色、大号等宽数字。SwiftUI + SwiftData + Swift Charts，iOS 18.0+，工程由 xcodegen 生成。

## 界面截图

| 摘要 | 历史 | 数据 |
| :---: | :---: | :---: |
| ![摘要](docs/screenshots/summary.png) | ![历史](docs/screenshots/history.png) | ![数据](docs/screenshots/data.png) |
| **纪录** | **训练详情** | **公开水域** |
| ![纪录](docs/screenshots/records.png) | ![训练详情](docs/screenshots/detail.png) | ![公开水域](docs/screenshots/open-water.png) |

## 功能

- **训练记录**：手动录入（100 / 50 / 25 米分段或总用时）＋ Apple 健康导入（自动跳过已导入）；泳池 25 / 50 米与自定义；泳姿多选；可选游泳馆（搜索或当前位置），详情页有场馆地图卡
- **公开水域**：GPS 实时记录（轨迹、暂停继续、后台记录、端点可拖动修正），保存后按轨迹中位点从 Open-Meteo 补气温与海温；支持手动录入与健康导入
- **日历视图**：按月或全年 12 个迷你月历，点选某天看当天训练
- **里程目标**：周 / 月 / 年目标三环
- **横渡海峡**：以真实海峡地图显示“相当于横渡 XX 海峡 N 次”（14 座海峡），可切本周 / 本月 / 今年，轻触全屏大图
- **耗能评级**：按周 / 月 / 年把动态千卡折成日均评 4 级别 × 3 档，轻触可手动改档
- **进阶指标**：划水次数、划水频率、SWOLF、平均心率、动态千卡、水温（公开水域另有气温）、逐点心率曲线
- **摘要**：本周概览、横渡海峡、耗能评级、最近训练
- **数据**：50 / 100 米配速折线、心率折线、每周里程柱状图、今年累计面积图、泳姿分布
- **个人最速**：50–3800 米由分段滚动窗口计算（best effort），附纪录走势与世界纪录参考线
- **分段与自动组合**：支持 100 / 50 / 25 米粒度，详情页可随时切换（更细粒度按用时均分拆细，拆不整置灰）；休息 ≥ 10 秒切出自动组合卡
- **分享**：四个 tab 页可渲染整页长图，训练详情生成海报，走系统分享面板
- **存储与隐私**：SwiftData 本机存储，CloudKit 可用时 iCloud 同步；条款与隐私内置在设置页

## 技术栈

- SwiftUI + SwiftData（iOS 18.0+），Swift Charts
- HealthKit 读取：`HKWorkout` .swimming，lap 事件保留原生 25 / 50 / 100 米分段与休息，关联统计取划水总数 / 心率均值 / 动态千卡
- 工程由 [xcodegen](https://github.com/yonaskolb/XcodeGen) 从 `project.yml` 生成

## 目录结构

```
project.yml                 xcodegen 工程描述（Info.plist / entitlements 也由它生成）
SwimTrace/
  Model/                    SwiftData 模型
  Core/                     纯计算逻辑（配速、最速、目标、月历、横渡海峡、耗能评级、格式化）
  Persistence/              ModelContainer（CloudKit 失败时回落本机）
  Health/                   HealthKit 导入与映射
  Debug/                    演示数据种子（仅 DEBUG，由启动参数触发）
  Views/                    四个 Tab（摘要 / 历史 / 数据 / 纪录）+ 详情、表单、设置
SwimTraceTests/               单元测试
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

覆盖：计算器（最速、配速、分段粒度、自动组合、目标区间、月历、进阶指标）、多泳姿与游泳馆存储、HealthKit 映射（分段、划水、心率、千卡、水温）、天气解析、横渡海峡、耗能评级、瓦片地名擦除。

## 调试启动参数（仅 DEBUG）

| 参数 | 作用 |
| --- | --- |
| `-seedDemoData` | 清空后写入约 30 条确定性演示训练 + 目标 |
| `-eraseAllData` | 清空全部数据 |
| `-tab N` | 启动后切到第 N 个 Tab（0 摘要 / 1 历史 / 2 数据 / 3 纪录） |
| `-showAddWorkout` | 直接弹出添加训练表单 |
| `-openSettings` | 直接弹出设置页 |
| `-legal <terms\|privacy>` | 配合 `-openSettings`：推入使用条款 / 隐私政策 |
| `-historyYear` | 历史页以年视图启动 |
| `-recordDetail <米>` | 深链到某距离的纪录详情，如 `-recordDetail 100` |
| `-historyDetail <UUID>` | 深链到某条训练详情（种子数据 id 固定） |
| `-sharePoster` | 配合 `-historyDetail`：进入详情后自动弹出分享预览 |
| `-openWaterRecord` | 摘要页启动后直接打开公开水域记录页 |
| `-openWaterStart` | 配合 `-openWaterRecord`：进入后自动开始 GPS 记录 |
| `-openMap` | 自动弹出地图大窗（横渡海峡地图 / 公开水域轨迹地图） |
| `-crossingPeriod <week\|month\|year>` | 横渡卡初始周期（默认今年） |
| `-energyPeriod <week\|month\|year>` | 耗能评级卡初始周期（默认本周） |
| `-achievements` | 自动推入成就徽章页 |
| `-achievementDetail <id>` | 配合 `-achievements`：推入后弹出该徽章详情 |

## HealthKit 与 iCloud 说明

- 真机运行需在 Xcode 里选择自己的 Team，并启用 HealthKit 与 iCloud（CloudKit）能力；`project.yml` 已声明 `iCloud.com.zephyr.swimtrace` 容器与 HealthKit entitlement。未登录 iCloud 时自动回落本机存储。
- 健康导入读取 `HKWorkout` .swimming 的 lap 事件（原生 25 / 50 / 100 米保留，其他趟长折为 50 米口径）、划水总数、心率均值、动态千卡、水温样本（Apple Watch Ultra）与训练窗口内的逐点心率。
- 公开水域记录需要定位权限；后台 `location` 模式让锁屏后轨迹继续。
- 游泳馆选择器用 `MKLocalSearch` 搜索，按坐标反查场馆（iOS 26 用 `MKReverseGeocodingRequest`，此前用 `CLGeocoder`）；场馆存在 `SwimWorkout.poolVenue`。
- 种子数据包含一条公开水域训练（id 末尾 `…0099`）与一条六泳姿训练（id 末尾 `…0098`）。
