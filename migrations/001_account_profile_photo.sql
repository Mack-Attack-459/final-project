-- Add profile pictures without rebuilding any existing tables or data.
-- Select the campus_artwork_exhibit database before running this script.
SET @photo_column_exists = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'Account'
      AND COLUMN_NAME = 'profile_photo_url'
);
SET @photo_migration = IF(@photo_column_exists = 0,
    'ALTER TABLE Account ADD COLUMN profile_photo_url VARCHAR(2048) NULL',
    'SELECT 1');
PREPARE photo_statement FROM @photo_migration;
EXECUTE photo_statement;
DEALLOCATE PREPARE photo_statement;
UPDATE Account a JOIN Artist ar ON ar.account_id = a.account_id
SET a.profile_photo_url = ar.profile_photo_url
WHERE a.profile_photo_url IS NULL;
