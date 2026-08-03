# MinorPay

A family-oriented digital wallet — parents manage a child's spending with limits, approvals, and real-time notifications, while children can request money, spend within set boundaries, and track their own transactions.

This is a **monorepo** containing both the backend and frontend:

```
minorpay/
├── backend/    # Spring Boot REST API (Java)
└── frontend/   # Flutter app (mobile/web client)
```

> Built as a portfolio project demonstrating role-based access control, JWT authentication, transactional financial operations, and a notification/email system across a full-stack Java + Flutter app. Live backend deployed on Render at `https://minorpay.onrender.com`.

---

## ✨ Features

### Authentication & Security
- JWT-based authentication (access + refresh tokens)
- BCrypt password hashing
- Account lockout after repeated failed logins (per-account)
- IP-based login rate limiting (per-IP, protects against credential stuffing)
- Role-based access control via Spring Security (`PARENT`, `CHILD`, `ADMIN`)
- Password reset via time-limited, single-use tokens

### Parent Features
- Register and link child accounts
- Transfer money to linked children
- Set spending limits (single transaction, daily, weekly)
- Approve or reject child spend requests
- View analytics: monthly spending, top-spending child, savings rate
- Toggle spend notifications per child
- View transaction history (own + per-child)

### Child Features
- Spend money (auto-approved within limits, or routed to parent for approval if over)
- Request money from linked parent
- View balance, transaction history, and spending summary (daily/weekly totals vs. limits)
- Low-balance alerts
- Request to link with a parent account

### Notifications & Email
- In-app notifications (typed, prioritized, with icons/colors) for spend alerts, approvals, low balance, welcome messages, and more
- HTML email notifications for registration, login lockouts, password resets, and spend alerts
- Email delivery logging for auditing (admin-only access)

---

## 🏗️ Tech Stack

| Layer            | Technology                                                        |
|-------------------|--------------------------------------------------------------------|
| Backend           | Java 17, Spring Boot 3.5.3 (Web, Security, Data JPA, Validation, Mail, Actuator) |
| Frontend          | Flutter (Dart)                                                     |
| Auth              | JWT (`jjwt` 0.12.6), BCrypt                                        |
| Database          | PostgreSQL (production, hosted on Render), H2 (local dev fallback) |
| Migrations        | Flyway                                                             |
| Money handling    | `BigDecimal` for all balance/limit fields (backend)                |
| Email             | Spring Mail (Gmail SMTP)                                           |
| API Docs          | springdoc-openapi (Swagger UI)                                     |
| Env config        | spring-dotenv (`.env` file loading)                                |
| Security scanning | OWASP Dependency-Check (Maven plugin, fails build on CVSS ≥ 8)     |
| Boilerplate       | Lombok                                                              |
| Deployment        | Render (backend + Postgres)                                        |

---

## 📁 Repository Structure

```
minorpay/
├── backend/
│   └── src/main/java/com/wallet/gpayminor
│       ├── config/            # App-level configuration
│       ├── controller/         # REST endpoints, grouped by role/domain
│       │   ├── AuthController          → /api/auth      (register, login, refresh, password reset)
│       │   ├── ParentController        → /api/parent    (children, transfers, limits, approvals)
│       │   ├── ChildController          → /api/child     (spend, requests, balance, notifications)
│       │   ├── AdminController          → /api/admin     (user management)
│       │   ├── TransactionController    → /api/transactions
│       │   ├── NotificationController   → /api/notifications
│       │   ├── MoneyRequestController   → /api/money-request
│       │   ├── EmailController          → /api/email     (admin-only email diagnostics)
│       │   ├── EmailLogController       → /api/admin/email-logs
│       │   └── DebugController          → /api/debug     (dev/test profile only, admin-gated)
│       ├── service/            # Business logic (Email, Notification, Transaction, RefreshToken, PasswordReset, MoneyRequest, User)
│       ├── security/           # JwtService, JwtAuthFilter, SecurityConfig, CustomUserDetailsService, LoginRateLimiter
│       ├── model/              # JPA entities (User, Transaction, MoneyRequest, Notification, etc.)
│       ├── repository/         # Spring Data JPA repositories
│       └── dto/                # Request/response payloads
│
└── frontend/
    └── lib/
        ├── main.dart
        ├── models/
        │   └── models.dart              # Shared data models
        ├── services/
        │   ├── ApiConfig.dart           # Backend base URL / API client config (env toggle)
        │   ├── AuthService.dart         # Login, token storage, auth state
        │   └── NotificationService.dart # In-app notification fetching
        └── views/
            ├── child/
            │   ├── child_dashboard.dart
            │   ├── child_dashboard_debug.dart
            │   ├── child_analytics.dart
            │   ├── child_list.dart
            │   ├── child_notifications.dart
            │   ├── child_parent_info.dart
            │   ├── child_parent_link.dart
            │   ├── child_spend.dart
            │   ├── child_transactions.dart
            │   ├── child_transactions_for_parent.dart
            │   └── child_transaction_history_dashboard.dart
            ├── parent/
            │   ├── parent_dashboard.dart
            │   ├── analytics_dashboard.dart
            │   ├── approvals.dart
            │   ├── approvals_dashboard.dart
            │   ├── balance_inquiry.dart
            │   ├── LinkChild.dart
            │   ├── parent_notifications.dart
            │   ├── parent_transactions.dart
            │   ├── set_limit.dart
            │   ├── set_limits_page.dart
            │   ├── transfer_money.dart
            │   └── transfer_money_page.dart
            └── shared/
                ├── login_page.dart
                ├── notifications_page.dart
                ├── profile_card.dart
                ├── transaction_history_dashboard.dart
                └── user_transactions_widget.dart
```

> Frontend is view-based rather than modularized per-feature — each screen lives directly under `views/<role>/`, with shared models/services at the top level rather than duplicated per module.

---

## 🔐 Authentication Flow

1. **Register** (`POST /api/auth/register`) — creates a `PARENT` or `CHILD` account.
   - Parents start with an initial balance (configurable, default ₹1000).
   - Children start at ₹0.
   - Public registration only permits `PARENT`/`CHILD` — `ADMIN` accounts are never self-assignable and must be created through a separate, protected path.
2. **Login** (`POST /api/auth/login`) — returns a short-lived access token + a longer-lived refresh token.
   - After 3 failed attempts on one account, that account locks for 15 minutes.
   - After 5 failed attempts from one IP, that IP is blocked for 15 minutes (independent of account lockout — protects against credential-stuffing across many accounts from one source).
3. **Refresh** (`POST /api/auth/refresh`) — exchanges a valid refresh token for a new access token.
4. **Authenticated requests** — send `Authorization: Bearer <accessToken>`. Spring Security enforces role-based access at the framework level (`@PreAuthorize` / `SecurityConfig` route rules), with additional ownership checks in controllers to prevent cross-user data access (e.g. a parent can only view their own analytics/children, never another family's).

The Flutter frontend persists the access/refresh tokens via `SharedPreferences` and attaches the access token to outgoing requests, refreshing automatically when it expires.

---

## 💰 Money Flow Overview

- All balances and limits are stored as `BigDecimal` for precision — no floating-point rounding issues on money.
- **Parent → Child transfer**: parent's balance debited, child's credited, transaction logged.
- **Child spend**: checked against per-transaction, daily, and weekly limits.
  - Within limits → deducted immediately, transaction logged, parent notified (if enabled).
  - Over limit → routed to parent as a pending `SpendApproval` instead of failing outright.
- **Money requests** (child → parent): child requests an amount; parent approves (balance transferred) or rejects (no balance change), either way both parties are notified.

---

## ⚙️ Configuration

### Backend

Configuration is loaded via a `.env` file at `backend/` root (using `spring-dotenv`). Key variables:

```dotenv
# Database
DATABASE_URL=jdbc:postgresql://localhost:5432/gpayminor
DB_USERNAME=your_db_user
DB_PASSWORD=your_db_password

# JWT (required — app fails to start if unset, no hardcoded fallback by design)
JWT_SECRET_KEY=your-secure-32+-character-secret
JWT_ACCESS_EXPIRATION=3600000    # 1 hour (ms)
JWT_REFRESH_EXPIRATION=86400000  # 24 hours (ms)

# Mail (Gmail SMTP)
MAIL_HOST=smtp.gmail.com
MAIL_PORT=587
MAIL_USERNAME=your-email@gmail.com
MAIL_PASSWORD=your-gmail-app-specific-password

# Business rules
MAX_CHILDREN_PER_PARENT=5
DEFAULT_SPENDING_LIMIT=1000.00
DEFAULT_DAILY_LIMIT=2000.00
DEFAULT_WEEKLY_LIMIT=10000.00
```

> ⚠️ Never commit `.env` to version control. A `.env.example` template (without real credentials) should be kept in the repo instead.

### Frontend

The Flutter app's backend base URL is configured in `lib/services/ApiConfig.dart` via a single toggle:

```dart
static const bool USE_PRODUCTION = true; // false → localhost:8081, true → live Render backend
```

When `USE_PRODUCTION = true`, the app points at `https://minorpay.onrender.com`. When `false`, it resolves a platform-appropriate `localhost:8081` for local development (web, Android, iOS, or desktop).

---

## 🚀 Getting Started

**Backend**
```bash
cd backend
./mvnw spring-boot:run
```

**Frontend**
```bash
cd frontend
flutter pub get
flutter run
```

---

## 🚧 Known Limitations (by design, for local/demo use)

These are intentionally left open for a local dev/demo environment and are called out here rather than silently shipped:

- **H2 console** (`/h2-console/**`) is publicly accessible — fine for local development, should be wrapped behind a `dev`-only profile before any public deployment.
- **CORS** allows broad localhost/private-network origin patterns with credentials enabled — convenient for juggling Flutter/web dev ports, should be narrowed to specific frontend domain(s) before production.
- **`DebugController`** is profile-gated (`dev`/`test` only) and ADMIN-only, but shouldn't be enabled in any environment reachable by real users.
- **Outbound SMTP on Render's free tier** is blocked, which affects the mail health indicator and live email delivery in the deployed instance.

---

## 🧭 Roadmap / Suggested Next Steps

- Enable Flutter web builds for Vercel deployment.
- Resolve outbound SMTP limitation on Render free tier (e.g. via a transactional email API instead of raw SMTP).
- Consolidate duplicated notification-fetch logic currently spread across multiple controllers.
- Move remaining analytics/notification endpoints fully out of `AuthController` into their respective `ParentController`/`ChildController` for cleaner separation of concerns.
- Add automated tests around spending-limit edge cases and role-based access boundaries.
