-- Drops all BloodLink tables. Only for local development!
-- Child tables first, parent tables last (because of foreign keys).
DROP TABLE IF EXISTS qa_release PURGE;
DROP TABLE IF EXISTS test_result PURGE;
DROP TABLE IF EXISTS blood_bag PURGE;
DROP TABLE IF EXISTS test_type PURGE;
DROP TABLE IF EXISTS donation PURGE;
DROP TABLE IF EXISTS blood_order PURGE;
DROP TABLE IF EXISTS hospital PURGE;
DROP TABLE IF EXISTS eligibility_check PURGE;
DROP TABLE IF EXISTS appointment PURGE;
DROP TABLE IF EXISTS app_user PURGE;
DROP TABLE IF EXISTS donation_site PURGE;
DROP TABLE IF EXISTS donor PURGE;