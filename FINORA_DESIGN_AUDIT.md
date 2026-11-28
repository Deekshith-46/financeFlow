# FINORA – COMPLETE UI/UX AND DESIGN SYSTEM AUDIT

> **Audit Scope & Constraint Notice**: This is an audit-only architectural and UI/UX inspection report of the Finora (`financeflow`) Flutter codebase. Zero Dart files, UI components, themes, colors, animations, routes, dependencies, database schemas, or API handlers were modified during this audit. All file paths, symbol names, hex values, dependency versions, and behaviors documented below were verified directly from source inspection. Unimplemented capabilities are explicitly marked **`NOT IMPLEMENTED`**, and unverifiable details are marked **`UNKNOWN`**.

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [Project Structure and Architecture](#1-project-structure-and-architecture)
3. [Complete Screen Inventory](#2-complete-screen-inventory)
4. [Existing Light Theme Audit](#3-existing-light-theme-audit)
5. [Existing Dark Theme Audit](#4-existing-dark-theme-audit)
6. [Typography Audit](#5-typography-audit)
7. [Component and Design System Audit](#6-component-and-design-system-audit)
8. [Animation and Transition Audit](#7-animation-and-transition-audit)
9. [Dashboard Design Audit](#8-dashboard-design-audit)
10. [Income and Expense Design Audit](#9-income-and-expense-design-audit)
11. [Accounts Module Design Audit](#10-accounts-module-design-audit)
12. [Charts and Analytics Audit](#11-charts-and-analytics-audit)
13. [Responsiveness and Accessibility Audit](#12-responsiveness-and-accessibility-audit)
14. [Performance Audit](#13-performance-audit)
15. [Current Dependencies](#14-current-dependencies)
16. [Redesign Requirements](#15-redesign-requirements)
17. [Redesign Opportunity Analysis](#16-redesign-opportunity-analysis)
18. [Proposed Future Design System Architecture](#17-proposed-future-design-system-architecture)
19. [Proposed Redesign Implementation Roadmap](#18-proposed-redesign-implementation-roadmap)
20. [File Reference Appendix](#19-file-reference-appendix)

---

## Executive Summary

Finora (`financeflow` in `pubspec.yaml`, branded `'Finora'` via `lib/core/constants/app_strings.dart`) is a Riverpod-powered (`flutter_riverpod`), local-first personal finance Flutter application with optional backend sync, multi-account tracking, income/expense management, PDF/CSV financial reporting, and biometric/PIN app lock.

Visually, the current UI sits in a **transitional state**:
- It uses a Material 3 dual-theme system (`buildLightTheme` and `buildDarkTheme`) paired with a `ThemeExtension<FinoraTheme>` (`context.finora`), `GoogleFonts.manropeTextTheme()`, `flutter_animate`, `fl_chart`, and shared primitives in `lib/shared/widgets/` (`GlassCard`, `GlassButton`, `GlassSheet`, `GlassInputField`, `FinoraBackdrop`, `FinoraAnimatedNumber`, `FinoraStaggerItem`).
- Despite legacy "Glass" naming (`GlassCard`, `GlassButton`, `GlassSheet`, `glassWhite70`), **true glassmorphism (`BackdropFilter` / blur) is `NOT IMPLEMENTED`**; source comments explicitly document a previous shift to opaque solid cards (`"no transparency, no blur"`).
- **Light theme** uses `#F5F6FA` off-white scaffolds, `#FFFFFF` cards, `#FF6B6B` warm coral primary CTAs, `#7C5CBF` violet secondary accents, and pastel semantic card tints (`#E8FDF4` mint, `#FDE8F0` pink, `#E8F4FD` blue, `#EDE8FD` lavender, `#FDF3E8` peach, `#FDF9E8` yellow).
- **Dark theme** uses true AMOLED `#000000` (`AppColors.darkBg`) scaffolds with `#111118` / `#1A1A25` slate-black card surfaces, `#F5A87E` warm peach primary accents, and deep desaturated dark tints (`#0D2E1A`, `#2E0D1A`, `#0D1A2E`, `#1A0D2E`, `#2E1A0D`).
- **Key gaps identified for the next-generation iOS fintech redesign**:
  1. **Dark-mode contrast defects remain in `analytics_screen.dart`**, `add_account_screen.dart` (success dialog icon), and `expense_category_details_screen.dart` (`surface.withValues(alpha: 0.6)`), where light-mode tints (`AppColors.incomeBackground`, `AppColors.expenseBackground`, `AppColors.savingsBackground`, `AppColors.lavender`, `AppColors.skyBlue`, `AppColors.balanceTint`) are passed without dark-mode adaptation.
  2. **Visual brand identity vs. target direction**: Current brand accents are coral/peach (`#FF6B6B` / `#FFB347` / `#F5A87E`), whereas the target iOS fintech redesign moves toward **cool blue/indigo primary anchors**, **violet/lavender gradients**, **refined glassmorphism**, and **subtle realistic depth**.
  3. **Duplicated & fragmented UI**: `_CategoryCard`, `_MetricCard`, `_StatChip`, `_ChartLegend`, and `IncomeGlassCard` are duplicated across feature modules; `AuthHeader`, `AuthTextField`, and `AuthButton` exist as unused dead files; some screens use `GlassCard` with `FinoraBackdrop`, others use plain `Scaffold` + `SafeArea`; navigation mixes `MaterialPageRoute` with `_slideRoute` (`PageRouteBuilder`).
  4. **Missing iOS-grade motion & feedback polish**: No skeleton/shimmer loading states (`CircularProgressIndicator` only), no `Hero` transitions, no `AnimationController`-orchestrated chart or empty-state motion, and `FinoraAnimatedNumber` uses `key: ValueKey(value)` with `begin: 0.0`, causing numbers to count from zero on every state change rather than interpolating smoothly from the previous value.

---

## 1. Project Structure and Architecture

### 1.1 Architecture Pattern
Finora uses a **feature-first modular structure** backed by **Riverpod** (`ConsumerWidget`, `ConsumerStatefulWidget`, `NotifierProvider`, `AsyncNotifierProvider`, `Provider`) with local Hive CE persistence and background sync coordination:
- **`lib/core/`**: Cross-cutting constants, theme system, providers, utilities, Hive storage, HTTP sync client, and outbox queue.
- **`lib/models/`**: Immutable domain models (`AccountModel`, `CategoryModel`, `TransactionModel`, `UserModel`).
- **`lib/features/`**: Feature modules (`accounts`, `analytics`, `auth`, `expense`, `income`, `profile`, `shell`, `sync`) organized into `providers/`, `repositories/`, `services/`, `screens/`, and `widgets/`.
- **`lib/shared/widgets/`**: Reusable UI design primitives and custom modal selectors.

### 1.2 Complete `lib/` File Tree (Verified)

```text
lib/
├── main.dart
├── core/
│   ├── constants/
│   │   ├── app_colors.dart                  # Re-export of ../theme/app_colors.dart
│   │   └── app_strings.dart
│   ├── providers/
│   │   └── theme_mode_provider.dart
│   ├── services/
│   │   ├── database_service.dart
│   │   ├── finora_api_service.dart
│   │   ├── sync_coordinator.dart
│   │   ├── sync_payload.dart
│   │   └── sync_queue_service.dart
│   ├── theme/
│   │   ├── app_colors.dart
│   │   ├── app_theme.dart
│   │   ├── dark_theme.dart
│   │   ├── light_theme.dart
│   │   └── theme_extensions.dart
│   └── utils/
│       ├── currency_formatter.dart
│       └── user_date_formatter.dart
├── models/
│   ├── account_model.dart
│   ├── category_model.dart
│   ├── transaction_model.dart
│   └── user_model.dart
├── shared/
│   └── widgets/
│       ├── account_selector_sheet.dart
│       ├── category_selector_sheet.dart
│       ├── filter_selector_sheet.dart
│       ├── financeflow_mark.dart
│       ├── finora_animated_number.dart
│       ├── finora_backdrop.dart
│       ├── finora_stagger.dart
│       ├── glass_button.dart
│       ├── glass_card.dart
│       ├── glass_input_field.dart
│       └── glass_sheet.dart
└── features/
    ├── accounts/
    │   ├── providers/account_provider.dart
    │   ├── repositories/account_repository.dart
    │   └── screens/
    │       ├── account_details_screen.dart
    │       ├── accounts_screen.dart
    │       └── add_account_screen.dart
    ├── analytics/
    │   ├── providers/analytics_provider.dart
    │   ├── screens/
    │   │   ├── analytics_screen.dart
    │   │   └── financial_report_screen.dart
    │   ├── services/
    │   │   ├── analytics_service.dart
    │   │   └── financial_report_service.dart
    │   └── widgets/
    │       └── analytics_date_filter.dart
    ├── auth/
    │   ├── providers/auth_provider.dart
    │   ├── repositories/auth_repository.dart
    │   ├── screens/
    │   │   ├── login_screen.dart
    │   │   └── register_screen.dart
    │   └── widgets/
    │       ├── auth_button.dart
    │       ├── auth_header.dart
    │       └── auth_text_field.dart
    ├── expense/
    │   ├── providers/expense_provider.dart
    │   ├── repositories/expense_repository.dart
    │   ├── screens/
    │   │   ├── add_expense_screen.dart
    │   │   ├── expense_category_details_screen.dart
    │   │   ├── expense_screen.dart
    │   │   ├── expense_transaction_details_screen.dart
    │   │   └── expense_transaction_history_screen.dart
    │   └── widgets/
    │       ├── expense_category_card.dart
    │       ├── expense_category_editor.dart
    │       ├── expense_icons.dart
    │       └── expense_transaction_tile.dart
    ├── income/
    │   ├── providers/income_provider.dart
    │   ├── repositories/income_repository.dart
    │   ├── screens/
    │   │   ├── add_income_screen.dart
    │   │   ├── income_category_details_screen.dart
    │   │   ├── income_history_screen.dart
    │   │   ├── income_screen.dart
    │   │   └── income_transaction_details_screen.dart
    │   └── widgets/
    │       ├── category_transaction_list.dart
    │       ├── income_category_editor.dart
    │       ├── income_glass_card.dart
    │       ├── income_icons.dart
    │       └── income_transaction_tile.dart
    ├── profile/
    │   ├── providers/app_lock_provider.dart
    │   ├── screens/
    │   │   └── profile_screens.dart
    │   └── services/
    │       ├── app_lock_service.dart
    │       └── profile_image_service.dart
    ├── shell/
    │   └── screens/
    │       ├── auth_gate.dart
    │       └── financeflow_home_screen.dart
    └── sync/
        ├── providers/sync_provider.dart
        └── services/legacy_migration_service.dart
```

### 1.3 Entry Point, Navigation, and Routing

| Aspect | Actual Implementation | File Path |
|---|---|---|
| Entry point | `main()` initializes `SharedPreferences` (pre-reads `'theme_mode'`) and `DatabaseService.initialize()`, then mounts `ProviderScope` overriding `themeModeProvider` | `lib/main.dart` |
| Root app widget | `FinanceFlowApp` (`ConsumerStatefulWidget` + `WidgetsBindingObserver`), wraps tree in `FinoraAppLockScope`, configures `MaterialApp` (`useMaterial3` themes, `themeAnimationDuration: AppTheme.medium`) and mounts global `AppLockOverlay` inside `MaterialApp.builder` via `Overlay`/`OverlayEntry` | `lib/main.dart` |
| Auth gate | `AuthGate` switches between `_StartupScreen`, `_StartupError`, `LoginScreen`, and `FinanceFlowHomeScreen` via `ref.watch(authProvider)` | `lib/features/shell/screens/auth_gate.dart` |
| Main shell | `FinanceFlowHomeScreen` uses `Scaffold(extendBody: true)` with `IndexedStack` (`_selectedIndex`, 5 tabs) and custom `_SolidNavBar` | `lib/features/shell/screens/financeflow_home_screen.dart` |
| Bottom navigation | Custom floating solid pill bar (`_SolidNavBar`, height `66`, radius `24`, 5 `_NavItem` tabs: `Dashboard`, `Income`, `Expenses`, `Accounts`, `Profile`) with `HapticFeedback.selectionClick()`, `AnimatedContainer`, `AnimatedSwitcher`, `AnimatedDefaultTextStyle`. `NavigationBarThemeData` is configured in `light_theme.dart` / `dark_theme.dart` but overridden by `_SolidNavBar` | `lib/features/shell/screens/financeflow_home_screen.dart` |
| Routing system | Imperative `Navigator.of(context).push(...)` everywhere. No named routes, `go_router`, `auto_route`, or `onGenerateRoute`. Two route types: `_slideRoute` (`PageRouteBuilder` with fade + right-to-left slide) on Dashboard only; default `MaterialPageRoute` across all other screens | `lib/features/shell/screens/financeflow_home_screen.dart` (lines 928–940) and feature screens |

### 1.4 Theme, Assets, Fonts, Icons, Charts & Animation Libraries

| System | Implementation Details | File Path |
|---|---|---|
| Theme architecture | `AppTheme.light` (`buildLightTheme()`), `AppTheme.dark` (`buildDarkTheme()`), `FinoraTheme` (`ThemeExtension<FinoraTheme>` accessed via `context.finora`), `AppColors`, `ThemeModeController` (`themeModeProvider`). Backward-compatible alias `lib/core/constants/app_colors.dart` exports `../theme/app_colors.dart` | `lib/core/theme/*.dart`, `lib/core/constants/app_colors.dart`, `lib/core/providers/theme_mode_provider.dart` |
| Asset organisation | **NOT IMPLEMENTED** — `assets/` directory does not exist (`Test-Path assets` returned `False`), and `pubspec.yaml` declares no `assets:` or `fonts:` entries | `pubspec.yaml` |
| Image assets | None bundled. Brand mark is vector-drawn (`FinanceFlowMark` with `Icons.account_balance_wallet_rounded`). User profile photos are local files, `data:image/...` base64 URIs, `http(s)`/`blob:` URLs via `image_picker` + `image_cropper` | `lib/shared/widgets/financeflow_mark.dart`, `lib/features/profile/screens/profile_screens.dart` (`_profileImageProvider`) |
| Font configuration | `GoogleFonts.manropeTextTheme()` via `google_fonts: 6.3.3` (runtime/cached font loading); `'Manrope'` string hardcoded once in `_NavItem`'s `AnimatedDefaultTextStyle` | `lib/core/theme/light_theme.dart`, `lib/core/theme/dark_theme.dart`, `lib/features/shell/screens/financeflow_home_screen.dart:315` |
| Icon libraries | Material Rounded / Outlined icons (`uses-material-design: true`); `cupertino_icons: ^1.0.8` is declared in `pubspec.yaml` (`1.0.9` in `pubspec.lock`) with **zero usages** in `lib/` | `pubspec.yaml`, `lib/features/income/widgets/income_icons.dart`, `lib/features/expense/widgets/expense_icons.dart` |
| Animation libraries | `flutter_animate: ^4.5.2` + built-in Flutter implicit/explicit animations (`TweenAnimationBuilder`, `AnimatedContainer`, `AnimatedScale`, `AnimatedSwitcher`, `AnimatedDefaultTextStyle`, `AnimatedBuilder`, `PageRouteBuilder`). **No** Lottie, Rive, or Shimmer packages | `pubspec.yaml`, `lib/shared/widgets/finora_stagger.dart`, `lib/shared/widgets/finora_animated_number.dart` |
| Chart libraries | `fl_chart: ^1.3.1` (`BarChart`, `LineChart`, `PieChart`) | `lib/features/shell/screens/financeflow_home_screen.dart`, `lib/features/analytics/screens/analytics_screen.dart`, `lib/features/income/screens/income_category_details_screen.dart`, `lib/features/expense/screens/expense_category_details_screen.dart`, `lib/features/accounts/screens/account_details_screen.dart` |

---

## 2. Complete Screen Inventory

All implemented screens and full-screen overlays discovered under `lib/` are documented below.

> **Legend / Scope**: Edit Income, Edit Expense, and Edit Account are implemented via constructor parameters (`transaction:` / `account:`) on `AddIncomeScreen`, `AddExpenseScreen`, and `AddAccountScreen` rather than separate classes. Income & Expense category creation/editing are modal bottom sheets (`IncomeCategoryEditor`, `ExpenseCategoryEditor`) rather than standalone screens; `ExpenseScreen` uses the shared `ExpenseCategoryEditor` or category grid (note: `ExpenseScreen` `+ Add` navigates to `AddExpenseScreen` on line 465 rather than opening `ExpenseCategoryEditor`). Search & Filters are implemented via `IncomeHistoryScreen`, `ExpenseTransactionHistoryScreen`, `AccountDetailsScreen`, and `CategoryTransactionList`.

| # | Screen Name | Dart File Path |
|---|---|---|
| 1 | Auth Gate / Startup & Error | `lib/features/shell/screens/auth_gate.dart` |
| 2 | Login | `lib/features/auth/screens/login_screen.dart` |
| 3 | Register | `lib/features/auth/screens/register_screen.dart` |
| 4 | App Shell (Home + Bottom Nav) | `lib/features/shell/screens/financeflow_home_screen.dart` (`FinanceFlowHomeScreen`) |
| 5 | Dashboard | `lib/features/shell/screens/financeflow_home_screen.dart` (`_DashboardTab`) |
| 6 | Income Overview | `lib/features/income/screens/income_screen.dart` |
| 7 | Add / Edit Income | `lib/features/income/screens/add_income_screen.dart` |
| 8 | Income Category Details | `lib/features/income/screens/income_category_details_screen.dart` |
| 9 | Income History (Search & Filters) | `lib/features/income/screens/income_history_screen.dart` |
| 10 | Income Transaction Details | `lib/features/income/screens/income_transaction_details_screen.dart` |
| 11 | Expenses Overview | `lib/features/expense/screens/expense_screen.dart` |
| 12 | Add / Edit Expense | `lib/features/expense/screens/add_expense_screen.dart` |
| 13 | Expense Category Details | `lib/features/expense/screens/expense_category_details_screen.dart` |
| 14 | Expense History (Search & Filters) | `lib/features/expense/screens/expense_transaction_history_screen.dart` |
| 15 | Expense Transaction Details | `lib/features/expense/screens/expense_transaction_details_screen.dart` |
| 16 | Accounts Overview | `lib/features/accounts/screens/accounts_screen.dart` |
| 17 | Add / Edit Account | `lib/features/accounts/screens/add_account_screen.dart` |
| 18 | Account Details | `lib/features/accounts/screens/account_details_screen.dart` |
| 19 | Financial Insights (Analytics) | `lib/features/analytics/screens/analytics_screen.dart` |
| 20 | Reports & Exports | `lib/features/analytics/screens/financial_report_screen.dart` |
| 21 | Profile & Settings | `lib/features/profile/screens/profile_screens.dart` (`ProfileScreen`) |
| 22 | Personal Information (Edit Profile) | `lib/features/profile/screens/profile_screens.dart` (`EditProfileScreen`) |
| 23 | Change Password | `lib/features/profile/screens/profile_screens.dart` (`ChangePasswordScreen`) |
| 24 | Currency Settings | `lib/features/profile/screens/profile_screens.dart` (`CurrencySettingsScreen`) |
| 25 | Appearance Settings | `lib/features/profile/screens/profile_screens.dart` (`AppearanceSettingsScreen`) |
| 26 | Language & Region Settings | `lib/features/profile/screens/profile_screens.dart` (`RegionalSettingsScreen`) |
| 27 | Security & Privacy (App Lock) | `lib/features/profile/screens/profile_screens.dart` (`SecuritySettingsScreen`) |
| 28 | Privacy Information | `lib/features/profile/screens/profile_screens.dart` (`PrivacySettingsScreen`) |
| 29 | Session Management | `lib/features/profile/screens/profile_screens.dart` (`SessionManagementScreen`) |
| 30 | Data / Storage Management | `lib/features/profile/screens/profile_screens.dart` (`DataManagementScreen`) |
| 31 | Sync Conflicts | `lib/features/profile/screens/profile_screens.dart` (`SyncConflictsScreen`) |
| 32 | Legacy Migration | `lib/features/profile/screens/profile_screens.dart` (`LegacyMigrationScreen`) |
| 33 | About Finora | `lib/features/profile/screens/profile_screens.dart` (`AboutFinoraScreen`) |
| 34 | App Lock Overlay | `lib/features/profile/screens/profile_screens.dart` (`AppLockOverlay`) |

---

### Detailed Per-Screen Audit (All 20 Attributes)

#### 1. `AuthGate` (`_StartupScreen`, `_StartupError`) — `lib/features/shell/screens/auth_gate.dart`
- **Main widgets**: `Scaffold`, `Center`, `Column`, `FinanceFlowMark(size: 66)`, `CircularProgressIndicator`, `Icon(Icons.storage_rounded)`, `FilledButton`.
- **Layout structure**: Centered single-column startup splash or error fallback.
- **Colors**: Theme `scaffoldBackgroundColor` (`#F5F6FA` / `#000000`); no cards; default `onSurface` text; primary coral gradient on `FinanceFlowMark` (`#FF8C6B` -> `#FF6B6B`), `#E8445A` error icon.
- **Borders/shadows/radius**: `FinanceFlowMark` uses radius `19.8` (`size * 0.30`) and `primaryCoral` shadow (`alpha 0.28`).
- **Padding/spacing**: `28` padding in `_StartupError`; `10`–`22` vertical gaps.
- **Typography & Icons**: `titleLarge`, `Icons.storage_rounded`, `Icons.account_balance_wallet_rounded`.
- **Navigation**: Root swap between `_StartupScreen`, `_StartupError`, `LoginScreen`, `FinanceFlowHomeScreen`.
- **Animations**: None custom (spinner only).
- **States**: Loading (`_StartupScreen`); Empty (`NOT IMPLEMENTED`); Error (`_StartupError` with Retry).
- **Responsive & Reusable**: Centered layout; reuses `FinanceFlowMark`.

#### 2. `LoginScreen` — `lib/features/auth/screens/login_screen.dart`
- **Main widgets**: `Scaffold`, `SafeArea`, `ConstrainedBox(maxWidth: 460)`, `SingleChildScrollView`, `AutofillGroup`, `Form`, `FinanceFlowMark(size: 60)`, `GlassCard`, `TextFormField` (x2), `Checkbox.adaptive`, `TextButton`, `GlassButton`, `AlertDialog` (`_forgotPassword`).
- **Layout structure**: Centered max-460px scrollable vertical stack: brand mark + welcome header, single card containing fields + remember/forgot row, primary CTA, register link, security footer.
- **Colors**: `scaffoldBackgroundColor`, card `tokens.surface` (`#FFFFFF` / `#111118`), `tokens.textPrimary`/`textSecondary`/`textMuted`, primary coral gradient button.
- **Borders/shadows/radius**: `GlassCard` radius `20`, 1px `tokens.border`, card elevation shadow; inputs radius `14`; button radius `14`.
- **Padding/spacing**: `fromLTRB(24, 32, 24, 32)` outer, `20` card inner, `14`–`36` vertical gaps.
- **Typography & Icons**: `headlineMedium` (`w800`, `-0.8` tracking), `bodyMedium`, `bodySmall`; `person_outline_rounded`, `lock_outline_rounded`, `visibility_*`, `login_rounded`, `lock_reset_rounded`.
- **Navigation**: `Navigator.push(MaterialPageRoute(RegisterScreen))`; dialog for forgot password.
- **Animations**: `flutter_animate` staggered entrance (`scale(elasticOut)` 500ms on mark, `fadeIn`/`slideY` delays 100ms–350ms on heading, card, CTA, link); `GlassButton` press scale (`120ms`).
- **States**: Loading inline spinner inside `GlassButton(isLoading: _submitting)`; Empty `NOT IMPLEMENTED`; Error inline field validation + `SnackBar`.
- **Responsive & Reusable**: `SafeArea` + `ConstrainedBox(460)` + scroll; reuses `FinanceFlowMark`, `GlassCard`, `GlassButton`. (Does not reuse `AuthHeader`/`AuthTextField`/`AuthButton`.)

#### 3. `RegisterScreen` — `lib/features/auth/screens/register_screen.dart`
- **Main widgets**: Identical stack to `LoginScreen` with 3 `TextFormField`s (username, password, confirm password) and `GlassButton` (`'Create account'`).
- **Layout/Colors/Borders/Spacing/Typography/Animations**: Mirrors `LoginScreen`; `person_add_rounded` button icon, `verified_user_outlined` field icon.
- **Navigation**: `Navigator.maybePop()` to Login; invokes `onRegistered(username)`.
- **States**: Loading in `GlassButton`; validation errors inline; runtime errors via `SnackBar`.

#### 4. `FinanceFlowHomeScreen` (App Shell) — `lib/features/shell/screens/financeflow_home_screen.dart`
- **Main widgets**: `Scaffold(extendBody: true)`, `IndexedStack` (5 pages), `_SolidNavBar` (`SafeArea`, `Container`, `Row`, 5 `_NavItem`s), `AppLockOverlay` fallback.
- **Layout structure**: Full-screen `IndexedStack` behind a floating bottom capsule navigation bar.
- **Colors**: Bar `tokens.surface` (`#FFFFFF` / `#111118`), `tokens.border`; active `#FF6B6B` / `#F5A87E` on `#FDF3E8` / `darkPeach.withValues(alpha: 0.14)` pill; inactive `lightTextMuted` / `darkTextMuted`.
- **Borders/shadows/radius**: Container radius `24` (`AppTheme.radiusNav`), 1px `tokens.border`, upward `BoxShadow(blurRadius: 20, offset: (0, -4), spreadRadius: -2)`. Nav pill radius `16`.
- **Padding/spacing**: `SafeArea(minimum: fromLTRB(12, 0, 12, 10))`, height `66`, horizontal item margin `4` vertical `8`.
- **Typography & Icons**: Hardcoded `TextStyle(fontSize: 10.5, fontFamily: 'Manrope', w800/w600)`; filled vs outlined pairs for Dashboard, Accounts, Profile, identical arrows (`south_west_rounded`, `north_east_rounded`) for Income/Expenses.
- **Navigation**: `IndexedStack` index switch with `HapticFeedback.selectionClick()`.
- **Animations**: `_SolidNavBar` slideY (`0.5->0`, `350ms` `easeOutBack`) + fadeIn (`220ms`); `_NavItem` `AnimatedContainer`, `AnimatedSwitcher`, `AnimatedDefaultTextStyle` (`220ms`).
- **States/Responsive/Reusable**: Shows `CircularProgressIndicator` if `session.isLoading`, otherwise `LoginScreen` when signed out; `SafeArea` bottom nav; hosts `_DashboardTab`, `IncomeScreen`, `ExpenseScreen`, `AccountsScreen`, `ProfileScreen`.

#### 5. `_DashboardTab` (Dashboard) — `lib/features/shell/screens/financeflow_home_screen.dart`
- **Main widgets**: `Scaffold`, `ListView`, `FinanceFlowMark`, `ProfileAvatar`, `ShaderMask`, `FinoraStaggerItem`, `_MetricCard` (2x2 `GlassCard`), `Chip` (multi-currency), `GlassCard` (Insights CTA + chart + empty states), `BarChart`, `_DistributionRow`, `FilterChip`, `_DashboardAccountTile`, `_DashboardRecentTxTile`.
- **Layout structure**: Vertical scrollable `ListView(padding: fromLTRB(18, 0, 18, 110))` with custom top greeting row (no `AppBar`), hero heading, 2x2 metrics, optional FX chips, Insights banner, 6-month bar chart, top 4 income distribution rows, Accounts overview list, top 6 recent transactions.
- **Colors**: Scaffold `#F5F6FA`/`#000000`; metric tints (`incomeTint`, `balanceTint`, `expenseTint`, `savingsTint` + dark equivalents); hero accent gradient `#FF8C6B` -> `#FF6B6B`; `AppColors.income`/`expense`/`balance`/`savings`.
- **Borders/shadows/radius**: `GlassCard` (`radius: 20`, 1px border, shadow). Progress bar `borderRadius: 4`.
- **Padding/spacing**: `18` horizontal, `110` bottom clearance for floating nav, `20`–`24` section spacing, `10` card grid spacing.
- **Typography & Icons**: `headlineMedium` (`-0.8` tracking, `height: 1.1`), `titleMedium`/`titleSmall`, `FinoraAnimatedNumber(compact: true)` inside `FittedBox`.
- **Navigation**: `_slideRoute` (`PageRouteBuilder`) to `AnalyticsScreen`, `AccountDetailsScreen`, `IncomeTransactionDetailsScreen`, `ExpenseTransactionDetailsScreen`.
- **Animations**: Top row `.animate().fadeIn(350ms).slideY(-0.04)`, `FinoraStaggerItem(index: 0..18)`, `FinoraAnimatedNumber` (`650ms`), `BarChart(duration: AppTheme.medium)`.
- **States**: Loading (`NOT IMPLEMENTED` explicitly on dashboard — renders `0` values while streams load); Empty state `GlassCard`s for income distribution, accounts overview, and recent transactions; Error (`NOT IMPLEMENTED`).
- **Responsive & Reusable**: `Expanded` + `FittedBox` inside 2x2 `Row`s, **lacks `SafeArea` at top** (uses `Padding(top: 14)`). Reuses `FinanceFlowMark`, `ProfileAvatar`, `GlassCard`, `FinoraAnimatedNumber`, `FinoraStaggerItem`.

#### 6. `IncomeScreen` — `lib/features/income/screens/income_screen.dart`
- **Main widgets**: `Scaffold`, `Stack`, `RefreshIndicator`, `CustomScrollView` (`SliverList.list`), `IconButton.filledTonal`, `FilterChip` bar, `GlassCard` summary + account strip + empty state, `FinoraAnimatedNumber`, `_StatChip`, `_CategoryCard` (`Wrap`), `IncomeTransactionTile`, `GlassButton` FAB, `GlassSheet` (`IncomeCategoryEditor`), `AlertDialog`.
- **Layout structure**: Scrollable header + horizontal account filter chips + monthly summary hero card + horizontal `'Income by Account'` cards + responsive category grid + recent 5 transactions + bottom-right floating `GlassButton`.
- **Colors**: `tokens.incomeTint` / `AppColors.income` (`#27AE7A`); category cards `Color(category.colorValue).withValues(alpha: 0.14)` (`GlassCard` tint); standard primary coral FAB (`GlassButton` default gradient `#FF8C6B` -> `#FF6B6B`).
- **Borders/shadows/radius**: `GlassCard` radius `20`, `_StatChip` radius `12` (`tokens.surface2`, `tokens.border`).
- **Padding/spacing**: `fromLTRB(18, 0, 18, 110)`, `20` summary padding, `10` grid spacing.
- **Typography & Icons**: `headlineSmall`, `headlineMedium`, `titleMedium`/`titleSmall`, `IncomeIcons` + account icons.
- **Navigation**: `MaterialPageRoute` to `IncomeHistoryScreen`, `AddIncomeScreen`, `IncomeCategoryDetailsScreen`, `IncomeTransactionDetailsScreen`; modal `GlassSheet` for `IncomeCategoryEditor`.
- **Animations**: Header `.fadeIn(350ms).slideY(-0.04)`, `FinoraStaggerItem`, `FinoraAnimatedNumber`, `GlassCard`/`GlassButton` press scale.
- **States**: Loading (`CircularProgressIndicator`); Error (`_ErrorView` with retry); Empty (`GlassCard` with `'Add your first income'` `FilledButton.icon`).
- **Responsive & Reusable**: `MediaQuery.sizeOf(context).width` switches grid between `2` (<600), `3` (>=600), `4` (>=900) columns via `LayoutBuilder` + `Wrap`; **no top `SafeArea`** on `CustomScrollView`. Reuses `GlassCard`, `GlassButton`, `GlassSheet`, `FinoraAnimatedNumber`, `FinoraStaggerItem`, `IncomeTransactionTile`, `IncomeCategoryEditor`.

#### 7. `AddIncomeScreen` (Add / Edit Income) — `lib/features/income/screens/add_income_screen.dart`
- **Main widgets**: `Scaffold`, `AppBar`, `SafeArea`, `ConstrainedBox(maxWidth: 620)`, `Form`, `ListView`, `GlassCard` hero banner, `AccountSelectorField`, `CategorySelectorField`, `GlassInputField`, `InkWell` + `InputDecorator` (date picker), `GlassButton` (Save & Cancel), custom success `Dialog`.
- **Layout structure**: Centered 620px form with soft mint banner, mandatory account picker, category bento selector, name, amount, date, description, notes, Save CTA, Cancel CTA.
- **Colors**: Soft mint palette (`AppColors.darkIncomeTint`/`incomeTint`, `#7EF5B8`/`#27AE7A` foreground, gradient save button `[Color(0xFF153D2B), AppColors.darkIncomeTint]` / `[AppColors.incomeTint, Color(0xFFD5F7E7)]`).
- **Borders/shadows/radius**: Banner radius `20`, inputs radius `14`, `CategorySelectorField` radius `16`, success dialog radius `24`.
- **Padding/spacing**: `fromLTRB(18, 10, 18, 32)`, `14`–`20` gaps.
- **Typography & Icons**: `titleMedium` (`w800`), `bodyLarge`, `labelSmall`; Material rounded icons + `IncomeIcons.resolve`.
- **Navigation**: Pops back with `true` after modal success dialog; opens `AccountSelectorSheet`, `CategorySelectorSheet`, `showDatePicker`.
- **Animations**: Success dialog `TweenAnimationBuilder` (`0.3->1.0`, `450ms`, `Curves.elasticOut`); `CategorySelectorField` `AnimatedContainer` (`180ms`); `GlassButton` press scale.
- **States**: Loading button spinner; Error via inline `FormField` error + `SnackBar`; Empty `NOT IMPLEMENTED` (account sheet handles empty accounts).
- **Responsive & Reusable**: `SafeArea` + `ConstrainedBox(620)`; reuses `GlassCard`, `AccountSelectorField`, `CategorySelectorField`, `GlassInputField`, `GlassButton`.

#### 8. `IncomeCategoryDetailsScreen` — `lib/features/income/screens/income_category_details_screen.dart`
- **Main widgets**: `Scaffold`, `AppBar` + `PopupMenuButton`, `FloatingActionButton.extended`, `ListView`, `IncomeGlassCard`, `BarChart`, `_Metric`, `CategoryTransactionList`.
- **Layout structure**: Category hero card, 2-up metric row (`Transactions`, `Average`), 6-month `BarChart`, searchable/date-filterable `CategoryTransactionList`.
- **Colors**: `Color(category.colorValue)` lerped with `tokens.surface` (`0.14`/`0.12`), metric cards use `tokens.savingsTint` & `tokens.balanceTint`, FAB uses `tokens.incomeTint` + `darkMint`/`income`.
- **Borders/shadows/radius**: `IncomeGlassCard` radius `20`, chart bars radius `6`, FAB radius `18`.
- **Padding/spacing**: `fromLTRB(20, 12, 20, 96)`.
- **Typography & Icons**: `headlineSmall`, `titleMedium`, `labelSmall`.
- **Navigation**: `MaterialPageRoute` to `AddIncomeScreen`, `IncomeTransactionDetailsScreen`; modal `GlassSheet` (`IncomeCategoryEditor`); delete `AlertDialog`.
- **Animations**: `BarChart(duration: 350ms)`.
- **States**: Loading (`CircularProgressIndicator`); Error (`Text`); Category missing state; Empty (`CategoryTransactionList` empty `IncomeGlassCard`).
- **Responsive & Reusable**: Standard vertical `ListView`; uses `IncomeGlassCard`, `CategoryTransactionList`, `IncomeCategoryEditor`, `GlassSheet`.

#### 9. `IncomeHistoryScreen` — `lib/features/income/screens/income_history_screen.dart`
- **Main widgets**: `Scaffold`, `AppBar`, `Column`, `TextField`, `FilterSelectorField` (Category, Date range, Account, compact Sort), `Expanded(ListView.separated)`, `IncomeTransactionTile`, `_EmptyHistory`.
- **Layout structure**: Fixed filter header (search field, 2-column Category/Date row, Account selector, count + compact Sort pill) above scrolling transaction list.
- **Colors**: Soft mint accents (`AppColors.darkMint` / `AppColors.income`), resolved category accents (`AppColors.resolveCategoryAccent`), account `displayColor`.
- **Borders/shadows/radius**: `FilterSelectorField` radius `15` (compact `13`), tile radius `20`.
- **Padding/spacing**: `fromLTRB(18, 8, 18, 10)` header, `fromLTRB(18, 6, 18, 24)` list, `10` separator.
- **Typography & Icons**: Theme `labelLarge`/`titleSmall`/`bodySmall`; `Icons.search_rounded`, `Icons.grid_view_rounded`, period & sort icons, `IncomeIcons`.
- **Navigation**: Opens `FilterSelectorSheet.show` (bento grid for categories, list for date/account/sort), `showDateRangePicker`, `IncomeTransactionDetailsScreen`, `AddIncomeScreen`.
- **Animations**: `FilterSelectorField`/`FilterSelectorSheet` `AnimatedContainer` (`160ms`).
- **States**: Loading (`CircularProgressIndicator`); Error (`Text`); Empty (`_EmptyHistory` with `Reset filters` `TextButton` + `Add income` `FilledButton.tonal`).
- **Responsive & Reusable**: Reuses `FilterSelectorField`, `FilterSelectorSheet`, `IncomeTransactionTile`.

#### 10. `IncomeTransactionDetailsScreen` — `lib/features/income/screens/income_transaction_details_screen.dart`
- **Main widgets**: `Scaffold`, `AppBar` (Edit/Delete icons), `ListView`, `IncomeGlassCard`, `CircleAvatar`, `_DetailRow`, `AlertDialog`.
- **Layout structure**: Tinted hero card with category badge, large amount, name, followed by stacked detail cards (`Account`, `Date`, `Description`, `Private notes`, `Created`, `Last updated`).
- **Colors**: `Color(category.colorValue)` lerped with `tokens.surface`.
- **Borders/shadows/radius**: Hero radius `20`, `_DetailRow` radius `18`.
- **Padding/spacing**: `fromLTRB(22, 16, 22, 30)`, `12` row gaps.
- **Typography & Icons**: `headlineMedium` (`w800`, `-1` tracking) for amount; `titleMedium`/`bodyLarge`/`labelMedium`.
- **Navigation**: `MaterialPageRoute` to `AddIncomeScreen(transaction:)`.
- **Animations**: Card tap animations only (inactive).
- **States**: Loading/Empty/Error: `NOT IMPLEMENTED` (receives loaded `TransactionModel`).

#### 11. `ExpenseScreen` — `lib/features/expense/screens/expense_screen.dart`
- **Main widgets**: `Scaffold`, `Stack`, `RefreshIndicator`, `CustomScrollView` (`SliverList.list`), `IconButton.filledTonal`, `FilterChip` bar, `GlassCard` summary + `'Expenses by Account'` horizontal strip + `'Monthly trend'` `BarChart` + empty card, `FinoraAnimatedNumber`, `_StatChip`, `ExpenseCategoryCard`, `ExpenseTransactionTile`, `GlassButton` FAB.
- **Layout structure**: Parallel to `IncomeScreen`, plus an embedded `'Monthly trend'` 6-month `BarChart` (`height: 160`) and `'Expenses by Account'` strip.
- **Colors**: Soft rose/crimson expense tints (`darkExpenseTint`/`expenseTint`, `AppColors.expense`, `AppColors.darkRosePink`, button gradients `[Color(0xFF3E1626), darkExpenseTint]` / `[expenseTint, Color(0xFFFADAE7)]`).
- **Borders/shadows/radius**: `GlassCard` radius `20`, `BarChartRodData` top radius `6`, `_StatChip` radius `12`.
- **Padding/spacing**: `fromLTRB(18, 0, 18, 110)`.
- **Typography & Icons**: Same scale as `IncomeScreen`; `AppColors.expense` on hero amount (`FinoraAnimatedNumber`) and stat chips.
- **Navigation**: `MaterialPageRoute` to `ExpenseTransactionHistoryScreen`, `AddExpenseScreen`, `ExpenseCategoryDetailsScreen`, `ExpenseTransactionDetailsScreen`.
- **Animations**: Header `.fadeIn(350ms).slideY(-0.04)`, `FinoraStaggerItem`, `FinoraAnimatedNumber`, `BarChart(duration: AppTheme.medium)`.
- **States**: Loading (`CircularProgressIndicator`); Error (`cloud_off_rounded` + Retry); Empty (`GlassCard` + tinted `'Add your first expense'` `FilledButton.icon`).
- **Responsive & Reusable**: `width >= 600 ? 3 : 2` columns (unlike Income's 4-column >=900 breakpoint); lacks top `SafeArea`; uses `ExpenseCategoryCard`, `ExpenseTransactionTile`, `GlassCard`, `GlassButton`.

#### 12. `AddExpenseScreen` (Add / Edit Expense) — `lib/features/expense/screens/add_expense_screen.dart`
- **Main widgets**: Mirrors `AddIncomeScreen`, with `'Paid from account'` (`AccountSelectorField`), `CategorySelectorField` (`ExpenseIcons.resolve`), rose-tinted `GlassCard` banner, `GlassInputField`s, date `InputDecorator`, and bottom `Row(Cancel, Save expense)` `GlassButton`s.
- **Colors**: Soft rose/crimson (`darkExpenseTint`/`expenseTint`, `darkRosePink`/`expense`, gradient `[Color(0xFF3E1626), darkExpenseTint]` / `[expenseTint, Color(0xFFFADAE7)]`).
- **Animations**: Same elastic success check dialog (`TweenAnimationBuilder`, `450ms`).
- **States/Responsive/Reusable**: `SafeArea` + `ConstrainedBox(620)`; reuses shared form selectors & `GlassButton`.

#### 13. `ExpenseCategoryDetailsScreen` — `lib/features/expense/screens/expense_category_details_screen.dart`
- **Main widgets**: `Scaffold`, `AppBar`, `FloatingActionButton.extended`, `SafeArea`, `ListView`, `IncomeGlassCard` (reused cross-feature!), `_StatTile`, `DecoratedBox` + `BarChart`, `ExpenseTransactionTile`, `GlassButton`.
- **Colors**: `AppColors.resolveCategoryAccent(category.colorValue)` lerped with `tokens.surface`; chart container uses **`Theme.of(context).colorScheme.surface.withValues(alpha: 0.6)`** (breaks no-transparency rule).
- **Navigation**: `MaterialPageRoute` to `AddExpenseScreen(categoryId:)`. Note: `ExpenseTransactionTile.onTap` is an empty closure `() {}` (line 291), so tapping a transaction here does not open `ExpenseTransactionDetailsScreen`.
- **Animations**: Implicit chart animation default.
- **States**: Loading (`Center(CircularProgressIndicator)` — missing `Scaffold` wrapper!), Error (`Center(Text)` — missing `Scaffold`), missing category `Scaffold`, Empty `IncomeGlassCard` + `GlassButton`.

#### 14. `ExpenseTransactionHistoryScreen` — `lib/features/expense/screens/expense_transaction_history_screen.dart`
- **Main widgets**: `Scaffold`, `AppBar`, `ListView`, search `TextField`, `FilterSelectorField` (Category, Date, Account, Sort by), `Min amount` & `Max amount` `TextField`s, `TextButton('Clear filters')`, `FilledButton.tonal('Add expense')`, `ExpenseTransactionTile`.
- **Colors**: Soft rose/crimson accents (`darkRosePink`/`expense`, `darkExpenseTint`/`expenseTint`), resolved category colors, empty card `darkSurface`/`lightSurface` + `darkBorder`/`lightBorder`.
- **Padding/spacing**: `fromLTRB(18, 8, 18, 24)`.
- **Navigation**: `FilterSelectorSheet.show`, `showDateRangePicker`, `AddExpenseScreen`.
- **States**: Loading (`CircularProgressIndicator`), Error (`Text`), Empty (`'No matching expenses found.'` container).

#### 15. `ExpenseTransactionDetailsScreen` — `lib/features/expense/screens/expense_transaction_details_screen.dart`
- **Main widgets**: `Scaffold`, `AppBar`, `SafeArea`, `ListView`, `GlassCard` (single unified card with header, amount, `_InfoRow` rows), `Row` of `GlassButton`s (`Edit`, `Delete`), `AlertDialog`.
- **Colors**: `AppColors.resolveCategoryAccent` hero tint, `darkRosePink`/`expense` amount and delete button.
- **Padding/spacing**: `fromLTRB(18, 16, 18, 30)`.
- **Navigation**: `AddExpenseScreen`.

#### 16. `AccountsScreen` — `lib/features/accounts/screens/accounts_screen.dart`
- **Main widgets**: `Scaffold`, `Stack`, `NestedScrollView`, `TabBar` (`Active`, `Archived`), `TabBarView`, `GlassCard` (Total balance, optional migration notice, `_AccountCard`), `FinoraAnimatedNumber`, `FinoraStaggerItem`, `PopupMenuButton`, `GlassButton` FAB.
- **Colors**: `darkBalanceTint`/`balanceTint`, `AppColors.balance`, optional `darkSavingsTint`/`savingsTint` migration banner, account `displayColor.withValues(alpha: 0.08/0.10)`, coral primary FAB.
- **Animations**: Header `.fadeIn(350ms).slideY(-0.04)`, `FinoraStaggerItem`, `FinoraAnimatedNumber`, `TabBarView` swipe, `TabController`.
- **States**: Loading (`Scaffold` spinner); Error (`cloud_off_rounded` + Retry); Empty active/archived icon + message.
- **Responsive**: Lacks top `SafeArea` around `NestedScrollView` header (`padding: fromLTRB(18, 14, 18, 0)`).

#### 17. `AddAccountScreen` (Add / Edit Account) — `lib/features/accounts/screens/add_account_screen.dart`
- **Main widgets**: `Scaffold`, `AppBar`, `SafeArea`, `ConstrainedBox(maxWidth: 640)`, `Form`, `ListView`, `GlassCard` preview banner, `FilterChip` `AccountType` wrap, `GlassInputField` (name, institution, last 4 digits, description), `DropdownButtonFormField<String>` (currency), `_IconPicker`, `_ColorPicker`, `GlassButton` (Save, Cancel), elastic `Dialog`.
- **Colors**: `darkBalanceTint`/`balanceTint` banner and chips; **hardcoded light `AppColors.balanceTint`** in `_showSuccess()` dialog badge (line 163). Predefined 12-color swatch palette.
- **Animations**: `_IconPicker` & `_ColorPicker` `AnimatedContainer(150ms)`; success dialog `TweenAnimationBuilder(450ms, elasticOut)`.

#### 18. `AccountDetailsScreen` — `lib/features/accounts/screens/account_details_screen.dart`
- **Main widgets**: `Scaffold`, `AppBar`, `ListView`, `GlassCard` (identity + multi-balance stat grid, 6-month `BarChart`, metadata `_DetailRow`s), `_BalanceStat`, `_InfoChip`, search `TextField`, `FilterChip` (`All`/`Income`/`Expenses`), `ActionChip` (`Date range`), `PopupMenuButton` (`Sort`), paginated `_TransactionTile` (20/page + `'Load more'` `OutlinedButton.icon`).
- **Colors**: Account `tint`, `AppColors.balance`/`income`/`expense`/`error`.
- **States**: Loading, not-found, empty chart text, empty filtered/unlinked transactions `GlassCard`, pagination button.

#### 19. `AnalyticsScreen` — `lib/features/analytics/screens/analytics_screen.dart`
- **Main widgets**: `Scaffold`, `FinoraBackdrop`, `ListView`, `AnalyticsDateFilter` (`DropdownButton`), 2x2 `GridView` (`_MetricCard`, `_RateMetricCard`), `GlassCard`s, `_ChoiceChips`, `_CashflowChart` (`BarChart`/`LineChart`), `SegmentedButton<bool>`, `PopupMenuButton<DistributionStyle>`, `PieChart`, `_MonthlyComparison`, `_SavingsAnalysis` (`LineChart`), `_PeriodOverview` (`GridView`), `_TopCategories`, `_InsightCard`, `DropdownButton<String>` activity filter, `_RecentActivity`, `showModalBottomSheet` (raw Material modal, not `GlassSheet`!).
- **Colors & Dark Mode Issues**: Uses **light-only constants** `AppColors.incomeBackground` (`#E8FDF4`), `AppColors.expenseBackground` (`#FDE8F0`), `AppColors.savingsBackground` (`#EDE8FD`), `AppColors.lavender` (`#EDE8FD`), `AppColors.skyBlue` (`#E8F4FD`) directly on `GlassCard.tint` / `CircleAvatar.backgroundColor`, causing bright pastel backgrounds against light dark-mode text! Also raw `Colors.white` chart tooltip text.
- **Animations**: Implicit `fl_chart` `duration: 350ms`/`300ms`; **no** `FinoraStaggerItem` or `FinoraAnimatedNumber`.

#### 20. `FinancialReportScreen` — `lib/features/analytics/screens/financial_report_screen.dart`
- **Main widgets**: `Scaffold`, `AppBar`, `FinoraBackdrop`, `ListView`, `AnalyticsDateFilter`, `GlassCard` (summary, PDF export, CSV export, disclaimer note), `OutlinedButton.icon`, `FilledButton.tonalIcon`, `TextButton.icon`, loading `CircularProgressIndicator`.
- **Colors**: Standard theme surfaces & button colors.
- **Animations**: None custom.

#### 21. `ProfileScreen` — `lib/features/profile/screens/profile_screens.dart`
- **Main widgets**: `Scaffold`, `ListView`, `GlassCard` hero profile (`ProfileAvatar`, `IconButton.filledTonal`), sync status card (`AnimatedBuilder` on `SyncCoordinator`) or local-only card, optional migration card, grouped `GlassCard` settings sections (`MY ACCOUNT`, `PREFERENCES`, `SECURITY`, `DATA`, `ABOUT`, `ACCOUNT`) with `ListTile`s and `Divider`s, logout/delete `AlertDialog`s.
- **Colors**: `darkSavingsTint`/`savingsTint` hero card, `AppColors.primaryCoral` section labels & item icons, `AppColors.error` delete item, `AppColors.balance`/`success`/`warning`/`error` sync status.
- **Responsive**: Bottom padding `46 + MediaQuery.paddingOf(context).bottom`; lacks top `SafeArea` (uses `padding: EdgeInsets.only(top: 14)`).

#### 22–33. Profile Sub-Screens (`lib/features/profile/screens/profile_screens.dart`)
All wrap `Scaffold(appBar: AppBar(...))` + `FinoraBackdrop` (`SafeArea` + `ColoredBox(scaffoldBackgroundColor)`) + `ListView` + `GlassCard`:
- **22. `EditProfileScreen`**: Avatar preview (`ProfileAvatar`-style circle with 2px violet border + camera `IconButton.filledTonal` opening modal photo action sheet), error banner, `Full name` & `Username` `TextFormField`s, soft violet `FilledButton` (`tokens.savingsTint` + `darkViolet`/`savings`), `TextButton('Cancel')`.
- **23. `ChangePasswordScreen`**: Error banner, 3 `TextFormField`s with show/hide toggles, soft violet `FilledButton('Update password')`.
- **24. `CurrencySettingsScreen`**: Info `GlassCard`, search `TextField`, `GlassCard` currency list with `tokens.balanceTint` `CircleAvatar` and selected row highlight (`AppColors.success` checkmark).
- **25. `AppearanceSettingsScreen`**: 3 selectable `GlassCard`s (`Light mode`, `Dark mode`, `System default`) using `tokens.savingsTint` + `selectedAccent` + `tokens.textPrimary`, plus explanatory card.
- **26. `RegionalSettingsScreen`**: Info card, date format list (`UserDateFormatter.supportedFormats`), number format list (`en_IN`, `en_US`, `en_GB`, `de_DE`) with `AppColors.balance` icons & `AppColors.success` checkmarks.
- **27. `SecuritySettingsScreen`**: `SwitchListTile('Enable app lock')`, conditional `ListTile('Change PIN')`, `ListTile('Lock app now')`, `SwitchListTile('Biometric unlock')`, info `GlassCard`, `_PinSetupDialog` (`AlertDialog`).
- **28. `PrivacySettingsScreen`**: 3 static `GlassCard(ListTile)` items explaining local storage, no cloud sync, deletion.
- **29. `SessionManagementScreen`**: 2 `GlassCard(ListTile)` items (current session info + logout trigger).
- **30. `DataManagementScreen`**: `GlassCard` transaction/category/record counts + disclaimer note + `'Export PDF or CSV'` link to `FinancialReportScreen`.
- **31. `SyncConflictsScreen`**: `AnimatedBuilder` on `SyncCoordinator`, empty text or conflict cards with `'Use cloud version'` (`OutlinedButton`) & `'Keep this device version'` (`FilledButton.tonal`).
- **32. `LegacyMigrationScreen`**: Info card, summary counts/amounts card, password `TextField`, `FilledButton.icon('Review and migrate')`, optional result card, confirmation `AlertDialog`.
- **33. `AboutFinoraScreen`**: `GlassCard(tint: context.finora.savingsTint)` hero with wallet icon (`primaryCoral`), `PackageInfo` version, tech summary, Privacy policy & Terms `AlertDialog` cards, Contact card.
- **34. `AppLockOverlay`**: Full-screen `PopScope(canPop: false)` `Material(color: theme.scaffoldBackgroundColor)` -> `SafeArea` -> `Center` -> `ConstrainedBox(maxWidth: 380)` -> `GlassCard` with violet lock badge, 6-digit PIN `TextField` (auto-submits on 6 digits), soft violet `FilledButton('Unlock')`, optional biometric `TextButton.icon` and logout `TextButton`.

---

## 3. Existing Light Theme Audit

Defined primarily in `lib/core/theme/app_colors.dart`, `lib/core/theme/light_theme.dart`, `lib/core/theme/theme_extensions.dart`, and `lib/core/theme/app_theme.dart`.

### 3.1 Light Theme Summary
- **Primary**: `AppColors.primaryCoral` (`#FF6B6B`) — used for `ColorScheme.primary`, `FilledButton` background, FAB, focused input border (`2px`), `NavigationBar` selected label/icon, switch/checkbox active tracks, and `AppTheme` progress indicator.
- **Secondary / Tertiary**: `AppColors.savings` (`#7C5CBF`) and `AppColors.balance` (`#3B8FD4`).
- **Background & Surfaces**: Scaffold `#F5F6FA` (`lightBg`), secondary `#EFF1F8` (`lightBgSecondary`), cards `#FFFFFF` (`lightSurface`), nested chips/tiles `#F0F2FA` (`lightSurface2`).
- **Glass Effects & Transparency**: **Blur (`BackdropFilter`) = 0 (`NOT IMPLEMENTED`)**. Card surfaces are 100% opaque (`#FFFFFF` or pastel `#E8F4FD`..`#FDF9E8`) or computed via `Color.lerp(tokens.surface, accent, alpha)` (`FilterSelectorField`, `CategorySelectorSheet`, hero cards). `tint.withValues(alpha: 0.06–0.22)` is used on `GlassCard` over `GlassCard`'s container, which sits directly on `#F5F6FA` (`scaffoldBackgroundColor`) — creating subtle tinted translucent layers on `Dashboard` / `Income` / `Expense` / `Accounts`, while `ExpenseCategoryDetailsScreen:184` uses `colorScheme.surface.withValues(alpha: 0.6)`.
- **Shadows & Elevation**: Material `CardThemeData`, `AppBarTheme`, `DialogThemeData`, `FilledButtonThemeData`, `NavigationBarThemeData` all set `elevation: 0` and `surfaceTintColor: Colors.transparent`. Shadows are custom `BoxShadow`s on `GlassCard` (`#1A1D2E` at `7%` opacity, `blurRadius: 12`, `spreadRadius: -1`, `offset: (0, 4)`), `GlassButton` (`primaryCoral` at `24%`, `blurRadius: 16`, `offset: (0, 6)`), `FinanceFlowMark` (`28%`), `GlassSheet` (`14%`, `blurRadius: 32`, `offset: (0, -8)`), and `_SolidNavBar` (`14%`, `blurRadius: 20`, `offset: (0, -4)`).
- **Gradients**: Only 3 inline gradients exist (no central gradient tokens):
  1. `[Color(0xFFFF8C6B), AppColors.primaryCoral]` (`FinanceFlowMark`, `GlassButton` default primary, `Dashboard` `"in focus."` `ShaderMask`).
  2. `[AppColors.incomeTint, Color(0xFFD5F7E7)]` (`AddIncomeScreen` Save button light mode).
  3. `[AppColors.expenseTint, Color(0xFFFADAE7)]` (`ExpenseScreen` FAB, `AddExpenseScreen` Save, `ExpenseCategoryDetailsScreen` empty CTA, `ExpenseTransactionDetailsScreen` Delete, `ExpenseCategoryEditor` Save).

### 3.2 Complete Verified Colour Inventory Table

| Colour Name | Hex / RGBA | Actual File Path | Usage |
|---|---|---|---|
| `white` | `#FFFFFFFF` | `lib/core/theme/app_colors.dart:8` | Primitive white |
| `black` | `#FF000000` | `lib/core/theme/app_colors.dart:9` | Primitive black |
| `transparent` | `#00000000` | `lib/core/theme/app_colors.dart:10` | Transparent utility |
| `primaryCoral` (alias `primary`) | `#FFFF6B6B` | `lib/core/theme/app_colors.dart:13,133` | Light `ColorScheme.primary`, buttons, FAB, profile headers |
| `primaryPeach` (alias `peach`) | `#FFFFB347` | `lib/core/theme/app_colors.dart:14,138` | Brand secondary warm / expense category palette |
| `accentViolet` / `savings` | `#FF7C5CBF` | `lib/core/theme/app_colors.dart:15,73` | Light `ColorScheme.secondary`, savings metrics, profile/security accents |
| `lightBg` (alias `background`) | `#FFF5F6FA` | `lib/core/theme/app_colors.dart:18,135` | Light scaffold & app bar background |
| `lightBgSecondary` | `#FFEFF1F8` | `lib/core/theme/app_colors.dart:19` | `FinoraTheme.light.bgSecondary` |
| `lightSurface` | `#FFFFFFFF` | `lib/core/theme/app_colors.dart:20` | Light cards, inputs, dialogs, sheets |
| `lightSurface2` | `#FFF0F2FA` | `lib/core/theme/app_colors.dart:21` | Stat chips, info chips, chip bg |
| `tintBlue` / `balanceTint` / `skyBlue` / `lightBlue` / `balanceBackground` | `#FFE8F4FD` | `lib/core/theme/app_colors.dart:24,82,117-118,125` | Account/balance light card tint (5 duplicate aliases!) |
| `tintPink` / `expenseTint` / `softPink` / `softRose` / `lightPink` / `expenseBackground` | `#FFFDE8F0` | `lib/core/theme/app_colors.dart:25,81,114-115,124,139` | Expense light card & button tint (6 aliases!) |
| `tintLavender` / `savingsTint` / `lavender` / `savingsBackground` | `#FFEDE8FD` | `lib/core/theme/app_colors.dart:26,83,116,126` | Savings/profile/appearance light card tint (4 aliases!) |
| `tintMint` / `incomeTint` / `mintGreen` / `softGreen` / `mint` / `incomeBackground` | `#FFE8FDF4` | `lib/core/theme/app_colors.dart:27,80,119-120,123,140` | Income light card & button tint (6 aliases!) |
| `tintPeach` / `lightPeach` | `#FFFDF3E8` | `lib/core/theme/app_colors.dart:28,122` | `primaryContainer`, nav/chip selected bg in light mode |
| `tintYellow` / `butterYellow` | `#FFFDF9E8` | `lib/core/theme/app_colors.dart:29,121` | Legacy yellow tint |
| `lightTextPrimary` (alias `darkText`) | `#FF1A1D2E` | `lib/core/theme/app_colors.dart:32,136` | Light primary text & light card shadow base |
| `lightTextSecondary` (alias `secondaryText`) | `#FF6B7080` | `lib/core/theme/app_colors.dart:33,137` | Light secondary text & default icon color |
| `lightTextMuted` (alias `lightTextMutedAlias`) | `#FFA0A4B8` | `lib/core/theme/app_colors.dart:34,134` | Input hints, muted nav labels |
| `lightBorder` | `#FFE4E6F0` | `lib/core/theme/app_colors.dart:37` | Card & input 1px outlines |
| `lightDivider` | `#FFEEF0F8` | `lib/core/theme/app_colors.dart:38` | `Divider` & inactive switch track |
| `darkBg` | `#FF000000` | `lib/core/theme/app_colors.dart:41` | True AMOLED dark scaffold & canvas |
| `darkBgSecondary` | `#FF0A0A0F` | `lib/core/theme/app_colors.dart:42` | `FinoraTheme.dark.bgSecondary` |
| `darkSurface` (alias `darkCard`) | `#FF111118` | `lib/core/theme/app_colors.dart:43,131` | Dark card, dialog, sheet, nav bar background |
| `darkSurface2` (alias `darkCardSecondary`) | `#FF1A1A25` | `lib/core/theme/app_colors.dart:44,132` | Elevated dark chips/tooltips/containers |
| `darkTintBlue` / `darkBalanceTint` / `darkBalanceBackground` | `#FF0D1A2E` | `lib/core/theme/app_colors.dart:47,88,129` | Dark account/balance card tint |
| `darkTintPink` / `darkExpenseTint` / `darkExpenseBackground` | `#FF2E0D1A` | `lib/core/theme/app_colors.dart:48,87,128` | Dark expense card/button tint |
| `darkTintLavender` / `darkSavingsTint` / `darkSavingsBackground` | `#FF1A0D2E` | `lib/core/theme/app_colors.dart:49,89,130` | Dark savings/profile card tint |
| `darkTintMint` / `darkIncomeTint` / `darkIncomeBackground` | `#FF0D2E1A` | `lib/core/theme/app_colors.dart:50,86,127` | Dark income card/button tint |
| `darkTintPeach` | `#FF2E1A0D` | `lib/core/theme/app_colors.dart:51` | Defined in palette (unused in `dark_theme.dart`) |
| `darkTextPrimary` | `#FFF0EFF8` | `lib/core/theme/app_colors.dart:54` | Dark primary text |
| `darkTextSecondary` | `#FFB0AFBF` | `lib/core/theme/app_colors.dart:55` | Dark secondary text & icons |
| `darkTextMuted` | `#FF707080` | `lib/core/theme/app_colors.dart:56` | Dark hints, muted labels |
| `darkBorder` | `#FF252535` | `lib/core/theme/app_colors.dart:59` | Dark 1px borders |
| `darkDivider` | `#FF1E1E2A` | `lib/core/theme/app_colors.dart:60` | Dark dividers |
| `darkIceBlue` | `#FF7EC8F5` | `lib/core/theme/app_colors.dart:63` | Dark tertiary, `catFreelance`, `FinoraTheme.dark.accentBlue` |
| `darkRosePink` | `#FFF57EB5` | `lib/core/theme/app_colors.dart:64` | Soft dark expense foreground, `catSponsorship` |
| `darkViolet` | `#FFB09AF5` | `lib/core/theme/app_colors.dart:65` | Dark secondary, profile/app-lock accent, `catBusiness` |
| `darkMint` | `#FF7EF5B8` | `lib/core/theme/app_colors.dart:66` | Soft dark income foreground, `catInvestment` |
| `darkPeach` | `#FFF5A87E` | `lib/core/theme/app_colors.dart:67` | Dark `ColorScheme.primary`, active nav item |
| `income` / `success` | `#FF27AE7A` | `lib/core/theme/app_colors.dart:70,74` | Income numbers, positive deltas, checkmarks |
| `expense` / `error` | `#FFE8445A` | `lib/core/theme/app_colors.dart:71,75` | Expense numbers, validation errors, delete actions |
| `balance` / `info` | `#FF3B8FD4` | `lib/core/theme/app_colors.dart:72,77` | Balance indicators, account UI accent |
| `warning` | `#FFE8963B` | `lib/core/theme/app_colors.dart:76` | Warning/pending sync icons |
| `chartIncome` | `#FF5BC8A0` | `lib/core/theme/app_colors.dart:92` | Bar/line income series |
| `chartExpense` | `#FFF5879A` | `lib/core/theme/app_colors.dart:93` | Bar/line expense series |
| `chartSavings` | `#FFA58BE8` | `lib/core/theme/app_colors.dart:94` | Line/area savings series |
| `chartBalance` | `#FF7EC0EE` | `lib/core/theme/app_colors.dart:95` | Expense category palette |
| `chartAdditional` | `#FFF5B87E` | `lib/core/theme/app_colors.dart:96` | Chart extra token |
| `catSalary` | `#FFFFB347` | `lib/core/theme/app_colors.dart:99` | Same hex as `primaryPeach` |
| `catFreelance` | `#FF7EC8F5` | `lib/core/theme/app_colors.dart:100` | Same hex as `darkIceBlue` |
| `catBusiness` | `#FFB09AF5` | `lib/core/theme/app_colors.dart:101` | Same hex as `darkViolet` |
| `catInvestment` | `#FF7EF5B8` | `lib/core/theme/app_colors.dart:102` | Same hex as `darkMint` |
| `catSponsorship` | `#FFF57EB5` | `lib/core/theme/app_colors.dart:103` | Same hex as `darkRosePink` |
| `catRental` | `#FFF5D87E` | `lib/core/theme/app_colors.dart:104` | Warm gold category accent |
| `catOther` | `#FF7EF5F5` | `lib/core/theme/app_colors.dart:105` | Cyan category accent |
| `glassWhite70` | `#B3FFFFFF` | `lib/core/theme/app_colors.dart:113` | Unused legacy semi-transparent white |
| Hardcoded gradient start | `#FFFF8C6B` | `financeflow_mark.dart:19`, `glass_button.dart:105`, `financeflow_home_screen.dart:492` | Top-left warm coral stop |
| Hardcoded soft income gradient | `#FF153D2B` (dark), `#FFD5F7E7` (light) | `add_income_screen.dart:410-411` | Save income button |
| Hardcoded soft expense gradient | `#FF3E1626` (dark), `#FFFADAE7` (light) | `add_expense_screen.dart:418-419`, `expense_screen.dart:630,686-687`, `expense_category_details_screen.dart:265-266`, `expense_transaction_details_screen.dart:158-159`, `expense_category_editor.dart:237-238` | Expense buttons/FABs (duplicated across 5 files) |
| Hardcoded account swatches | `0xFF6EADE5`, `0xFF43B78B`, `0xFFEB7895`, `0xFFA58BE8`, `0xFFFFB347`, `0xFFFF8F87`, `0xFF7EC8F5`, `0xFF7EF5B8`, `0xFFF5879A`, `0xFFB09AF5`, `0xFFF5D87E`, `0xFFF5A87E` | `lib/features/accounts/screens/add_account_screen.dart:32-45` | Account color picker |
| Legacy Hive default map | `0xFFFFBFA9`, `0xFFA8CCFF`, `0xFFC9B5FF`, `0xFF9AD9B1`, `0xFFFFB5D0`, `0xFFFFD27F`, `0xFF9FD9DB` | `lib/core/theme/app_colors.dart:152-160` | One-time migration only |

### 3.3 Duplication & Inconsistency Findings
1. **Massive alias duplication**: `AppColors` defines 6 names for `#FFFDE8F0`, 6 for `#FFE8FDF4`, 5 for `#FFE8F4FD`, 4 for `#FFEDE8FD`, and duplicates `#FFFFB347`, `#FF7EC8F5`, `#FFB09AF5`, `#FF7EF5B8`, `#FFF57EB5` under both dark accents and category constants.
2. **`FinoraTheme.light` vs `AppColors` inconsistency**: `FinoraTheme.light` hardcodes `accentBlue: Color(0xFF3B8FD4)` / `accentPink: Color(0xFFE8445A)` / `accentViolet: Color(0xFF7C5CBF)` / `accentMint: Color(0xFF27AE7A)` / `accentPeach: Color(0xFFFFB347)` / `cardShadowColor: Color(0xFF1A1D2E)` as literals instead of referencing `AppColors` constants.
3. **Button gradient duplication**: Identical dark/light rose expense gradients (`0xFF3E1626` / `0xFFFADAE7`) are copy-pasted across 5 separate expense files instead of being tokenized.

---

## 4. Existing Dark Theme Audit

Defined in `lib/core/theme/dark_theme.dart`, `lib/core/theme/app_colors.dart`, and `lib/core/theme/theme_extensions.dart` (`FinoraTheme.dark`).

### 4.1 True AMOLED Status & Dark Tokens
- **True AMOLED Black**: **YES** (`AppColors.darkBg = Color(0xFF000000)` assigned to `scaffoldBackgroundColor`, `canvasColor`, and `AppBarTheme.backgroundColor`). Secondary background (`darkBgSecondary`) is `#0A0A0F`.
- **Card Surfaces**: Subtle cool obsidian surfaces `#111118` (`darkSurface`) and `#1A1A25` (`darkSurface2`) bordered by `#252535` (`darkBorder`) and `#1E1E2A` (`darkDivider`). Notice that `#111118` + `#000000` is true AMOLED black with tinted dark elevation rather than conventional Material `#121212` grey.
- **Text Hierarchy**: `#F0EFF8` (`darkTextPrimary`), `#B0AFBF` (`darkTextSecondary`), `#707080` (`darkTextMuted`).
- **Component Overrides**: `dark_theme.dart` sets `primary: darkPeach (#F5A87E)`, `secondary: darkViolet (#B09AF5)`, `tertiary: darkIceBlue (#7EC8F5)`, dark `InputDecorationTheme`, `NavigationBarThemeData` (`darkSurface` / `darkSurface2` indicator), `DialogThemeData`, `SnackBarThemeData` (`darkSurface2` + `darkBorder`), `ChipThemeData`, `SwitchThemeData`, `CheckboxThemeData`, `DividerThemeData`.
- **Dark Shadows**: `Colors.black` at `0.40` opacity (`0.80` for sheets & nav bar), `blurRadius: 20` on `GlassCard`. (Black shadow over `#000000` AMOLED scaffold contributes almost zero visual separation; separation relies mostly on `darkBorder` `#252535`.)

### 4.2 Dark Mode Contrast Defects & Light-Locked Components (Verified)

| Location | Verified Issue in Dark Mode | Impact |
|---|---|---|
| `lib/features/analytics/screens/analytics_screen.dart:148,157,166` | Passes `AppColors.incomeBackground` (`#E8FDF4`), `AppColors.expenseBackground` (`#FDE8F0`), `AppColors.savingsBackground` (`#EDE8FD`) to `_MetricCard.tint` while card text uses `Theme.of(context).colorScheme.onSurface` (`#F0EFF8`) | **Severe low contrast**: pale white/cream cards with white text in dark mode |
| `lib/features/analytics/screens/analytics_screen.dart:665` | `_RateMetricCard` hardcodes `tint: AppColors.lavender` (`#EDE8FD`) | **Severe low contrast**: light lavender card with `#F0EFF8` white text |
| `lib/features/analytics/screens/analytics_screen.dart:1158` | `_SavingsComparison` hardcodes `tint: AppColors.savingsBackground` (`#EDE8FD`) | **Severe low contrast** |
| `lib/features/analytics/screens/analytics_screen.dart:1514-1515` | `_RecentActivity` `CircleAvatar` uses `AppColors.expenseBackground` / `incomeBackground` (light-only tints) | Harsh bright circles on dark `#111118` cards |
| `lib/features/analytics/screens/analytics_screen.dart:1573` | `_InsightCard` hardcodes `tint: AppColors.skyBlue` (`#E8F4FD`) | **Severe low contrast**: `#F0EFF8` white body text on `#E8F4FD` sky blue |
| `lib/features/accounts/screens/add_account_screen.dart:163` | `_showSuccess()` dialog icon container hardcodes `color: AppColors.balanceTint` (`#E8F4FD`) | Bright pastel circle inside dark `#111118` dialog |
| `lib/features/expense/screens/expense_category_details_screen.dart:184` | Monthly spending `BarChart` container uses `Theme.of(context).colorScheme.surface.withValues(alpha: 0.6)` over `#000000`, breaking opaque surface rules | Dimmed/inconsistent surface (`~#0A0A0E`) without border |
| `lib/features/income/screens/income_screen.dart:713` & `income_transaction_tile.dart:33` & `income_category_details_screen.dart:215` & `income_transaction_details_screen.dart:72` | Uses raw `Color(category.colorValue)` directly instead of `AppColors.resolveCategoryAccent(...)` (unlike Expense modules). Legacy pale tint values would lose contrast unless migrated | Potential low contrast for unmigrated pastel category colors |
| `lib/features/income/screens/income_history_screen.dart:421` & `expense_transaction_history_screen.dart:439` | Uses `AppColors.secondaryText` (`#6B7080` light gray) directly as icon/pill `accent` when `_unassignedKey` is selected | Slightly muted against `#111118` compared to `tokens.textSecondary` (`#B0AFBF`) |
| `lib/features/analytics/screens/analytics_screen.dart:434,492` | `showModalBottomSheet` omits `backgroundColor: Colors.transparent` / `GlassSheet`, falling back to `BottomSheetThemeData(backgroundColor: Colors.transparent)` -> invisible sheet bg if not provided! Wait: `bottomSheetTheme` in both themes sets `backgroundColor: Colors.transparent` and `modalBackgroundColor: Colors.transparent`! | **Verified bug**: calling `showModalBottomSheet` without `GlassSheet` or explicit container background in `_showCategoryDetails` and `_showAllExpenseCategories` relies on `BottomSheetThemeData` where `modalBackgroundColor` is `Colors.transparent`! |

---

## 5. Typography Audit

- **Font Family & Assets**:
  - `GoogleFonts.manropeTextTheme(...)` applied in `light_theme.dart` (`GoogleFonts.manropeTextTheme()`) and `dark_theme.dart` (`GoogleFonts.manropeTextTheme(ThemeData.dark().textTheme)`).
  - `AppBarTheme.titleTextStyle` explicitly calls `GoogleFonts.manrope(fontSize: 20, fontWeight: FontWeight.w800)`.
  - Zero local font `.ttf`/`.otf` files bundled in `pubspec.yaml` (relies on `google_fonts: 6.3.3` HTTP fetch or system fallback when offline on first launch).
- **Theme Scale Overrides (`light_theme.dart:37-46`, `dark_theme.dart:37-46`)**:
  - `displayLarge`: `w800`, `letterSpacing: -1.2`
  - `headlineLarge`: `w800`, `letterSpacing: -0.6`
  - `headlineMedium`: `w800`, `letterSpacing: -0.5`
  - `headlineSmall`: `w800`, `letterSpacing: -0.4`
  - `titleLarge`: `w800`
  - `titleMedium`: `w700`
  - `titleSmall`: `w700`
  - `labelLarge`: `w700`
  - `labelMedium`: `w600`
  - Default `bodyLarge`, `bodyMedium`, `bodySmall`, `labelSmall`: inherited Manrope weights/sizes.
- **Line Heights (`height`)**: **Unspecified globally**; only customized twice locally (`login_screen` / `dashboard` `'Your money,'` `height: 1.1`, `auth_header.dart:38` `height: 1.5`).
- **Financial Number Styles**:
  - Hero KPI amounts use `headlineMedium` + `w800` + `letterSpacing: -1` (`IncomeScreen`, `ExpenseScreen`, `AccountsScreen`, `IncomeTransactionDetailsScreen`), or `titleLarge` (`w800`) on Dashboard 2x2 metrics (`_MetricCard`), or `titleLarge` (`AccountDetailsScreen`, `ExpenseTransactionDetailsScreen`).
  - `FontFeature.tabularFigures()` (`tabular-nums`) is **`NOT IMPLEMENTED`** anywhere in `lib/`, causing numeric columns/counters (`FinoraAnimatedNumber`) to subtly shift width while counting.
- **Typography Inconsistencies**:
  - Screens frequently add `.copyWith(fontWeight: FontWeight.w800)` on `titleSmall`/`labelLarge` and `headlineSmall` with varying `letterSpacing` (`-0.5`, `-0.6`, `-0.8`, `-1.0`).
  - `_NavItem` (`financeflow_home_screen.dart:315`) hardcodes `fontFamily: 'Manrope'` and `fontSize: 10.5` instead of deriving from `GoogleFonts.manrope(...)` or `textTheme`.
  - Multiple screens (`CurrencySettingsScreen`, `AnalyticsScreen`, `ProfileScreen`) use un-themed `const TextStyle(fontWeight: FontWeight.w700)` or `TextStyle(fontSize: 10)` bypassing responsive theme scaling.
  - `FilledButtonThemeData` vs `GlassButton`: `FilledButton` uses `fontWeight: FontWeight.w800, fontSize: 15`; `GlassButton` duplicates that with an inline `TextStyle`.

---

## 6. Component and Design System Audit

### 6.1 Shared UI Components (`lib/shared/widgets/`)

| Component | File Path | Key Properties | Theme Dependencies | Verified Reuse Locations |
|---|---|---|---|---|
| `GlassCard` | `lib/shared/widgets/glass_card.dart` | `child`, `tint`, `padding` (18), `radius` (`AppTheme.radiusCard` = 20), `onTap`, `border` (true), `shadow` (true) | `context.finora`, `Brightness`, `AppTheme.micro`, `AppTheme.radiusCard` | Used across nearly every screen (~15+ files) |
| `GlassButton` | `lib/shared/widgets/glass_button.dart` | `label`, `onPressed`, `leading`, `trailing`, `isLoading`, `primary` (true), `expand`, `height` (52), `gradientColors`, `foregroundColor`, `shadowColor`, `borderColor` | `context.finora`, `AppColors`, `AppTheme.micro`, `AppTheme.radiusControl` | `LoginScreen`, `RegisterScreen`, `IncomeScreen`, `AddIncomeScreen`, `ExpenseScreen`, `AddExpenseScreen`, `ExpenseCategoryDetailsScreen`, `ExpenseTransactionDetailsScreen`, `AccountsScreen`, `AddAccountScreen`, category editors |
| `GlassInputField` | `lib/shared/widgets/glass_input_field.dart` | `controller`, `decoration`, `validator`, `obscureText`, `keyboardType`, `minLines`/`maxLines`/`maxLength`, `onChanged`, `onSubmitted` | Delegates 100% to `ThemeData.inputDecorationTheme` | `AddAccountScreen`, `AddIncomeScreen`, `AddExpenseScreen`, `IncomeCategoryEditor`, `ExpenseCategoryEditor`, `AuthTextField` |
| `GlassSheet` | `lib/shared/widgets/glass_sheet.dart` | `child`, `padding` (`EdgeInsets.zero`) | `context.finora`, `AppTheme.radiusChip` | `IncomeScreen`, `IncomeCategoryDetailsScreen`, `AccountSelectorSheet`, `CategorySelectorSheet`, `FilterSelectorSheet` |
| `FinoraBackdrop` | `lib/shared/widgets/finora_backdrop.dart` | `child`, `padding` | `Theme.scaffoldBackgroundColor` + `SafeArea` | `AnalyticsScreen`, `FinancialReportScreen`, all Profile sub-screens (`EditProfileScreen`, `ChangePasswordScreen`, `CurrencySettingsScreen`, `AppearanceSettingsScreen`, `RegionalSettingsScreen`, `SecuritySettingsScreen`, `PrivacySettingsScreen`, `SessionManagementScreen`, `DataManagementScreen`, `SyncConflictsScreen`, `LegacyMigrationScreen`, `AboutFinoraScreen`) |
| `FinoraAnimatedNumber` | `lib/shared/widgets/finora_animated_number.dart` | `value`, `style`, `compact`, `duration` (`650ms`), `curve` (`easeOutCubic`) | `CurrencyFormatter.inr` | `_DashboardTab`, `IncomeScreen`, `ExpenseScreen`, `AccountsScreen`, `AccountDetailsScreen` |
| `FinoraStaggerItem` | `lib/shared/widgets/finora_stagger.dart` | `index`, `child` | `AppTheme.staggerStep`, `AppTheme.medium`, `AppTheme.entryCurve` | `_DashboardTab`, `IncomeScreen`, `ExpenseScreen`, `AccountsScreen`, `AccountDetailsScreen` |
| `FinanceFlowMark` | `lib/shared/widgets/financeflow_mark.dart` | `size` (48) | `AppColors.primaryCoral` + `#FF8C6B` | `AuthGate`, `LoginScreen`, `RegisterScreen`, `_DashboardTab` |
| `AccountSelectorSheet` / `AccountSelectorField` | `lib/shared/widgets/account_selector_sheet.dart` | `account`, `label`, `hasError`, `enabled`, `balanceMinorUnits`, `snapshotName`, `isLegacyUnassigned`, `onTap` | `context.finora`, `AppColors`, `accountProvider` | `AddIncomeScreen`, `AddExpenseScreen` |
| `CategorySelectorSheet` / `CategorySelectorField` | `lib/shared/widgets/category_selector_sheet.dart` | `label`, `sheetTitle`, `selectedCategory`, `categories`, `resolveIcon`, `themeAccent`, `onSelected`, `validator` | `context.finora`, `AppColors.resolveCategoryAccent` | `AddIncomeScreen`, `AddExpenseScreen` |
| `FilterSelectorSheet` / `FilterSelectorField` | `lib/shared/widgets/filter_selector_sheet.dart` | `FilterOption<T>`, `compact`, `isActive`, `bentoGrid` | `context.finora` | `IncomeHistoryScreen`, `ExpenseTransactionHistoryScreen` |

### 6.2 Feature Widgets & Duplicated Components
- **Feature-level reusable widgets**:
  - `IncomeTransactionTile` (`lib/features/income/widgets/income_transaction_tile.dart`) vs `ExpenseTransactionTile` (`lib/features/expense/widgets/expense_transaction_tile.dart`) — ~85% identical layout, only amount sign/notes icon/icon resolver differ.
  - `IncomeCategoryEditor` vs `ExpenseCategoryEditor` — nearly identical category editor sheets with slightly different color palettes and button colors.
  - `ExpenseCategoryCard` (`lib/features/expense/widgets/expense_category_card.dart`) vs private `_CategoryCard` (`lib/features/income/screens/income_screen.dart:694-769`) — visually parallel category bento cards implemented twice.
  - `CategoryTransactionList` (`lib/features/income/widgets/category_transaction_list.dart`) — used only by `IncomeCategoryDetailsScreen`, not reused by `ExpenseCategoryDetailsScreen`.
  - `AnalyticsDateFilter` (`lib/features/analytics/widgets/analytics_date_filter.dart`) — used on `AnalyticsScreen` and `FinancialReportScreen` (still uses raw Material `DropdownButton`, inconsistent with the new `FilterSelectorSheet`).
  - `ProfileAvatar` (`lib/features/profile/screens/profile_screens.dart:470`) — reused on `ProfileScreen` and `_DashboardTab`, but `EditProfileScreen` re-implements an inline `CircleAvatar` stack.
- **Unnecessary/Dead Wrappers**:
  - `IncomeGlassCard` (`lib/features/income/widgets/income_glass_card.dart`) is a pure forwarding wrapper to `GlassCard`, yet is imported cross-module by `ExpenseCategoryDetailsScreen` (`features/expense/...`).
  - `AuthHeader` (`lib/features/auth/widgets/auth_header.dart`), `AuthTextField` (`auth_text_field.dart`), and `AuthButton` (`auth_button.dart`) are **unused dead components**.
- **Screen-Private Duplications**:
  - `_MetricCard` duplicated between `financeflow_home_screen.dart` and `analytics_screen.dart`.
  - `_StatChip` duplicated identically in `income_screen.dart:773` and `expense_screen.dart:705` (and `_InfoChip` in `account_details_screen.dart:775`).
  - `_LegendDot` (`financeflow_home_screen.dart:1076`), `_Legend` (`analytics_screen.dart:1588`), `_ChartLegend` (`account_details_screen.dart:954`) — three identical chart legend dot builders.
  - `_TransactionTile` (`account_details_screen.dart:848`) and `_DashboardRecentTxTile` (`financeflow_home_screen.dart:1195`) — two more custom transaction row variants alongside `IncomeTransactionTile` and `ExpenseTransactionTile`.
  - **Bottom sheets**: `IncomeScreen`, `IncomeCategoryDetailsScreen`, `AddIncomeScreen`, `AddExpenseScreen`, `IncomeHistoryScreen`, `ExpenseTransactionHistoryScreen` use `GlassSheet`, whereas `EditProfileScreen` (`_photoActions`) and `AnalyticsScreen` (`_showCategoryDetails`, `_showAllExpenseCategories`) use raw `showModalBottomSheet`.

---

## 7. Animation and Transition Audit

### 7.1 Implemented Animations & Motion Inventory

| Mechanism | Package / API | Durations | Curves | Where Used |
|---|---|---|---|---|
| Staggered card entrances | `FinoraStaggerItem` (`flutter_animate` `.fadeIn().slideY(0.06->0)`) | `duration: 350ms` (`AppTheme.medium`), `delay: 50ms * index` (`staggerStep`) | `Curves.easeOutCubic` (`AppTheme.entryCurve`) | `_DashboardTab`, `IncomeScreen`, `ExpenseScreen`, `AccountsScreen`, `AccountDetailsScreen` |
| Ad-hoc `flutter_animate` chains | `.animate().fadeIn().slideY()` / `.scale()` | `300ms`–`500ms`, delays `100ms`–`350ms` | `Curves.elasticOut` (auth logo), default ease | `LoginScreen`, `RegisterScreen`, `_SolidNavBar`, tab headers (`_DashboardTab`, `IncomeScreen`, `ExpenseScreen`, `AccountsScreen`) |
| Animated currency counters | `FinoraAnimatedNumber` (`TweenAnimationBuilder<double>`) | `650ms` | `Curves.easeOutCubic` | `_DashboardTab` (`_MetricCard`), `IncomeScreen`, `ExpenseScreen`, `AccountsScreen`, `AccountDetailsScreen` |
| Press micro-interactions | `AnimatedScale` (`1.0 <-> 0.975`) | `120ms` (`AppTheme.micro`) | `Curves.easeOut` | `GlassCard` (when `onTap != null`), `GlassButton` |
| Nav bar selection | `AnimatedContainer`, `AnimatedSwitcher`, `AnimatedDefaultTextStyle` | `220ms` (`AppTheme.short`) | `Curves.easeOutCubic` / linear | `_SolidNavBar` / `_NavItem` (`financeflow_home_screen.dart`) |
| Custom selector transitions | `AnimatedContainer`, `AnimatedSwitcher` | `150ms`–`180ms` | Default linear | `CategorySelectorField`, `CategorySelectorSheet`, `FilterSelectorField`, `FilterSelectorSheet`, `AddAccountScreen` pickers, `IncomeCategoryEditor`, `ExpenseCategoryEditor` |
| Success dialog pop | `TweenAnimationBuilder<double>` (`0.3->1.0` `Transform.scale`) | `450ms` | `Curves.elasticOut` | `AddIncomeScreen`, `AddExpenseScreen`, `AddAccountScreen` |
| Custom route transition | `_slideRoute` (`PageRouteBuilder`: `FadeTransition` + `SlideTransition` from `(1, 0)`) | `350ms` forward, `220ms` reverse | `Curves.easeIn` (opacity), `Curves.easeOutCubic` (slide) | **Dashboard only** (`AnalyticsScreen`, `AccountDetailsScreen`, recent tx details) |
| Theme morphing | `MaterialApp.themeAnimationDuration` | `350ms` (`AppTheme.medium`) | Default | `lib/main.dart` |
| Chart animations | `fl_chart` `duration` | `300ms`–`350ms` (`AppTheme.medium`) | `fl_chart` default | Dashboard `BarChart`, `AnalyticsScreen`, `IncomeCategoryDetailsScreen`, `ExpenseScreen`, `AccountDetailsScreen` |
| `TabController` | `SingleTickerProviderStateMixin` | Default Material tab timing | Default | `AccountsScreen` (`Active` / `Archived`) |
| Reactive status animations | `AnimatedBuilder` | Driven by `ChangeNotifier` | N/A | `ProfileScreen` sync card, `SyncConflictsScreen` |

### 7.2 Missing Animations (`NOT IMPLEMENTED`)
- Custom `AnimationController` (aside from Flutter's `TabController`): **`NOT IMPLEMENTED`**
- `Hero` shared-element transitions: **`NOT IMPLEMENTED`**
- Lottie / Rive vector animations: **`NOT IMPLEMENTED`**
- Skeleton / Shimmer loading placeholders: **`NOT IMPLEMENTED`** (every loading screen uses `CircularProgressIndicator`)
- Scroll-driven / parallax / collapsible header animations: **`NOT IMPLEMENTED`**
- Meaningful empty-state animations: **`NOT IMPLEMENTED`**
- Custom modal bottom sheet transition overrides: **`NOT IMPLEMENTED`** (uses Flutter's default modal sheet transition)

### 7.3 Animation Performance & Correctness Concerns
1. **`_SolidNavBar` rebuilt inside `FinanceFlowHomeScreen.build()`**: `_SolidNavBar` applies `.animate().slideY(...).fadeIn(...)` at the widget root. Whenever `FinanceFlowHomeScreen` rebuilds for unrelated provider changes, `_SolidNavBar` preserves state only if widget structure doesn't remount, whereas `showLocalOverlay` toggling destroys and re-animates it.
2. **`FinoraAnimatedNumber` always resets from `0.0`**: Because `key: ValueKey(value)` forces widget recreation on every amount change and `tween: Tween(begin: 0.0, end: value)`, changing account filters on `IncomeScreen`/`ExpenseScreen` restarts the counter from `₹0` rather than interpolating smoothly from the previous value.
3. **`IndexedStack` eager mount**: All 5 tabs (`Dashboard`, `Income`, `Expenses`, `Accounts`, `Profile`) mount simultaneously on login, meaning `FinoraStaggerItem` animations on **non-visible tabs** (tabs 1–3) fire off-screen at startup and have already finished before the user taps those tabs!
4. **Unbounded `FinoraStaggerItem` delays**: On `Dashboard`, `index` reaches `13 + 5 = 18` (`900ms` delay + `350ms` = `1.25s` total settle time); `AccountsScreen` lists animate every row with `50ms * i` (capped only in `AccountDetailsScreen` via `.clamp(8, 12)`).

---

## 8. Dashboard Design Audit

Inspecting `_DashboardTab` (`lib/features/shell/screens/financeflow_home_screen.dart:329-1267`):
- **Header & Greeting**: Custom padded row (`top: 14`, **missing `SafeArea`**, risking status bar overlap on notched devices without parent `SafeArea` — note `FinanceFlowHomeScreen`'s `Scaffold` does not wrap body in `SafeArea`!). Contains `FinanceFlowMark(42)`, time-of-day greeting (`Good morning`/`afternoon`/`evening,`), `user.displayName`, and `ProfileAvatar(radius: 20)` (avatar is non-interactive — tapping does not jump to Profile).
- **Hero Typographic Statement**: `'Your money,'` + coral gradient `ShaderMask` `'in focus.'` + `UserDateFormatter.format(now)` (`textMuted`).
- **2x2 Metric Summary Grid**: Four equal-width `_MetricCard`s (`Income · <Month>`, `Available balance`, `Total expenses` [lifetime], `Monthly savings`) wrapped in `FittedBox`. Note inconsistency: `Income` and `Monthly savings` show **current month**, while `Total expenses` shows **lifetime (`totalExpMinor`)** — mixing time frames inside one 2x2 grid without a sub-label indicating lifetime!
- **Account Summaries & Multi-Currency**: If non-primary currencies exist, displays `Wrap` of `Chip`s below the 2x2 grid. Further down (`index: 10–11`), renders `'Accounts overview'` with an `'Include archived'` `FilterChip` and clickable `_DashboardAccountTile` cards showing balance + `'X in · Y out'` counts.
- **Financial Insights Banner**: `GlassCard` (`savingsTint` / `darkSavingsTint`) pushing `AnalyticsScreen` via `_slideRoute`.
- **Income vs Expenses Chart**: 6-month grouped `BarChart` (`height: 180`), dashed horizontal grid lines, bottom month labels only, custom `_LegendDot` row.
- **Income Distribution**: Up to 4 top income categories via `_DistributionRow` with thin 4px linear progress bar.
- **Recent Transactions**: Top 6 combined income/expense items (`_DashboardRecentTxTile`) showing category, account name (or `'Unassigned'`), date, and signed amount.
- **Scroll & Bottom Nav**: Single `ListView` with `bottom: 110` padding scrolling under `_SolidNavBar`.

### Dashboard Redesign Opportunities
- Wrap header in `SafeArea(bottom: false)` and make `ProfileAvatar` interactive (e.g., navigate to Profile or show quick profile sheet).
- Clarify or unify metric time windows (e.g., `This Month` income/expense/savings vs dedicated hero `Total Net Balance` card at top instead of burying `Available balance` in slot #2 of a flat 2x2 grid).
- Add touch tooltips / value inspection on the Dashboard 6-month `BarChart`.

---

## 9. Income and Expense Design Audit

| Aspect | Income Module (`income_screen.dart`, `add_income_screen.dart`, `income_history_screen.dart`, `income_category_details_screen.dart`, `income_transaction_details_screen.dart`) | Expense Module (`expense_screen.dart`, `add_expense_screen.dart`, `expense_transaction_history_screen.dart`, `expense_category_details_screen.dart`, `expense_transaction_details_screen.dart`) |
|---|---|---|
| **Overview Summary Card** | Soft mint `GlassCard` (`darkIncomeTint`/`incomeTint`), `south_west_rounded` badge, monthly `FinoraAnimatedNumber`, 2 `_StatChip`s (`Lifetime`, `Transactions`) | Soft rose `GlassCard` (`darkExpenseTint`/`expenseTint`), `north_east_rounded` badge, monthly `FinoraAnimatedNumber`, 2 `_StatChip`s (`Lifetime`, `Daily avg`), plus `Expenses by Account` strip and `Monthly trend` `BarChart` |
| **Account Strip** | `'Income by Account'` horizontal `GlassCard` row + `FilterChip` bar (`All accounts`, each account, `Unassigned`) | `'Expenses by Account'` horizontal `GlassCard` row + `FilterChip` bar |
| **Category Grid** | `Wrap` (`2`/`3`/`4` columns) of private `_CategoryCard` widgets with popup `Edit`/`Delete` menu | `Wrap` (`2`/`3` columns, lacks 4-col >=900 breakpoint) of `ExpenseCategoryCard` with count pill (no popup menu on card!) |
| **Category Icons & Colors** | `IncomeIcons` (12 Material rounded choices); overview uses raw `Color(category.colorValue)`, selector & history use `resolveCategoryAccent` | `ExpenseIcons` (28 Material rounded choices); consistently uses `AppColors.resolveCategoryAccent(category.colorValue)` |
| **Category Management** | Header `Add` opens `GlassSheet(IncomeCategoryEditor)`; category details menu supports Edit/Delete with transaction migration | Header `+ Add` navigates to **`AddExpenseScreen`** instead of `ExpenseCategoryEditor` (`ExpenseCategoryEditor` is orphaned/unused in the read screens!) |
| **Add / Edit Form** | Soft mint banner, `AccountSelectorField` (`'Deposit into account'`), `CategorySelectorField`, name/amount/date/description/notes, stacked full-width soft mint `GlassButton` + secondary `Cancel` | Soft rose banner, `AccountSelectorField` (`'Paid from account'`), `CategorySelectorField`, name/amount/date/description/notes, side-by-side `Row(Cancel, Save expense)` `GlassButton`s! |
| **Search & History Filters** | `IncomeHistoryScreen`: `TextField` + custom Liquid Glass `FilterSelectorField` + `FilterSelectorSheet` (Category bento, Date range + `showDateRangePicker`, Account, compact Sort pill) | `ExpenseTransactionHistoryScreen`: `TextField` + `FilterSelectorField` + `FilterSelectorSheet` (Category bento, Date, Account, full-width Sort) + `Min amount` / `Max amount` fields + `Clear filters` / `Add expense` buttons |
| **Transaction Details** | `IncomeTransactionDetailsScreen`: AppBar Edit/Delete icons + Hero `IncomeGlassCard` + 6 separate `_DetailRow` cards | `ExpenseTransactionDetailsScreen`: Single `GlassCard` containing header + `_InfoRow`s + bottom `Row(Edit, Delete)` `GlassButton`s |
| **FAB** | Default coral gradient `GlassButton('Add income')` (`Positioned(right: 20, bottom: 14)`) | Soft rose gradient `GlassButton('Add expense')` (`Positioned(right: 20, bottom: 14)`) |

### Visual Hierarchy Observations
- **Layout parity gap**: `AddIncomeScreen` stacks Save/Cancel vertically; `AddExpenseScreen` puts Cancel/Save in a 2-column `Row`. `IncomeScreen` FAB is coral while `ExpenseScreen` FAB is soft rose; `IncomeCategoryDetailsScreen` and `ExpenseCategoryDetailsScreen` use Material `FloatingActionButton.extended` rather than `GlassButton`. `IncomeTransactionDetailsScreen` puts Edit/Delete in the `AppBar`; `ExpenseTransactionDetailsScreen` puts them in bottom `GlassButton`s.
- **Orphaned Expense Category Editor**: `ExpenseCategoryEditor` (`lib/features/expense/widgets/expense_category_editor.dart`) is implemented cleanly, yet `ExpenseScreen`'s `+ Add` button navigates to `AddExpenseScreen` and `ExpenseCategoryDetailsScreen` has no edit/delete category menu.

---

## 10. Accounts Module Design Audit

- **Models & Consumers**: `AccountModel` (`lib/models/account_model.dart`) supports 7 `AccountType` values (`savings`, `current`, `cashWallet`, `digitalWallet`, `investment`, `fixedDeposit`, `custom`), `displayColor`, `maskedAccountNumber`, `institutionName`, `isArchived`, and strictly transaction-based balance summaries (`AccountRepository.balanceSummary`: `income - expenses + transfersIn - transfersOut + adjustments`).
  - **UI Widgets consuming Account data**:
    - `AccountsScreen` & `_AccountCard`
    - `AccountDetailsScreen` (`_BalanceStat`, `BarChart`, `_TransactionTile`)
    - `_DashboardTab` (`_DashboardAccountTile`, multi-currency chips, `_DashboardRecentTxTile`)
    - `IncomeScreen` (`FilterChip` bar, `'Income by Account'`, `IncomeTransactionTile`)
    - `ExpenseScreen` (`FilterChip` bar, `'Expenses by Account'`, `ExpenseTransactionTile`)
    - `AccountSelectorSheet` & `AccountSelectorField` (used by `AddIncomeScreen` & `AddExpenseScreen`)
    - `IncomeHistoryScreen` & `ExpenseTransactionHistoryScreen` (Account `FilterSelectorSheet`)
    - `IncomeTransactionDetailsScreen` & `ExpenseTransactionDetailsScreen`
- **`AccountsScreen`**:
  - Header with `Add` `IconButton.filledTonal`, `FinoraAnimatedNumber` Total Balance card (`balanceTint`/`darkBalanceTint`), optional opening-balance migration backup banner, `TabBar` (`Active (N)`, `Archived (N)`), `_AccountList` with `_AccountCard`s (`tint.withValues(alpha: 0.08/0.10)`), popup menu (`Edit`, `Archive`/`Restore`, `Delete`), and floating `GlassButton('Add account')`.
- **`AddAccountScreen`**:
  - Supports create & edit (`account:`), omits opening balance & date completely, contains 8 sections (`AccountType` `FilterChip`s, `accountName`, `institutionName`, `lastFour`, `DropdownButtonFormField` currency — *still uses raw Material dropdown!*, 12-item `_IconPicker`, 12-item `_ColorPicker`, `description`), plus elastic success dialog.
- **`AccountDetailsScreen`**:
  - Identity card showing `Current balance`, income/expense totals, transfer placeholders (`Transfers received`, `Transfers sent` — both 0 until Phase 13), transaction/created `_InfoChip`s, 6-month `BarChart`, details table, search + chips (`All`/`Income`/`Expenses`, `Date range`, `Sort` popup), and 20-item paginated `_TransactionTile` list.

---

## 11. Charts and Analytics Audit

All charts use **`fl_chart: ^1.3.1`**:

| Location | Chart Type | Series & Colors | Labels / Axes | Grid Lines | Animations | Empty / Loading State |
|---|---|---|---|---|---|---|
| `_DashboardTab` (`financeflow_home_screen.dart:638`) | `BarChart` (6 mo Income vs Expense) | `tokens.chartIncome` (`#5BC8A0`), `tokens.chartExpense` (`#F5879A`), width `9`, top radius `5` | Bottom month abbr (`10px`); top/left/right hidden | Dashed horizontal lines (`tokens.border` 60%, `[4,4]`) | `duration: 350ms` | No empty card if 0; draws empty axis grid |
| `ExpenseScreen` (`expense_screen.dart:530`) | `BarChart` (6 mo Expenses) | `tokens.chartExpense`, width `14`, top radius `6`, `barTouchData: false` | Bottom month abbr (`10px`) | Dashed horizontal lines (`50%`, `[4,4]`) | `duration: 350ms` | Flat baseline (`maxY` clamped >=1) |
| `IncomeCategoryDetailsScreen` (`:343`) | `BarChart` (6 mo category income) | `Color(category.colorValue)` (`85%`/`90%`), width `18`, radius `6`, touch tooltip (`tokens.surface2`) | Bottom month abbr (`labelSmall`) | Hidden (`FlGridData(show: false)`) | `duration: 350ms` | Empty baseline |
| `ExpenseCategoryDetailsScreen` (`:190`) | `BarChart` (6 mo category spend) | `resolveCategoryAccent` (`85%`/`90%`), width `10`, top radius `7`, touch disabled | Bottom month (`10px`, `.substring(0,3)` redundant!) | Hidden | Default `fl_chart` (`150ms`) | Empty baseline |
| `AccountDetailsScreen` (`:393`) | `BarChart` (6 mo account activity) | Account `tint` (80% alpha) + `AppColors.expense` (70% alpha), width `9`, touch disabled | Bottom month abbr (`10px`) | Dashed horizontal lines (`50%`, `[4,4]`) | `duration: 350ms` | Centered `'No linked transactions yet.'` when `transactionCount == 0` |
| `AnalyticsScreen` (`_CashflowChart:739,779`) | `BarChart` or `LineChart` (toggled) | `chartIncome`, `chartExpense`, `chartSavings`; bar width `7`, line width `2.5` curved, tooltips (`Colors.white` `10`/`11px`) | Left (`compact` currency, `reservedSize: 42`, `9px`) + bottom labels (`interval: >8 ? 2 : 1`) | Line chart: default solid horizontal; Bar chart: hidden | `duration: 350ms` | Renders empty axes when buckets = 0 |
| `AnalyticsScreen` (`PieChart` Donut `:925`) | `PieChart` (`centerSpaceRadius: 53`, `sectionsSpace: 3`) | `Color(item.category.colorValue)`, radius `56` (`65` when selected), `%` titles | Inside slices (`10px`, `onSurface`) + list below | N/A | `duration: 300ms` | `'No transactions in this period yet.'` text + zero-value rows |
| `AnalyticsScreen` (`_SavingsAnalysis` `:1233`) | `LineChart` (Monthly net trend) | `chartSavings` (`#A58BE8`), width `3`, curved, area fill (`14%` alpha) | Bottom months (`interval: 3`), left/top/right hidden | Hidden | `duration: 300ms` | Empty chart |

- **Missing Analytics/Chart States & Improvements**:
  - `AnalyticsScreen` & `Dashboard` `BarChart`s lack rich interactive crosshairs/tooltips on Dashboard/Expense/Account Details.
  - `ExpenseCategoryDetailsScreen` calls `label.substring(0, 3)` on `DateFormat('MMM')` (safe only when abbreviated month >= 3 chars) and crashes visually in dark mode on `surface.withValues(alpha: 0.6)` container.
  - `AnalyticsScreen` relies heavily on static `AppColors.chart*` without gradient bar fills or custom dark-mode tooltip surfaces (`getTooltipColor` is only set in `IncomeCategoryDetailsScreen`).

---

## 12. Responsiveness and Accessibility Audit

- **Screen Size & Tablet Handling**:
  - Max-width form constraints: `LoginScreen` & `RegisterScreen` (`460`), `AppLockOverlay` (`380`), `AddIncomeScreen` & `AddExpenseScreen` (`620`), `AddAccountScreen` (`640`).
  - Multi-column category grids via `LayoutBuilder` + `Wrap`: `IncomeScreen` (`2`/`3`/`4` cols at `<600`, `>=600`, `>=900`), `ExpenseScreen` (`2`/`3` cols at `<600`, `>=600`), `CategorySelectorSheet` & `FilterSelectorSheet` (`2`/`3` cols at `maxWidth >= 460`).
  - `AnalyticsScreen` `GridView.count(crossAxisCount: 2, childAspectRatio: 1.55 / 1.0)`: fixed `crossAxisCount: 2` and tight `childAspectRatio: 1.0` on `_PeriodOverview` risk vertical overflow under large system font scaling (`MediaQuery.textScaler`)!
- **SafeArea Usage**:
  - Good: `FinoraBackdrop`, form screens (`AddIncomeScreen`, `AddExpenseScreen`, `AddAccountScreen`, `LoginScreen`, `RegisterScreen`, `AppLockOverlay`), modal sheets (`useSafeArea: true`), `_SolidNavBar`.
  - **Missing top `SafeArea`**: `_DashboardTab`, `IncomeScreen`, `ExpenseScreen`, `AccountsScreen`, and `ProfileScreen` are hosted inside `IndexedStack` -> `Scaffold(extendBody: true)` without top `SafeArea` (only `top: 14` padding)! On iOS/Android devices with status bars, notches, or Dynamic Island, headers will collide with the status bar.
- **Text Scaling & Overflow**:
  - `FittedBox(BoxFit.scaleDown)` prevents currency overflow on KPI cards.
  - **Issue**: `IncomeScreen`, `ExpenseScreen`, `AccountsScreen`, `AccountDetailsScreen`, `AnalyticsScreen` (`_PeriodOverview` 1.0 aspect ratio, fixed-height `SizedBox` charts, `ProfileScreen`) do not guard fixed-height rows/cards against `textScaleFactor` > 1.3x. `_NavItem` forces `Text(label, maxLines: 1)` without `overflow: TextOverflow.ellipsis` inside `66px` height.
- **Touch Target Sizes**:
  - `GlassButton` & `FilledButton` meet `>=48px` (`52px` default); compact `_IconPicker` (`48x48`) passes; however, `IncomeCategoryEditor` / `ExpenseCategoryEditor` icon tiles (`42x42`), color circles (`28x28`–`36x36`), `FilterSelectorField(compact: true)`, and `PopupMenuButton` icon triggers can fall below `48x48dp` accessibility hit targets.
- **Contrast & Dark Theme Contrast**:
  - Critical contrast defects documented in [Section 4.2](#42-dark-mode-contrast-defects--light-locked-components-verified) (`analytics_screen.dart` light tints in dark mode).
  - Also `AppColors.expense` (`#E8445A`) and `AppColors.income` (`#27AE7A`) are sometimes rendered inside dark `#2E0D1A` / `#111118` surfaces where `darkRosePink` (`#F57EB5`) or `darkMint` (`#7EF5B8`) would have higher WCAG contrast (`IncomeTransactionTile`, `ExpenseTransactionTile`, `ExpenseScreen` hero figure).
- **Screen Readers (`Semantics`), Keyboard Handling & Form Usability**:
  - Explicit `Semantics` is implemented **only once** in `_NavItem` (`button: true, selected: selected, label: label`). Interactive `GlassButton` and `_IconPicker`/`_ColorPicker` use `GestureDetector` without `Semantics` wrappers!
  - Keyboard handling: Forms use `TextInputAction`, `AutofillGroup` (`LoginScreen`/`RegisterScreen`), `FocusScope.of(context).unfocus()`, and modal editors add `MediaQuery.viewInsetsOf(context).bottom` padding. `TextButton` `'Clear filters'` / `IconButton` tooltips are consistently provided.

---

## 13. Performance Audit

1. **Blur & Transparency Cost**: `BackdropFilter` is **0 usages** (`NOT IMPLEMENTED`), so GPU shader blur overhead is zero today. However, **introducing unguarded `BackdropFilter` in the upcoming redesign** across scrolling lists will hurt frame rates on mid-range Android if not restricted to static overlays/headers/nav bars.
2. **`IndexedStack` Eager Build**: `FinanceFlowHomeScreen` mounts all 5 main tabs (`_DashboardTab`, `IncomeScreen`, `ExpenseScreen`, `AccountsScreen`, `ProfileScreen`) simultaneously on login — causing 5 full widget trees, chart painters, and stagger animation tickers to build upfront.
3. **Heavy / Repeated Linear Passes Inside `build()`**:
   - `_DashboardTab.build` iterates `income.categories` multiple times inside the `for` loop (`income.categories.where(...).take(4).elementAt(i)` runs repeated scans per row, lines 758–778!).
   - `IncomeScreen` & `ExpenseScreen` build `Account` cards by running `state.transactions.where(...).fold(...)` inside `build()` per account (`O(accounts * transactions)` on every frame).
   - `AccountsScreen` calls `repo.balanceSummary(account)` inside every `_AccountCard.build` (and `totalBalanceMinorUnits` in parent `build`), scanning Hive boxes synchronously per build!
4. **Unpaginated Lists**: `AccountDetailsScreen` paginates at 20 items (`_pageSize = 20`), whereas `IncomeHistoryScreen`, `ExpenseTransactionHistoryScreen`, `IncomeCategoryDetailsScreen` (`CategoryTransactionList`), and `ExpenseCategoryDetailsScreen` render all matching transactions eagerly with `for (final t in transactions)` inside `ListView`/`Column` instead of `ListView.builder`! (Large histories >500 items will degrade scroll smoothness.)
5. **`FinoraStaggerItem` Re-animation**: Using `flutter_animate` inside stateless wrappers without preserving completion state causes every staggered section to re-animate if removed/re-inserted in the widget tree.
6. **Shadow & Image Memory**: `BoxShadow` uses `blurRadius` `12`–`32` on opaque rounded containers (moderate raster cost; acceptable if `RepaintBoundary` is added around charts). Profile images decode base64 synchronously in `_profileImageProvider` during `build()` (`base64Decode(path.substring(comma + 1))` on every `ProfileAvatar` rebuild!).

---

## 14. Current Dependencies

Verified against `pubspec.yaml` and `pubspec.lock`.

| Package Name | `pubspec.yaml` Constraint | Installed (`pubspec.lock`) | UI Role / Current Usage | Implementation Locations |
|---|---|---|---|---|
| `google_fonts` | `6.3.3` | `6.3.3` | `Manrope` typography (`manropeTextTheme`, `AppBarTheme`) | `lib/core/theme/light_theme.dart`, `dark_theme.dart` |
| `flutter_animate` | `^4.5.2` | `4.5.2` | Staggered card entrances, login/register & nav bar transitions | `lib/shared/widgets/finora_stagger.dart`, `login_screen.dart`, `register_screen.dart`, `financeflow_home_screen.dart`, `income_screen.dart`, `expense_screen.dart`, `accounts_screen.dart` |
| `fl_chart` | `^1.3.1` | `1.3.1` | `BarChart`, `LineChart`, `PieChart` financial visualizations | `financeflow_home_screen.dart`, `analytics_screen.dart`, `income_category_details_screen.dart`, `expense_screen.dart`, `expense_category_details_screen.dart`, `account_details_screen.dart` |
| `flutter_riverpod` | `^3.5.0` | `3.5.0` | UI state reactivity (`ConsumerWidget`, `ConsumerStatefulWidget`, providers) | `main.dart` & all screens |
| `cupertino_icons` | `^1.0.8` | `1.0.9` | **Unused** (zero `CupertinoIcons` references in `lib/`) | `pubspec.yaml` only |
| `image_picker` | `^1.2.4` | `1.2.4` | Gallery/camera profile avatar selection | `lib/features/profile/services/profile_image_service.dart`, `profile_screens.dart` |
| `image_cropper` | `^13.0.0` | `13.0.0` | Avatar image cropping | `lib/features/profile/services/profile_image_service.dart` |
| `intl` | `^0.20.3` | `0.20.3` | Currency & date formatting (`DateFormat`, `NumberFormat`) | `currency_formatter.dart`, `user_date_formatter.dart`, screens |
| `pdf` / `printing` / `share_plus` | `^3.13.1` / `^5.15.1` / `^13.3.1` | `3.13.1` / `5.15.1` / `13.3.1` | PDF/CSV report rendering, print preview & sharing | `financial_report_service.dart`, `financial_report_screen.dart` |
| `local_auth` | `^3.0.2` | `3.0.2` | Biometric UI option in App Lock | `app_lock_service.dart`, `profile_screens.dart` |
| `package_info_plus` | `^10.2.2` | `10.2.2` | Version & build display | `AboutFinoraScreen` (`profile_screens.dart`) |
| `connectivity_plus` | `^7.3.2` | `7.3.2` | Sync connectivity status | `sync_coordinator.dart`, `profile_screens.dart` sync card |
| Shimmer / Skeleton / Lottie / Rive / `lucide_icons` / `go_router` | — | — | **`NOT IMPLEMENTED`** | N/A |

---

## 15. Redesign Requirements

Preserved target visual and experiential requirements for the upcoming Finora redesign (not yet implemented):

### Visual Direction
- **Inspiration**: Premium iOS banking and fintech applications.
- **Light Theme**:
  - Clean premium white backgrounds.
  - Very light blue and cool neutral surfaces.
  - Beautiful blue and indigo primary colors.
  - Violet and lavender gradients.
  - Soft pink, mint, and subtle peach accents.
  - Refined glassmorphism.
  - Layered cards with subtle borders and soft realistic shadows.
  - Beautiful financial summary cards, clear typography, consistent iconography, smooth visual hierarchy.
- **Dark Theme**:
  - True AMOLED black background (`#000000`).
  - Deep black secondary surfaces.
  - Carefully selected dark card surfaces.
  - Vibrant blue and violet accents.
  - Subtle gradient highlights, crisp contrast, minimal unnecessary glow, excellent text readability.
- **Animations**:
  - Smooth screen transitions and animated page content.
  - Subtle card entrance animations and animated financial numbers.
  - Smooth chart rendering, interactive bottom navigation, animated selection states.
  - Premium button feedback, beautiful modal and bottom sheet transitions, smooth scrolling, micro-interactions.
  - Skeleton loading animations and meaningful empty-state animations.

---

## 16. Redesign Opportunity Analysis

### Verified Findings (From Current Codebase)
1. **Strengths**:
   - Clean `FinoraTheme` (`ThemeExtension`) foundation in `lib/core/theme/theme_extensions.dart` already models semantic light/dark tints and chart tokens.
   - True AMOLED `#000000` scaffold is already established in `dark_theme.dart`.
   - Recent additions (`AccountSelectorSheet`, `CategorySelectorSheet`, `FilterSelectorSheet`) already demonstrate rich custom modal sheets, live search, bento grids, and `Color.lerp(tokens.surface, accent, ...)` adaptive dark/light surfaces.
   - Precision-safe minor-unit currency handling (`CurrencyFormatter`) and transaction-based account balance math (`AccountRepository`) are solid and decoupled from presentation.
2. **Weaknesses & Inconsistent Components**:
   - **Theme mismatch vs. target**: Current brand CTA is `#FF6B6B` coral (light) and `#F5A87E` peach (dark), whereas target design anchors on **blue / indigo primary + violet/lavender gradients**.
   - **Dark-mode contrast bugs**: Verified light-tint leaks in `analytics_screen.dart`, `add_account_screen.dart`, and `expense_category_details_screen.dart`, plus transparent `showModalBottomSheet` in `analytics_screen.dart` and `edit_profile`.
   - **Fragmented component usage**: `AuthHeader`/`AuthTextField`/`AuthButton` unused; `IncomeGlassCard` redundant; `AnalyticsDateFilter` and `AddAccountScreen`'s currency picker still use raw `DropdownButton`/`DropdownButtonFormField`; duplicated `_StatChip`, `_MetricCard`, `_CategoryCard`, `_Legend`, and 4 distinct transaction tile widgets.
   - **Missing top `SafeArea`** across all 5 main shell tabs (`_DashboardTab`, `IncomeScreen`, `ExpenseScreen`, `AccountsScreen`, `ProfileScreen`).
   - **Accessibility & Performance gaps**: Zero `Semantics` on custom `GlassButton`s, `42px` / `28px` touch targets in icon/color pickers, no `tabularFigures` on numbers, synchronous `base64Decode` inside `ProfileAvatar`, unpaginated lists in transaction history/category screens, and `FinoraAnimatedNumber` resetting from `0.0`.

### Recommendations (For Future Implementation)
- **Consolidate color & gradient tokens**: Retire the ~20 legacy aliases in `AppColors`, eliminate inline hex gradients across expense/income screens, and move all gradients and elevation shadows into `FinoraTheme`.
- **Restore selective, GPU-safe glassmorphism**: Provide an opt-in frosted `GlassSurface` (`BackdropFilter`) strictly for pinned overlays (floating bottom nav, top header bars, modal sheets) while keeping scrolling list cards solid/semi-tinted layered containers.
- **Unify page scaffolding & routes**: Create a shared `FinoraPageScaffold` (top `SafeArea` + consistent scroll padding) and central `FinoraRoute` transition helper (iOS-style horizontal slide + parallax fade and spring-curved modal sheet transitions).
- **Replace raw spinners with skeleton loaders** matching dashboard, transaction list, and chart shapes.
- **Preserve calculation integrity**: Keep `AccountRepository.balanceSummary`, `AnalyticsService`, and `CurrencyFormatter` untouched while upgrading visuals.

---

## 17. Proposed Future Design System Architecture

| Layer | Proposed Token / Component Group | Design Specification |
|---|---|---|
| **Color Foundation** (`AppColors` -> `FinoraColors`) | Neutral, Brand, Semantic, Accent | **Light**: `#FFFFFF` / `#F7F9FC` cool white-blue canvas, `#F0F4FA` subtle blue-gray surface, `#2563EB` (Cobalt Blue) & `#4F46E5` (Indigo) primaries, `#7C3AED`–`#A78BFA` violet/lavender accents, soft pink/mint/peach micro-accents.<br>**Dark (AMOLED)**: `#000000` canvas, `#07080D` deep secondary, `#0F111A` / `#171A26` layered surfaces, `#1F2437` hairline borders, `#60A5FA` / `#818CF8` / `#A78BFA` blue-violet highlights |
| **Gradients** (`FinoraGradients`) | Hero Card, Primary CTA, Chart Fill, Surface Glow | Indigo->Blue primary (`#4F46E5 -> #2563EB`), Violet->Lavender highlight (`#7C3AED -> #A78BFA`), AMOLED edge-sheen gradients (`white @ 6% -> transparent`), semantic subtle gradients for Income/Expense CTAs |
| **Glassmorphism** (`FinoraGlassTokens`) | Surface blur & hairline specs | Selective `ImageFilter.blur(sigmaX: 18, sigmaY: 18)` for static overlays (bottom nav capsule, sticky headers, `FinoraSheet`), `1px` specular inner rim border (`white @ 55%` light / `white @ 10%` dark) |
| **Typography** (`FinoraTypography`) | Scale + `tabularFigures` | Manrope or Plus Jakarta Sans / SF-like geometric humanist scale with explicit `height` ratios (`1.12` display, `1.25` title, `1.45` body) and `FontFeature.tabularFigures()` on all KPI amounts & transaction amounts |
| **Spacing & Radius** (`FinoraSpace`, `FinoraRadius`) | 4pt grid (`4, 8, 12, 16, 20, 24, 32`) & iOS squircle-feel radii (`12` chip, `16` input, `20`–`24` card, `28` sheet, `32` nav) | Eliminates arbitrary `5, 7, 9, 11, 13, 17, 19, 21, 22, 23` ad-hoc paddings |
| **Elevation & Shadows** (`FinoraShadows`) | Layered ambient + key shadows | **Light**: dual-layer soft cool-slate shadow (`#0F172A @ 4%` + `#1E3A8A @ 5%`). **Dark**: minimal glow, rely on `1px` surface step + top highlight rim instead of heavy blur shadows |
| **Motion** (`FinoraMotion`) | Durations & Curves | `micro (120ms)`, `fast (180ms)`, `medium (280ms)`, `slow (420ms)`, `counter (550ms)`; curves `standard (Curves.easeOutCubic)`, `emphasized (Cubic(0.22, 1, 0.36, 1))`, `spring` |
| **Shared Primitives** (`lib/shared/widgets/`) | Unified Component Library | `FinoraCard`, `FinoraGlassNavBar`, `FinoraButton` (Primary/Secondary/Semantic/Tonal), `FinoraTextField`, `FinoraSheet`, `FinoraMetricCard`, `FinoraTransactionTile`, `FinoraCategoryTile`, `FinoraSkeleton`, `FinoraEmptyState`, `FinoraRoute`, upgraded `FinoraAnimatedNumber` (preserving previous value for smooth delta interpolation) |

---

## 18. Proposed Redesign Implementation Roadmap

| Phase | Scope & Deliverables | Expected Modules / Files | Dependencies |
|---|---|---|---|
| **Phase A: Design Tokens & Theme Foundation** | Create central color, light/AMOLED dark, gradient, spacing, radius, shadow, and motion tokens; upgrade `FinoraTheme` (`ThemeExtension`) & Material `light_theme.dart` / `dark_theme.dart`; remove redundant aliases in `app_colors.dart` | `lib/core/theme/app_colors.dart`, `app_theme.dart`, `light_theme.dart`, `dark_theme.dart`, `theme_extensions.dart`, new token files | None |
| **Phase B: Typography, Icons & Shared Components** | Add `tabularFigures` financial text styles; bundle local Manrope font (or preload safely); unify `GlassCard`/`GlassButton`/`GlassSheet`/`GlassInputField`; merge duplicate `_MetricCard`, `_StatChip`, `IncomeTransactionTile`/`ExpenseTransactionTile`, `_Legend`; remove dead `Auth*` widgets & `IncomeGlassCard` | `pubspec.yaml`, `lib/shared/widgets/*`, `lib/features/income/widgets/*`, `lib/features/expense/widgets/*`, `lib/features/auth/widgets/*` | Phase A |
| **Phase C: Navigation & Global Transitions** | Implement top `SafeArea`-safe `FinoraPageScaffold`; build floating frosted `FinoraGlassNavBar`; introduce shared `FinoraRoute` page transitions & smooth modal sheet curves; fix `IndexedStack` / lazy tab entrance trigger | `lib/features/shell/screens/financeflow_home_screen.dart`, `auth_gate.dart`, `lib/main.dart`, shared router helper | Phases A, B |
| **Phase D: Dashboard Redesign** | Hero Net Worth / Balance summary card with subtle blue-violet gradient, unified monthly KPI row, interactive Avatar -> Profile shortcut, upgraded 6-mo Cashflow chart with tooltips, polished Accounts & Recent Activity sections | `lib/features/shell/screens/financeflow_home_screen.dart` (`_DashboardTab`) | Phases A–C |
| **Phase E: Income & Expense Redesign** | Unify Add/Edit form layouts & button placements; fix Expense `+ Add` category editor routing; migrate unpaginated lists to `ListView.builder`; polish `FilterSelectorField`/`FilterSelectorSheet` & `CategorySelectorSheet` | `lib/features/income/screens/*`, `lib/features/expense/screens/*`, `lib/features/income/widgets/*`, `lib/features/expense/widgets/*` | Phases A–C |
| **Phase F: Accounts Redesign** | Upgrade `AddAccountScreen` currency dropdown to `FilterSelectorSheet`; fix success dialog dark tint; optimize `balanceSummary` caching outside item build loops; unify `_AccountCard` & `AccountDetailsScreen` ledger styling | `lib/features/accounts/screens/*`, `lib/shared/widgets/account_selector_sheet.dart` | Phases A–C |
| **Phase G: Profile & Settings Redesign** | Add top `SafeArea` to `ProfileScreen`; cache decoded base64 profile images outside `build()`; polish `AppLockOverlay`, `EditProfileScreen`, `SecuritySettingsScreen`, and preferences screens | `lib/features/profile/screens/profile_screens.dart`, `lib/features/auth/screens/login_screen.dart`, `register_screen.dart` | Phases A–C |
| **Phase H: Analytics & Reports Redesign** | **Fix all dark-mode light-tint leaks** in `analytics_screen.dart`; replace raw `DropdownButton` in `AnalyticsDateFilter` and raw `showModalBottomSheet`s with `GlassSheet`/`FilterSelectorSheet`; upgrade charts & report cards | `lib/features/analytics/screens/analytics_screen.dart`, `financial_report_screen.dart`, `lib/features/analytics/widgets/analytics_date_filter.dart` | Phases A–C |
| **Phase I: Animations & Micro-interactions** | Upgrade `FinoraAnimatedNumber` (interpolate from old value); add skeleton shimmer loaders, animated empty states, smooth tab-switch reveals, and haptic feedback | `lib/shared/widgets/finora_animated_number.dart`, `finora_stagger.dart`, new skeleton/empty widgets | Phases B–H |
| **Phase J: Dark Theme Refinement** | Full screen-by-screen AMOLED (`#000000`) audit ensuring zero `#E8*`/`#FD*`/`#ED*` light tints leak, optimal hairline surface contrast, and WCAG AA contrast ratios on semantic text | All `lib/features/*/screens/*` & `lib/shared/widgets/*` | Phases D–I |
| **Phase K: Responsive Design & Accessibility** | Replace fixed-aspect `GridView`s with adaptive height/Wrap grids; enforce `>=48x48` hit areas on icon/color pickers; add `Semantics` labels to custom buttons; verify `1.3x`–`2.0x` text scaling | All screens & `lib/shared/widgets/*` | Phases D–J |
| **Phase L: Performance Optimisation & Final QA** | Add `RepaintBoundary` on charts, profile `IndexedStack` vs lazy tab mounting, paginate history/category lists, verify `dart analyze` + full Flutter widget/golden tests | Entire `lib/` and `test/` | All phases |

---

## 19. File Reference Appendix

| Category | Relative File Path |
|---|---|
| App Entry & Lock Gate | `lib/main.dart`, `lib/features/shell/screens/auth_gate.dart` |
| App Shell & Dashboard | `lib/features/shell/screens/financeflow_home_screen.dart` |
| Core Theme & Tokens | `lib/core/theme/app_colors.dart`, `lib/core/theme/app_theme.dart`, `lib/core/theme/light_theme.dart`, `lib/core/theme/dark_theme.dart`, `lib/core/theme/theme_extensions.dart`, `lib/core/constants/app_colors.dart`, `lib/core/constants/app_strings.dart`, `lib/core/providers/theme_mode_provider.dart` |
| Formatting Utilities | `lib/core/utils/currency_formatter.dart`, `lib/core/utils/user_date_formatter.dart` |
| Shared UI Primitives | `lib/shared/widgets/glass_card.dart`, `lib/shared/widgets/glass_button.dart`, `lib/shared/widgets/glass_input_field.dart`, `lib/shared/widgets/glass_sheet.dart`, `lib/shared/widgets/finora_backdrop.dart`, `lib/shared/widgets/finora_animated_number.dart`, `lib/shared/widgets/finora_stagger.dart`, `lib/shared/widgets/financeflow_mark.dart`, `lib/shared/widgets/account_selector_sheet.dart`, `lib/shared/widgets/category_selector_sheet.dart`, `lib/shared/widgets/filter_selector_sheet.dart` |
| Auth Screens & Widgets | `lib/features/auth/screens/login_screen.dart`, `lib/features/auth/screens/register_screen.dart`, `lib/features/auth/widgets/auth_button.dart`, `lib/features/auth/widgets/auth_header.dart`, `lib/features/auth/widgets/auth_text_field.dart` |
| Income Screens & Widgets | `lib/features/income/screens/income_screen.dart`, `lib/features/income/screens/add_income_screen.dart`, `lib/features/income/screens/income_category_details_screen.dart`, `lib/features/income/screens/income_history_screen.dart`, `lib/features/income/screens/income_transaction_details_screen.dart`, `lib/features/income/widgets/income_category_editor.dart`, `lib/features/income/widgets/category_transaction_list.dart`, `lib/features/income/widgets/income_glass_card.dart`, `lib/features/income/widgets/income_icons.dart`, `lib/features/income/widgets/income_transaction_tile.dart` |
| Expense Screens & Widgets | `lib/features/expense/screens/expense_screen.dart`, `lib/features/expense/screens/add_expense_screen.dart`, `lib/features/expense/screens/expense_category_details_screen.dart`, `lib/features/expense/screens/expense_transaction_history_screen.dart`, `lib/features/expense/screens/expense_transaction_details_screen.dart`, `lib/features/expense/widgets/expense_category_card.dart`, `lib/features/expense/widgets/expense_category_editor.dart`, `lib/features/expense/widgets/expense_icons.dart`, `lib/features/expense/widgets/expense_transaction_tile.dart` |
| Accounts Screens | `lib/features/accounts/screens/accounts_screen.dart`, `lib/features/accounts/screens/add_account_screen.dart`, `lib/features/accounts/screens/account_details_screen.dart` |
| Analytics & Reports | `lib/features/analytics/screens/analytics_screen.dart`, `lib/features/analytics/screens/financial_report_screen.dart`, `lib/features/analytics/widgets/analytics_date_filter.dart`, `lib/features/analytics/services/analytics_service.dart`, `lib/features/analytics/services/financial_report_service.dart` |
| Profile, Settings & Lock | `lib/features/profile/screens/profile_screens.dart`, `lib/features/profile/services/app_lock_service.dart`, `lib/features/profile/services/profile_image_service.dart`, `lib/features/profile/providers/app_lock_provider.dart` |
| Project Config & Lockfile | `pubspec.yaml`, `pubspec.lock` |
