# This was done collaboratively by Group 9

if (!require(DBI)) install.packages("DBI", dependencies = TRUE)
if (!require(RSQLite)) install.packages("RSQLite", dependencies = TRUE)
if (!require(XML)) install.packages("XML", dependencies = TRUE)
if (!require(httr)) install.packages("httr", dependencies = TRUE)
if (!require(tidyverse)) install.packages("tidyverse", dependencies = TRUE)

library(DBI)
library(RSQLite)
library(XML)
library(httr)
library(tidyverse) 

# Load db file from part 1
db_file <- "hospital-beds.sqlitedb"
con <- dbConnect(SQLite(), dbname = db_file)
dbExecute(con, "PRAGMA foreign_keys = ON;")

# Get list of header names for each db table
all_tables <- dbListTables(con)
for (table_name in all_tables) {
  # Pull the existing data from the database and name the col list the table name
  # We know we can just open the code from part 1 to check, but this seemed less
  # Hard coded
  table_data <- dbListFields(con, table_name)
  assign(paste0(table_name, "_cols"), table_data, envir = .GlobalEnv)
} 


# Load XML
# We were running into issues with the xml link not being read, I used this solution
# https://forum.posit.co/t/error-when-parse-an-url-of-xml/136853/2
xmlURI <- "https://s3.us-east-2.amazonaws.com/artificium.us/datasets/HospitalBeds.xml"
raw_data <- GET(xmlURI, config = timeout(300))
xml_text <- rawToChar(raw_data$content)
xmlDOM <- xmlParse(xml_text)

# Select all hospital nodes
hosp_nodes <- getNodeSet(xmlDOM, "//hospital")

full_list <- list()
# Extract all information from xml
for (hosp_node in hosp_nodes) {
  ims_org_id <- xmlAttrs(hosp_node)["ims-org-id"]
  h_name <- xpathSApply(hosp_node, "name", xmlValue)
  
  beds_nodes <- getNodeSet(hosp_node, "./beds")
  for (beds_node in beds_nodes) {
    cluster_id <- xmlAttrs(beds_node)["cluster-id"]
    beds_children <- xmlChildren(beds_node)
    
    bed_nodes <- getNodeSet(beds_node, "./bed")
    for (bed_node in bed_nodes) { 
      type <- xmlAttrs(bed_node)["type"]
      desc <- xmlAttrs(bed_node)["desc"]
      ttl_licensed <- xpathSApply(bed_node, "ttl-licensed", xmlValue)
      ttl_census <- xpathSApply(bed_node, "ttl-census", xmlValue)
      ttl_staff <- xpathSApply(bed_node, "ttl-staffed", xmlValue)
      current_list <- list(IMSID = as.character(ims_org_id), 
                           NAME = as.character(h_name), 
                           CLUSTER = as.character(type), 
                           CATEGORY = as.character(type),
                           DESCR = as.character(desc), 
                           LICENSED = as.numeric(gsub("[^0-9.]", "", ttl_licensed)), 
                           CENSUS = as.numeric(gsub("[^0-9.]", "", ttl_census)), 
                           STAFFED = as.numeric(gsub("[^0-9.]", "", ttl_staff)))
      full_list[[length(full_list) + 1]] <- current_list
    }}} 

full_df <- bind_rows(full_list)

FACILITY <- full_df %>%
  group_by(IMSID) %>%
  mutate(TTL_LICENSED = sum(LICENSED),
         TTL_CENSUS = sum(CENSUS),
         TTL_STAFFED = sum(STAFFED)) %>%
  ungroup() %>%
  select(IMSID, NAME, TTL_LICENSED, TTL_CENSUS, TTL_STAFFED) %>%
  # Unique function has not been working across Catarina's projects
  distinct(IMSID, .keep_all = TRUE) 

BED_CATEGORIES <- full_df %>%
  select(CATEGORY, DESCR) %>%
  # Unique function has not been working across Catarina's projects
  distinct(CATEGORY, .keep_all = TRUE) %>%
  mutate(CATID = row_number())
  
BED_FACTS <- full_df %>% 
  left_join(BED_CATEGORIES, by = c("CATEGORY", "DESCR")) %>%
  select(IMSID, CATID, LICENSED, CENSUS, STAFFED)

# Load the tables into db
dbWriteTable(con, "FACILITY", FACILITY, overwrite = FALSE, append = TRUE, row.names = FALSE)
dbWriteTable(con, "BED_CATEGORIES", BED_CATEGORIES, overwrite = FALSE, append = TRUE, row.names = FALSE)
dbWriteTable(con, "BED_FACTS", BED_FACTS, overwrite = FALSE, append = TRUE, row.names = FALSE)
 
dbDisconnect(con)
