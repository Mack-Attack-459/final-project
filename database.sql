-- COSC 459 Final Project — Milestone 2, Part 2
-- Campus Artwork Exhibit
-- Students: Okikioluwa Popoola and Jesse Obasi

-- MySQL script. Re-running this file rebuilds the database from the beginning.

DROP DATABASE IF EXISTS `campus_artwork_exhibit`;
CREATE DATABASE `campus_artwork_exhibit`;
USE `campus_artwork_exhibit`;

-- Parent table: one account stores authentication and role information.
CREATE TABLE `Account` (
    `account_id` INT AUTO_INCREMENT PRIMARY KEY,
    `first_name` VARCHAR(60) NOT NULL,
    `last_name` VARCHAR(60) NOT NULL,
    `email` VARCHAR(254) NOT NULL UNIQUE,
    `password_hash` VARCHAR(255) NOT NULL,
    `profile_photo_url` VARCHAR(2048) NULL,
    `role` VARCHAR(20) NOT NULL,
    `account_status` VARCHAR(10) NOT NULL DEFAULT 'Active',
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT `chk_account_role`
        CHECK (`role` IN ('Artist', 'Customer', 'Administrator')),
    CONSTRAINT `chk_account_status`
        CHECK (`account_status` IN ('Active', 'Inactive'))
);

-- Artist profile; account_id is unique so one account has at most one profile.
CREATE TABLE `Artist` (
    `artist_id` INT AUTO_INCREMENT PRIMARY KEY,
    `account_id` INT NOT NULL UNIQUE,
    `display_name` VARCHAR(120) NOT NULL,
    `biography` TEXT NOT NULL,
    `art_medium` VARCHAR(100) NOT NULL,
    `profile_photo_url` VARCHAR(2048) NULL,
    CONSTRAINT `fk_artist_account`
        FOREIGN KEY (`account_id`) REFERENCES `Account` (`account_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- Customer profile; phone_number is optional in the approved design.
CREATE TABLE `Customer` (
    `customer_id` INT AUTO_INCREMENT PRIMARY KEY,
    `account_id` INT NOT NULL UNIQUE,
    `phone_number` VARCHAR(25) NULL,
    CONSTRAINT `fk_customer_account`
        FOREIGN KEY (`account_id`) REFERENCES `Account` (`account_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- Keep role-specific profile rows attached to accounts with the matching role.
DELIMITER //
CREATE TRIGGER `trg_artist_before_insert`
BEFORE INSERT ON `Artist`
FOR EACH ROW
BEGIN
    DECLARE v_role VARCHAR(20);
    SELECT `role` INTO v_role FROM `Account` WHERE `account_id` = NEW.`account_id`;
    IF v_role IS NULL OR v_role <> 'Artist' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Artist profile must reference an Artist account';
    END IF;
END//

CREATE TRIGGER `trg_artist_before_update`
BEFORE UPDATE ON `Artist`
FOR EACH ROW
BEGIN
    DECLARE v_role VARCHAR(20);
    SELECT `role` INTO v_role FROM `Account` WHERE `account_id` = NEW.`account_id`;
    IF v_role IS NULL OR v_role <> 'Artist' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Artist profile must reference an Artist account';
    END IF;
END//

CREATE TRIGGER `trg_customer_before_insert`
BEFORE INSERT ON `Customer`
FOR EACH ROW
BEGIN
    DECLARE v_role VARCHAR(20);
    SELECT `role` INTO v_role FROM `Account` WHERE `account_id` = NEW.`account_id`;
    IF v_role IS NULL OR v_role <> 'Customer' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Customer profile must reference a Customer account';
    END IF;
END//

CREATE TRIGGER `trg_customer_before_update`
BEFORE UPDATE ON `Customer`
FOR EACH ROW
BEGIN
    DECLARE v_role VARCHAR(20);
    SELECT `role` INTO v_role FROM `Account` WHERE `account_id` = NEW.`account_id`;
    IF v_role IS NULL OR v_role <> 'Customer' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Customer profile must reference a Customer account';
    END IF;
END//
DELIMITER ;

-- Artwork belongs to one artist. A non-sale item may have no asking price.
CREATE TABLE `Artwork` (
    `artwork_id` INT AUTO_INCREMENT PRIMARY KEY,
    `artist_id` INT NOT NULL,
    `title` VARCHAR(160) NOT NULL,
    `description` TEXT NOT NULL,
    `medium` VARCHAR(100) NOT NULL,
    `creation_year` VARCHAR(80) NOT NULL,
    `source_creator` VARCHAR(200) NULL,
    `source_url` VARCHAR(2048) NULL,
    `source_credit` VARCHAR(255) NULL,
    `source_license` VARCHAR(80) NULL,
    `image_url` VARCHAR(2048) NOT NULL,
    `asking_price` DECIMAL(10,2) NULL,
    `availability_status` VARCHAR(20) NOT NULL DEFAULT 'Available',
    CONSTRAINT `fk_artwork_artist`
        FOREIGN KEY (`artist_id`) REFERENCES `Artist` (`artist_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_artwork_price`
        CHECK (`asking_price` IS NULL OR `asking_price` >= 0),
    CONSTRAINT `chk_artwork_availability`
        CHECK (`availability_status` IN ('Available', 'Not for Sale', 'Sold'))
);

-- Parent table for exhibitions.
CREATE TABLE `Location` (
    `location_id` INT AUTO_INCREMENT PRIMARY KEY,
    `location_name` VARCHAR(120) NOT NULL,
    `building_name` VARCHAR(120) NOT NULL,
    `room_number` VARCHAR(30) NOT NULL,
    `street_address` VARCHAR(255) NOT NULL
);

CREATE TABLE `Exhibition` (
    `exhibition_id` INT AUTO_INCREMENT PRIMARY KEY,
    `location_id` INT NOT NULL,
    `exhibition_title` VARCHAR(160) NOT NULL,
    `description` TEXT NOT NULL,
    `start_date` DATE NOT NULL,
    `end_date` DATE NOT NULL,
    `exhibition_status` VARCHAR(10) NOT NULL DEFAULT 'Planned',
    CONSTRAINT `fk_exhibition_location`
        FOREIGN KEY (`location_id`) REFERENCES `Location` (`location_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_exhibition_dates` CHECK (`end_date` >= `start_date`),
    CONSTRAINT `chk_exhibition_status`
        CHECK (`exhibition_status` IN ('Planned', 'Open', 'Closed'))
);

-- Bridge table records which artworks are displayed at each exhibition.
CREATE TABLE `ExhibitionArtwork` (
    `exhibition_artwork_id` INT AUTO_INCREMENT PRIMARY KEY,
    `exhibition_id` INT NOT NULL,
    `artwork_id` INT NOT NULL,
    `display_label` VARCHAR(255) NOT NULL,
    `display_position` INT NOT NULL,
    CONSTRAINT `fk_ea_exhibition`
        FOREIGN KEY (`exhibition_id`) REFERENCES `Exhibition` (`exhibition_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `fk_ea_artwork`
        FOREIGN KEY (`artwork_id`) REFERENCES `Artwork` (`artwork_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `uq_ea_exhibition_artwork` UNIQUE (`exhibition_id`, `artwork_id`),
    CONSTRAINT `uq_ea_exhibition_position` UNIQUE (`exhibition_id`, `display_position`),
    CONSTRAINT `chk_ea_display_position` CHECK (`display_position` > 0)
);

CREATE TABLE `Sale` (
    `sale_id` INT AUTO_INCREMENT PRIMARY KEY,
    `artwork_id` INT NOT NULL,
    `customer_id` INT NOT NULL,
    `recorded_by_account_id` INT NOT NULL,
    `sale_date` DATETIME NOT NULL,
    `sale_amount` DECIMAL(10,2) NOT NULL,
    `sale_status` VARCHAR(10) NOT NULL DEFAULT 'Pending',
    CONSTRAINT `fk_sale_artwork`
        FOREIGN KEY (`artwork_id`) REFERENCES `Artwork` (`artwork_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `fk_sale_customer`
        FOREIGN KEY (`customer_id`) REFERENCES `Customer` (`customer_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `fk_sale_recorded_by`
        FOREIGN KEY (`recorded_by_account_id`) REFERENCES `Account` (`account_id`)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT `chk_sale_amount` CHECK (`sale_amount` >= 0),
    CONSTRAINT `chk_sale_status`
        CHECK (`sale_status` IN ('Pending', 'Completed', 'Cancelled'))
);

-- Enforce the proposal's sale rules: only an administrator records a sale,
-- and a completed sale can only be made for available artwork once.
DELIMITER //
CREATE TRIGGER `trg_sale_before_insert`
BEFORE INSERT ON `Sale`
FOR EACH ROW
BEGIN
    DECLARE v_role VARCHAR(20);
    DECLARE v_availability VARCHAR(20);
    DECLARE v_completed_count INT DEFAULT 0;

    SELECT `role` INTO v_role
      FROM `Account` WHERE `account_id` = NEW.`recorded_by_account_id`;
    IF v_role IS NULL OR v_role <> 'Administrator' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an Administrator can record a sale';
    END IF;

    IF NEW.`sale_status` = 'Completed' THEN
        SELECT `availability_status` INTO v_availability
          FROM `Artwork` WHERE `artwork_id` = NEW.`artwork_id`;
        SELECT COUNT(*) INTO v_completed_count
          FROM `Sale`
          WHERE `artwork_id` = NEW.`artwork_id` AND `sale_status` = 'Completed';
        IF v_availability <> 'Available' OR v_completed_count > 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Completed sale requires available artwork with no completed sale';
        END IF;
    END IF;
END//

CREATE TRIGGER `trg_sale_after_insert`
AFTER INSERT ON `Sale`
FOR EACH ROW
BEGIN
    IF NEW.`sale_status` = 'Completed' THEN
        UPDATE `Artwork`
           SET `availability_status` = 'Sold'
         WHERE `artwork_id` = NEW.`artwork_id`;
    END IF;
END//

CREATE TRIGGER `trg_sale_before_update`
BEFORE UPDATE ON `Sale`
FOR EACH ROW
BEGIN
    DECLARE v_role VARCHAR(20);
    DECLARE v_availability VARCHAR(20);
    DECLARE v_completed_count INT DEFAULT 0;

    SELECT `role` INTO v_role
      FROM `Account` WHERE `account_id` = NEW.`recorded_by_account_id`;
    IF v_role IS NULL OR v_role <> 'Administrator' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an Administrator can record a sale';
    END IF;

    IF OLD.`sale_status` = 'Completed'
       AND (NEW.`sale_status` <> 'Completed' OR NEW.`artwork_id` <> OLD.`artwork_id`) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Completed sales are retained and cannot be reassigned';
    END IF;

    IF NEW.`sale_status` = 'Completed' AND OLD.`sale_status` <> 'Completed' THEN
        SELECT `availability_status` INTO v_availability
          FROM `Artwork` WHERE `artwork_id` = NEW.`artwork_id`;
        SELECT COUNT(*) INTO v_completed_count
          FROM `Sale`
          WHERE `artwork_id` = NEW.`artwork_id`
            AND `sale_status` = 'Completed'
            AND `sale_id` <> OLD.`sale_id`;
        IF v_availability <> 'Available' OR v_completed_count > 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Completed sale requires available artwork with no completed sale';
        END IF;
    END IF;
END//

CREATE TRIGGER `trg_sale_after_update`
AFTER UPDATE ON `Sale`
FOR EACH ROW
BEGIN
    IF NEW.`sale_status` = 'Completed' AND OLD.`sale_status` <> 'Completed' THEN
        UPDATE `Artwork`
           SET `availability_status` = 'Sold'
         WHERE `artwork_id` = NEW.`artwork_id`;
    END IF;
END//
DELIMITER ;

-- Realistic sample data: 10 Artist, Customer, Location, and Exhibition records;
-- 11 Sale records so the table remains above its minimum after a DELETE;
-- 30 Accounts; 50 sourced Artwork records (five per Artist); and 12 bridge-table records.
INSERT INTO `Account`
    (`account_id`, `first_name`, `last_name`, `email`, `password_hash`, `role`, `account_status`, `created_at`)
VALUES
    (1,'Claude','Monet','amina.cole@example.edu',SHA2('demo-password-01!', 256),'Artist','Active','2026-01-10 09:00:00'),
    (2,'Vincent','van Gogh','jordan.reed@example.edu',SHA2('demo-password-02!', 256),'Artist','Active','2026-01-11 09:00:00'),
    (3,'Pierre-Auguste','Renoir','nia.brooks@example.edu',SHA2('demo-password-03!', 256),'Artist','Active','2026-01-12 09:00:00'),
    (4,'Rembrandt','van Rijn','malik.price@example.edu',SHA2('demo-password-04!', 256),'Artist','Active','2026-01-13 09:00:00'),
    (5,'Edgar','Degas','zara.fields@example.edu',SHA2('demo-password-05!', 256),'Artist','Active','2026-01-14 09:00:00'),
    (6,'Katsushika','Hokusai','ethan.miles@example.edu',SHA2('demo-password-06!', 256),'Artist','Active','2026-01-15 09:00:00'),
    (7,'Mary','Cassatt','imani.gray@example.edu',SHA2('demo-password-07!', 256),'Artist','Active','2026-01-16 09:00:00'),
    (8,'Paul','Gauguin','noah.bennett@example.edu',SHA2('demo-password-08!', 256),'Artist','Active','2026-01-17 09:00:00'),
    (9,'Albrecht','Dürer','amara.young@example.edu',SHA2('demo-password-09!', 256),'Artist','Active','2026-01-18 09:00:00'),
    (10,'Camille','Pissarro','caleb.ward@example.edu',SHA2('demo-password-10!', 256),'Artist','Active','2026-01-19 09:00:00'),
    (11,'Olivia','King','olivia.king@example.edu',SHA2('demo-password-01!', 256),'Customer','Active','2026-01-20 09:00:00'),
    (12,'Liam','Scott','liam.scott@example.edu',SHA2('demo-password-02!', 256),'Customer','Active','2026-01-21 09:00:00'),
    (13,'Maya','Adams','maya.adams@example.edu',SHA2('demo-password-03!', 256),'Customer','Active','2026-01-22 09:00:00'),
    (14,'Evan','Hill','evan.hill@example.edu',SHA2('demo-password-04!', 256),'Customer','Active','2026-01-23 09:00:00'),
    (15,'Aaliyah','Baker','aaliyah.baker@example.edu',SHA2('demo-password-05!', 256),'Customer','Active','2026-01-24 09:00:00'),
    (16,'James','Rivera','james.rivera@example.edu',SHA2('demo-password-06!', 256),'Customer','Active','2026-01-25 09:00:00'),
    (17,'Sofia','Cox','sofia.cox@example.edu',SHA2('demo-password-07!', 256),'Customer','Active','2026-01-26 09:00:00'),
    (18,'Mason','Howard','mason.howard@example.edu',SHA2('demo-password-08!', 256),'Customer','Active','2026-01-27 09:00:00'),
    (19,'Chloe','Bell','chloe.bell@example.edu',SHA2('demo-password-09!', 256),'Customer','Active','2026-01-28 09:00:00'),
    (20,'Lucas','Cook','lucas.cook@example.edu',SHA2('demo-password-10!', 256),'Customer','Active','2026-01-29 09:00:00'),
    (21,'Morgan','James','morgan.james@example.edu',SHA2('demo-password-01!', 256),'Administrator','Active','2026-01-02 09:00:00'),
    (22,'Taylor','Lewis','taylor.lewis@example.edu',SHA2('demo-password-02!', 256),'Administrator','Active','2026-01-03 09:00:00'),
    (23,'Riley','Walker','riley.walker@example.edu',SHA2('demo-password-03!', 256),'Administrator','Active','2026-01-04 09:00:00'),
    (24,'Casey','Hall','casey.hall@example.edu',SHA2('demo-password-04!', 256),'Administrator','Active','2026-01-05 09:00:00'),
    (25,'Drew','Allen','drew.allen@example.edu',SHA2('demo-password-05!', 256),'Administrator','Active','2026-01-06 09:00:00'),
    (26,'Avery','Harris','avery.harris@example.edu',SHA2('demo-password-06!', 256),'Administrator','Active','2026-01-07 09:00:00'),
    (27,'Quinn','Nelson','quinn.nelson@example.edu',SHA2('demo-password-07!', 256),'Administrator','Active','2026-01-08 09:00:00'),
    (28,'Skyler','Carter','skyler.carter@example.edu',SHA2('demo-password-08!', 256),'Administrator','Active','2026-01-09 09:00:00'),
    (29,'Parker','Mitchell','parker.mitchell@example.edu',SHA2('demo-password-09!', 256),'Administrator','Active','2026-01-30 09:00:00'),
    (30,'Rowan','Turner','rowan.turner@example.edu',SHA2('demo-password-10!', 256),'Administrator','Active','2026-01-31 09:00:00');

INSERT INTO `Artist` (`artist_id`, `account_id`, `display_name`, `biography`, `art_medium`, `profile_photo_url`) VALUES
    (1,1,'Claude Monet','This sample gallery profile features five public-domain artworks by Claude Monet, with images and collection records from the Cleveland Museum of Art.','oil on canvas',NULL),
    (2,2,'Vincent van Gogh','This sample gallery profile features five public-domain artworks by Vincent van Gogh, with images and collection records from the Cleveland Museum of Art.','oil on fabric',NULL),
    (3,3,'Pierre-Auguste Renoir','This sample gallery profile features five public-domain artworks by Pierre-Auguste Renoir, with images and collection records from the Cleveland Museum of Art.','oil on fabric',NULL),
    (4,4,'Rembrandt van Rijn','This sample gallery profile features five public-domain artworks by Rembrandt van Rijn, with images and collection records from the Cleveland Museum of Art.','oil on wood',NULL),
    (5,5,'Edgar Degas','This sample gallery profile features five public-domain artworks by Edgar Degas, with images and collection records from the Cleveland Museum of Art.','oil on fabric',NULL),
    (6,6,'Katsushika Hokusai','This sample gallery profile features five public-domain artworks by Katsushika Hokusai, with images and collection records from the Cleveland Museum of Art.','Color woodblock print',NULL),
    (7,7,'Mary Cassatt','This sample gallery profile features five public-domain artworks by Mary Cassatt, with images and collection records from the Cleveland Museum of Art.','pastel',NULL),
    (8,8,'Paul Gauguin','This sample gallery profile features five public-domain artworks by Paul Gauguin, with images and collection records from the Cleveland Museum of Art.','oil on canvas',NULL),
    (9,9,'Albrecht Dürer','This sample gallery profile features five public-domain artworks by Albrecht Dürer, with images and collection records from the Cleveland Museum of Art.','engraving',NULL),
    (10,10,'Camille Pissarro','This sample gallery profile features five public-domain artworks by Camille Pissarro, with images and collection records from the Cleveland Museum of Art.','oil on fabric',NULL);

INSERT INTO `Customer` (`customer_id`, `account_id`, `phone_number`) VALUES
    (1,11,'410-555-0101'),(2,12,'410-555-0102'),(3,13,NULL),(4,14,'410-555-0104'),
    (5,15,'410-555-0105'),(6,16,NULL),(7,17,'410-555-0107'),(8,18,'410-555-0108'),
    (9,19,NULL),(10,20,'410-555-0110');

INSERT INTO `Artwork`
    (`artwork_id`,`artist_id`,`title`,`description`,`medium`,`creation_year`,`image_url`,`asking_price`,`availability_status`,`source_creator`,`source_url`,`source_credit`,`source_license`) VALUES
    (1, 1, 'Water Lilies (Agapanthus)', 'Public-domain collection artwork by Claude Monet. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on canvas', 'c. 1915–26', 'https://openaccess-cdn.clevelandart.org/1960.81/1960.81_web.jpg', 320.00, 'Available', 'Claude Monet', 'https://clevelandart.org/art/1960.81', 'Cleveland Museum of Art · CC0 · John L. Severance Fund and an anonymous gift', 'CC0 (Public Domain)'),
    (2, 1, 'The Red Kerchief', 'Public-domain collection artwork by Claude Monet. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on fabric', 'c. 1868–73', 'https://openaccess-cdn.clevelandart.org/1958.39/1958.39_web.jpg', 275.00, 'Available', 'Claude Monet', 'https://clevelandart.org/art/1958.39', 'Cleveland Museum of Art · CC0 · Bequest of Leonard C. Hanna Jr.', 'CC0 (Public Domain)'),
    (3, 1, 'Low Tide at Pourville, near Dieppe, 1882', 'Public-domain collection artwork by Claude Monet. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on fabric', '1882', 'https://openaccess-cdn.clevelandart.org/1947.196/1947.196_web.jpg', 450.00, 'Available', 'Claude Monet', 'https://clevelandart.org/art/1947.196', 'Cleveland Museum of Art · CC0 · Gift of Mrs. Henry White Cannon', 'CC0 (Public Domain)'),
    (4, 1, 'Gardener''s House at Antibes', 'Public-domain collection artwork by Claude Monet. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on canvas', '1888', 'https://openaccess-cdn.clevelandart.org/1916.1044/1916.1044_web.jpg', 390.00, 'Available', 'Claude Monet', 'https://clevelandart.org/art/1916.1044', 'Cleveland Museum of Art · CC0 · Gift of Mr. and Mrs. J. H. Wade', 'CC0 (Public Domain)'),
    (5, 1, 'Spring Flowers', 'Public-domain collection artwork by Claude Monet. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on canvas', '1864', 'https://openaccess-cdn.clevelandart.org/1953.155/1953.155_web.jpg', 180.00, 'Available', 'Claude Monet', 'https://clevelandart.org/art/1953.155', 'Cleveland Museum of Art · CC0 · Gift of the Hanna Fund', 'CC0 (Public Domain)'),
    (6, 2, 'Adeline Ravoux', 'Public-domain collection artwork by Vincent van Gogh. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on fabric', '1890', 'https://openaccess-cdn.clevelandart.org/1958.31/1958.31_web.jpg', 125.00, 'Available', 'Vincent van Gogh', 'https://clevelandart.org/art/1958.31', 'Cleveland Museum of Art · CC0 · Bequest of Leonard C. Hanna Jr.', 'CC0 (Public Domain)'),
    (7, 2, 'The Large Plane Trees (Road Menders at Saint-Rémy)', 'Public-domain collection artwork by Vincent van Gogh. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on fabric', '1889', 'https://openaccess-cdn.clevelandart.org/1947.209/1947.209_web.jpg', 210.00, 'Available', 'Vincent van Gogh', 'https://clevelandart.org/art/1947.209', 'Cleveland Museum of Art · CC0 · Gift of the Hanna Fund', 'CC0 (Public Domain)'),
    (8, 2, 'Two Poplars in the Alpilles near Saint-Rémy', 'Public-domain collection artwork by Vincent van Gogh. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on fabric', '1889', 'https://openaccess-cdn.clevelandart.org/1958.32/1958.32_web.jpg', 260.00, 'Available', 'Vincent van Gogh', 'https://clevelandart.org/art/1958.32', 'Cleveland Museum of Art · CC0 · Bequest of Leonard C. Hanna Jr.', 'CC0 (Public Domain)'),
    (9, 2, 'Landscape with Wheelbarrow', 'Public-domain collection artwork by Vincent van Gogh. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'watercolor and opaque watercolor with black chalk on cream paper', '1883', 'https://openaccess-cdn.clevelandart.org/1958.30/1958.30_web.jpg', 95.00, 'Available', 'Vincent van Gogh', 'https://clevelandart.org/art/1958.30', 'Cleveland Museum of Art · CC0 · Bequest of Leonard C. Hanna Jr.', 'CC0 (Public Domain)'),
    (10, 2, 'Dr. Gachet', 'Public-domain collection artwork by Vincent van Gogh. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'Etching and drypoint, enhanced with black ink on laid paper', '1890', 'https://openaccess-cdn.clevelandart.org/1948.303/1948.303_web.jpg', 150.00, 'Available', 'Vincent van Gogh', 'https://clevelandart.org/art/1948.303', 'Cleveland Museum of Art · CC0 · Dudley P. Allen Fund', 'CC0 (Public Domain)'),
    (11, 3, 'Romaine Lacaux', 'Public-domain collection artwork by Pierre-Auguste Renoir. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on fabric', '1864', 'https://openaccess-cdn.clevelandart.org/1942.1065/1942.1065_web.jpg', 500.00, 'Available', 'Pierre-Auguste Renoir', 'https://clevelandart.org/art/1942.1065', 'Cleveland Museum of Art · CC0 · Gift of the Hanna Fund', 'CC0 (Public Domain)'),
    (12, 3, 'Laundress and Her Child (Aline and Pierre)', 'Public-domain collection artwork by Pierre-Auguste Renoir. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'pastel on brown paper', 'c. 1886', 'https://openaccess-cdn.clevelandart.org/1977.167/1977.167_web.jpg', NULL, 'Not for Sale', 'Pierre-Auguste Renoir', 'https://clevelandart.org/art/1977.167', 'Cleveland Museum of Art · CC0 · Bequest of Alexander Ginn', 'CC0 (Public Domain)'),
    (13, 3, 'Young Woman Arranging Her Earring', 'Public-domain collection artwork by Pierre-Auguste Renoir. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on fabric', '1905', 'https://openaccess-cdn.clevelandart.org/1951.324/1951.324_web.jpg', 220.00, 'Available', 'Pierre-Auguste Renoir', 'https://clevelandart.org/art/1951.324', 'Cleveland Museum of Art · CC0 · Bequest of William G. Mather', 'CC0 (Public Domain)'),
    (14, 3, 'Peasant Girl with Dog', 'Public-domain collection artwork by Pierre-Auguste Renoir. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'red chalk', 'c. 1894', 'https://openaccess-cdn.clevelandart.org/1949.551/1949.551_web.jpg', 340.00, 'Available', 'Pierre-Auguste Renoir', 'https://clevelandart.org/art/1949.551', 'Cleveland Museum of Art · CC0 · John L. Severance Fund', 'CC0 (Public Domain)'),
    (15, 3, 'The Apple Seller', 'Public-domain collection artwork by Pierre-Auguste Renoir. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on fabric', 'c. 1890', 'https://openaccess-cdn.clevelandart.org/1958.47/1958.47_web.jpg', 175.00, 'Available', 'Pierre-Auguste Renoir', 'https://clevelandart.org/art/1958.47', 'Cleveland Museum of Art · CC0 · Bequest of Leonard C. Hanna Jr.', 'CC0 (Public Domain)'),
    (16, 4, 'Portrait of a Woman', 'Public-domain collection artwork by Rembrandt van Rijn. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on wood', '1635 or earlier', 'https://openaccess-cdn.clevelandart.org/1944.90/1944.90_web.jpg', 286.00, 'Available', 'Rembrandt van Rijn', 'https://clevelandart.org/art/1944.90', 'Cleveland Museum of Art · CC0 · The Elisabeth Severance Prentiss Collection', 'CC0 (Public Domain)'),
    (17, 4, 'A Young Man with a Chain', 'Public-domain collection artwork by Rembrandt van Rijn. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on wood', 'c. 1629 or 1632', 'https://openaccess-cdn.clevelandart.org/1942.644/1942.644_web.jpg', 323.00, 'Available', 'Rembrandt van Rijn', 'https://clevelandart.org/art/1942.644', 'Cleveland Museum of Art · CC0 · Bequest of John L. Severance', 'CC0 (Public Domain)'),
    (18, 4, 'Tobias Healing His Father''s Blindness', 'Public-domain collection artwork by Rembrandt van Rijn. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'Pen and brown ink, touched with white gouache; framing lines in pen and brown ink', 'c. 1640–45', 'https://openaccess-cdn.clevelandart.org/1969.69/1969.69_web.jpg', 360.00, 'Available', 'Rembrandt van Rijn', 'https://clevelandart.org/art/1969.69', 'Cleveland Museum of Art · CC0 · Purchase from the J. H. Wade Fund', 'CC0 (Public Domain)'),
    (19, 4, 'Christ Crucified Between the Two Thieves: ''The Three Crosses''', 'Public-domain collection artwork by Rembrandt van Rijn. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'drypoint', '1653-c.1660', 'https://openaccess-cdn.clevelandart.org/1959.241/1959.241_web.jpg', 397.00, 'Available', 'Rembrandt van Rijn', 'https://clevelandart.org/art/1959.241', 'Cleveland Museum of Art · CC0 · Bequest of Ralph King and Purchase from the J. H. Wade Fund', 'CC0 (Public Domain)'),
    (20, 4, 'A Bearded Man Wearing a Hat', 'Public-domain collection artwork by Rembrandt van Rijn. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on canvas', 'c. 1655–60', 'https://openaccess-cdn.clevelandart.org/1950.252/1950.252_web.jpg', 434.00, 'Available', 'Rembrandt van Rijn', 'https://clevelandart.org/art/1950.252', 'Cleveland Museum of Art · CC0 · Gift of the Hanna Fund', 'CC0 (Public Domain)'),
    (21, 5, 'Frieze of Dancers', 'Public-domain collection artwork by Edgar Degas. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on fabric', 'c. 1895', 'https://openaccess-cdn.clevelandart.org/1946.83/1946.83_web.jpg', 471.00, 'Available', 'Edgar Degas', 'https://clevelandart.org/art/1946.83', 'Cleveland Museum of Art · CC0 · Gift of the Hanna Fund', 'CC0 (Public Domain)'),
    (22, 5, 'Estérel Village', 'Public-domain collection artwork by Edgar Degas. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'color monotype', 'c. 1890', 'https://openaccess-cdn.clevelandart.org/1966.177/1966.177_web.jpg', 107.00, 'Available', 'Edgar Degas', 'https://clevelandart.org/art/1966.177', 'Cleveland Museum of Art · CC0 · Fiftieth anniversary gift of The Print Club of Cleveland', 'CC0 (Public Domain)'),
    (23, 5, 'Paul Lafond and Alphonse Cherfils Examining a Painting', 'Public-domain collection artwork by Edgar Degas. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on wood panel', 'c. 1878–80', 'https://openaccess-cdn.clevelandart.org/1958.25/1958.25_web.jpg', 144.00, 'Available', 'Edgar Degas', 'https://clevelandart.org/art/1958.25', 'Cleveland Museum of Art · CC0 · Bequest of Leonard C. Hanna Jr.', 'CC0 (Public Domain)'),
    (24, 5, 'Before the Race', 'Public-domain collection artwork by Edgar Degas. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'pastel with charcoal underdrawing on tracing paper mounted on cardboard', 'c. 1887–89', 'https://openaccess-cdn.clevelandart.org/1958.27/1958.27_web.jpg', 181.00, 'Available', 'Edgar Degas', 'https://clevelandart.org/art/1958.27', 'Cleveland Museum of Art · CC0 · Bequest of Leonard C. Hanna Jr.', 'CC0 (Public Domain)'),
    (25, 5, 'Victoria Dubourg', 'Public-domain collection artwork by Edgar Degas. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'graphite', 'c. 1866', 'https://openaccess-cdn.clevelandart.org/1951.483/1951.483_web.jpg', 218.00, 'Available', 'Edgar Degas', 'https://clevelandart.org/art/1951.483', 'Cleveland Museum of Art · CC0 · Mr. and Mrs. Lewis B. Williams Collection', 'CC0 (Public Domain)'),
    (26, 6, 'Poem by Minamoto no Muneyuki from the series One Hundred Poems by One Hundred Poets Explained by the Nurse', 'Public-domain collection artwork by Katsushika Hokusai. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'Color woodblock print', '1835–36', 'https://openaccess-cdn.clevelandart.org/1985.327/1985.327_web.jpg', 255.00, 'Available', 'Katsushika Hokusai', 'https://clevelandart.org/art/1985.327', 'Cleveland Museum of Art · CC0 · The Kelvin Smith Collection, given by Mrs. Kelvin Smith', 'CC0 (Public Domain)'),
    (27, 6, 'South Wind, Clear Sky, from Thirty-Six Views of Mount Fuji', 'Public-domain collection artwork by Katsushika Hokusai. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'color woodblock print', 'early 1830s', 'https://openaccess-cdn.clevelandart.org/1930.189/1930.189_web.jpg', 292.00, 'Available', 'Katsushika Hokusai', 'https://clevelandart.org/art/1930.189', 'Cleveland Museum of Art · CC0 · Bequest of Edward L. Whittemore', 'CC0 (Public Domain)'),
    (28, 6, 'Poem by Emperor Sanjo, from the series One Hundred Poems by One Hundred Poets Explained by an Old Nurse', 'Public-domain collection artwork by Katsushika Hokusai. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'color woodblock print', '1835–36', 'https://openaccess-cdn.clevelandart.org/1985.326/1985.326_web.jpg', 329.00, 'Available', 'Katsushika Hokusai', 'https://clevelandart.org/art/1985.326', 'Cleveland Museum of Art · CC0 · Gift of J. H. Wade', 'CC0 (Public Domain)'),
    (29, 6, 'Poem by Kakinomoto no Hitomaro, from One Hundred Poems by One Hundred Poets Explained by an Old Nurse', 'Public-domain collection artwork by Katsushika Hokusai. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'color woodblock print', '1835–36', 'https://openaccess-cdn.clevelandart.org/1930.190/1930.190_web.jpg', 366.00, 'Available', 'Katsushika Hokusai', 'https://clevelandart.org/art/1930.190', 'Cleveland Museum of Art · CC0 · Bequest of Edward L. Whittemore', 'CC0 (Public Domain)'),
    (30, 6, 'Poem by Emperor Tenchi, from the series One Hundred Poems by One Hundred Poets Explained by the Nurse', 'Public-domain collection artwork by Katsushika Hokusai. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'color woodblock print', '1835–36', 'https://openaccess-cdn.clevelandart.org/1916.1164/1916.1164_web.jpg', 403.00, 'Available', 'Katsushika Hokusai', 'https://clevelandart.org/art/1916.1164', 'Cleveland Museum of Art · CC0 · Gift of Mr. and Mrs. J. H. Wade', 'CC0 (Public Domain)'),
    (31, 7, 'After the Bath', 'Public-domain collection artwork by Mary Cassatt. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'pastel', '1901', 'https://openaccess-cdn.clevelandart.org/1920.379/1920.379_web.jpg', 440.00, 'Available', 'Mary Cassatt', 'https://clevelandart.org/art/1920.379', 'Cleveland Museum of Art · CC0 · Gift of J. H. Wade', 'CC0 (Public Domain)'),
    (32, 7, 'In the Omnibus', 'Public-domain collection artwork by Mary Cassatt. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'color drypoint and aquatint', '1890–91', 'https://openaccess-cdn.clevelandart.org/1941.71/1941.71_web.jpg', 477.00, 'Available', 'Mary Cassatt', 'https://clevelandart.org/art/1941.71', 'Cleveland Museum of Art · CC0 · Bequest of Charles T. Brooks', 'CC0 (Public Domain)'),
    (33, 7, 'After-Dinner Coffee (recto)', 'Public-domain collection artwork by Mary Cassatt. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'graphite  ', 'c. 1889', 'https://openaccess-cdn.clevelandart.org/2009.137.a/2009.137.a_web.jpg', 113.00, 'Available', 'Mary Cassatt', 'https://clevelandart.org/art/2009.137.a', 'Cleveland Museum of Art · CC0 · Bequest of Muriel Butkin', 'CC0 (Public Domain)'),
    (34, 7, 'After-Dinner Coffee (recto); After-Dinner Coffee (verso)', 'Public-domain collection artwork by Mary Cassatt. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'graphite', 'c. 1889', 'https://openaccess-cdn.clevelandart.org/2009.137/2009.137_web.jpg', 150.00, 'Available', 'Mary Cassatt', 'https://clevelandart.org/art/2009.137', 'Cleveland Museum of Art · CC0 · Bequest of Muriel Butkin', 'CC0 (Public Domain)'),
    (35, 7, 'After-Dinner Coffee (verso)', 'Public-domain collection artwork by Mary Cassatt. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'transferred soft (etching) ground', 'c. 1889', 'https://openaccess-cdn.clevelandart.org/2009.137.b/2009.137.b_web.jpg', 187.00, 'Available', 'Mary Cassatt', 'https://clevelandart.org/art/2009.137.b', 'Cleveland Museum of Art · CC0 · Bequest of Muriel Butkin', 'CC0 (Public Domain)'),
    (36, 8, 'In the Waves (Dans les Vagues)', 'Public-domain collection artwork by Paul Gauguin. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on canvas', '1889', 'https://openaccess-cdn.clevelandart.org/1978.63/1978.63_web.jpg', 224.00, 'Available', 'Paul Gauguin', 'https://clevelandart.org/art/1978.63', 'Cleveland Museum of Art · CC0 · Gift of Mr. and Mrs. William Powell Jones', 'CC0 (Public Domain)'),
    (37, 8, 'The Large Tree', 'Public-domain collection artwork by Paul Gauguin. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on canvas', '1891', 'https://openaccess-cdn.clevelandart.org/1975.263/1975.263_web.jpg', 261.00, 'Available', 'Paul Gauguin', 'https://clevelandart.org/art/1975.263', 'Cleveland Museum of Art · CC0 · Gift of Barbara Ginn Griesinger', 'CC0 (Public Domain)'),
    (38, 8, 'Head of a Tahitian Woman', 'Public-domain collection artwork by Paul Gauguin. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'graphite with stumping and graphite wash on parchment', '1891', 'https://openaccess-cdn.clevelandart.org/1949.439/1949.439_web.jpg', 298.00, 'Available', 'Paul Gauguin', 'https://clevelandart.org/art/1949.439', 'Cleveland Museum of Art · CC0 · Mr. and Mrs. Lewis B. Williams Collection', 'CC0 (Public Domain)'),
    (39, 8, 'The Call', 'Public-domain collection artwork by Paul Gauguin. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on canvas', '1902', 'https://openaccess-cdn.clevelandart.org/1943.392/1943.392_web.jpg', 335.00, 'Available', 'Paul Gauguin', 'https://clevelandart.org/art/1943.392', 'Cleveland Museum of Art · CC0 · Gift of the Hanna Fund', 'CC0 (Public Domain)'),
    (40, 8, 'Nave Nave Fenua (Fragrant Isle)', 'Public-domain collection artwork by Paul Gauguin. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'color woodcut', '1893–94', 'https://openaccess-cdn.clevelandart.org/1933.444/1933.444_web.jpg', 372.00, 'Available', 'Paul Gauguin', 'https://clevelandart.org/art/1933.444', 'Cleveland Museum of Art · CC0 · Gift of The Print Club of Cleveland', 'CC0 (Public Domain)'),
    (41, 9, 'Melencolia I', 'Public-domain collection artwork by Albrecht Dürer. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'engraving', '1514', 'https://openaccess-cdn.clevelandart.org/1926.211/1926.211_web.jpg', 409.00, 'Available', 'Albrecht Dürer', 'https://clevelandart.org/art/1926.211', 'Cleveland Museum of Art · CC0 · Gift of Leonard C. Hanna Jr., in memory of Ralph King', 'CC0 (Public Domain)'),
    (42, 9, 'Arm of Eve', 'Public-domain collection artwork by Albrecht Dürer. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'point of brush and gray and black wash, brush and gray and black wash, heightened with white gouache', '1507', 'https://openaccess-cdn.clevelandart.org/1965.470/1965.470_web.jpg', 446.00, 'Available', 'Albrecht Dürer', 'https://clevelandart.org/art/1965.470', 'Cleveland Museum of Art · CC0 · Gift of Alan Kennedy', 'CC0 (Public Domain)'),
    (43, 9, 'St. Jerome Seated near a Pollard Willow', 'Public-domain collection artwork by Albrecht Dürer. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'drypoint', '1512', 'https://openaccess-cdn.clevelandart.org/1925.72/1925.72_web.jpg', 483.00, 'Available', 'Albrecht Dürer', 'https://clevelandart.org/art/1925.72', 'Cleveland Museum of Art · CC0 · Gift of Ralph King', 'CC0 (Public Domain)'),
    (44, 9, 'Adam and Eve', 'Public-domain collection artwork by Albrecht Dürer. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'engraving', '1504', 'https://openaccess-cdn.clevelandart.org/1944.473/1944.473_web.jpg', 119.00, 'Available', 'Albrecht Dürer', 'https://clevelandart.org/art/1944.473', 'Cleveland Museum of Art · CC0 · Dudley P. Allen Fund', 'CC0 (Public Domain)'),
    (45, 9, 'Dead Blue Roller', 'Public-domain collection artwork by Albrecht Dürer. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'watercolor and gouache with touches of gold', '1583', 'https://openaccess-cdn.clevelandart.org/1946.217/1946.217_web.jpg', 156.00, 'Available', 'Albrecht Dürer', 'https://clevelandart.org/art/1946.217', 'Cleveland Museum of Art · CC0 · Dudley P. Allen Fund', 'CC0 (Public Domain)'),
    (46, 10, 'Edge of the Woods Near L''Hermitage, Pontoise', 'Public-domain collection artwork by Camille Pissarro. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on fabric', '1879', 'https://openaccess-cdn.clevelandart.org/1951.356/1951.356_web.jpg', 193.00, 'Available', 'Camille Pissarro', 'https://clevelandart.org/art/1951.356', 'Cleveland Museum of Art · CC0 · Gift of the Hanna Fund', 'CC0 (Public Domain)'),
    (47, 10, 'The Mender', 'Public-domain collection artwork by Camille Pissarro. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'pen and black ink and gray wash over graphite heightened with white gouache', 'c. 1881', 'https://openaccess-cdn.clevelandart.org/1927.298/1927.298_web.jpg', 230.00, 'Available', 'Camille Pissarro', 'https://clevelandart.org/art/1927.298', 'Cleveland Museum of Art · CC0 · Gift of The Print Club of Cleveland', 'CC0 (Public Domain)'),
    (48, 10, 'Fishmarket', 'Public-domain collection artwork by Camille Pissarro. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on canvas', '1902', 'https://openaccess-cdn.clevelandart.org/2020.113/2020.113_web.jpg', 267.00, 'Available', 'Camille Pissarro', 'https://clevelandart.org/art/2020.113', 'Cleveland Museum of Art · CC0 · Nancy F. and Joseph P. Keithley Collection Gift', 'CC0 (Public Domain)'),
    (49, 10, 'The Lock at Pontoise', 'Public-domain collection artwork by Camille Pissarro. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'oil on fabric', '1872', 'https://openaccess-cdn.clevelandart.org/1990.7/1990.7_web.jpg', 304.00, 'Available', 'Camille Pissarro', 'https://clevelandart.org/art/1990.7', 'Cleveland Museum of Art · CC0 · Leonard C. Hanna Jr. Fund', 'CC0 (Public Domain)'),
    (50, 10, 'La Roche-Guyon', 'Public-domain collection artwork by Camille Pissarro. This sample gallery listing is linked to the Cleveland Museum of Art record.', 'etching', '1866', 'https://openaccess-cdn.clevelandart.org/1976.20/1976.20_web.jpg', 341.00, 'Available', 'Camille Pissarro', 'https://clevelandart.org/art/1976.20', 'Cleveland Museum of Art · CC0 · Delia E. Holden and L. E. Holden Funds', 'CC0 (Public Domain)');

INSERT INTO `Location` (`location_id`, `location_name`, `building_name`, `room_number`, `street_address`) VALUES
    (1,'Student Gallery','Murphy Fine Arts Center','Gallery 101','2201 Argonne Drive, Baltimore, MD'),
    (2,'Library Atrium','Earl S. Richardson Library','Atrium','1100 W. Cold Spring Lane, Baltimore, MD'),
    (3,'North Campus Gallery','Jenkins Hall','Room 112','2201 Argonne Drive, Baltimore, MD'),
    (4,'Arts Studio Hall','Fine Arts Building','Room 204','2201 Argonne Drive, Baltimore, MD'),
    (5,'Alumni Gallery','Tyler Hall','Room 18','1700 E. Cold Spring Lane, Baltimore, MD'),
    (6,'Student Center Showcase','University Student Center','Second Floor','1700 E. Cold Spring Lane, Baltimore, MD'),
    (7,'Garden Walk Display','Campus Garden Pavilion','Outdoor Wall','1700 E. Cold Spring Lane, Baltimore, MD'),
    (8,'Digital Arts Room','Murphy Fine Arts Center','Room 315','2201 Argonne Drive, Baltimore, MD'),
    (9,'Community Room Gallery','Jenkins Hall','Room 206','2201 Argonne Drive, Baltimore, MD'),
    (10,'East Hall Exhibit Space','East Campus Hall','Room 10','1700 E. Cold Spring Lane, Baltimore, MD');

INSERT INTO `Exhibition` (`exhibition_id`, `location_id`, `exhibition_title`, `description`, `start_date`, `end_date`, `exhibition_status`) VALUES
    (1,1,'New Voices','Student work introducing emerging campus artists.','2026-09-01','2026-09-30','Closed'),
    (2,2,'Baltimore in Color','Artwork reflecting the city and its neighborhoods.','2026-10-01','2026-11-30','Open'),
    (3,3,'Material Stories','Sculpture and mixed media made with varied materials.','2026-11-10','2026-12-15','Planned'),
    (4,4,'Threads of Home','Textile art about family, memory, and place.','2026-09-15','2026-10-15','Closed'),
    (5,5,'Campus Light','Photography and painting inspired by campus spaces.','2026-10-20','2026-12-01','Open'),
    (6,6,'Small Works','Affordable small-scale art by student creators.','2026-11-15','2026-12-20','Planned'),
    (7,7,'Garden Observations','Artworks inspired by the campus garden.','2026-08-01','2026-08-31','Closed'),
    (8,8,'Digital Directions','Digital illustration, print, and design work.','2026-11-01','2026-12-10','Open'),
    (9,9,'Patterns and Repetition','Printmaking and repeated visual forms.','2026-12-01','2027-01-15','Planned'),
    (10,10,'Community Portraits','Portraits and stories from the university community.','2026-10-05','2026-11-05','Closed');

INSERT INTO `ExhibitionArtwork` (`exhibition_artwork_id`, `exhibition_id`, `artwork_id`, `display_label`, `display_position`) VALUES
    (1,1,1,'Blue Hour Portrait — Amina Cole',1),
    (2,1,5,'Family Threads — Zara Fields',2),
    (3,2,2,'North Avenue Lines — Jordan Reed',1),
    (4,2,6,'Campus After Rain — Ethan Miles',2),
    (5,3,3,'Second Life Form — Nia Brooks',1),
    (6,3,8,'Small Grove — Noah Bennett',2),
    (7,4,5,'Threads of Home — Zara Fields',1),
    (8,5,6,'Campus After Rain — Ethan Miles',1),
    (9,6,9,'Garden Notes — Amara Young',1),
    (10,8,7,'The Welcome Table — Imani Gray',1),
    (11,9,10,'Repeated Steps — Caleb Ward',1),
    (12,10,4,'Pulse in Red — Malik Price',1);

INSERT INTO `Sale` (`sale_id`, `artwork_id`, `customer_id`, `recorded_by_account_id`, `sale_date`, `sale_amount`, `sale_status`) VALUES
    (1,1,1,21,'2026-09-05 13:10:00',310.00,'Completed'),
    (2,2,2,22,'2026-09-08 14:20:00',275.00,'Completed'),
    (3,3,3,23,'2026-09-12 11:30:00',425.00,'Completed'),
    (4,4,4,24,'2026-09-16 15:40:00',390.00,'Completed'),
    (5,5,5,25,'2026-10-02 10:00:00',180.00,'Pending'),
    (6,6,6,26,'2026-10-06 12:15:00',125.00,'Cancelled'),
    (7,7,7,27,'2026-10-09 13:30:00',210.00,'Pending'),
    (8,8,8,28,'2026-10-12 16:00:00',260.00,'Cancelled'),
    (9,9,9,29,'2026-10-18 09:45:00',95.00,'Pending'),
    (10,10,10,30,'2026-10-21 14:25:00',150.00,'Cancelled'),
    (11,11,10,29,'2026-10-23 11:00:00',500.00,'Cancelled');

-- 15 required SQL statements. Each comment says what the statement demonstrates.

-- 1. Retrieval: show every column from the Artwork table.
SELECT *
FROM `Artwork`;

-- 2. Retrieval: connect exhibition placements to artwork and its artist.
SELECT e.`exhibition_title`, a.`title` AS `artwork_title`, ar.`display_name`, ea.`display_position`
FROM `ExhibitionArtwork` ea
JOIN `Exhibition` e ON e.`exhibition_id` = ea.`exhibition_id`
JOIN `Artwork` a ON a.`artwork_id` = ea.`artwork_id`
JOIN `Artist` ar ON ar.`artist_id` = a.`artist_id`;

-- 3. Filter: find artwork that is available to purchase.
SELECT `artwork_id`, `title`, `asking_price`
FROM `Artwork`
WHERE `availability_status` = 'Available';

-- 4. Filter: find art priced from $100 through $300.
SELECT `artwork_id`, `title`, `asking_price`
FROM `Artwork`
WHERE `asking_price` BETWEEN 100.00 AND 300.00;

-- 5. Filter: find exhibition titles that contain the word Color.
SELECT `exhibition_id`, `exhibition_title`, `start_date`, `end_date`
FROM `Exhibition`
WHERE `exhibition_title` LIKE '%Color%';

-- 6. Sort: list artwork from least to most expensive, with unpriced work last.
SELECT `title`, `asking_price`
FROM `Artwork`
ORDER BY `asking_price` IS NULL, `asking_price` ASC;

-- 7. Sort: list exhibitions from the most recent start date to the earliest.
SELECT `exhibition_title`, `start_date`, `exhibition_status`
FROM `Exhibition`
ORDER BY `start_date` DESC;

-- 8. Aggregate: count the complete artwork inventory.
SELECT COUNT(*) AS `artwork_count`
FROM `Artwork`;

-- 9. Aggregate: calculate completed-sale revenue and average sale amount.
SELECT SUM(`sale_amount`) AS `completed_revenue`, AVG(`sale_amount`) AS `average_completed_sale`
FROM `Sale`
WHERE `sale_status` = 'Completed';

-- 10. Group: count sales in each status.
SELECT `sale_status`, COUNT(*) AS `number_of_sales`
FROM `Sale`
GROUP BY `sale_status`
ORDER BY `sale_status`;

-- 11. Group: count the registered artwork for each artist.
SELECT ar.`display_name`, COUNT(a.`artwork_id`) AS `artwork_count`
FROM `Artist` ar
LEFT JOIN `Artwork` a ON a.`artist_id` = ar.`artist_id`
GROUP BY ar.`artist_id`, ar.`display_name`
ORDER BY `artwork_count` DESC, ar.`display_name`;

-- 12. Update: deactivate the selected administrator account.
UPDATE `Account`
SET `account_status` = 'Inactive'
WHERE `account_id` = 30;

-- 13. Update: adjust the asking price for one available artwork.
UPDATE `Artwork`
SET `asking_price` = 185.00
WHERE `artwork_id` = 15 AND `availability_status` = 'Available';

-- 14. Delete: remove one cancelled sale record, retaining completed history.
DELETE FROM `Sale`
WHERE `sale_id` = 10 AND `sale_status` = 'Cancelled';

-- 15. Delete: remove one display assignment while keeping exhibition and artwork.
DELETE FROM `ExhibitionArtwork`
WHERE `exhibition_artwork_id` = 12;
