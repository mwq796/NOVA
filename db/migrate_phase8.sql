-- Phase 8A Migration (safe to run on an existing NOVA database)

CREATE TABLE IF NOT EXISTS audit_log (
    id SERIAL PRIMARY KEY,
    actor_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    action VARCHAR(100) NOT NULL,
    target_type VARCHAR(50) NOT NULL,
    target_id INTEGER,
    details VARCHAR(255) NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO audit_log (actor_id, action, target_type, target_id, details, created_at)
SELECT 3, 'announcement.create', 'announcement', 1, 'Welcome to NOVA Reading Community', NOW() - INTERVAL '3 days'
WHERE NOT EXISTS (SELECT 1 FROM audit_log WHERE action = 'announcement.create' AND target_id = 1);

INSERT INTO audit_log (actor_id, action, target_type, target_id, details, created_at)
SELECT 3, 'event.create', 'event', 1, 'Sunday Silent Reading Hour', NOW() - INTERVAL '2 days'
WHERE NOT EXISTS (SELECT 1 FROM audit_log WHERE action = 'event.create' AND target_id = 1);

INSERT INTO audit_log (actor_id, action, target_type, target_id, details, created_at)
SELECT 3, 'article.approve', 'article', 1, 'How to Start a Weekly Reading Circle in Your City', NOW() - INTERVAL '1 day'
WHERE NOT EXISTS (SELECT 1 FROM audit_log WHERE action = 'article.approve' AND target_id = 1);

INSERT INTO audit_log (actor_id, action, target_type, target_id, details, created_at)
SELECT 3, 'user.role_change', 'user', 2, 'member -> sparrow', NOW() - INTERVAL '12 hours'
WHERE NOT EXISTS (SELECT 1 FROM audit_log WHERE action = 'user.role_change' AND target_id = 2);

-- Phase 8D: reviewer note for sparrow applications
ALTER TABLE sparrow_applications ADD COLUMN IF NOT EXISTS reviewer_note TEXT;
