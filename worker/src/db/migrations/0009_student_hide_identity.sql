-- Migration: 0009_student_hide_identity.sql
-- Description: Allow students to toggle showing or hiding their name from counselors

ALTER TABLE student_profiles ADD COLUMN hide_identity INTEGER DEFAULT 0;
