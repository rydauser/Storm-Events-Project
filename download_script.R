#!/usr/bin/env Rscript
# =============================================================================
# download script  --  Download NOAA Storm Events bulk CSV files
#
# Run from the PROJECT ROOT:   Rscript 01_download.R
#
# What it does
#   1. Reads NOAA's public directory listing to find which files exist.
#   2. For each chosen year and each file type (details, fatalities) it picks
#      the NEWEST version of the file (highest creation date).
#   3. Downloads any file we do not already have into Data/raw/.
#   4. Writes download_log.csv: exactly which file versions were downloaded.
#
# Why it works this way
#   NOAA file names embed a creation date, e.g.
#       StormEvents_details-ftp_v1.0_d2007_c20250520.csv.gz
#   NOAA re-issues a year's file when it revises the data, and the "_c" date
#   changes. If we hard-coded that name, the script would break (or silently
#   fetch stale data). So we hard-code only the YEARS, ask NOAA what is
#   currently published, and discover the full name at run time.
# =============================================================================

# Configuration
YEARS     <- 2007:2013                       # The only thing that would need to be edited
TYPES     <- c("details", "fatalities")      # events file + fatalities file
BASE_URL  <- "https://www.ncei.noaa.gov/pub/data/swdi/stormevents/csvfiles/"
RAW_DIR   <- file.path("Data", "raw")        # git-ignored (raw data stays out of the repo)
LOG_FILE  <- "download_log.csv"              # committed (it is small and documents versions)

options(timeout = 600)                       # add timeout in case file takes too long to download
dir.create(RAW_DIR, recursive = TRUE, showWarnings = FALSE)

# 1.Ask NOAA what files exist
# The URL is an Apache "directory index" page: plain HTML with one link per file.
# We read it as text and pull out the file names with a regular expression, so
# no extra packages are needed (important for running on the department server).
message("Reading NOAA directory listing ...")
listing <- tryCatch(
  readLines(BASE_URL, warn = FALSE),
  error = function(e) stop("Could not reach NOAA at ", BASE_URL, "\n",
                           "Check your internet connection. Original error: ",
                           conditionMessage(e), call. = FALSE)
)

# Pattern pieces:  type = details|fatalities|locations, d = data year,
  #c = creation date of this version of the file.
pattern <- "StormEvents_(details|fatalities|locations)-ftp_v1\\.0_d(\\d{4})_c(\\d{8})\\.csv\\.gz"
hits    <- unique(unlist(regmatches(listing, gregexpr(pattern, listing))))
stopifnot("No Storm Events files found in the NOAA listing (page layout may have changed)" =
            length(hits) > 0)

# Turn the file names into data frame: one row per published file.
parts <- regmatches(hits, regexec(pattern, hits))
available <- data.frame(
  file   = hits,
  type   = vapply(parts, `[`, character(1), 2),
  year   = as.integer(vapply(parts, `[`, character(1), 3)),
  c_date = vapply(parts, `[`, character(1), 4),
  stringsAsFactors = FALSE
)

# 2.Choose the newest version for each (type, year)
wanted <- available[available$type %in% TYPES & available$year %in% YEARS, ]

# If NOAA ever lists two versions of the same year, keep the one with the
# latest creation date. The dates are YYYYMMDD strings, which sort correctly.
wanted <- wanted[order(wanted$type, wanted$year, wanted$c_date, decreasing = TRUE), ]
wanted <- wanted[!duplicated(wanted[, c("type", "year")]), ]
wanted <- wanted[order(wanted$type, wanted$year), ]

# Fail loudly if a requested year/type is not published, rather than carrying
# on with a partial data set that would quietly change every later result.
expected <- expand.grid(type = TYPES, year = YEARS, stringsAsFactors = FALSE)
missing  <- merge(expected, wanted, by = c("type", "year"), all.x = TRUE)
missing  <- missing[is.na(missing$file), ]
stopifnot("Some requested years/types are not on the NOAA server" = nrow(missing) == 0)

# 3. Download (skipping files we already have)
wanted$url  <- paste0(BASE_URL, wanted$file)
wanted$path <- file.path(RAW_DIR, wanted$file)

# download.file() can fail on a flaky connection, so retry a few times.
download_with_retry <- function(url, dest, tries = 3) {
  for (i in seq_len(tries)) {
    ok <- tryCatch({
      download.file(url, dest, mode = "wb", quiet = TRUE)   # "wb" = binary; required on Windows for .gz
      TRUE
    }, error = function(e) FALSE, warning = function(w) FALSE)
    if (ok && file.exists(dest) && file.size(dest) > 0) return(TRUE)
    message("  attempt ", i, " failed for ", basename(url))
    Sys.sleep(2 * i)                                         # wait a little longer each time
  }
  FALSE
}

wanted$downloaded_at_utc <- NA_character_
for (i in seq_len(nrow(wanted))) {
  # Because the creation date is part of the file name, "same name" means
  # "same version". A revised file has a NEW name and so is downloaded again.
  if (file.exists(wanted$path[i]) && file.size(wanted$path[i]) > 0) {
    message("Already have ", wanted$file[i])
    next
  }
  message("Downloading ", wanted$file[i], " ...")
  ok <- download_with_retry(wanted$url[i], wanted$path[i])
  stopifnot("Download failed after 3 attempts (see file name above)" = ok)
  wanted$downloaded_at_utc[i] <- format(Sys.time(), "%Y-%m-%d %H:%M:%S", tz = "UTC")
}

# 4. Remove OLD versions of the same year/type
# If NOAA revised a year since the last run, the old file is still in Data/raw/.
# The cleaning script reads every matching file, so a stale copy would load
# duplicates. Delete any local file for these years/types that is not current.
local_files <- list.files(RAW_DIR, pattern = "^StormEvents_.*\\.csv\\.gz$")
stale <- setdiff(local_files, wanted$file)
if (length(stale) > 0) {
  message("Removing superseded files: ", paste(stale, collapse = ", "))
  file.remove(file.path(RAW_DIR, stale))
}

# 5.Record which versions we have
# size_bytes and md5 let a grader (or future you) confirm the files are
# byte-for-byte what was used. downloaded_at_utc is NA for files that were
# already present from an earlier run.
wanted$size_bytes <- file.size(wanted$path)
wanted$md5        <- unname(tools::md5sum(wanted$path))

log <- wanted[, c("type", "year", "file", "c_date", "url",
                  "size_bytes", "md5", "downloaded_at_utc")]
write.csv(log, LOG_FILE, row.names = FALSE)
message("\nDone. ", nrow(log), " files in ", RAW_DIR, ". Version log written to ", LOG_FILE)
print(log[, c("type", "year", "c_date", "size_bytes")], row.names = FALSE)

