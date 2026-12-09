<div align="center">

# 📒 Daftar — دفتر الديون

### Easy-peasy debt notebook for grocery shop owners

A light, modern, and beautiful Flutter app that replaces the old paper debt notebook:
write debts in seconds, never lose them, and get reminded automatically.

![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-FFCA28?style=for-the-badge&logo=firebase&logoColor=black)

</div>

---

## 💡 The Idea

Many grocery shop owners still write customer debts in a paper notebook or an old, ugly app.
**Daftar** makes it effortless:

- ➕ Add a debt in two taps: customer + amount
- ✅ Record partial or full payments just as fast
- 🔍 Search any customer instantly
- 📊 See today's total, total outstanding, and who owes the most

## ⭐ Core Features

### 1. Simple debt book
- Customer list with balance, phone number, and notes
- Debt entries with amount, date, and optional item note (e.g. "rice + oil")
- Partial payments, full settlement, and full history per customer
- Works **offline** first — syncs when internet is back

### 2. ☁️ Daily backup linked to email
- Sign in with the phone's **Google account / email**
- Automatic **daily backup** of all debts to the cloud (Firestore)
- Daily backup file also sent to the owner's **email** (PDF/Excel summary)
- Restore everything on a new phone just by signing in
- Manual "Backup now" button + export to PDF / Excel / WhatsApp

### 3. ⏰ Reminders
- Daily reminder to the owner: today's new debts and unpaid balances
- Gentle payment reminder message ready to send to the customer on **WhatsApp**
- Optional due date per debt with overdue highlighting

### 4. 🎨 Modern & beautiful
- Clean Arabic-first interface (RTL), big buttons, large readable numbers
- Dark mode, smooth animations, works on low-end phones

## 🚀 Extra Ideas (roadmap)

- 📷 Scan / attach a photo of the old paper notebook page per customer
- 🧾 Print or share a customer statement as PDF
- 👨‍👩‍👧 Family / employee accounts with permissions (cashier adds, owner approves)
- 📈 Simple reports: best customers, monthly debt vs. payments chart
- 🔐 PIN / fingerprint lock so nobody else opens the debt book
- 💱 Multi-currency support (YER / SAR / USD)
- 🏪 Optional mini inventory + daily sales, growing into a full shop app later

## 🛠️ Tech Stack

| Layer | Choice |
| --- | --- |
| App | Flutter (Android first) |
| Auth | Firebase Auth (Google sign-in with phone email) |
| Database | Cloud Firestore (offline persistence) + local cache |
| Backup | Firestore sync + daily email export (PDF/Excel) |
| Notifications | Local notifications + FCM |
| State | Riverpod |

## 📦 Main Packages

```yaml
dependencies:
  flutter_riverpod: ^2.5.1
  firebase_core: ^3.6.0
  firebase_auth: ^5.3.1
  google_sign_in: ^6.2.1
  cloud_firestore: ^5.4.4
  hive_flutter: ^1.1.0
  flutter_local_notifications: ^17.2.3
  workmanager: ^0.5.2
  pdf: ^3.11.1
  printing: ^5.13.2
  excel: ^4.0.6
  share_plus: ^10.0.2
  url_launcher: ^6.3.0
  intl: ^0.19.0
```

## 🗂️ Project Structure (planned)

```text
lib/
  main.dart
  app/            # theme, routes
  features/
    auth/         # Google sign-in
    customers/    # list, add, details
    debts/        # add debt, payment, history
    backup/       # daily backup, export, restore
    reminders/    # notifications, WhatsApp message
    reports/      # totals, charts, PDF statement
  shared/         # widgets, utils, models
```

## 📌 Status

🚧 Project created — idea, features, and packages defined. Development starting soon.

---

<div align="center">

Built by [aboodissa](https://github.com/abdulrhman4iss) — Laravel · Flutter · React

</div>
