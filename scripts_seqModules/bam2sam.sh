#!/bin/sh
set -e

#===================================================================================================================================
# Convert Bam file to Sam file for introduction into the sequence analysis pipeline.
#-----------------------------------------------------------------------------------------------------------------------------------
user="$1"
project="$2"
inputFile="$3"
main_dir=$(pwd)

# Load local installed program location variables.
. "$main_dir/local_installed_programs.sh"

projectDirectory="$main_dir/users/$user/projects/$project"
logFile="$projectDirectory/process_log.txt"
outputFile="data.sam"

#===================================================================================================================================
# Use SAMtools to convert Bam to Sam with 16 MB block-buffered disk writes.
#---------------------------------------------------------------------------------------------------
cd "$projectDirectory"

if [ ! -f "${inputFile}.bai" ]; then
	"$samtools_exec" index -@ 2 "$inputFile"
	indexed_msg="#| indexed BAM file."
else
	indexed_msg="#| BAM index already exists; skipping index."
fi

stdbuf -o 16M "$samtools_exec" view -@ 2 -h "$inputFile" > "$outputFile"

# Single buffered log append
printf '#|---- bam2sam.sh ---- begin.\n#| input file  : %s\n#| output file : %s\n%s\n#| converted to SAM file.\n#|---- bam2sam.sh ---- end.\n' \
	"$inputFile" "$outputFile" "$indexed_msg" >> "$logFile"

cd "$main_dir"
