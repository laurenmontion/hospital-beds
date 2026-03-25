# This was done collaboratively by Group 9

if (!require(DBI)) install.packages("DBI", dependencies = TRUE)
if (!require(RSQLite)) install.packages("RSQLite", dependencies = TRUE)

library(DBI)
library(RSQLite)

db_file <- "hospital-beds.sqlitedb"

# removes old files
if (file.exists(db_file)) {
  file.remove(db_file)
}

con <- dbConnect(SQLite(), dbname = db_file)
dbExecute(con, "PRAGMA foreign_keys = ON;")

# facility table
dbExecute(con, "
  CREATE TABLE FACILITY (
    IMSID TEXT PRIMARY KEY,
    NAME TEXT,
    TTL_LICENSED INTEGER,
    TTL_CENSUS INTEGER,
    TTL_STAFFED INTEGER
  );
")

# bed categories table
dbExecute(con, "
  CREATE TABLE BED_CATEGORIES (
    CATID INTEGER PRIMARY KEY,
    CATEGORY TEXT UNIQUE,
    DESCR TEXT
  );
")

dbExecute(con, "
  CREATE TABLE BED_FACTS (
    IMSID TEXT,
    CATID INTEGER,
    LICENSED INTEGER,
    CENSUS INTEGER,
    STAFFED INTEGER,
    PRIMARY KEY (IMSID, CATID),
    FOREIGN KEY (IMSID) REFERENCES FACILITY(IMSID),
    FOREIGN KEY (CATID) REFERENCES BED_CATEGORIES(CATID)
  );
")

dbDisconnect(con)

