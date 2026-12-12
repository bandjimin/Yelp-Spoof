-- YelpSpoof: sample data
-- Run AFTER schema.sql. Insert order follows foreign-key dependencies.
-- Addresses, prices, and coordinates are sample values; replace with real ones if you like.

USE YelpSpoof;

-- 1. Users ------------------------------------------------------------------
INSERT INTO Users (user_id, username, email, created_at) VALUES
  (1, 'Ben',     'ben@example.com',     '2026-10-01 09:00:00'),
  (2, 'Jeffrey', 'jeffrey@example.com', '2026-10-01 09:15:00'),
  (3, 'Jake',    'jake@example.com',    '2026-10-20 18:30:00'),
  (4, 'Maria',   'maria@example.com',   '2026-10-02 12:00:00'),
  (5, 'Sam',     'sam@example.com',     '2026-10-03 16:45:00');

-- 2. Location ---------------------------------------------------------------
INSERT INTO Location (location_id, name, address, city, state, latitude, longitude) VALUES
  (1, 'Sky Zone',        '100 Sample Blvd', 'Brea',             'CA', 33.916700, -117.900000),
  (2, 'Ice Palace',      '200 Sample Ave',  'Aliso Viejo',      'CA', 33.567600, -117.725600),
  (3, 'Sunset Bowl',     '300 Sample St',   'Anaheim',          'CA', 33.836600, -117.914300),
  (4, 'Pier Park',       '400 Sample Way',  'Huntington Beach', 'CA', 33.660300, -117.999800);

-- 3. Category ---------------------------------------------------------------
INSERT INTO Category (category_id, name) VALUES
  (1, 'Sports'),
  (2, 'Food'),
  (3, 'Music'),
  (4, 'Outdoors'),
  (5, 'Faith'),
  (6, 'Family');

-- 4. Social_Group -----------------------------------------------------------
INSERT INTO Social_Group (group_id, name, created_by, created_at) VALUES
  (1, 'Weekend Crew',       1, '2026-10-05 10:00:00'),
  (2, 'Family Fun',         4, '2026-10-06 11:00:00'),
  (3, 'Church Youth Group', 5, '2026-10-07 19:00:00');

-- 5. Group_Member -----------------------------------------------------------
INSERT INTO Group_Member (group_id, user_id, role, joined_at) VALUES
  (1, 1, 'admin',  '2026-10-05 10:00:00'),
  (1, 2, 'member', '2026-10-05 10:30:00'),
  (1, 3, 'member', '2026-11-01 08:00:00'),
  (2, 4, 'admin',  '2026-10-06 11:00:00'),
  (2, 5, 'member', '2026-10-06 12:00:00'),
  (2, 1, 'member', '2026-10-10 14:00:00'),
  (3, 5, 'admin',  '2026-10-07 19:00:00'),
  (3, 3, 'member', '2026-10-21 17:00:00'),
  (3, 2, 'member', '2026-10-22 17:30:00');

-- 6. Activity ---------------------------------------------------------------
INSERT INTO Activity
  (activity_id, location_id, added_by, title, description, cost_per_person, duration_minutes, is_indoor) VALUES
  (1, 1, 1, 'Brea Sky Zone',             'Indoor trampoline park.',               25.00,  90, TRUE),
  (2, 2, 2, 'Aliso Viejo Ice Palace',    'Public ice skating session.',           18.00, 120, TRUE),
  (3, 3, 3, 'Sunset Bowling Night',      'Bowling with shoe rental included.',    15.00, 120, TRUE),
  (4, 4, 4, 'Pier Picnic and Volleyball','Bring food, sand volleyball nearby.',    8.00, 180, FALSE),
  (5, 2, 4, 'Family Ice Skating',        'Skating afternoon for all ages.',       18.00, 120, TRUE),
  (6, 3, 5, 'Youth Bowling Social',      'Youth group bowling and snacks.',       12.00, 150, TRUE);

-- 7. Activity_Category ------------------------------------------------------
INSERT INTO Activity_Category (activity_id, category_id) VALUES
  (1, 1), (1, 6),
  (2, 1),
  (3, 1),
  (4, 4), (4, 2), (4, 1),
  (5, 1), (5, 6),
  (6, 5), (6, 1);

-- 8. Outing -----------------------------------------------------------------
INSERT INTO Outing (outing_id, group_id, activity_id, scheduled_date, status) VALUES
  (1,  1, 1, CURDATE() - INTERVAL 1 WEEK, 'done'),
  (2, 1, 2, CURDATE() + INTERVAL 1 WEEK, 'planned'),
  (3, 1, 3, CURDATE() - INTERVAL 2 WEEK, 'done'),
  (4, 2, 4, CURDATE() - INTERVAL 1 WEEK, 'done'),
  (5, 3, 6, CURDATE() - INTERVAL 2 WEEK, 'planned'),
  (6, 2, 5, CURDATE() - INTERVAL 1 DAY, 'cancelled');

