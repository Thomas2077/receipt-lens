# 大饼记账 · Receipt Lens

**中文** · [日本語](README.ja.md) · [English](README.en.md)

一个给住在日本的人用的 iPhone 记账 App：**拍一下超市小票，自动识别成一条条商品记录**，再帮你看每个月花了多少、钱花在哪、东西是不是变贵了。大饼是一只狸花猫。

- 小票上的日文商品名会翻译成中文，并自动归到「食品」「零食」「日用品」等分类。
- 数据只保存在手机本地，没有账号、没有服务器。
- 两种界面风格随时切换：**普通**和**赛博像素**。
- 界面支持**中文、日语、英语**，默认跟随系统，也可以在设置里选。

## 截图

> 截图在 iOS 模拟器上拍摄，里面都是演示数据。

### 普通风格

<table>
  <tr>
    <td align="center"><img src="doc/screenshots/minimal-home.jpg" width="220" alt="首页：本月收支"><br>首页 · 本月收支</td>
    <td align="center"><img src="doc/screenshots/minimal-prices.jpg" width="220" alt="单品价格追踪"><br>价格追踪</td>
    <td align="center"><img src="doc/screenshots/minimal-stats-month.jpg" width="220" alt="月度分类饼图"><br>月度分类</td>
    <td align="center"><img src="doc/screenshots/minimal-stats-trend.jpg" width="220" alt="分类年度趋势"><br>年度趋势</td>
  </tr>
</table>

### 赛博像素风格

<table>
  <tr>
    <td align="center"><img src="doc/screenshots/cyber-home.jpg" width="220" alt="赛博像素风格首页"><br>首页</td>
    <td align="center"><img src="doc/screenshots/cyber-calendar.jpg" width="220" alt="统计页里的日历热力图"><br>月度报表和日历</td>
    <td align="center"><img src="doc/screenshots/cyber-receipt.jpg" width="220" alt="赛博像素风格小票详情"><br>小票详情</td>
  </tr>
  <tr>
    <td align="center"><img src="doc/screenshots/cyber-stats.jpg" width="220" alt="赛博像素风格年度汇总"><br>年度汇总</td>
    <td align="center"><img src="doc/screenshots/cyber-settings.jpg" width="220" alt="设置里切换界面风格"><br>设置 · 切换风格</td>
    <td></td>
  </tr>
</table>

## 功能

**记账**
- **拍小票识别**：拍照或从相册选图，识别店名、结账时间、支付方式和每件商品；日文商品名翻译成中文并分好类。
- **消费税**：小票是税前价时，税额单独记，不摊进商品，合计和小票对得上。
- **账单和订单截图**：PayPay、支付宝、微信的账单列表和网购订单截图可以批量记账。
- **说一句话记账**：和大饼聊天或按住说话；也能设固定支出和固定收入。
- **确认和修改**：识别不确定的商品会标出来；也可以手动记一笔。
- **多币种**：外币小票按消费当天的汇率换算。

**管理**
- **账本**：个人账本之外可以单独开旅行账本（带总预算），按需计入个人账本。
- **账户和余额**：现金、信用卡、PayPay、支付宝、微信等，按支付方式自动扣减；支持各自的货币和实时汇率，看余额需要 Face ID。
- **固定收支**：房租、话费、工资等到日子自动记账。
- **预算**：每月总预算和分类预算。
- **分类**：可以自己添加、改名、删除分类并挑图标，内置分类可以收起。

**查看**
- **首页**：本月支出、收入、结余、预算进度和账户。
- **统计**：月度报表、日历、分类图表、年度趋势和汇总。
- **价格追踪**：同一件商品在不同时间、不同店的价格。
- **明细**：按店名、商品名或分类搜索，按日期和金额筛选。
- **小组件和快捷指令**：桌面和锁屏小组件、Siri「跟大饼说」、轻点背面截屏记账。

**数据**
- **只存在手机上**：小票、收入和照片保存在 App 本地。
- **备份和恢复**：导出 JSON（可带照片），恢复时可选覆盖或合并；每天第一次打开自动备份，保留最近 7 份。自己加的分类和图标暂时不在备份里。
- **导出 CSV**：Excel / Numbers 可以直接打开。
- **重复小票**：提示可能重复的记录，可以合并和撤销。

## 技术栈

| 部分 | 用到的东西 |
| --- | --- |
| App | Swift、SwiftUI、WidgetKit（iOS 17 及以上） |
| 识别和 AI 助手 | Claude，也可以选 OpenAI、Gemini、DeepSeek 或兼容 OpenAI 的接口 |
| 本机能力 | Vision（截图 OCR）、App Intents（快捷指令）、Speech（语音）、LocalAuthentication（Face ID） |
| 本地存储 | SwiftData、UserDefaults；小票照片存在 App 的 Documents；API Key 存钥匙串 |
| 图表 | Swift Charts |

## 快速开始

用 Xcode 打开 `ios-native/DabingLedger.xcodeproj`，在 Signing 里换成自己的开发团队（App 和小组件两个目标，App Group 也要改成自己的），选模拟器或 iPhone 运行。

打开 App 后在首页往右滑（或点左上角头像），到「大饼」里填自己的 API Key 并选模型。不填也能用：账单列表截图在手机上识别，其他情况手动记账；拍照识别需要 Key。

**会联网发送什么**：识别和聊天时，相关内容（小票图片、账单文字、你问的问题和查到的账目）发给你选的模型服务商；汇率查询只发送币种和日期。

## 目录结构

```
receipt-lens/
├── ios-native/            # iPhone App（Swift / SwiftUI）
│   ├── DabingLedger/
│   │   ├── App/           # 入口、主题
│   │   ├── Core/          # 数据模型、存储、统计
│   │   ├── Services/      # 模型调用、识别、语音、快捷指令
│   │   └── Views/         # 页面和组件
│   └── DabingWidget/      # 桌面和锁屏小组件
├── specs/                 # 后台服务的需求和设计文档（App 目前不依赖后台）
└── doc/
    ├── requirement/       # 最初的 UI 设计说明和设计稿
    └── screenshots/       # README 里的截图
```

## 说明

- 已上架 App Store（中国大陆地区除外）。
- 小票商品名目前只翻译成中文，和界面语言无关。

## 许可

代码按 [MIT 许可证](LICENSE) 开源。

以下内容**不在** MIT 许可范围内，保留所有权利：「大饼记账」名称、App 图标、狸花猫「大饼」的形象和相关图画（包括像素版），以及用到这些形象的截图和设计稿。

像素字体 Fusion Pixel 按 OFL 授权使用，见 `ios-native/DabingLedger/Fonts/FusionPixel-OFL.txt`。
