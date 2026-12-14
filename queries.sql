-- =============================================================================
-- queries.sql -- Questions answered from storm_events.sqlite
--
-- Run standalone:  sqlite3 storm_events.sqlite < queries.sql
-- (Storm_Events_Project.qmd also runs every SELECT below and shows the results.)
--
-- Each query is preceded by a comment "-- Qn:" stating the question it answers.
-- Techniques used: JOIN (Q1, Q2, Q4, Q5, Q6, Q7, Q8), GROUP BY (Q1-Q3, Q5-Q8),
-- HAVING (Q5), subquery (Q4), date functions (Q3, Q8).
-- =============================================================================

-- Q1: Which event types are responsible for the most recorded fatalities?
SELECT t.event_type_name AS event_type,
       COUNT(*)          AS fatalities
FROM fatalities f
JOIN events e      ON e.event_id      = f.event_id
JOIN event_types t ON t.event_type_id = e.event_type_id
GROUP BY t.event_type_name
ORDER BY fatalities DESC
LIMIT 10;

-- Q2: Which 10 states had the largest total property damage (in dollars)? (land states only, events with no damage estimate are ignored by SUM)
SELECT s.state_name,
       COUNT(*)                  AS events,
       SUM(e.damage_property)    AS total_property_damage
FROM events e
JOIN episodes ep ON ep.episode_id = e.episode_id
JOIN states s    ON s.state_id    = ep.state_id
WHERE s.area_type = 'state'
GROUP BY s.state_name
ORDER BY total_property_damage DESC
LIMIT 10;

-- Q3: How many events were reported in each year?
SELECT substr(begin_date_time, 1, 4) AS year,
       COUNT(*)                      AS events
FROM events
GROUP BY year
ORDER BY year;

-- Q4: Which individual events caused more property damage than the average damaging event? (subquery computes the average of events with a positive estimate)
SELECT e.event_id,
       t.event_type_name AS event_type,
       e.begin_date_time,
       e.damage_property
FROM events e
JOIN event_types t ON t.event_type_id = e.event_type_id
WHERE e.damage_property > (SELECT AVG(damage_property)
                           FROM events
                           WHERE damage_property > 0)
ORDER BY e.damage_property DESC
LIMIT 10;

-- Q5: Which states had more than 100 tornadoes, and how many people did those tornadoes kill directly?
SELECT s.state_name,
       COUNT(*)                 AS tornadoes,
       SUM(e.deaths_direct)     AS direct_deaths
FROM events e
JOIN event_types t ON t.event_type_id = e.event_type_id
JOIN episodes ep   ON ep.episode_id   = e.episode_id
JOIN states s      ON s.state_id      = ep.state_id
WHERE t.event_type_name = 'Tornado'
GROUP BY s.state_name
HAVING COUNT(*) > 100
ORDER BY tornadoes DESC;

-- Q6: What is the age profile of storm fatalities by sex? (rows with unknown sex or age are excluded)
SELECT fatality_sex                 AS sex,
       COUNT(*)                     AS fatalities,
       ROUND(AVG(fatality_age), 1)  AS mean_age,
       MIN(fatality_age)            AS youngest,
       MAX(fatality_age)            AS oldest
FROM fatalities
WHERE fatality_sex IS NOT NULL
  AND fatality_age IS NOT NULL
GROUP BY fatality_sex;

-- Q7: Which 10 episodes (storm systems) contained the most individual events, and where were they?
SELECT ep.episode_id,
       s.state_name,
       COUNT(*)               AS events_in_episode,
       MIN(e.begin_date_time) AS first_event
FROM episodes ep
JOIN events e ON e.episode_id = ep.episode_id
JOIN states s ON s.state_id   = ep.state_id
GROUP BY ep.episode_id, s.state_name
ORDER BY events_in_episode DESC
LIMIT 10;

-- Q8: In which months of the year do tornadoes occur most often?
SELECT strftime('%m', e.begin_date_time) AS month,
       COUNT(*)                          AS tornadoes
FROM events e
JOIN event_types t ON t.event_type_id = e.event_type_id
WHERE t.event_type_name = 'Tornado'
GROUP BY month
ORDER BY month;

-- =============================================================================
-- INDEX DEMONSTRATION
-- The report runs this section from R. These are not SELECT queries so the
-- report skips them here. Run in the sqlite3 shell to see the plans yourself.
--
-- Question the plans are for: all events in one state. The state lives on the
-- episode, so the query joins episodes to events.
-- =============================================================================

-- Start without the index (safe to re-run)
DROP INDEX IF EXISTS idx_episodes_state;

-- PLAN BEFORE: expect a full scan (SCAN) of a table
EXPLAIN QUERY PLAN
SELECT e.event_id
FROM episodes ep
JOIN events e ON e.episode_id = ep.episode_id
WHERE ep.state_id = 7;

-- Index 1: finds all episodes in a state without reading every episode
CREATE INDEX idx_episodes_state ON episodes(state_id);

-- PLAN AFTER: expect SEARCH ... USING INDEX idx_episodes_state
EXPLAIN QUERY PLAN
SELECT e.event_id
FROM episodes ep
JOIN events e ON e.episode_id = ep.episode_id
WHERE ep.state_id = 7;

-- Index 2: speeds up ranking and filtering by damage (Q4 and similar queries)
CREATE INDEX IF NOT EXISTS idx_events_damage ON events(damage_property);

-- Index 3: case-insensitive county/zone name lookups (used by find_events in the report)
CREATE INDEX IF NOT EXISTS idx_events_cz_name ON events(cz_name COLLATE NOCASE);
