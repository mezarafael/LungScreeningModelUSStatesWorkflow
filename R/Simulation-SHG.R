## Simulate smoking histories using R wrapper - SHGv6.3.5

rm(list = ls())

library(SmokingHistoryGenerator)
library(data.table)
library(stringr) # For string manipulation

run <- function(input_data_folder, output_folder) {

  shg <- new(SHGInterface)

  ### Setting for the folder that contains input tables and input tables file names for Texas

  shg$input_data_folder<-input_data_folder
  shg$initiation_filename<-"smoking/initiation.csv"  # SHG_initiation_TX_121024.txt"
  shg$cessation_filename<-"smoking/cessation.csv"
  shg$cpd_filename<-"smoking/cpd.csv"
  shg$mortality_filename<-"mortality/ocm-excl-lung-cancer.csv"


  ### Simulation of smoking histories
  N <- 10^6 # Individuals to simulate (REPEAT)
  byrs<-1925:2005

  # If you want to produce identical results as previous versions of shg-cli you must set the following properties:
  shg$rng_strategy <- "RngStream" 
  shg$rngstream_seed <- c(11111, 22222, 33333, 44444, 55555, 66666)
  shg$number_of_segments <- 10
  shg$num_threads <- as.integer(Sys.getenv("NUM_THREADS"))
  race<-0 # All races combined
  shg$cpd_format <- "legacy"

  savedir <- paste0(output_folder, "/")

  for (sex in c(0,1)){

    auxsex<-ifelse(sex==0,"AM","AFEM")

    for (i in byrs){
      start <- Sys.time()

      MT_SIM <- shg$runSimFromFixedValues(N, race, sex, i)
      filenm<-paste0(savedir,auxsex,".output_",i,".out")

      MT_SIM$race <- race
      MT_SIM$sex <- sex
      MT_SIM$birth_cohort <- i
      MT_SIM <- MT_SIM[, c(5, 6, 7, 1, 2, 3, 4)]

      dt.MT.SIM <- as.data.table(MT_SIM)
      # MT_SIM$cigarettes_per_day <- mapply(function(s, X) {
      #                     vals <- as.numeric(strsplit(s, ",\\s*")[[1]])
      #                     paste(as.vector(rbind(X + seq_along(vals) - 1L, vals)), collapse = ";")
      #                   }, MT_SIM$cigarettes_per_day, MT_SIM$smoking_initiation_age)
 
      result <- dt.MT.SIM[1:N,
                      str_replace_all(
                        str_remove_all(
                          str_remove_all(
                            str_remove_all(
                              cigarettes_per_day,
                              fixed("(")),
                            fixed(")")),
                          fixed(",")),
                        fixed(" "),";")]

      res <- cbind(MT_SIM[1:N,1:6],result)
      fwrite(res,filenm,sep = ";",row.names = FALSE,col.names = FALSE,quote = FALSE) 
      end <- Sys.time()
      duration <- difftime(end, start, units = "secs")
      print(paste0(i, ": ", duration, "s"))
    }
  }
}

args <- commandArgs(trailingOnly=T)
kwargs <- jsonlite::fromJSON(args[1])
r <- run(kwargs$input_data_directory, kwargs$output_directory)
