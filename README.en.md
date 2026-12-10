# 大饼记账 (Dabing Cat Ledger) · Receipt Lens

[中文](README.md) · [日本語](README.ja.md) · **English**

An iPhone expense tracker for people living in Japan. **Snap a supermarket receipt and it becomes an item-by-item record**, so you can see how much you spent each month, where it went and whether things are getting more expensive. Dabing is a tabby cat.

- Product names follow the interface language (translated into English or Chinese; the Japanese interface keeps the receipt's wording) and are sorted into categories such as groceries, snacks and household.
- Data stays on your phone. No account, no server.
- Two looks you can switch at any time: **normal** and **cyber pixel**.
- The interface is available in **Chinese, Japanese and English**. It follows the system language by default and can be changed in Settings.

## Screenshots

> Taken in the iOS Simulator with the Chinese interface. All data is made up.

<table>
  <tr>
    <td align="center"><img src="doc/screenshots/minimal-home.jpg" width="220" alt="Home"><br>Home · this month</td>
    <td align="center"><img src="doc/screenshots/minimal-prices.jpg" width="220" alt="Price tracking"><br>Price tracking</td>
    <td align="center"><img src="doc/screenshots/minimal-stats-month.jpg" width="220" alt="Monthly categories"><br>Monthly categories</td>
    <td align="center"><img src="doc/screenshots/cyber-home.jpg" width="220" alt="Cyber pixel home"><br>Cyber pixel</td>
  </tr>
</table>

## Features

**Recording**
- **Receipt scanning**: take or pick a photo to read the store, time, payment method and every item.
- **Consumption tax**: for tax-excluded receipts the tax is recorded separately, so the total matches the receipt.
- **Bill and order screenshots**: record PayPay, Alipay and WeChat histories or online orders in bulk.
- **Say it**: chat with Dabing or use voice input. Recurring expenses and income can be set up too.
- **Review and edit**: uncertain items are flagged, and you can enter records by hand.
- **Multiple currencies**: foreign receipts are converted at the rate of the purchase date.

**Managing**
- **Ledgers**: besides your personal ledger, create travel ledgers with their own budget.
- **Accounts and balances**: cash, cards, PayPay and others are deducted automatically. Viewing balances requires Face ID.
- **Recurring entries**: rent, phone bills and salary are recorded on their day.
- **Budgets**: a monthly total and per-category budgets.
- **Categories**: add, rename, delete and pick icons.

**Viewing**
- **Home**: this month's spending, income, net and budget progress.
- **Stats**: monthly report, calendar, charts, yearly trend and summary.
- **Price tracking**: the price of an item over time and across stores.
- **Details**: search by store, item or category and filter by date and amount.
- **Widgets and shortcuts**: Home and Lock Screen widgets, Siri, and Back Tap to record from a screenshot.

**Data**
- **Backup and restore**: export JSON (optionally with photos). An automatic backup is made on the first launch each day and the last 7 are kept. Categories and icons you added are not included.
- **CSV export**: opens in Excel or Numbers.
- **Duplicate receipts**: likely duplicates are flagged and can be merged and undone.

## Tech stack

| Part | Used |
| --- | --- |
| App | Swift, SwiftUI, WidgetKit (iOS 17 or later) |
| Recognition and assistant | Claude, or OpenAI, Gemini, DeepSeek or any OpenAI-compatible API |
| On device | Vision (OCR), App Intents, Speech, LocalAuthentication (Face ID) |
| Storage | SwiftData and UserDefaults; photos in the app's Documents; API key in the Keychain |
| Charts | Swift Charts |

## Getting started

Open `ios-native/DabingLedger.xcodeproj` in Xcode, change Signing to your own team (both the app and widget targets, and the App Group), then run on a simulator or iPhone.

In the app, swipe right on Home (or tap the avatar), open the Dabing settings, enter your own API key and choose a model. Without a key, bill-history screenshots are still read on the device and you can enter records by hand; reading photos needs a key.

**What goes over the network**: for recognition and chat, the relevant content (receipt images, bill text, your questions and the records looked up) is sent to the model provider you chose. Exchange-rate lookups send only currencies and dates.

## Notes

- Available on the App Store (except mainland China).

## License

The code is released under the [MIT License](LICENSE).

The following are **not** covered by the MIT License, all rights reserved: the name "大饼记账", the app icon, the likeness of Dabing the tabby cat and related artwork (including pixel versions), and screenshots and design drafts that show them.

The pixel font Fusion Pixel is used under the OFL, see `ios-native/DabingLedger/Fonts/FusionPixel-OFL.txt`.
