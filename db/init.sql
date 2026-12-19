-- NOVA App Database Schema & Seed Data (PostgreSQL 16)

CREATE TABLE IF NOT EXISTS users (
    id SERIAL PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    role VARCHAR(20) NOT NULL DEFAULT 'member' CHECK (role IN ('member', 'sparrow', 'admin')),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    city VARCHAR(120),
    phone VARCHAR(40),
    avatar_path VARCHAR(255),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS announcements (
    id SERIAL PRIMARY KEY,
    title VARCHAR(200) NOT NULL,
    body TEXT NOT NULL,
    audience VARCHAR(20) NOT NULL DEFAULT 'everyone' CHECK (audience IN ('everyone', 'sparrow')),
    is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
    created_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS events (
    id SERIAL PRIMARY KEY,
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    location VARCHAR(255) NOT NULL,
    starts_at TIMESTAMPTZ NOT NULL,
    created_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS event_registrations (
    id SERIAL PRIMARY KEY,
    event_id INTEGER NOT NULL REFERENCES events(id) ON DELETE CASCADE,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    ticket_code VARCHAR(36) NOT NULL UNIQUE,
    checked_in_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (event_id, user_id)
);

CREATE TABLE IF NOT EXISTS sparrow_applications (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    city VARCHAR(120) NOT NULL,
    motivation TEXT NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
    reviewed_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
    reviewer_note TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Phase 7A: Articles table
CREATE TABLE IF NOT EXISTS articles (
    id SERIAL PRIMARY KEY,
    author_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title VARCHAR(200) NOT NULL,
    body TEXT NOT NULL,
    category VARCHAR(80) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'pending', 'published', 'rejected')),
    reject_reason TEXT,
    attachment_filename VARCHAR(255),
    attachment_path VARCHAR(255),
    reviewed_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    published_at TIMESTAMPTZ
);

-- Phase 7B: Bookmarks table
CREATE TABLE IF NOT EXISTS bookmarks (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    item_type VARCHAR(20) NOT NULL CHECK (item_type IN ('article', 'event')),
    item_id INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, item_type, item_id)
);

-- Phase 8A: Admin audit log
CREATE TABLE IF NOT EXISTS audit_log (
    id SERIAL PRIMARY KEY,
    actor_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    action VARCHAR(100) NOT NULL,
    target_type VARCHAR(50) NOT NULL,
    target_id INTEGER,
    details VARCHAR(255) NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed demo users (all use password: "nova1234", hashed with bcrypt)
INSERT INTO users (full_name, email, password_hash, role, is_active) VALUES
    ('Demo Member', 'member@nova.test', '$2b$12$hBpSNVYW3ntHVVSds18nke0lNGkAj26Wkd006Sg4V30Xq6yTxnwim', 'member', TRUE),
    ('Demo Sparrow', 'sparrow@nova.test', '$2b$12$hBpSNVYW3ntHVVSds18nke0lNGkAj26Wkd006Sg4V30Xq6yTxnwim', 'sparrow', TRUE),
    ('Demo Admin', 'admin@nova.test', '$2b$12$hBpSNVYW3ntHVVSds18nke0lNGkAj26Wkd006Sg4V30Xq6yTxnwim', 'admin', TRUE)
ON CONFLICT (email) DO NOTHING;

-- Seed sample announcements (including pinned and sparrow-only items)
INSERT INTO announcements (title, body, audience, is_pinned, created_by, created_at) VALUES
    (
        'Welcome to NOVA Reading Community',
        'NOVA brings readers together across cities for weekly book discussions, silent reading hours, and local meetups. Check the Events tab to RSVP!',
        'everyone',
        TRUE,
        3,
        NOW() - INTERVAL '3 days'
    ),
    (
        'Monthly Reading Challenge: December',
        'Pick any non-fiction or classic novel this month and share your favorite quote at our upcoming meetup.',
        'everyone',
        FALSE,
        3,
        NOW() - INTERVAL '2 days'
    ),
    (
        'Sparrow Volunteers: Chapter Host Guide',
        'Thank you for leading local reading circles! Please review the host checklist before opening a new city meetup this weekend.',
        'sparrow',
        TRUE,
        3,
        NOW() - INTERVAL '1 day'
    ),
    (
        'Sparrow Sync Call This Friday',
        'All approved sparrows are invited to our monthly coordination call to plan next month''s reading circles.',
        'sparrow',
        FALSE,
        3,
        NOW() - INTERVAL '12 hours'
    );

-- Seed sample upcoming events
INSERT INTO events (title, description, location, starts_at, created_by) VALUES
    (
        'Sunday Silent Reading Hour',
        'Bring whatever book you are currently reading. We read silently for 45 minutes, followed by casual tea and book chat.',
        'Central City Library, Room 2B',
        NOW() + INTERVAL '5 days',
        3
    ),
    (
        'Book Swap & Coffee Meetup',
        'Bring one or two books you have already finished and swap them with fellow NOVA members.',
        'The Corner Roastery, Main Street',
        NOW() + INTERVAL '12 days',
        3
    ),
    (
        'Classic Literature Discussion: The Little Prince',
        'An open discussion on themes of curiosity, friendship, and perspective. Newcomers are always welcome.',
        'University Student Center, Hall A',
        NOW() + INTERVAL '20 days',
        3
    );

-- Seed sample articles (published in different categories + one pending)
INSERT INTO articles (author_id, title, body, category, status, reviewed_by, published_at) VALUES
    (
        2,
        'How to Start a Weekly Reading Circle in Your City',
        'Starting a reading circle only takes three consistent readers, a quiet library corner or cafe, and a shared 45-minute silent reading block followed by informal discussion.',
        'Community',
        'published',
        3,
        NOW() - INTERVAL '3 days'
    ),
    (
        2,
        'Notes on Slow Reading in a Fast Digital Age',
        'Deep reading trains focus and empathy. Try setting aside 20 pages every morning before checking notifications to build a lasting reading habit.',
        'Reading Culture',
        'published',
        3,
        NOW() - INTERVAL '2 days'
    ),
    (
        2,
        'Book Review: The Little Prince',
        'Antoine de Saint-Exupery''s classic remains a gentle reminder to look past appearances and value curiosity, friendship, and responsibility.',
        'Book Reviews',
        'published',
        3,
        NOW() - INTERVAL '1 day'
    ),
    (
        2,
        'Drafting Reading Lists for University Freshmen',
        'A curated list of accessible short novels and essays designed to welcome first-year students into campus reading groups.',
        'Education',
        'pending',
        NULL,
        NULL
    );

-- Seed a few audit rows so the Phase 8 audit page is not empty on first run
INSERT INTO audit_log (actor_id, action, target_type, target_id, details, created_at) VALUES
    (3, 'announcement.create', 'announcement', 1, 'Welcome to NOVA Reading Community', NOW() - INTERVAL '3 days'),
    (3, 'event.create', 'event', 1, 'Sunday Silent Reading Hour', NOW() - INTERVAL '2 days'),
    (3, 'article.approve', 'article', 1, 'How to Start a Weekly Reading Circle in Your City', NOW() - INTERVAL '1 day'),
    (3, 'user.role_change', 'user', 2, 'member -> sparrow', NOW() - INTERVAL '12 hours');
