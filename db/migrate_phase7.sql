-- Phase 7A Migration (safe to run on an existing NOVA database)

CREATE TABLE IF NOT EXISTS articles (
    id SERIAL PRIMARY KEY,
    author_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title VARCHAR(200) NOT NULL,
    body TEXT NOT NULL,
    category VARCHAR(80) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'pending', 'published', 'rejected')),
    reject_reason TEXT,
    reviewed_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    published_at TIMESTAMPTZ
);

INSERT INTO articles (author_id, title, body, category, status, reviewed_by, published_at)
SELECT 2, 'How to Start a Weekly Reading Circle in Your City',
       'Starting a reading circle only takes three consistent readers, a quiet library corner or cafe, and a shared 45-minute silent reading block followed by informal discussion.',
       'Community', 'published', 3, NOW() - INTERVAL '3 days'
WHERE NOT EXISTS (SELECT 1 FROM articles WHERE title = 'How to Start a Weekly Reading Circle in Your City');

INSERT INTO articles (author_id, title, body, category, status, reviewed_by, published_at)
SELECT 2, 'Notes on Slow Reading in a Fast Digital Age',
       'Deep reading trains focus and empathy. Try setting aside 20 pages every morning before checking notifications to build a lasting reading habit.',
       'Reading Culture', 'published', 3, NOW() - INTERVAL '2 days'
WHERE NOT EXISTS (SELECT 1 FROM articles WHERE title = 'Notes on Slow Reading in a Fast Digital Age');

INSERT INTO articles (author_id, title, body, category, status, reviewed_by, published_at)
SELECT 2, 'Book Review: The Little Prince',
       'Antoine de Saint-Exupery''s classic remains a gentle reminder to look past appearances and value curiosity, friendship, and responsibility.',
       'Book Reviews', 'published', 3, NOW() - INTERVAL '1 day'
WHERE NOT EXISTS (SELECT 1 FROM articles WHERE title = 'Book Review: The Little Prince');

INSERT INTO articles (author_id, title, body, category, status, reviewed_by, published_at)
SELECT 2, 'Drafting Reading Lists for University Freshmen',
       'A curated list of accessible short novels and essays designed to welcome first-year students into campus reading groups.',
       'Education', 'pending', NULL, NULL
WHERE NOT EXISTS (SELECT 1 FROM articles WHERE title = 'Drafting Reading Lists for University Freshmen');

-- Phase 7B/7D/7E additions (safe to run on an existing NOVA database)

ALTER TABLE users ADD COLUMN IF NOT EXISTS city VARCHAR(120);

ALTER TABLE event_registrations ADD COLUMN IF NOT EXISTS ticket_code VARCHAR(36);
ALTER TABLE event_registrations ADD COLUMN IF NOT EXISTS checked_in_at TIMESTAMPTZ;
UPDATE event_registrations SET ticket_code = gen_random_uuid()::text WHERE ticket_code IS NULL;
ALTER TABLE event_registrations ALTER COLUMN ticket_code SET NOT NULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname IN ('uq_event_registration_ticket', 'event_registrations_ticket_code_key')
    ) THEN
        ALTER TABLE event_registrations
            ADD CONSTRAINT uq_event_registration_ticket UNIQUE (ticket_code);
    END IF;
END $$;

CREATE TABLE IF NOT EXISTS bookmarks (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    item_type VARCHAR(20) NOT NULL CHECK (item_type IN ('article', 'event')),
    item_id INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, item_type, item_id)
);
