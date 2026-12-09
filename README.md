# NOVA Community Platform

Semester project: a reading-culture community platform with a Dockerized web stack (PostgreSQL 16, FastAPI, React + Vite served by nginx, optional Redis 7) and a Flutter Android app.

## 1. Run the Backend & Admin Panel (Docker)

### Prerequisites
- Docker Desktop / Docker Compose

### Start Everything
```bash
docker compose up --build
```

Services:
- **Admin Panel (React + nginx):** `http://localhost:3000`
- **API Base URL:** `http://localhost:8000/api`
- **Swagger Docs:** `http://localhost:8000/docs`
- **Health Check:** `GET http://localhost:8000/api/health`
- **Database:** `postgres:16-alpine` (internal, persisted in `nova_pgdata` volume)
- **Redis (optional cache):** `redis:7-alpine` (internal, caches `GET /api/announcements` and `GET /api/events` for 60s with `X-Cache: HIT/MISS` and automatic PostgreSQL fallback if Redis is down)

### Backend Logs
```bash
docker compose logs -f backend
```
Set `LOG_LEVEL=DEBUG` in `.env` for more detail. Login attempts, permission failures, profile changes, and every admin audit action are logged without passwords or tokens.

### Database Persistence
PostgreSQL stores its data files in the Docker named volume `nova_pgdata`. The first time the database starts with an empty volume, `db/init.sql` creates the tables and inserts demo data. Later starts use the existing database in the volume; the init script does not overwrite or re-import data.

To stop and start the stack without losing database data:
```bash
docker compose down
docker compose up --build
```

Do not use `docker compose down -v` unless you intend to delete the database volume and all data stored in it.

### Seeded Demo Accounts
All seeded accounts use password **`nova1234`**:
- **Member:** `member@nova.test`
- **Sparrow:** `sparrow@nova.test`
- **Admin:** `admin@nova.test`

## 2. Run & Build the Flutter Android App

### Prerequisites
- Flutter SDK (`3.x`) + Android SDK

### Run on Emulator or Physical Device
```bash
cd mobile
flutter pub get
flutter run
```

- By default, `mobile/lib/core/config.dart` uses `http://10.0.2.2:8000/api` (Android emulator).
- For a physical phone on the same Wi-Fi, pass your laptop's LAN IP:
```bash
flutter run --dart-define=API_BASE_URL=http://<YOUR_LAN_IP>:8000/api
```

### Build Release APK
```bash
cd mobile
flutter analyze
flutter test
flutter build apk --release
```
The release APK is generated at `mobile/build/app/outputs/flutter-apk/app-release.apk`.
