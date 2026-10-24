# BEDER (የብድር ደብተር)
## Complete Product Requirements Document & Technical Specification
**Version:** 1.0 (MVP Release)  
**Target Market:** Ethiopia (Addis Ababa & Regional Commercial Centers)  
**Target Users:** Neighborhood Kiosk (*Suq*) Owners, Small Retailers, Fruit/Vegetable Vendors (*Gulit*), Mini-markets  
**Core Model:** 100% Free, Offline-First, Zero-Friction (No Mandatory Account Creation)

---

## 1. Executive Summary & Core Philosophy

### 1.1 The Core Mission
Replace the fragile, grease-stained paper *Ye-Beder Debter* (የብድር ደብተር) used by Ethiopian neighborhood shopkeepers with a simple, private, offline digital notebook that runs seamlessly on low-cost Android smartphones.

### 1.2 Guiding Product Principles
1. **Zero-Friction First Run (No Account Required):** Shopkeepers will not be forced to sign up with email, password, or SMS verification. They open the app, enter their shop name, and start recording transactions within 10 seconds.
2. **100% Free to Build Trust:** No artificial customer limits, no trial periods, and no locked basic features. Rapid adoption and word-of-mouth distribution in local communities (*seferoch*) takes precedence over premature monetization.
3. **Single-Player Utility:** The customer does not need an account, smartphone, or app installed. Only the shopkeeper uses the app.
4. **Resilient Offline Architecture:** 100% of ledger actions (creating customers, adding credit, recording repayments, generating reports) must work without an active internet connection.
5. **Cultural & Linguistic Authenticity:** Built specifically for Ethiopian commerce, featuring native support for **Amharic (አማርኛ)**, **Afaan Oromo**, and **English**, dual **Ethiopian Calendar (E.C.)** and Gregorian Calendar (G.C.) dates, and Ethiopic character search normalization.

---

## 2. User Roles & Ecosystem Structure

```
+-------------------------------------------------------+
|                    SHOP OWNER                         |
|  - Manages shop data on device                        |
|  - Enters customers, credit, and repayments           |
|  - Retains 100% data ownership locally                |
+-------------------------------------------------------+
                           |
            Records transactions & sends reminders
                           v
+-------------------------------------------------------+
|                    CUSTOMER                           |
|  - No account, no app, no password                    |
|  - Buys on credit and repays as usual                 |
|  - Receives respectful SMS / Telegram payment notices |
+-------------------------------------------------------+
```

---

## 3. Detailed Functional Requirements

### Module 1: Zero-Friction Shop Setup & Local Profile (UPDATED)

* **1.1 Instant First-Launch Onboarding:**
  * Screen 1 asks for only 3 fields:
    1. **Shop Name** (e.g., *አበበ ሱቅ* or *Bekele Kiosk*)
    2. **Owner's Name** (optional)
    3. **Language Selection** (Amharic [Default], Afaan Oromo, English)
  * Tap **"ጀምር / Start Using"** &rarr; Immediate access to the main dashboard.
  * No email, no password, no network connection required.
* **1.2 Optional Security (PIN / Biometric):**
  * Optional 4-digit security PIN or fingerprint lock to prevent unauthorized customers or family members from viewing the shop's credit book.
* **1.3 Shop Settings & Preferences:**
  * Edit Shop Name and Owner Contact Phone.
  * Configure Default Payment Receiving Channels: Telebirr Account Number, CBE Birr Account Number, Bank Account Number (displayed inside payment reminders).
  * Calendar Preference: Toggle between **Ethiopian Calendar (ዓ.ም)** and Gregorian Calendar (G.C.).
  * Number formatting in **ETB (ብር)**.

---

### Module 2: Customer Management

* **2.1 Adding a Customer:**
  * Customer Name (Required).
  * Phone Number (Optional — a customer can buy on credit even if they do not own a phone).
  * Customer Address / Nickname (e.g., *አበበ (የወ/ሮ አልማዝ ልጅ)* / *ከቤተክርስቲያኑ ጀርባ*) to prevent confusion in neighborhoods where multiple customers share identical names.
* **2.2 Amharic Fidel Search & Phonetic Normalizer (NEW CRITICAL ADDITION):**
  * When searching customer names, the search engine must automatically normalize interchangeable Ge'ez characters:
    * `ሀ`, `ሐ`, `ኀ` treated as equivalent
    * `ሰ`, `ሠ` treated as equivalent
    * `አ`, `ዐ` treated as equivalent
    * `ጸ`, `ፀ` treated as equivalent
  * Searching *አበበ* will find *ዐበበ*.
* **2.3 Customer Ledger Profile:**
  * Header Card: Total Outstanding Debt, Total Historical Credit, Total Repayments.
  * Timeline of every transaction (Red badge for Credit, Green badge for Payment).
  * Quick Action Buttons: **[+ Credit]**, **[+ Payment]**, **[Send Reminder]**, **[Call]**.
* **2.4 Customer List Sorting & Filtering:**
  * Sort by: Highest Debt (Default), Recently Active, Oldest Unpaid Debt, Alphabetical.
  * Filter: "Owing Customers Only", "Settled / Zero Balance", "All Customers".
* **2.5 Archival & History Protection:**
  * Inactive customers can be archived from the active view, but their financial history is permanently retained for legal and historical reconciliation.

---

### Module 3: Credit Recording Engine (The Heart of Beder)

* **3.1 Flexible Credit Entry Modes:**
  * **Mode A: Quick Total Entry (Fast Counter Mode):**
    * For busy hours: Shopkeeper enters a single total amount (e.g., `100 ETB`) and an optional quick note (e.g., *ዘይት እና ስኳር*).
    * Integrated POS Numpad with quick arithmetic (`+`, `-`) directly in the keypad.
  * **Mode B: Multi-Item Itemized Entry:**
    * Add individual items: Item Name, Quantity, Unit Price.
    * Auto-calculates line item totals and the grand total.
* **3.2 Transaction Metadata:**
  * Auto-recorded date and time (saved both in UTC and converted to Ethiopian Calendar).
  * Optional voice note attachment (NEW: 5-second audio memo for fast verbal recording).
  * Immediate balance recalculation and high-contrast confirmation toast.
* **3.3 Offline Storage Guarantee:**
  * Transactions write directly to local on-device SQLite / Hive storage with atomic commits. Never fails due to bad network.

---

### Module 4: Repayments & Debt Settlement

* **4.1 Payment Entry Options:**
  * Full Settlement (1-tap clears the exact remaining balance).
  * Partial Repayment (any custom amount).
* **4.2 Payment Channel Tagging:**
  * Tag payment method for shopkeeper's personal accounting:
    * Cash (*በጥሬ ገንዘብ*)
    * Telebirr (*በቴሌብር*)
    * CBE Birr (*በሲቢኢ ብር*)
    * Bank Transfer / Other (*በባንክ*)
* **4.3 Payment Verification Principle:**
  * The app explicitly clarifies: Tagging a payment as "Telebirr" records the owner's confirmation that they checked their SMS/wallet. It does not auto-verify without API integration.
* **4.4 Duplicate Entry Safeguard:**
  * If a shopkeeper submits the exact same payment amount for the same customer within 60 seconds, display a warning dialog to prevent double-charging.

---

### Module 5: Customer Reminders & Communication (Multi-Channel)

* **5.1 1-Tap Native SMS Dispatch (Free to the App):**
  * Uses Android's native SMS intent (`sms:URI`). Does not require expensive third-party SMS server gateways.
  * Shopkeeper taps "Send Reminder" &rarr; opens pre-filled SMS app &rarr; taps send using their existing mobile airtime package.
* **5.2 Free Telegram / WhatsApp Share Option (NEW ADDITION):**
  * Because Telegram is universally popular in Ethiopia and consumes negligible data, add a **[Share to Telegram]** button that sends the customer an instant receipt or balance reminder with zero SMS cost.
* **5.3 Respectful Local Language Templates:**
  * **Amharic (አማርኛ):**
    > *"ሰላም [ስም]፣ ከ[የሱቅ ስም] የወዳጅነት ማስታወሻ ነው። ቀሪ የብድር ሂሳብዎ [መጠን] ብር ነው። በቴሌብር በ [ስልክ] ወይም በCBE በ [ሒሳብ] መክፈል ይችላሉ። እናመሰግናለን!"*
  * **Afaan Oromo:**
    > *"Nagaa [Maqaa], Suuqi [Maqaa Suuqi] irraa. Liqiin keessan hafe Qr [Hamma] dha. Karaa Telebirr [Lakk] ykn CBE [Lakk] kaffaluu dandeessu. Galatoomaa!"*
  * **English:**
    > *"Hello [Name], this is a friendly reminder from [Shop Name]. Your outstanding balance is [Amount] ETB. You can pay via Telebirr at [Phone] or CBE at [Account]. Thank you!"*
* **5.4 Reminder Audit Log:**
  * Tracks last reminder sent date and time on the customer profile to prevent embarrassing, excessive messaging.

---

### Module 6: Dashboard & Real-Time Business Insights

* **6.1 Top Metrics Row:**
  * **ጠቅላላ የሚሰበሰብ ብድር (Total Outstanding Credit):** In bold red.
  * **ዛሬ የተሰበሰበ (Collected Today):** In bold green.
  * **ዛሬ የተሰጠ ብድር (Credit Given Today):** In amber.
  * **ባለዕዳ ደንበኞች (Active Debtors Count):** Total count of people owing.
* **6.2 Quick Action Floating Action Buttons:**
  * **[+ አዲስ ብድር / New Credit]**
  * **[+ ክፍያ ተቀበል / Record Payment]**
* **6.3 High-Risk / Attention List:**
  * Highlight debts untouched for over 30 days (*ያልተከፈለ ከ 30 ቀናት በላይ*).
* **6.4 Offline Indicator:**
  * Subtle green checkmark indicator showing "100% Offline & Saved on Device".

---

### Module 7: Transaction Corrections & Dispute Prevention

* **7.1 Non-Destructive Corrections:**
  * Financial records are never deleted silently.
  * If a transaction of 500 ETB was entered by mistake instead of 50 ETB, the shopkeeper records a "Correction / Reversal" with an optional note (*"የቁጥር ስህተት"*).
* **7.2 Shareable Customer PDF / Image Statement:**
  * Generates a clean, branded receipt or statement showing every item, date, and repayment to resolve customer disputes calmly.

---

### Module 8: Data Backup, Recovery & Export

* **8.1 Automatic Local Backup:**
  * Every night or on app exit, auto-exports an encrypted JSON backup file into the device's internal `Documents/BederBackup/` folder.
* **8.2 1-Tap Google Drive Cloud Backup (Optional):**
  * When internet is available, shopkeeper can tap "Backup to Google Drive" using their Android Google account without needing a Beder company account.
* **8.3 Export to Excel / CSV / PDF:**
  * Export the entire shop's debtor list and transaction history for printing or personal accounting.

---

## 4. Technical Architecture & Technology Stack

| Component | Choice | Justification |
| :--- | :--- | :--- |
| **Framework** | **Flutter (Dart)** | High-performance, native 60fps on cheap Android phones, perfect Unicode rendering for Ethiopic Fidel fonts. |
| **Local Database** | **Isar Database / SQLite (sqflite)** | Blazing fast offline read/writes, ACID-compliant transactions, zero server dependency. |
| **State Management** | **Flutter Riverpod** | Predictable, reactive, testable state architecture. |
| **Typography & Fonts** | **Noto Sans Ethiopic / Nyala** | Crisp rendering of all 300+ Fidel glyphs and punctuation marks (`፦`, `፣`, `፤`, `።`). |
| **SMS Integration** | `url_launcher` (sms: intent) | Zero ongoing SMS gateway costs, 100% privacy compliance. |
| **File Generation** | `pdf` + `printing` packages | Generates localized Amharic PDF statements directly on the phone. |

---

## 5. Development Milestones & Phased Roadmap

```
+--------------------------------------------------------------------------+
| MILESTONE 1: Local Foundation & Instant Onboarding (Weeks 1-2)            |
| - Project initialization in Flutter                                      |
| - Zero-account setup screen (Shop Name, Language, Currency)             |
| - Local SQLite/Isar schema & database repository                         |
+--------------------------------------------------------------------------+
                                     |
                                     v
+--------------------------------------------------------------------------+
| MILESTONE 2: Customer Ledger & Quick Transaction Engine (Weeks 3-4)      |
| - Customer directory with Amharic Fidel fuzzy search                     |
| - Quick-Calculator Credit entry & multi-item entry                        |
| - Repayment recording with payment channel tags                          |
+--------------------------------------------------------------------------+
                                     |
                                     v
+--------------------------------------------------------------------------+
| MILESTONE 3: Localized Communication & Daily Dashboard (Weeks 5-6)       |
| - Multi-channel reminders (SMS & Telegram share)                         |
| - Dashboard analytics (Total outstanding, today collected, overdue list) |
| - Ethiopian Calendar (E.C.) date conversion engine                       |
+--------------------------------------------------------------------------+
                                     |
                                     v
+--------------------------------------------------------------------------+
| MILESTONE 4: PDF Statement Export, Backup & Play Store Release (Weeks 7-8)|
| - PDF statement generation for customers                                 |
| - Local auto-backup & Google Drive export                                |
| - Play Store listing optimization (Amharic keywords & screenshots)       |
+--------------------------------------------------------------------------+
```

---

## 6. Success Metrics for Version 1.0 (Play Store Launch)
* **Crash-free sessions:** > 99.5% on Android 8.0 through Android 15.
* **App Download Size:** Under **20 MB** (vital for Ethiopian mobile data conservation).
* **First Action Speed:** A new user records their first customer credit within **45 seconds** of initial download.
* **User Retention:** > 40% 30-day active ledger retention purely through organic utility.
