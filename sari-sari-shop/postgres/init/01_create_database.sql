-- Create database if not exists (handled by docker-compose)
-- This file ensures proper extension setup

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Enable citext for case-insensitive text
CREATE EXTENSION IF NOT EXISTS "citext";

-- Set timezone
SET TIMEZONE = 'Asia/Manila';