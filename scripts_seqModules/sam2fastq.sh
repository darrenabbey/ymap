#!/bin/bash
set -e

#===================================================================================================================================
# Decompose SAM/BAM files into FASTQ files for introduction into the sequence analysis pipeline.
#-----------------------------------------------------------------------------------------------------------------------------------
user="$1"
project="$2"
inputFile="$3"
outputFile="$4"
main_dir=$(pwd)

projectDirectory="$main_dir/users/$user/projects/$project"
logName="$projectDirectory/process_log.txt"

## Error handling in case something crashes.
handle_error() {
	local err_line="$1"
	local err_source="${2:-${BASH_SOURCE[1]:-unknown}}"
	trap - ERR
	set +e

	local err_msg="Something went wrong. ${err_source##*/}:${err_line}"
	printf '%s\n' "$err_msg" >> "${projectDirectory}/error.txt"

	(
		cd "${main_dir}/scripts_seqModules/scripts_WGseq/" || exit 1
		bash queue_end.sh "$user" "$project" "$main_dir" "$logName" "$err_msg"
	)

	cd "$main_dir" || true
	exit 1
}
trap 'handle_error "$LINENO" "${BASH_SOURCE[0]}"' ERR

# Import locations of auxiliary software for pipeline analysis.
. "$main_dir/local_installed_programs.sh"

if [ -f "$inputFile" ]; then
	resolvedInput="$inputFile"
else
	resolvedInput="$projectDirectory/$inputFile"
fi

finalOutput1="$projectDirectory/$outputFile"

## Check if SAM/BAM header references single or paired FASTQ files
SAMheader=$("$samtools_exec" view -H "$resolvedInput")
count=$(grep -E -o '\.fastq|\.fq' <<< "$SAMheader" | wc -l)

if [ "$count" -eq 1 ]; then
	mode_msg="#|\tSingle end reads."
else
	mode_msg="#|\tPaired end reads."
fi

## Paired-end position data isn't used in YMAP, so it's faster to treat everything as single-read data.
stdbuf -o 16M "$samtools_exec" fastq -@ 2 -0 /dev/null -n "$resolvedInput" | LC_ALL=C stdbuf -o 16M tr -d '\r' > "$finalOutput1"

printf '%b' "#|---- sam2fastq.sh ---- begin.\n\
${mode_msg}\n\
#|\t$samtools_exec fastq -@ 2 -0 /dev/null -n $resolvedInput > $finalOutput1\n\
#|---- sam2fastq.sh ---- end.\n" >> "$logName"
