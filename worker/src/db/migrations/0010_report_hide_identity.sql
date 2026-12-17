-- Migration: 0010_report_hide_identity.sql
-- Description: Persist per-report identity hiding flag cleanly on reports table

ALTER TABLE reports ADD COLUMN hide_identity INTEGER DEFAULT 0;
