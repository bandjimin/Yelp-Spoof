-- Yelp Spoof: MySQL schema (3NF)
-- Create order respects foreign-key dependencies.

DROP DATABASE IF EXISTS YelpSpoof;
CREATE DATABASE YelpSpoof;
USE YelpSpoof;

-- 1. Tables with no foreign keys --------------------------------------------

CREATE TABLE Users (
  user_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
  username    VARCHAR(50)  NOT NULL,
  email       VARCHAR(255) NOT NULL,
  created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id),
  UNIQUE KEY uq_users_username (username),
  UNIQUE KEY uq_users_email (email)
);

CREATE TABLE Location (
  location_id INT UNSIGNED  NOT NULL AUTO_INCREMENT,
  name        VARCHAR(100)  NOT NULL,
  address     VARCHAR(255)  NOT NULL,
  city        VARCHAR(100)  NOT NULL,
  state       CHAR(2)       NOT NULL,
  latitude    DECIMAL(9,6)  NULL,
  longitude   DECIMAL(9,6)  NULL,
  PRIMARY KEY (location_id),
  UNIQUE KEY uq_location_address (address, city, state),
  CONSTRAINT chk_location_lat CHECK (latitude  IS NULL OR latitude  BETWEEN -90  AND 90),
  CONSTRAINT chk_location_lng CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180)
);

CREATE TABLE Category
(
    category_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
    name        VARCHAR(50)  NOT NULL,
    PRIMARY KEY (category_id),
    UNIQUE KEY uq_category_name (name)
);

-- 2. Social_Group (named to avoid the reserved word GROUPS in MySQL 8) -------

CREATE TABLE Social_Group (
  group_id    INT UNSIGNED NOT NULL AUTO_INCREMENT,
  name        VARCHAR(100) NOT NULL,
  created_by  INT UNSIGNED NOT NULL,
  created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (group_id),
  CONSTRAINT fk_group_creator FOREIGN KEY (created_by)
    REFERENCES Users (user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

-- 3. Junction table: Users <-> Social_Group (many-to-many) -------------------

CREATE TABLE Group_Member (
  group_id    INT UNSIGNED NOT NULL,
  user_id     INT UNSIGNED NOT NULL,
  role        ENUM('admin','member') NOT NULL DEFAULT 'member',
  joined_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (group_id, user_id),
  KEY idx_member_user (user_id),
  CONSTRAINT fk_member_group FOREIGN KEY (group_id)
    REFERENCES Social_Group (group_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_member_user FOREIGN KEY (user_id)
    REFERENCES Users (user_id) ON DELETE CASCADE ON UPDATE CASCADE
);

-- 4. Activity ---------------------------------------------------------------

CREATE TABLE Activity (
  activity_id       INT UNSIGNED  NOT NULL AUTO_INCREMENT,
  location_id       INT UNSIGNED  NOT NULL,
  added_by          INT UNSIGNED  NOT NULL,
  title             VARCHAR(150)  NOT NULL,
  description       TEXT          NULL,
  cost_per_person   DECIMAL(8,2)  NOT NULL DEFAULT 0.00,
  duration_minutes  SMALLINT UNSIGNED NULL,
  is_indoor         BOOLEAN       NOT NULL DEFAULT FALSE,
  PRIMARY KEY (activity_id),
  KEY idx_activity_location (location_id),
  KEY idx_activity_cost (cost_per_person),
  CONSTRAINT chk_activity_cost CHECK (cost_per_person >= 0),
  CONSTRAINT chk_activity_duration CHECK (duration_minutes IS NULL OR duration_minutes > 0),
  CONSTRAINT fk_activity_location FOREIGN KEY (location_id)
    REFERENCES Location (location_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_activity_added_by FOREIGN KEY (added_by)
    REFERENCES Users (user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

-- 5. Junction table: Activity <-> Category (many-to-many) -------------------

CREATE TABLE Activity_Category (
  activity_id INT UNSIGNED NOT NULL,
  category_id INT UNSIGNED NOT NULL,
  PRIMARY KEY (activity_id, category_id),
  KEY idx_ac_category (category_id),
  CONSTRAINT fk_ac_activity FOREIGN KEY (activity_id)
    REFERENCES Activity (activity_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_ac_category FOREIGN KEY (category_id)
    REFERENCES Category (category_id) ON DELETE CASCADE ON UPDATE CASCADE
);

-- 6. Outing: the group is derived through Activity.group_id, not stored here -

CREATE TABLE Outing (
    outing_id      INT UNSIGNED NOT NULL AUTO_INCREMENT,
    group_id          INT UNSIGNED  NOT NULL,
    activity_id    INT UNSIGNED NOT NULL,
    scheduled_date DATE         NOT NULL,
    status         ENUM('planned','done','cancelled') NOT NULL DEFAULT 'planned',
    PRIMARY KEY (outing_id),
    KEY idx_activity_group (group_id),
    UNIQUE KEY uq_outing_activity_date (activity_id, scheduled_date),
    CONSTRAINT fk_activity_group FOREIGN KEY (group_id)
        REFERENCES Social_Group (group_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_outing_activity FOREIGN KEY (activity_id)
        REFERENCES Activity (activity_id) ON DELETE CASCADE ON UPDATE CASCADE
);

-- Create Events and Triggers to update Outing status ------------------------

DELIMITER $$
CREATE TRIGGER trg_outing_no_past_planned
BEFORE INSERT ON Outing
FOR EACH ROW
BEGIN
  IF NEW.status = 'planned' AND NEW.scheduled_date < CURDATE() THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Cannot schedule a planned outing in the past';
  END IF;
END$$
DELIMITER ;

CREATE EVENT IF NOT EXISTS ev_complete_past_outings
ON SCHEDULE EVERY 1 DAY
STARTS (CURRENT_DATE + INTERVAL 1 DAY + INTERVAL 5 MINUTE)
COMMENT 'Mark planned outings as done once their date has passed'
DO
  UPDATE Outing SET status = 'done'
  WHERE status = 'planned' AND scheduled_date < CURDATE();

-- Create indexes for performance ------------------------------------------------

-- Group page and groups-list count both filter on status, then date.
CREATE INDEX idx_outing_status_date ON Outing (status, scheduled_date);

-- Finder filter: "activities in <city>".
CREATE INDEX idx_location_city ON Location (city);

-- Lookups by activity name.
CREATE INDEX idx_activity_title ON Activity (title);

-- Create view for common query -------------------------------------------------

CREATE VIEW v_outing_details AS
SELECT o.outing_id, o.scheduled_date, o.status,
       a.activity_id, o.group_id, a.title, a.cost_per_person,
       l.name AS location, l.city
FROM Outing o
JOIN Activity a ON a.activity_id = o.activity_id
JOIN Location l ON l.location_id = a.location_id;