Title: Storm Events Project



This project uses the NOAA data base to look at storm/ severe weather events from the years 2007-2013 as well as the ugc\_area.csv to examine different weather events and the impacts they had on different states.



\##To reproduce everything:



1. clone the repository

   1. git clone <repository url>
   2. cd <Storm-Events-Project>

2. Install all required R packages
   1. Rscript -e 'lib <- Sys.getenv("R\_LIBS\_USER"); dir.create(lib, recursive = TRUE, showWarnings = FALSE); install.packages(c("DBI","RSQLite","dplyr","readr","stringr","lubridate","purrr","janitor","ggplot2","scales","knitr","rmarkdown"), lib = lib, repos = "https://cloud.r-project.org")'

3. download the raw data

   1.`Rscript download script.R`

4. If need to install quarto run these steps (can skip if quarto already installed), note: don't do this in the project directory itself as it will add bloat to git.
	1.mkdir -p ~/opt ~/.local/bin
	2.curl -L -o /tmp/quarto.tar.gz https://quarto.org/download/latest/quarto-linux-amd64.tar.gz
	3.tar -C ~/opt -xzf /tmp/quarto.tar.gz
	4.rm /tmp/quarto.tar.gz
	5.ln -sf ~/opt/quarto-*/bin/quarto ~/.local/bin/quarto
	6.echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
	7.source ~/.bashrc
	8.quarto --version (should be 1.11.9)

5. Build database, run checks, reproduce report
   1. `quarto render Storm_Events_Project.qmd`
   2. This command, cleans data, creates `storm_events.sqlite` from `schema.sql`, and runs the checks (stops with message if one fails), runs queries in `queries.sql` and writes the report to `Storm_Events_Project.HTML`



