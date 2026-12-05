# 小票记账 · Receipt Lens

一个给住在日本的人用的 iPhone 记账 App：**拍一下超市小票，自动识别成一条条商品记录**，再帮你看每个月花了多少、钱花在哪、东西是不是变贵了。

- 小票上的日文商品名会翻译成中文，并自动归到「蔬菜」「肉类」「日用品」等分类。
- 所有数据都只保存在手机本地，没有账号、没有服务器。
- 有两种界面风格可以随时切换：**极简**和**赛博像素**。

> 截图里是演示数据。

## 截图

### 极简风格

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
    <td align="center"><img src="doc/screenshots/cyber-calendar.jpg" width="220" alt="日历热力图"><br>日历</td>
    <td align="center"><img src="doc/screenshots/cyber-receipt.jpg" width="220" alt="小票详情和像素食材图标"><br>小票详情</td>
  </tr>
  <tr>
    <td align="center"><img src="doc/screenshots/cyber-stats.jpg" width="220" alt="赛博像素风格统计页"><br>统计</td>
    <td align="center"><img src="doc/screenshots/cyber-settings.jpg" width="220" alt="设置里切换界面风格"><br>设置 · 切换风格</td>
    <td></td>
  </tr>
</table>

## 功能

**记账**
- **拍小票识别**：拍照或从相册选图，用 Claude 识别店名、结账时间（精确到秒）、支付方式和每件商品；日文商品名翻译成中文并分好类。
- **消费税**：小票是税前价时，会单独加一行「消费税」，合计和小票对得上。
- **确认和修改**：识别不确定的商品会标出来，点一下就能改；也可以不拍照手动记一笔。
- **收入**：手动记录工资、奖金等收入。

**查看**
- **首页 · 本月收支**：本月支出、收入、结余、预算进度，以及和上个月同期相比的变化。
- **日历**：每天花了多少，花得越多颜色越深；点某一天看当天的小票和收入。
- **价格追踪**：同一件商品在不同时间、不同店的价格，看它有没有涨价、哪家最便宜。
- **明细和搜索**：按天列出所有小票，可以按店名、商品名或分类标签（例如「日用品」）搜索。
- **统计图表**：月度分类饼图（和上个月比）、分类的年度走势折线图、年度分类汇总（和上一年比）。
- **AI 助手**：用中文问「这个月零食花了多少？」「鸡蛋哪家最便宜？」，Claude 会查你的账本后回答。

**数据**
- **只存在手机上**：小票、收入和照片都保存在 App 本地。
- **备份和恢复**：导出成一个 JSON 文件（可以带上小票照片），通过分享菜单存到「文件」、iCloud Drive 或 AirDrop；恢复时可以选择覆盖或合并。
- **重复小票**：结账时间到秒相同、金额也相同的小票会提示可能重复，可以合并（留有备份，能撤销）。

**界面**
- **两种风格**：极简（浅色，主色可选）和赛博像素（深色霓虹、像素字体、12×12 像素图标），在设置里切换，立刻生效。

## 技术栈

| 部分 | 用到的东西 |
| --- | --- |
| App | Swift、SwiftUI（iOS 17 及以上） |
| 识别和 AI 助手 | 默认 Claude Haiku 5.5，也可以选 OpenAI、Gemini、DeepSeek 或兼容 OpenAI 的接口 |
| 本机能力 | Vision（截图 OCR）、App Intents（快捷指令）、Speech（按住说话） |
| 本地存储 | SwiftData；小票照片存在 App 的 Documents；API Key 存钥匙串 |
| 图表 | Swift Charts |

## 快速开始

用 Xcode 打开 `ios-native/DabingLedger.xcodeproj`，在 Signing 里换成自己的开发团队，选模拟器或 iPhone 运行。

打开 App 后到「设置」里填自己的 API Key 并选模型。不填也能用：PayPay、支付宝、微信支付的账单列表截图在手机上识别，其他情况手动记账；拍照识别需要 Key。填了 Key 时，账单里的商家名会发给模型做分类（图片、金额和时间不发送）。

## 目录结构

```
receipt-lens/
├── ios-native/          # iPhone App（Swift / SwiftUI）
│   └── DabingLedger/
│       ├── App/         # 入口、主题
│       ├── Core/        # 数据模型、存储、统计
│       ├── Services/    # 模型调用、识别、语音、快捷指令
│       └── Views/       # 页面和组件
├── ms/                  # 后台服务（Spring Boot，开发中，App 目前不依赖它）
├── specs/               # 后台的需求和设计文档（Spec Kit）
└── doc/
    ├── requirement/     # 最初的 UI 设计说明和设计稿
    └── screenshots/     # README 里的截图
```

## 说明

- 现在只用开发签名装在 iPhone 上用过，没有上架 App Store。
- 上面的截图和部分功能描述来自之前的 React Native 版，还没有按原生版更新。
