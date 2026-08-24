module load gcc/13.2.0 intel-mkl/2020.4.304-gcc-13.2.0 openmpi/5.0.2-gcc-13.2.0 python/3.11.6-gcc-13.2.0
# python/3.11.6-gcc-13.2.0

READLINE_LIB="/lcrc/project/EMEWS/improv/sfw/gcc-13.2.0/readline-8.2/lib"
GETTEXT_LIB="/gpfs/fs1/soft/improv/software/spack-built/linux-rhel8-zen3/gcc-13.2.0/gettext-0.22.3-ycr7uf7/lib"
XML_LIB="/gpfs/fs1/soft/improv/software/spack-built/linux-rhel8-zen3/gcc-13.2.0/libxml2-2.13.4-ty34a5r/lib"

HARFBUZZ_LIB="/lcrc/project/EMEWS/improv/sfw/gcc-13.2.0/harfbuzz-9.0.0/lib64"
FREETYPE_LIB="/lcrc/project/EMEWS/improv/sfw/gcc-13.2.0/freetype-2.13.2/lib"
TIFF_LIB="/lcrc/project/EMEWS/improv/sfw/gcc-13.2.0/tiff-4.6.0/lib"

export LD_LIBRARY_PATH=$READLINE_LIB:$GETTEXT_LIB:$XML_LIB:$HARFBUZZ_LIB:$FREETYPE_LIB:$TIFF_LIB:$LD_LIBRARY_PATH

R=/lcrc/project/EMEWS/improv/sfw/gcc-13.2.0/R-4.5.1/lib64/R
JULIA_BIN=/gpfs/fs1/home/collier/.julia/juliaup/julia-1.11.5+0.x64.linux.gnu/bin
export PATH=$R/bin:/lcrc/project/EMEWS/improv/sfw/gcc-13.2.0/openmpi-5.0.2/swift_ju_06202025/stc/bin:$JULIA_BIN:$PATH

