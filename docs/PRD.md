# NOVA App: Product Requirements Document

> Base specification (v1.0, Phases 1–6) was provided as the NOVA PRD PDF.
> Phases 1–6 are implemented and verified (PostgreSQL 16, FastAPI, React + Vite/nginx, optional Redis 7, Flutter Android app + release APK).

---

## Phase 7 Addendum (Extended Features: 7A – 7E)

### New Permissions (added to `ROLE_PERMISSIONS` in `backend/app/permissions.py`)
- `article:read` → `member`, `sparrow`, `admin`
- `article:write` → `sparrow`, `admin`
- `article:review` → `admin`
- `bookmark:manage` → `member`, `sparrow`, `admin`
- `profile:edit` → `member`, `sparrow`, `admin`
- `event:checkin` → `admin`

### 7A. Articles (Sparrows write, Admins approve)
- **Table `articles`:** `id`, `author_id`, `title`, `body`, `category`, `status` (`draft`, `pending`, `published`, `rejected`), `reject_reason`, `reviewed_by`, `created_at`, `published_at`.
- **Endpoints:**
  - `GET /api/articles` (published only; supports `?q=` and `?category=`; paginated)
  - `GET /api/articles/{id}` (published, or the author's own, or admin)
  - `GET /api/articles/mine` (current user's articles of every status)
  - `POST /api/articles` (`article:write`; creates a `draft`)
  - `PATCH /api/articles/{id}` (author only, only while `draft` or `rejected`)
  - `POST /api/articles/{id}/submit` (author; `draft` or `rejected` → `pending`)
  - `GET /api/articles/pending` (`article:review`)
  - `POST /api/articles/{id}/approve` and `/reject` (`article:review`; `/reject` takes `reason`)
- **Flutter:** Articles tab (list with category chips and search box), article detail, "My articles" screen for sparrows/admins (create, edit, submit, see status & reject reason). Members see Articles read-only with no write buttons.
- **Admin panel:** "Article Review" tab with approve and reject (with reason).

### 7B. Bookmarks
- **Table `bookmarks`:** `id`, `user_id`, `item_type` (`article` | `event`), `item_id`, `created_at`; unique on `(user_id, item_type, item_id)`.
- **Endpoints:** `GET /api/bookmarks`, `POST /api/bookmarks`, `DELETE /api/bookmarks/{id}` (`bookmark:manage`; users only touch their own).
- **Flutter:** Bookmark icon on article detail and event detail; Bookmarks screen reachable from Profile; per-user offline cache (`cache_<userId>_bookmarks`) cleared on logout.

### 7C. Search and Filters
- Add `?q=` (case-insensitive match on title and body/description) to `GET /api/announcements`, `GET /api/events`, and `GET /api/articles` while preserving role filtering.
- Add `?category=` to `GET /api/articles`.
- **Flutter:** Debounced (~400 ms) search box on feeds; search results are not cached offline; show offline banner if request fails.

### 7D. Profile Edit
- Add `city` column to `users` (nullable).
- `PATCH /api/auth/me` (`profile:edit`; `full_name`, `city`) and `POST /api/auth/change-password` (`profile:edit`; current & new password, min 8 chars, bcrypt).
- **Flutter:** Edit Profile screen and Change Password screen; refresh cached profile on success.

### 7E. Event QR Check-In
- Add to `event_registrations`: `ticket_code` (UUID created at registration) and `checked_in_at` (nullable).
- `GET /api/events/{id}/my-ticket` (returns ticket code for current user's registration).
- `POST /api/events/checkin` with `{ticket_code}` (`event:checkin`; returns user's name and event, rejects unknown or already checked-in codes).
- **Flutter:** "My ticket" screen (`qr_flutter`); Admin tab "Scan ticket" screen (`mobile_scanner` + manual code field, camera permission in `AndroidManifest.xml`).
- **Admin panel:** Check-in page with ticket code input, plus checked-in counts on the events list.

---

## Phase 8 Addendum (Admin Portal Upgrade: 8A – 8E)

### New Permissions (admin only, added to `ROLE_PERMISSIONS`)
- `dashboard:read`
- `audit:read`

`user:manage`, `event:manage`, `article:review` and `sparrow:review` already exist. The single `users.role` column stays the only role field, and all access checks continue to use `require_permission(code)`.

### 8A. Backend Additions
- **Table `audit_log`:** `id`, `actor_id` (nullable, `ON DELETE SET NULL`), `action` (e.g. `article.approve`), `target_type`, `target_id`, `details` (short text), `created_at`.
- **Helper `log_action(...)`:** one helper used by every existing admin write endpoint:
  - announcement create / edit / pin / unpin / delete
  - event create / edit / delete / check-in
  - article approve / reject
  - sparrow application approve / reject
  - user role change / deactivate / reactivate
- **`GET /api/admin/stats`** (`dashboard:read`): users per role, total announcements, total events, total registrations, pending articles, pending sparrow applications, top 10 events by registrations, and daily signups for the last 14 days.
- **`GET /api/admin/users`** (`user:manage`): `?q=` (name or email), `?role=`, `?page=`, `?page_size=` (default 20). Returns `{items, total, page, page_size}`.
- **`PATCH /api/admin/users/{id}`** (`user:manage`): update `role` and/or `is_active`. An admin cannot change their own role or deactivate themselves (`400`).
- **`GET /api/admin/events/{id}/registrations`** (`event:manage`): attendee name, email, role, registered_at, checked_in_at.
- **`GET /api/admin/events/{id}/registrations.csv`** (`event:manage`): the same list as a CSV download.
- **`GET /api/admin/audit`** (`audit:read`): `?page=`, `?page_size=`, `?action=`, `?actor=`, newest first.
- **Database:** update `db/init.sql`; add `db/migrate_phase8.sql` for existing databases and seed a few audit rows.

### 8B. Panel Foundation (frontend container)
- Use `react-router-dom` with a sidebar layout: Dashboard, Users, Announcements, Events, Articles, Sparrow applications, Audit log, Settings. The active item is highlighted.
- Keep the token in memory plus `localStorage`. On any `401`, clear the session and return to the login page. Only admins may enter; other roles see a clear message.
- Reusable parts used by every page: `Table` (sorting + pagination), `ConfirmDialog`, `Toast` (success/error), `Spinner`, `EmptyState`.
- Layout works on narrow screens with a collapsible sidebar.
- `nginx.conf` keeps `try_files … /index.html` and proxies `/api` to the backend.

### 8C. Dashboard and Users
- **Dashboard:** stat cards for users, announcements, events, registrations, pending articles and pending applications (the two pending cards link to the review pages), a `recharts` bar chart of registrations per event, and a line chart of daily signups.
- **Users page:** search box, role filter, paginated table, role dropdown with `ConfirmDialog`, deactivate/reactivate button, and disabled controls on the admin's own row.

### 8D. Events and Content Pages
- **Events:** edit event, view attendees with checked-in status, and an Export CSV button that requests the CSV endpoint with the auth header and saves the blob.
- **Announcements:** edit, pin/unpin, change audience, search.
- **Articles:** list every article with a status filter and a preview before approve/reject; reject asks for a reason.
- **Sparrow applications:** full detail view and a reviewer note when approving or rejecting (`reviewer_note` column if missing).

### 8E. Audit Log and Settings
- **Audit log:** paginated table (time, admin, action, target, details) with an action filter.
- **Settings:** show the admin's name and email, change password (reuse `POST /api/auth/change-password`), and logout.

### Docker
- No new containers. `docker compose up --build` still starts `db`, `backend` and `frontend` (plus `redis` when the cache profile is enabled).
- The frontend multi-stage build still works with `react-router-dom` and `recharts`, and the final image stays small.

### Phase 8 Acceptance Checks
1. Member or sparrow calling `/admin/stats`, `/admin/users` or `/admin/audit` gets `403`.
2. Dashboard counts match the database and both charts render.
3. Users can be searched, filtered by role and paged; an admin cannot change or deactivate their own account.
4. A role change takes effect in the Flutter app after the user logs in again.
5. CSV export opens correctly in Excel/Google Sheets and matches the attendee list.
6. Every admin write in 8A creates an `audit_log` row with the correct admin and time.
7. A deleted or expired token returns the panel to login without a blank screen.
8. The panel is usable at phone-sized width.
9. `docker compose up --build` succeeds from a clean state and the Flutter app still passes the Phase 7 checks.
