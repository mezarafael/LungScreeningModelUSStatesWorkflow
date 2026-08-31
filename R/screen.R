
library(parallel)

ncores <- 100
emews_root <- Sys.getenv("EMEWS_PROJECT_ROOT")
R_DIR <- Sys.getenv("R_DIR")

#######################################################################
#                           screening function                        #
#######################################################################
LCSmodel_scrn <- function(s, o, d, k, cessprob, coverage, birthcohort, scrstage,
                          scredage, scrpky, scrqt, TFyear, state, input_file_prefix,
                          results_d, uptake_file, sex) {  

  source(paste0(R_DIR, "/LCSpecMortality.R"))
  source(paste0(R_DIR, "/Michigan_OCmort_model_PLCO.R"))
  source(paste0(R_DIR, "/histology.R"))
  source(paste0(R_DIR, "/followup_new.R"))
  source(paste0(R_DIR, "/treatment.R"))
  source(paste0(R_DIR, "/lifetable.R"))
  source(paste0(R_DIR, "/screening.R"))
  source(paste0(R_DIR, "/screening_core.R"))
  source(paste0(R_DIR, "/screening_newages.R"))
  source(paste0(R_DIR, "/stage_pst.R"))
  source(paste0(R_DIR, "/global_lungrads.R"))
  source(paste0(R_DIR, "/TSCE_formulas_updated.R"))

  age=45

  if (sex == "FEM") {
    fsex = "AFEM"
  } else {
    fsex="AM"
  }
 
  seed1<-birthcohort*1e6+1234567
  seed1<-seed1+as.numeric(k)
  # TODO: set?
  #   set.seed(seed1)

  out2 = matrix(0,ncol = 90, nrow = 1, byrow = TRUE)
  fuy2 = matrix(0,ncol = 9*(scredage-scrstage+1), nrow = 1, byrow = TRUE)


  simTime=100
  # input_file_prefix: /global/cfs/cdirs/m5067/gsharing/LWG/50_states/tx/no_scrn_fem
  input_path <- input_file_prefix # paste0(input_file_prefix, "/", birthcohort)
  uptake <<- read.csv(uptake_file, header=T)
  # Rescaled uptake ramp per coverage tier, indexed by screening.R's n1 over
  # tarscrvec = c(18,28,50,100). Hoisted here because it depends only on the
  # coverage arm, not on the individual -- screening.R used to rebuild it per person.
  utrate_by_target <<- lapply(seq_len(4), function(n1)
    cbind(uptake[,1], round(uptake[,n1+1]/uptake[nrow(uptake),n1+1], 3)))

#  if(k>99){k1=k%%100} else {k1=k}
  
  #input parameter list for screening() function
  input2 = read.csv(paste0(input_path, "/SQ_NoScr_", sex, "_mod_", state, "_", birthcohort, "_", k,".csv"),header=T)
  input2 = cbind(input2[,1:9],0,input2[,10:ncol(input2)])

   N0<-ncol(input2)
   Nrow<-nrow(input2)

   tarscr<-as.numeric(uptake[37,2:4])
   # c(0.18,0.22) #Target screening uptake rate
   input2<-cbind(input2,matrix(0,Nrow,length(tarscr)+1))

   flagscr0<-NULL
   tmp0<-1:Nrow   
  
   for (j in 1:length(tarscr)){
   N0<-N0+1  
   scruptake<-ifelse(j==1,tarscr[j],tarscr[j]-tarscr[j-1])

   tmpflag<-sample(tmp0,round(scruptake*Nrow),replace = FALSE)   
   flagscr0<-c(flagscr0,tmpflag)
   input2[flagscr0,N0]<-1   
#   print(sum(input2[,N0]))
   tmp0<-tmp0[which(!tmp0 %in% flagscr0)]
   }

   N0<-N0+1
   input2[,N0]<-1 # Target uptake rate 100%

   # All-numeric, so drop the data.frame wrapper: the per-person loop below takes
   # six row slices each, and [.data.frame dominated the stage's runtime.
   input2 <- as.matrix(input2)
   stopifnot(is.numeric(input2))

  #######################################################################
  #                           Overdiagnosis                             #
  #######################################################################
  id = c()
  #LC probability at the end of life
  prob = c()
  # TODO: understand goal and vectorize? input2 is ~10K rows
  for (i in 1:nrow(input2)){
    if(input2[i,2]==0){
      id = c(id,i)
      prob = c(prob, input2[i,9])
    }
  }

  ovd = sample(id,round(over[o]*length(input2[input2[,2],1])),prob=prob)
  # TODO: log length of ovc
  if(length(ovd)>0){
    #reassigning variables
    for (i in 1:length(ovd)){
      input2[[ovd[i],10]]=1 #assign variable overdiagnosis to 1
      input2[[ovd[i],2]] = input2[ovd[i],5] #assign LCAge to dthAge_NS
      input2[[ovd[i],6]] = 2 #LC type is adenocarcinoma, which includes BAC
      input2[[ovd[i],7]] = 1 #LC stage is 1
      #assigning preclinical sojourn time in stage 1 based on gender
      if(input2[[ovd[i],1]]==1) {input2[[ovd[i],11]][1] = rweibull(1, b, 2*MPSTMaleAD[1]/gamma(1+1/b))} #male
      else{input2[[ovd[i],11]][1] = rweibull(1, b, 2*MPSTFemaleAD/gamma(1+1/b))} #female
    }
  }
  
  #######################################################################
  #                       LDCT Screening arm                            #
  #######################################################################

  
  #output files from screening component: out2 & fuy2
  #out2: sex, LCAge, dthAge_LC, dthAge_OC_NS, dthAge, LCType, LCStage, 0, burden, eligible, overdiagnosis, detected, survTime, diagdth, quitte, count_cess
  #fuy2: length of array=(ending age of screening-starting age of screening) * 9; first entry: true positive indicator (NA did not screen; 0 screen but negative; 1 screen but false positive; 2 screen and true positive); entries 2-9: CXR, Chest CT, FDG PET or FDG PET/CT, Percutaneous cytology or biopsy, Bronchoscopy, Mediastinoscopy/tomy, thoracoscopy, thoracoscopy (NA did not get that follow-up test, 1 get the f/u test)

  # TODO: vectorize

  numScrn = 9*(scredage-scrstage+1)
  
  scruptakevec<-1:(length(tarscr)+1)
  outputs = lapply(1:nrow(input2), function(i) {
    #USPSTF
    id= 10000 * as.numeric(k) + i
    screening(c(input2[i,1:8],input2[i,10],list(input2[i,11:16]),list(input2[i,17:117]),list(input2[i,118:218]),list(input2[i,218+scruptakevec])), age, s, d, 1,scrstage, scredage, scrpky, scrqt, numScrn, cessprob,birthcohort,id,coverage)
  })

  # append in one shot rather than rbind-ing a row at a time (that is quadratic).
  # The leading zero row of out2/fuy2 is kept so the output shape is unchanged.
  out2 = rbind(out2, t(vapply(1:nrow(input2), function(i)
    as.numeric(c(input2[i,1], outputs[[i]][1:15],outputs[[i]][(16+numScrn):(16+numScrn+length(2014:2050)*2-1)])),
    numeric(ncol(out2)))))
  fuy2 = rbind(fuy2, t(vapply(outputs, function(o) o[16:(16+numScrn-1)], numeric(ncol(fuy2)))))

  write.csv(out2, paste0(results_d, "/", fsex,birthcohort,"-out_Scr",coverage,"_Cess",cessprob,"_",k,".csv"),row.names = F)
  write.csv(fuy2, paste0(results_d, "/", fsex,birthcohort,"-fuy_Scr",coverage,"_Cess",cessprob,"_",k,".csv"),row.names = F)
}

create_mod_init <- function(birth, init_f, out_f)  {
  auxrt<-read.csv(paste0(R_DIR, "/", init_f),header=T)
  init_mod<-as.numeric(auxrt$Coeff[auxrt$BY==birth])
  write.csv(init_mod, file=out_f, row.names=F)
}

run <- function(birth, state, input_prefix, results_d, sex, uptake_file) {
  instance_d <- paste0(Sys.getenv("TURBINE_OUTPUT"), "/instances/", state, "/", birth)

  if (sex == "FEM") {
    mod_init_ff <- paste0(instance_d, "/mod_init_f.csv")
    create_mod_init(birth, "USFEM-biradj-init-mod.csv", mod_init_ff)
    Sys.setenv(MOD_INIT_FF=mod_init_ff)
  } else {
    mod_init_mf <- paste0(instance_d, "/mod_init_m.csv")
    create_mod_init(birth, "USM-biradj-init-mod.csv", mod_init_mf)
    Sys.setenv(MOD_INIT_MF=mod_init_mf)
  }

  ## Cessation probability (0%, 15%)
  for (cess in c(0,15)){
  ## Screening coverage current uptake (18%); 10% increase of current uptake (22%); 100% uptake (100)
    for (cov in c(18,28,50,100)) { 
      cl <- makeCluster(ncores,type="FORK")
      clusterMap(cl,LCSmodel_scrn,k=c(paste0("0",0:9),paste0(10:99)),
      MoreArgs = list(s=1, o=1, d=1, birthcohort=birth, cessprob=cess,
                      coverage=cov, scrstage=50, scredage=80, scrpky=20, scrqt=15, TFyear=2021,
                      state=state, sex=sex,
                      input_file_prefix=input_prefix,results_d=results_d, uptake_file=uptake_file))
      stopCluster(cl)
      # LCSmodel_scrn(k="00", s=1, o=1, d=1, birthcohort=birth, cessprob=cess,
      #                  coverage=cov, scrstage=50, scredage=80, scrpky=20, scrqt=15, TFyear=2021,
      #                  state=state, sex=sex,
      #                  input_file_prefix=input_prefix,results_d=results_d, uptake_file=uptake_file)
    }
  }
}

# state, input_file_prefix,
#                       results_d, uptake_file) {  
args <- commandArgs(trailingOnly=T)
kwargs <- jsonlite::fromJSON(args[1])
r <- run(kwargs$year, kwargs$state, kwargs$input_file_prefix, kwargs$results, kwargs$sex,
         kwargs$uptake_file)

