# Beder Debter (የብድር ደብተር)

A 100% free, offline-first Flutter digital credit notebook (*Ye-Beder Debter*) built for Ethiopian neighborhood shopkeepers (*suq* / kiosk owners and small retailers).

---

## Core Features

- **Zero-Friction Setup & Optional PIN Lock:** Start using in seconds with no sign-up, password, or internet connection; protect the ledger with an optional 4-digit PIN.
- **Multilingual UI:** Instant switching between **English**, **Afaan Oromo**, and **Amharic (አማርኛ)** with `Noto Sans Ethiopic` typography.
- **Ethiopian & Gregorian Calendars:** Accurate conversion and date formatting in both **Ethiopian Calendar (E.C. / ዓ.ም)** and **Gregorian Calendar (G.C.)**.
- **Customer Directory & Fidel Search:** Filter by *All*, *Owing Only*, *Settled*, or *Archived*; sort by *Highest Debt*, *Recently Active*, *Oldest Unpaid*, or *Name (A–Z)*; search Amharic names with Fidel phonetic normalization (`ሀ/ሐ/ኀ`, `ሰ/ሠ`, `አ/ዐ`, `ጸ/ፀ`).
- **Quick & Itemized Credit Recording:** Fast counter mode with quick `+`/`-` adjustments and common item chips, or multi-item itemized entry (`name × quantity × unit price`).
- **Repayments & Safeguards:** 1-tap full debt settlement, payment channel tagging (*Cash*, *Telebirr*, *CBE Birr*, *Bank Transfer*), and a 60-second duplicate payment warning.
- **Non-Destructive Corrections:** Reverse mistaken entries with an audit reason instead of silently deleting financial history.
- **Reminders & Statements:** Launch SMS, Telegram, WhatsApp, or phone calls with pre-filled payment details, track the last reminder date, and share formatted customer statements.
- **Local Backup, Restore & CSV Export:** Export and restore full JSON backups (from local files or clipboard) and export UTF-8 BOM CSV files for Excel/Sheets.

---

## Tech Stack

- **Framework:** Flutter (Dart `^3.11.4`)
- **Local Storage:** SQLite via `sqflite` + `SharedPreferences`
- **Typography:** `google_fonts` (`Noto Sans Ethiopic`)
- **External Intents:** `url_launcher` (`sms:`, `tel:`, `tg://`, `https://wa.me/`)

---

## Running & Testing

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm
```

For full product requirements, see [BEDER_REQUIREMENTS_SPECIFICATION.md](BEDER_REQUIREMENTS_SPECIFICATION.md).
