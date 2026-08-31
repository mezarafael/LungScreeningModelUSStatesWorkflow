### Create the template tables
rm(list=ls())

emews_root <- Sys.getenv("EMEWS_PROJECT_ROOT")
R_DIR <- Sys.getenv("R_DIR")

source(paste0(R_DIR, "/LCproj-subfunctions-sim.R"))

run <- function(state, birth, sex, no_screen_input_path, screen_input_path, output_path) {
    # print(Sys.time())
    TFyear <- 2021
    fname<-paste0(output_path, "/SQ-NoScr-", sex)
    gentab(no_screen_input_path, birth, fname, state, sex, "Noscreen", 0, 0, output_path) #path1,fname,sex,auxscr,scrn,cessprob,outpath
    # print(Sys.time())
    for (cessprob in c(0, 15)){
        # must match the coverage grid screen.R writes and screening.R's tarscrvec
        for (scrn in c(18, 28, 50, 100)) {
            fname <- paste0(output_path, "/TF", TFyear, "-SQ-Scr", scrn, "-Cess", cessprob, "-", "A", sex)
            gentab(screen_input_path, birth, fname, state, sex, "Screen", scrn, cessprob, output_path)
        }
    }
    # print(Sys.time())
}


# TFyear<-2021

# for(s in c(sex,fsex)){
#   si = paste0("A",s)
  
#   if(state==1){path1<-paste0(dir,"TF_",TFyear,"_",s,"/SQ_",s,"_output/KY/")}
#   else if(state==2){path1<-paste0(dir,"TF_",TFyear,"_",s,"/SQ_",s,"_output/CA/")}
#   else if(state==3){path1<-paste0(dir,"TF_",TFyear,"_",s,"/SQ_",s,"_output/SC/")}
#   else if(state==4){path1<-paste0(dir,"TF_",TFyear,"_",s,"/SQ_",s,"_output/NJ/")}
#   else if(state==5){path1<-paste0(dir,"TF_",TFyear,"_",s,"/SQ_",s,"_output/TX/")}
  

#   for (cessprob in c(0,15)){
#     for (scrn in c(18,22,100)){ #,30,50,100
#       fname<-paste0(outpath,"TF",TFyear,"-SQ-Scr",scrn,"-Cess",cessprob,"-",si)
#       gentab(path1,fname,si,"Screen",scrn,cessprob,outpath)
      
#     }
#   }
# }


# state, input_file_prefix,
#                       results_d, uptake_file) {  
args <- commandArgs(trailingOnly=T)
kwargs <- jsonlite::fromJSON(args[1])
r <- run(kwargs$state, kwargs$year, kwargs$sex, kwargs$no_screen_input_path, kwargs$screen_input_path,
         kwargs$output_path)
