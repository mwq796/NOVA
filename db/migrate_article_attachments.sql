-- Migration: Add optional doc/docx/pdf attachment columns to articles
ALTER TABLE articles
    ADD COLUMN IF NOT EXISTS attachment_filename VARCHAR(255),
    ADD COLUMN IF NOT EXISTS attachment_path VARCHAR(255);
