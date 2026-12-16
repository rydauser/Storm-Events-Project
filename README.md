Title: Storm Events Project



This project uses the NOAA data base to look at storm/ severe weather events from the years 2007-2013 as well as the ugc\_area.csv to examine different weather events and the impacts they had on different states.



\##To reproduce everything:



1. clone the repository

   1. git clone <repository url>
   2. cd <repository folder name>
2. Install all required R packages

   1. Rscript -e 'lib <- Sys.getenv("R\_LIBS\_USER"); dir.create(lib, recursive = TRUE, showWarnings = FALSE); install.packages(c("DBI","RSQLite","dplyr","readr","stringr","lubridate","purrr","janitor","ggplot2","scales","knitr","rmarkdown"), lib = lib, repos = "https://cloud.r-project.org")'
3. download the raw data

   1. run `download script.R`
4. Build database, run chekcs, reproduce report

   1. quarto render Storm\_Events\_Project.qmd
   2. This command, cleans data, creates `storm\_events.sqlite` from `schema.sql`, and runs the checks (stops with message if one fails), runs queries in `queries.sql` and writes the report to `Storm\_Events\_Project.HTML`



