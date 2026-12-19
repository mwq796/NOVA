-- Migration: Add phone number and profile picture path to users
ALTER TABLE users
    ADD COLUMN IF NOT EXISTS phone VARCHAR(40),
    ADD COLUMN IF NOT EXISTS avatar_path VARCHAR(255);
