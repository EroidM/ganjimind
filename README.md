# Ganjimind — Personal Finance Tracker

> AI-powered · SMS-aware · Offline-first · Android APK

---

## Architecture at a glance

```
INPUT LAYER
  Manual (FAB form)  ──┐
  SMS parser         ──┼──▶  Validation + Dedup Gate
  AI (Groq API)      ──┘            │
                                    ▼
ENGINE LAYER              Transaction Engine
                          (TransactionRepository)
                                    │
STORAGE LAYER        ┌──────────────┤──────────────┐
                  Hive (primary)            Firebase (sync)
                     └──────────────┬──────────────┘
                                    ▼
STATE LAYER               Riverpod Providers
                    (reactive, zero reload buttons)
                                    │
UI LAYER         Dashboard · Transactions · Insights · Goals
```

---

## Core principle

**Every transaction goes through ONE engine.  
The balance is ALWAYS derived, never stored.**

---

## Folder structure

```
lib/
├── main.dart                          # Entry point
├── app_shell.dart                     # Bottom nav shell + FAB
│
├── core/
│   ├── models/
│   │   ├── transaction_model.dart     # THE data unit
│   │   ├── transaction_model.g.dart   # Hive adapters
│   │   └── parse_failure_log.dart     # SMS failure log
│   ├── database/
│   │   ├── local_database.dart        # Hive wrapper (READ/WRITE gate)
│   │   └── transaction_repository.dart # Engine — validation + CRUD
│   ├── providers/
│   │   └── transaction_providers.dart # Riverpod providers
│   └── utils/
│       └── formatters.dart            # Currency + date helpers
│
├── features/
│   ├── dashboard/
│   │   └── dashboard_screen.dart      # Balance card + ring chart
│   ├── transactions/
│   │   ├── transactions_screen.dart   # Full list + filter
│   │   └── add_transaction_sheet.dart # FAB bottom sheet
│   ├── sms/
│   │   └── sms_parser.dart            # M-Pesa + bank parser (Phase 3)
│   ├── insights/
│   │   └── insights_screen.dart       # AI chat stub (Phase 4)
│   └── goals/
│       └── goals_screen.dart          # Goals stub (Phase 5)
│
└── shared/
    ├── theme/
    │   └── app_theme.dart             # Design system — colors, typography
    └── widgets/
        └── app_widgets.dart           # Reusable components
```

---

## Design System

| Token | Value |
|-------|-------|
| Background | `#0F1117` |
| Surface | `#1A1D27` |
| Income color | `#4CAF50` (green) |
| Expense color | `#EF5350` (red) |
| Brand | `#1A6B5A` (deep teal) |
| Typography | Inter (Google Fonts) |
| Corner radius | 8 / 12 / 16 / 24px |
| Spacing | 4 / 8 / 16 / 24 / 32 / 48px |

---

## Transaction Model

```dart
TransactionModel {
  id:          String    // UUID v4 — immutable
  amount:      double    // Always positive (> 0)
  type:        TransactionType   // income | expense
  category:    TransactionCategory
  timestamp:   DateTime
  source:      TransactionSource // manual | sms | ai
  notes:       String?
  smsHash:     String?  // dedup key for SMS entries
  externalRef: String?  // M-Pesa code / bank ref
}
```

**Balance is computed as:**  
`balance = Σ(income amounts) - Σ(expense amounts)` — always from the raw list, never cached.

---

## Development Phases

| Phase | Status | Scope |
|-------|--------|-------|
| 1 | ✅ **Complete** | Transaction engine + local DB + dashboard UI |
| 2 | 🔜 Next | Firebase sync + full dashboard polish |
| 3 | 🔜 | SMS integration (M-Pesa + bank — parser is ready) |
| 4 | 🔜 | AI assistant (Groq API chat) |
| 5 | 🔜 | Goals, reminders, notifications |

---

## Getting started

### Prerequisites

- Flutter 3.19+
- Dart 3.1+
- Android SDK (min API 21)
- Java 17

### Run

```bash
flutter pub get
flutter run --debug                    # Hot reload dev
flutter build apk --release           # Production APK
```

### Code generation (if you modify the model)

```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

---

## Phase 3 — SMS Setup

The `SmsParser` class is ready. To wire it up:

1. Add `telephony` permission request in the onboarding flow  
2. Create `SmsService` that calls `telephony.listenIncomingSms()`  
3. Pipe each incoming message through `SmsParser.instance.parse()`  
4. On `ParseSuccess`, call `transactionNotifier.addTransaction(source: TransactionSource.sms, smsHash: result.smsHash, ...)`  
5. On `ParseFailure`, write to `ParseFailureLog` for debugging

---

## Phase 4 — AI Setup

Groq API key is stored in a `.env` file (never committed):

```
GROQ_API_KEY=your_key_here
```

Load with `flutter_dotenv`. The AI screen sends the user's spending context + message to:  
`POST https://api.groq.com/openai/v1/chat/completions`  
Model: `llama3-8b-8192`

**AI must not modify transactions without explicit user confirmation.**

---

## Failure prevention checklist

- [ ] Amount > 0 enforced at model level (assert) + repository level (validation)
- [ ] Duplicate IDs rejected by `LocalDatabase.addTransaction`
- [ ] Duplicate SMS rejected by `smsHashExists` before saving
- [ ] Future timestamps rejected by repository validator
- [ ] Balance is never stored — always recomputed from event list
- [ ] UI updates driven by Hive stream — zero manual reload calls
