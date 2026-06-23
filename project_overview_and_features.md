# RupeeRadar: Architectural Overview and Feature Documentation

Welcome to the technical documentation for **RupeeRadar** (`expense_intelligence`), a smart, local-first personal finance and expense tracking application built with Flutter.

---

## 🚀 Key Features

RupeeRadar is designed to simplify financial tracking by automating transaction capture while preserving user privacy through offline, local-first storage.

### 1. Multi-Channel Transaction Capture
*   **Automatic SMS Scanning:** Periodically scans the inbox for financial SMS messages from banks or payment gateways (like HDFC, SBI, ICICI, etc.) using platform-specific channels.
*   **Notification Listener Service:** Captures transaction details directly from active push notifications sent by payment and shopping apps (such as Google Pay, PhonePe, Paytm, Amazon, etc.).
*   **Manual Entry:** Provides a manual input screen allowing users to log transaction details (amount, category, payment source, merchant, date, and notes) when automatic capture is not applicable.

### 2. Intelligent Transaction Parser
*   **Amount & Type Extraction:** Uses regular expressions to extract amounts in INR (e.g., `Rs.`, `₹`, `INR`) and determines if the transaction is a **Debit** (spent) or **Credit** (received) based on semantic scoring of keywords.
*   **Merchant Detection:** Extracts the merchant name or payment recipient from the notification or SMS body.
*   **Automated Categorization:** Classifies transactions into standard categories (Food, Grocery, Shopping, Transport, Bills, Entertainment, Health, Transfer, Salary, or Other) based on keywords and merchant patterns.
*   **Payment Source Mapping:** Maps transaction events to specific channels (Google Pay, PhonePe, Paytm, Amazon Pay, CRED, BHIM UPI, Credit/Debit Cards, Net Banking, Cash, Bank App, or Other).

### 3. Smart Deduplication & Enrichment
*   **Overlapping Event Merging:** If the same transaction is captured from multiple channels (e.g., both an SMS and a push notification arrive for the same purchase within a 15-minute window), they are automatically merged into a single entry.
*   **Data Enrichment:** Prioritizes notification data over SMS for higher detail (such as precise merchant tags), but preserves payment source details from SMS if notification info is generic.

### 4. Advanced Analytics & Dashboards
*   **Interactive Visual Charts:**
    *   **Expense Categories (Pie Chart):** Visualizes spending distribution across categories and highlights the highest spending category.
    *   **Source Cluster Chart (Bar Chart):** Shows the balance of spent vs. received amounts across different payment instruments/sources.
    *   **Weekly/Monthly Trends (Line Chart):** Uses `fl_chart` to trace debit and credit trajectories over time.
*   **Comparison Statistics:** Computes Week-over-Week (WoW) and Month-over-Month (MoM) spending comparisons with visual indicators.
*   **Recurring & Auto-Debit Detection:** Scans transaction patterns to identify recurring bills, subscriptions, auto-debits, or SIPs, calculating average amounts and occurrences.

### 5. Category Budget Thresholds
*   **Custom Thresholds:** Allows users to set monthly budget limits for specific categories (linked directly) or specific merchant query names.
*   **Smart Alerts:** Monitors spending and triggers local system alerts when utilization exceeds **80%** of the allocated budget.

### 6. Privacy & App Security
*   **App Lock:** Secure access protection using a custom 4–6 digit PIN or local device biometrics (fingerprint/face unlock).
*   **Session State Memory:** Automatically locks the application interface when minimized or sent to the background.
*   **Theme Control:** Supports System, Light, and Dark themes.

---

## 🏗️ How it Works (System Architecture & Data Flow)

RupeeRadar relies on a reactive, event-driven, and local-first architecture built around Flutter's `ChangeNotifier` state management and `shared_preferences` storage.

```mermaid
graph TD
    A[SMS Inbox Scanner] -->|SmsMessage| D[TransactionParser]
    B[Push Notification Listener] -->|Event Channel Map| D
    C[Manual Input Form] -->|Manual Transaction| E[TransactionRepository]
    
    D -->|Parsed Transaction| E
    E -->|Deduplication & Enrichment| F[DeduplicationService]
    F -->|Clean Transaction| G[Local Database: SharedPreferences]
    G -->|Updates UI State| H[Notifier & App Views]
    
    E -->|Check Budget| I[CategoryThresholdService]
    I -->|Utilization >= 80%| J[LocalAlertService]
    J -->|Push Alert| K[System Notification Tray]
```

### 1. Initialization Phase (`main.dart`)
Upon startup, the application performs asynchronous initialization of all singletons:
1.  **`AppInstallService`:** Establishes the initial installation timestamp. The app *only* processes transactions that occur after this time to prevent polluting the dashboard with history.
2.  **`ThemeService`, `ProfileService`, & `AppLockService`:** Restore UI themes, user preferences (e.g., name), and security configuration.
3.  **`FilterPreferencesService` & `CategoryThresholdService`:** Load period filters and category budget rules.
4.  **`TransactionRepository`:** Loads saved transactions from `shared_preferences`, marks recurring flags, and starts listening.

### 2. Transaction Stream & Parsing Lifecycle
When a financial message arrives:
1.  **Capture:** The native side (Java/Kotlin on Android) intercepts incoming SMS/notifications and sends them to Flutter via `EventChannel` (for streaming notifications) or `MethodChannel` (for inbox fetching).
2.  **Parsing (`TransactionParser`):**
    *   Determines if text is financial.
    *   Finds amount, transaction type (debit/credit), merchant, payment source, and category.
    *   Identifies if it has auto-debit triggers (keywords like `standing instruction`, `sip`, `mandate`).
3.  **Deduplication (`DeduplicationService`):**
    *   Compares the new transaction with existing ones within a 15-minute threshold.
    *   If a match is found, it updates the existing entry by enriching fields (e.g., merging merchant names or choosing the most detailed description).
    *   If no match is found, it adds it as a new transaction.
4.  **Storage:** Writes the updated list to `SharedPreferences` as serialized JSON and calls `notifyListeners()`.
5.  **Budget Guard (`CategoryThresholdService`):**
    *   Runs a budget verification check.
    *   If spending on a category exceeds 80% of its budget, it calls `LocalAlertService` to fire a native local notification alert to the user.

---

## 📁 Codebase Directory Structure

```text
lib/
│
├── main.dart                      # App entry point, lifecycle observer, & root initialization
│
├── models/                        # Data structures & schemas
│   ├── category_budget_entry.dart # Category budget limits
│   ├── expense_category.dart      # Category enum definitions, colors, and icon mappings
│   ├── payment_source.dart        # Payment source configurations
│   ├── period_filter.dart         # Date filter presets (week, month, quarter, year)
│   ├── sms_message.dart           # SMS data structures
│   └── transaction.dart           # Transaction model schema
│
├── screens/                       # User interfaces
│   ├── add_transaction_screen.dart# Form to log transactions manually
│   ├── app_lock_screen.dart       # Security PIN/Biometric overlay screen
│   ├── history_screen.dart        # List view of transactions with category/source filters
│   ├── home_screen.dart           # Dashboard showing summary cards, category pie charts, & breakdown
│   ├── main_shell.dart            # Tab shell wrapper, SMS/Notification listener orchestration
│   ├── profile_screen.dart        # Profile settings, PIN setup, biometrics configurations
│   ├── splash_screen.dart         # Intro logo animation
│   └── statistics_screen.dart     # FlCharts rendering, wow-compare, budget control center
│
├── services/                      # Business logic, native channels, parsing, repository
│   ├── app_install_service.dart   # Tracking installation boundary
│   ├── app_lock_service.dart      # Biometrics & PIN lock controller
│   ├── category_threshold_service.dart # Category budget limit calculator
│   ├── deduplication_service.dart # Deduplicates multiple streams of same transaction
│   ├── filter_preferences_service.dart # Holds current active history filters
│   ├── local_alert_service.dart   # System notifications pusher
│   ├── notification_service.dart  # Native EventChannel listener for notifications
│   ├── profile_service.dart       # Local user profile information store
│   ├── recurring_detector.dart    # Recurring and auto-debit pattern identifier
│   ├── sms_service.dart           # Native MethodChannel listener for SMS inbox
│   ├── theme_service.dart         # Light/Dark mode state holder
│   ├── transaction_parser.dart    # Natural Language text parsing engine
│   └── transaction_repository.dart# Central transaction database controller
│
└── widgets/                       # Reusable UI component elements
    ├── category_pie_chart.dart    # High-performance pie chart
    ├── period_filter_chips.dart   # Selectable chips for time window filters
    ├── permission_banner.dart     # System permission warning banner
    ├── rupee_radar_logo.dart      # Brand asset component
    ├── source_breakdown_list.dart # Text list of payments per source
    ├── source_cluster_chart.dart  # Bar chart comparing debit vs. credit per source
    ├── summary_cards.dart         # Large summary widgets (Spent, Received, Counts)
    ├── transaction_filters.dart   # Filter sheet options
    └── transaction_tile.dart      # Elegant transaction list tile item
```
