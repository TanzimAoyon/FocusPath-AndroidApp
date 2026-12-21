# FocusPath — Flutter (Android) Migration Specification

**Target Platform:** Native Android (Flutter / Dart in Android Studio)

**Existing Production Backend:** `https://focuspath-black.vercel.app` (Node.js / Express on Vercel Serverless)

**Existing Database & Auth:** Supabase (PostgreSQL + Supabase Auth + RLS)

**Web Reference Repo:** `https://github.com/TanzimAoyon/FocusPath`

**Scope Note:** **KEEP** Co-Op Accountability (Friend / Study Partner invites, Shared Goals, Shared Weekly XP, Nudges/+25 XP Boosts). **EXCLUDE** Mentor Mode, skill pickers, and all mentorship endpoints/UI.

## 0.1. Connecting Antigravity (Android Studio) to Your Existing Project

1. **Create the Flutter Project:** Create a new Flutter project in Android Studio (e.g., `focuspath_mobile`).

2. **Add This Spec:** Save this file as `MIGRATION_SPEC.md` in the root of your Flutter project (`focuspath_mobile/MIGRATION_SPEC.md`).

3. **Give Antigravity Reference Access to Your GitHub Repo:**

   * **Recommended (Local Reference Folder):** Clone your existing web repo into a sibling folder or a temporary `_web_reference/` folder (and add `_web_reference/` to `.gitignore`):

     ```
     git clone https://github.com/TanzimAoyon/FocusPath.git _web_reference
     
     ```

     This lets Antigravity directly read `Backend/server.js`, `Database/project.sql`, `Database/multiuser_migration.sql`, and `Frontend/app.js` for exact JSON payloads and logic.

   * **Alternative:** Paste the GitHub URL (`https://github.com/TanzimAoyon/FocusPath`) into Antigravity along with `@MIGRATION_SPEC.md`.

4. **Architecture Clarification (DOM & Vercel):**

   * **No DOM Needed:** Flutter does **not** use HTML/CSS/DOM. Antigravity will translate the Vanilla JS DOM state (`data`) and views into Flutter Widgets and state management (e.g., `Provider` or `Riverpod`).

   * **Keep Vercel Backend:** **Yes, keep Vercel running.** Your Flutter app will call `https://focuspath-black.vercel.app/api/...` using `http` or `dio`. This keeps `GEMINI_API_KEY` hidden server-side and reuses your tested `save_app_state()` and partner logic without rewriting backend code.

5. **First Prompt to Give Antigravity:**

   > "Read `MIGRATION_SPEC.md` (and `_web_reference/Backend/server.js` if needed). Do not implement Mentor Mode. Scaffold the Flutter project structure, theme, API service, and authentication flow first."

## 1. App Overview & Core User Flows

FocusPath converts broad user goals into sequential, stage-gated roadmaps with AI-generated tasks, timed distraction-free focus sessions, gamified XP/streaks, and friend-based Co-Op Accountability.

### Navigation Structure (Web Sidebar → Mobile Bottom Nav + Drawer)

* **Bottom Navigation Bar (5 primary tabs):**

  1. **Home:** Welcome banner, active goal summary, live Streak & XP badges, Roadmap stage counter, weekly active-day strip, and pending Partner Invite alert banner.

  2. **Goals:** Goal creation form, Goal Tracker list (personal + `"Shared Goal"` category), 3-stage sequential milestone cards (`Short-term`, `Mid-term`, `Long-term`), and **"Invite Study Partner"** modal.

  3. **To-Do:** Task creation form, AI milestone task suggestions (one-click **Add task**), time-window filter chips (`Today`, `Tomorrow`, `This week`, `Next week`, `All tasks`, `Completed`), task CRUD, and **"Start time block"** trigger.

  4. **Practice:** Repeatable skill-building sessions (`daily`, `weekdays`, `3x_week`, `weekly`), AI milestone practice suggestions, and session completion logging.

  5. **Profile:** User avatar/display name/username, XP & Streak stats, weekly activity summary, **Partners / Co-Op Hub** (or accessible via a top-bar icon/Goals tab), and Sign Out.

* **Secondary Screens (Push Routes / Drawer):**

  * **Auth Screen:** Sign In, Create Account, and **Continue as Guest**.

  * **Roadmap Screen:** 7-stage learning path overview and progress tracker.

  * **Daily Plan Screen:** Daily time-blocking and energy/focus target settings.

  * **Focus Shield Screen (Full-Screen Route):** Dedicated countdown timer (`MM:SS`) with native Android lock/pinning integration.

  * **Milestone Action Modal (Bottom Sheet):** Opens when tapping an unlocked milestone; triggers AI task or practice generation.

### Core Business Rules

* **Sequential Milestone Unlocking:**

  * `Short-term` milestone starts **Unlocked** (`0%` threshold).

  * `Mid-term` milestone remains **Locked** until `Short-term` reaches **100%**.

  * `Long-term` milestone remains **Locked** until `Mid-term` reaches **40%**.

* **Co-Op Accountability Flow (Retained):**

  1. User A creates a goal → taps **Invite Study Partner** → searches User B by `username` → sends invite.

  2. User B receives an in-app notification pop-up (and/or Android local notification) with **Accept / Decline**.

  3. On **Accept**, the goal is automatically added to User B's Goals list under `category: "Shared Goal"` with its own 3-tier milestone structure and synced via `PUT /api/state`.

  4. Both users view **Shared Weekly XP** vs. individual XP, partner's daily streak/activity, and can send **Nudge** or **+25 XP Boost**.

## 2. Authentication & Session Flow

* **Auth Provider:** Supabase Auth (Email + Password) proxied through Vercel (`/api/auth/signup`, `/api/auth/login`) or directly via `supabase_flutter`.

* **Required User Fields:**

  * `email` (String, required)

  * `password` (String, required)

  * `display_name` / `name` (String, required on signup)

  * `username` / `handle` (String, unique, searchable for friend invites)

* **Token Storage:** Store the Supabase JWT `access_token` securely using `flutter_secure_storage`. Attach `Authorization: Bearer <access_token>` to every Vercel API call.

* **First Login / Empty Account State:**

  * After login, call `GET /api/state`.

  * If `data` is `null` or empty (brand-new account), initialize a **clean empty state**: `0` goals, `0` XP, `0` streak, empty `todos`, empty `practice_sessions`. **Never** seed dummy goals into an authenticated account.

* **Guest Mode:**

  * Tapping **Continue as guest** bypasses Supabase Auth and loads sample demo data strictly into local device storage (`shared_preferences` or `hive`).

  * Guest Mode **never** calls `/api/state` or `/api/partners/*`.

## 3. Supabase Schema & Queries

All tables live in the `public` schema with **Row Level Security (RLS) enabled**.

| Table | Key Columns & Types | Relationships | RLS Policy | 
| ----- | ----- | ----- | ----- | 
| `app_state` | `user_id` (UUID, PK), `data` (JSONB), `schema_version` (int2), `updated_at` (timestamptz) | `user_id` → `auth.users(id)` (1:1) | `auth.uid() = user_id` | 
| `profiles` | `user_id` (UUID, PK), `display_name` (text), `username`/`handle` (text, unique), `email` (text), `bio` (text) | `user_id` → `auth.users(id)` (1:1) | Authenticated users can `SELECT` for username search; `UPDATE` restricted to `auth.uid() = user_id` | 
| `goals` | `id` (text/UUID, PK), `user_id` (UUID), `title`, `motivation`, `category` (incl. `'Shared Goal'`), `status`, `target_date` | `user_id` → `auth.users(id)` (1:N) | `auth.uid() = user_id` | 
| `goal_milestones` | `id` (PK), `goal_id` (FK), `user_id` (UUID), `tier` (`short`|`mid`|`long`), `title`, `progress` (int), `unlocked` (bool) | `goal_id` → `goals(id)` (N:1) | `auth.uid() = user_id` | 
| `todos` | `id` (PK), `user_id` (UUID), `goal_id` (FK), `milestone_tier`, `title`, `priority` (`high`|`medium`|`low`), `minutes` (int), `due_date`, `done` (bool) | `user_id` → `auth.users(id)` (1:N) | `auth.uid() = user_id` | 
| `practice_sessions` | `id` (PK), `user_id` (UUID), `goal_id` (FK), `title`, `cadence`, `minutes` (int), `completed` (bool) | `user_id` → `auth.users(id)` (1:N) | `auth.uid() = user_id` | 
| `user_progress` | `user_id` (UUID, PK), `xp` (int), `partner_xp_bonus` (int), `streak_days` (int), `active_dates` (jsonb/text\[\]) | `user_id` → `auth.users(id)` (1:1) | `auth.uid() = user_id` | 
| `focus_tracking` | `id` (PK), `user_id` (UUID), `task_id`, `duration_minutes` (int), `pauses` (int), `completed_at` (timestamptz) | `user_id` → `auth.users(id)` (1:N) | `auth.uid() = user_id` | 
| `goal_partners` | `id` (UUID, PK), `goal_id` (text), `goal_title` (text), `sender_id` (UUID), `receiver_id` (UUID), `status` (`pending`|`accepted`|`declined`), `shared_weekly_xp` (int), `created_at`, `updated_at` | `sender_id`, `receiver_id` → `auth.users(id)` | `auth.uid() = sender_id OR auth.uid() = receiver_id` | 
| `partner_interactions` | `id` (UUID, PK), `partnership_id` (FK), `sender_id` (UUID), `receiver_id` (UUID), `type` (`nudge`|`xp_boost`), `message` (text), `xp_amount` (int), `is_read` (bool), `created_at` | `partnership_id` → `goal_partners(id)` | `auth.uid() = sender_id OR auth.uid() = receiver_id` | 

> **Atomic Sync RPC:** State writes use PostgreSQL RPC `save_app_state(p_user_id, p_data)` invoked via `PUT /api/state`, which upserts `app_state` and syncs normalized child tables in one transaction.
>
> **Excluded Tables:** Ignore `mentorship_requests`, `mentor_suggestions`, `profiles.is_mentor`, and `profiles.skills` in the Flutter app.

## 4. Vercel Backend API Reference

**Base URL:** `https://focuspath-black.vercel.app`

**Auth Header (for all protected routes):** `Authorization: Bearer <jwt_access_token>`

**Content-Type:** `application/json`

| Endpoint | Method | Auth | Request Body / Query | Response JSON Shape | Keep on Vercel? | 
| ----- | ----- | ----- | ----- | ----- | ----- | 
| `/api/auth/signup` | `POST` | Public | `{ "email", "password", "name", "username" }` | `{ "user": { "id", "email", ... }, "session": { "access_token", ... } }` | Optional (or use `supabase_flutter`) | 
| `/api/auth/login` | `POST` | Public | `{ "email", "password" }` | `{ "user": { "id", "email", ... }, "session": { "access_token", ... } }` | Optional (or use `supabase_flutter`) | 
| `/api/state` | `GET` | Bearer | None | `{ "data": { "xp", "streak", "goals": [...], "todos": [...], "practices": [...], "daily": {...} } | null }` | **Yes** (hydrates unified state) | 
| `/api/state` | `PUT` | Bearer | `{ "data": { ...fullAppState } }` | `{ "ok": true, "updated_at": "ISO8601" }` | **Yes** (calls `save_app_state` RPC) | 
| `/api/ai/roadmap` | `POST` | Bearer | `{ "title", "motivation", "category" }` | `{ "milestones": { "short": "...", "mid": "...", "long": "..." } }` | **CRITICAL — YES** (Hides `GEMINI_API_KEY`) | 
| `/api/ai/milestone-actions` | `POST` | Bearer | `{ "goalTitle", "goalDescription", "milestoneTier", "milestoneText" }` | `{ "tasks": [{ "title", "description", "priority", "minutes" }], "practices": [{ "title", "description", "cadence", "minutes" }] }` | **CRITICAL — YES** (Hides `GEMINI_API_KEY`) | 
| `/api/users/search` | `GET` | Bearer | Query: `?q=<username>` | `{ "users": [{ "user_id", "display_name", "username" }] }` | **Yes** | 
| `/api/partners/invite` | `POST` | Bearer | `{ "receiver_id", "goal_id", "goal_title" }` | `{ "ok": true, "partnership": { "id", "status": "pending", ... } }` | **Yes** | 
| `/api/partners/overview` | `GET` | Bearer | None | `{ "incomingInvites": [...], "activePartnerships": [{ "partnership_id", "goal_id", "goal_title", "shared_weekly_xp", "partner_xp", "partner_streak", "partner_name", "partner_username", ... }], "interactions": [...] }` | **Yes** | 
| `/api/partners/respond` | `POST` | Bearer | `{ "partnership_id", "status": "accepted" | "declined" }` | `{ "ok": true, "partnership": { ... } }` | **Yes** | 
| `/api/partners/interact` | `POST` | Bearer | `{ "partnership_id", "receiver_id", "type": "nudge" | "xp_boost", "message" }` | `{ "ok": true, "interaction": { ... }, "xp_amount": 25 }` | **Yes** | 

*(Note: Verify exact field names in `_web_reference/Backend/server.js` before generating Dart `fromJson`/`toJson` models.)*

## 5. UI Components & Design System

### Color Palette (Light Productivity Theme + Dark Focus Shield)

* **Primary Action Green:** `#2E7D32` (Buttons, active indicators, progress fills)

* **Deep Forest Green:** `#1B5E20` (Pressed states, dark accents)

* **Focus Shield Canvas (Dark Mode Only):** `#1E3524` (Full-screen distraction-free timer background with crisp `#FFFFFF` text)

* **App Background (Soft Sage / Cream):** `#F6F9F4`

* **Card Surface:** `#FFFFFF` with subtle border (`#E2EAE0`) and soft elevation

* **Accent Badges:**

  * Streak Pill: Soft Warm Amber (`#FFF8E1` background, `#F57F17` text/icon)

  * XP Pill: Soft Mint (`#E8F5E9` background, `#2E7D32` text/icon)

  * Priority Tags: High (`#FFEBEE` / `#C62828`), Medium (`#FFF3E0` / `#EF6C00`), Low (`#E8F5E9` / `#2E7D32`)

  * Shared Goal Pill: Soft Mint/Teal badge (`"Shared Goal"`)

### Typography & Vibe

* **Vibe:** Calm, airy, Duolingo-meets-Notion minimal productivity. Generous padding (`16px`–`20px`), rounded cards (`BorderRadius.circular(16)`), pill buttons (`BorderRadius.circular(24)`).

* **Font Family:** Clean geometric sans-serif (`Inter` or `Plus Jakarta Sans` via `google_fonts`).

### Key Reusable Flutter Widgets to Build

1. `TopStatusPills`: Compact Streak (`🔥 X day streak`) and XP (`⭐ X XP`) pills in the `AppBar`.

2. `GoalCard`: Displays goal title, status pill, `"Shared Goal"` badge (if shared), 3 horizontal/stacked `MilestoneTile` widgets (showing progress bar + Lock icon if locked), and **Invite Partner** button.

3. `TaskTile`: Checkbox, title, priority badge, duration (`25 min`), **Start Focus** button, and swipe-to-delete.

4. `PartnerInviteDialog` & `PartnerAlertBanner`: Floating/banner alert for pending friend invites with inline **Accept / Decline**.

5. `SharedProgressCard`: Displays `Shared Weekly XP`, `Your XP vs. Partner XP`, partner's streak, and **Send Nudge** / **+25 XP Boost** buttons.

## 6. Integration Points for New Mobile-Only Features

### A. Android Local Notifications (`flutter_local_notifications` + `timezone`)

* **Hook Point 1 — Focus Shield Timer Completion:** When the user taps **Start Focus**, schedule a local notification for `now + remainingDuration` (and cancel/reschedule if paused or ended early) so the alarm fires even if the screen turns off.

* **Hook Point 2 — Scheduled Task & Practice Reminders:** On any `TaskTile` or `Practice` card, hook the **"Set reminder"** button to schedule an exact Android alarm (`zonedSchedule`) at the task's `due_date` + `time`.

* **Hook Point 3 — Partner Invite / Nudge Alerts:** When `GET /api/partners/overview` detects a new unread `incomingInvite` or `partner_interaction` (`nudge` / `xp_boost`), trigger an immediate local notification.

* **Android Manifest Permissions:** `POST_NOTIFICATIONS` (Android 13+), `SCHEDULE_EXACT_ALARM` / `USE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`.

### B. Android Focus-Timer Screen Lock ("Phone Brick Lock")

* **Hook Point:** Inside the **Focus Shield** screen (`Start time block` → user optionally toggles **"Strict Lock Mode"** before starting).

* **Recommended Implementation (Two-Tier Android Native Bridge via `MethodChannel`):**

  1. **App Pinning (Screen Pinning / Lock Task Mode):** Call Android's `Activity.startLockTask()` when the timer starts, and `Activity.stopLockTask()` when the timer hits `00:00` or the user completes an emergency unlock hold (e.g., long-press 5 seconds). Prevents switching apps or pressing Home/Recents without requiring invasive Device Admin privileges.

  2. **Foreground Service + WakeLock:** Run an Android `ForegroundService` (`foregroundServiceType="specialUse"` or timer notification) with `wakelock_plus` so Android OS never kills the countdown timer in the background.

* **Optional Supabase Schema Addition (for Logging Strict Lock Sessions):**
  Run this optional `ALTER TABLE` in Supabase SQL Editor if you want to track verified strict-lock sessions:

  ```
  ALTER TABLE public.focus_tracking
  ADD COLUMN IF NOT EXISTS strict_lock_enabled boolean DEFAULT false,
  ADD COLUMN IF NOT EXISTS lock_broken_early boolean DEFAULT false;
  
  ```