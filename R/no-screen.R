library(parallel)
library(jsonlite)

ncores <- 100

emews_root <- Sys.getenv("EMEWS_PROJECT_ROOT")
R_DIR <- Sys.getenv("R_DIR")

LCSmodel_noscrn <- function(d, k, birth, state, input_prefix, results_d, sex) {
  source(paste0(R_DIR, "/global_lungrads.R"))
  source(paste0(R_DIR, "/histology.R"))
  source(paste0(R_DIR, "/LCSpecMortality.R"))
  source(paste0(R_DIR, "/lifetable.R"))
  source(paste0(R_DIR, "/TSCE_formulas_updated.R"))

  age<-45
  seed0<-birth*1e6+as.numeric(k)*1e5+1234567

  out1<-NULL
  inp<-as.matrix(read.table(file=paste0(input_prefix,k,".txt",sep=""),header=FALSE,sep=';',fill=TRUE,col.names=1:206)) #

  inp<-inp[inp[,6]>age|inp[,6]==-999,]
  inp<-inp[!inp[,4]==0,] #Remove the subjects with smoking initiation at age 0
  N<-nrow(inp)

  # initiating output matrix of the no screening arm
  #######################################################################
  #                           No screening arm                          #
  #######################################################################
  for (i in 1:N){#1:N
    seed0<-seed0+1  
    output1<-NULL
    output1<-lifetable(inp[i,],age,d,seed0)
    #lifetable return:
    #sex, LCAge, dthAge_LC, dthAge_OC, dthAge, LCType, LCStage, burden, baseline lc prob, list(PST[1:6]), list(pky),list(curryearsquit)
    out1<-rbind(out1, as.numeric(unlist(output1[1:12])))
  }
  write.csv(out1,file=paste0(results_d, "/SQ_NoScr_", sex, "_mod_", state, "_", birth, "_",
                             k,".csv"), row.names = F)
}

create_mod_init <- function(birth, init_f, out_f)  {
  auxrt<-read.csv(paste0(R_DIR, "/", init_f),header=T)
  init_mod<-as.numeric(auxrt$Coeff[auxrt$BY==birth])
  write.csv(init_mod, file=out_f, row.names=F)
}

run <- function(year, state, input_prefix, results_d, sex) {
  instance_d <- paste0(Sys.getenv("TURBINE_OUTPUT"), "/instances/", state, "/", year)

  if (sex == "FEM") {
    mod_init_ff <- paste0(instance_d, "/mod_init_f.csv")
    create_mod_init(year, "USFEM-biradj-init-mod.csv", mod_init_ff)
    Sys.setenv(MOD_INIT_FF= mod_init_ff)
  } else {
    mod_init_mf <- paste0(instance_d, "/mod_init_m.csv")
    create_mod_init(year, "USM-biradj-init-mod.csv", mod_init_mf)
    Sys.setenv(MOD_INIT_MF = mod_init_mf)
  }

  # LCSmodel_noscrn(k="00", d=1, birth=year, state=state, input_prefix=input_prefix, results_d=results_d, sex=sex)

  cl <- makeCluster(ncores, type="FORK")
  clusterMap(cl, LCSmodel_noscrn,k=c(paste0("0",0:9),paste0(10:99)),MoreArgs = list(d=1, birth=year, state=state, input_prefix=input_prefix,
              results_d=results_d, sex=sex))
  
  stopCluster(cl)
}

args <- commandArgs(trailingOnly=T)
kwargs <- jsonlite::fromJSON(args[1])
# print(kwargs)
r <- run(kwargs$year, kwargs$state, kwargs$input_file_prefix, kwargs$results, kwargs$sex)