-- Drops all BloodLink tables. Only for development!
-- Child tables first, parent tables last (because of foreign keys).
DROP TABLE IF EXISTS eligibility_check PURGE;
DROP TABLE IF EXISTS app_user PURGE;
DROP TABLE IF EXISTS appointment PURGE;
DROP TABLE IF EXISTS donor PURGE;
DROP TABLE IF EXISTS donation_site PURGE;