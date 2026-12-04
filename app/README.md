# 小票记账 App（React Native + Expo）

纯手机端的应用，不需要后台。所有数据都存在手机本地（SQLite）。

## 在 iPhone 上运行（不需要 Xcode）

1. 在 iPhone 上从 App Store 安装 **Expo Go**。
2. 在电脑上运行：

   ```bash
   cd receipt-lens/app
   npm install
   npx expo start
   ```

3. 用 iPhone 相机扫终端里的二维码，会在 Expo Go 里打开。手机和电脑要连同一个 Wi-Fi。

在浏览器里预览：`npx expo start --web`（网页版用 localStorage 存数据，只用来看界面）。

> Expo SDK 58 要求 Node.js 22.13 及以上版本，太旧会有警告。

## 安装到自己的 iPhone（独立 App，免费 Apple ID）

用 Xcode 和免费 Apple ID（Personal Team）签名，iPhone 用数据线连接 Mac。装好的 App 7 天后会打不开，
到时候连上手机重新执行下面的第 2、3 步就行，App 里的数据不会丢。

1. 只在第一次或改了 `app.json` 之后需要：生成 iOS 工程

   ```bash
   cd receipt-lens/app && DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer LANG=en_US.UTF-8 npx expo prebuild --platform ios
   ```

2. 编译 Release 版（代码和 `.env.local` 里的 Key 会打包进 App，不需要 Mac 开着）

   ```bash
   cd receipt-lens/app/ios && DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -workspace app.xcworkspace -scheme app -configuration Release -destination id=<iPhone 的 UDID> -derivedDataPath build -allowProvisioningUpdates -allowProvisioningDeviceRegistration build
   ```

   iPhone 的 UDID 用 `xcrun devicectl list devices` 查看。

3. 安装到手机

   ```bash
   DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun devicectl device install app --device <iPhone 的 UDID> receipt-lens/app/ios/build/Build/Products/Release-iphoneos/app.app
   ```

第一次打开前，在 iPhone 上：设置 → 通用 → VPN 与设备管理 → 点你的 Apple ID → 信任。

## 页面

| 页面 | 文件 |
| --- | --- |
| 首页 · 本月支出 | `src/screens/HomeScreen.tsx` |
| 拍小票 | `src/app/scan.tsx` |
| 识别结果确认 / 修改小票 | `src/app/confirm.tsx` |
| 单品价格追踪 | `src/screens/PricesScreen.tsx` |
| AI 助手 | `src/app/assistant.tsx` |
| 明细 | `src/screens/DetailsScreen.tsx` |
| 小票详情 | `src/app/receipt/[id].tsx` |
| 设置（预算、主色、数据） | `src/app/settings.tsx` |

## 代码结构

- `src/app/`：Expo Router 的页面路由
- `src/screens/`：底部导航里的三个标签页
- `src/components/`：通用组件（卡片、按钮、标签、底部导航、折线图、编辑弹窗）
- `src/lib/types.ts`：数据模型（小票、商品明细、置信度、商品主表 ID）
- `src/lib/store.tsx`：本地存储和全局状态
- `src/lib/stats.ts`：月度汇总、分类、价格历史、最便宜的店
- `src/lib/translator.ts`：日文商品名 → 中文 + 分类的本地词典
- `src/lib/receiptVision.ts`：拍照识别小票（把照片发给 Claude，返回店铺、日期、商品和合计）
- `src/lib/claude.ts`：Claude 客户端和 AI 助手用的查询工具
- `src/lib/assistant.ts`：本地版 AI 助手（识别意图 → 调用查询工具 → 文字 + 图表）

## 接入 Claude（AI 助手）

AI 助手和拍照识别都用 Claude Haiku 5.5（`claude-haiku-5-5`，在 `src/lib/claude.ts` 的 `CLAUDE_MODEL` 里改）。
模型自己决定调用哪些查询工具（月度概览、分类/商品支出、比较店铺、商品价格、小票列表），
工具在手机本地计算，模型只拿到计算结果。没配置 Key 或请求出错时，自动退回本地规则版。

1. 在 https://platform.claude.com 创建 API Key（按用量收费，不是免费的）。
2. 复制 `.env.example` 为 `.env.local`，填入 `EXPO_PUBLIC_ANTHROPIC_API_KEY=...`。
3. 重启开发服务器（改了环境变量或 `metro.config.js` 都要重启）：`npx expo start --clear`。

> `EXPO_PUBLIC_` 开头的变量会被打包进 app，只适合自己测试。要发布给别人用，Key 要放在后台，app 去调后台。
>
> `metro.config.js` 让 Metro 使用 SDK 的 CommonJS 版本，因为 SDK 的 ESM 版本在 Metro 下会出现循环引用错误。

## 现在的限制

- **拍照识别需要 Claude API Key。** 照片缩小后发给 Claude Haiku 5.5（`src/lib/receiptVision.ts`），
  返回店铺、日期、支付方式、商品（日文原名、中文、分类、价格、置信度）和合计。没有 Key 时拍照后要手动录入商品。
- **AI 助手在没有 Key 时是本地规则版**（`src/lib/assistant.ts`），能回答支出、分类、店铺、预算、商品价格这几类问题。
- 中文字体用系统自带的（苹方），金额用 IBM Plex Mono。
