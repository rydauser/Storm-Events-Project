-- =============================================================================
-- schema.sql -- NOAA Storm Events database (SQLite)
--
-- Design in one sentence: every fact is stored once, in the table for the
-- thing it describes (a state, an event type, a forecast zone, an episode, an
-- event, a person who died), and tables point at each other with foreign keys.
--
-- Tables are created PARENTS FIRST so each foreign key refers to a table that
-- already exists. Load them in the same order.
-- =============================================================================

PRAGMA foreign_keys = ON;

-- ---- Lookup table 1: states and other "areas" -------------------------------
-- NOAA's STATE column holds more than states: territories and bodies of water
-- (LAKE ERIE, GULF OF MEXICO ...). We keep them all and label each one with
-- area_type so analyses can filter (e.g. WHERE area_type = 'state').
CREATE TABLE states (
  state_id    INTEGER PRIMARY KEY,           -- surrogate key (small integer, fast joins)
  state_name  TEXT    NOT NULL UNIQUE,       -- e.g. 'CONNECTICUT', 'LAKE ERIE'
  state_code  TEXT    NOT NULL UNIQUE,       -- NWS 2-letter code, e.g. 'CT', 'LE'
  state_fips  INTEGER NOT NULL,              -- FIPS code as published by NOAA
  area_type   TEXT    NOT NULL               -- 'state' | 'district' | 'territory' | 'water'
);

-- ---- Lookup table 2: event types --------------------------------------------
-- 'Hail', 'Tornado', 'Marine Thunderstorm Wind' ... (about 50 values) repeated
-- hundreds of thousands of times in the raw file. Stored once here.
CREATE TABLE event_types (
  event_type_id   INTEGER PRIMARY KEY,
  event_type_name TEXT NOT NULL UNIQUE
);

-- ---- Lookup table 3: NWS forecast zones / counties (from ugc_areas.csv) -----
-- One row per county or forecast zone. Gives each event a standard place to
-- point at, plus the zone's time zone, which we use to repair missing event
-- time zones and to cross-check the recorded ones.
CREATE TABLE zones (
  zone_id          INTEGER PRIMARY KEY,
  state_id         INTEGER NOT NULL,
  ugc_type         TEXT    NOT NULL,         -- 'County' | 'Zone' | 'MarineZone'
  zone_fips        INTEGER NOT NULL,         -- county FIPS or zone number within the state/area
  zone_name        TEXT    NOT NULL,
  wfo              TEXT,                     -- responsible NWS Weather Forecast Office
  timezone_abbr    TEXT,                     -- standard-time abbreviation, e.g. 'EST'
  std_utc_offset   INTEGER,                  -- that abbreviation as hours from UTC, e.g. -5
  FOREIGN KEY (state_id) REFERENCES states(state_id),
  UNIQUE (state_id, ugc_type, zone_fips)     -- one row per real-world zone
);

-- ---- Episodes ---------------------------------------------------------------
-- An episode is a larger weather situation (e.g. a storm system) that contains
-- many events. In the raw file the state, forecast office and the long
-- EPISODE_NARRATIVE text are repeated on EVERY event row of the episode, which
-- is the redundancy normalization removes. Each episode lies in exactly one
-- state and has one office (verified in the data), so they live here.
CREATE TABLE episodes (
  episode_id         INTEGER PRIMARY KEY,
  state_id           INTEGER NOT NULL,
  wfo                TEXT,
  episode_narrative  TEXT,
  FOREIGN KEY (state_id) REFERENCES states(state_id)
);

-- ---- Events -----------------------------------------------------------------
-- One row per reported storm event. Text categories are replaced by IDs.
-- zone_id is allowed to be NULL: a handful of events name a zone that is not in
-- ugc_areas.csv and we do not want to throw those events away.
CREATE TABLE events (
  event_id           INTEGER PRIMARY KEY,
  episode_id         INTEGER NOT NULL,
  event_type_id      INTEGER NOT NULL,
  zone_id            INTEGER,
  cz_type            TEXT,                   -- 'C' county, 'Z' zone (as NOAA coded it)
  cz_fips            INTEGER,
  cz_name            TEXT,
  begin_date_time    TEXT,                   -- local clock time, ISO 8601: 'YYYY-MM-DD HH:MM:SS'
  end_date_time      TEXT,
  utc_offset_hours   INTEGER NOT NULL,       -- cleaned CZ_TIMEZONE, e.g. -6 for CST
  begin_utc          TEXT,                   -- same instant in UTC (sortable across zones)
  end_utc            TEXT,
  injuries_direct    INTEGER,
  injuries_indirect  INTEGER,
  deaths_direct      INTEGER,
  deaths_indirect    INTEGER,
  damage_property    REAL,                   -- US dollars; NULL = no estimate recorded
  damage_crops       REAL,                   -- US dollars; NULL = no estimate recorded
  source             TEXT,
  magnitude          REAL,
  magnitude_type     TEXT,
  flood_cause        TEXT,
  tor_f_scale        TEXT,
  tor_length         REAL,
  tor_width          REAL,
  begin_lat          REAL,
  begin_lon          REAL,
  end_lat            REAL,
  end_lon            REAL,
  event_narrative    TEXT,
  FOREIGN KEY (episode_id)    REFERENCES episodes(episode_id),
  FOREIGN KEY (event_type_id) REFERENCES event_types(event_type_id),
  FOREIGN KEY (zone_id)       REFERENCES zones(zone_id)
);

-- ---- Fatalities -------------------------------------------------------------
-- One row per person who died (from NOAA's separate fatalities file). One event
-- can have many fatalities, so this is a true one-to-many child of events.
CREATE TABLE fatalities (
  fatality_id        INTEGER PRIMARY KEY,    -- NOAA's own ID
  event_id           INTEGER NOT NULL,
  fatality_type      TEXT,                   -- 'D' direct | 'I' indirect
  fatality_date      TEXT,                   -- ISO 8601 local time
  fatality_age       INTEGER,
  fatality_sex       TEXT,                   -- 'M' | 'F' | NULL if unknown
  fatality_location  TEXT,                   -- e.g. 'MH' mobile home, 'OU' outside
  FOREIGN KEY (event_id) REFERENCES events(event_id)
);

-- ---- Indexes ----------------------------------------------------------------
-- SQLite does not automatically index foreign-key columns. These make the
-- joins and time filters used in the report fast.
CREATE INDEX idx_events_episode ON events(episode_id);
CREATE INDEX idx_events_type    ON events(event_type_id);
CREATE INDEX idx_events_zone    ON events(zone_id);
CREATE INDEX idx_events_begin   ON events(begin_utc);
CREATE INDEX idx_fatal_event    ON fatalities(event_id);
