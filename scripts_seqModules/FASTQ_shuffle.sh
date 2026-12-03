#!/bin/sh
set -e

# If no data file option is given, describe script purpose and input.
if [ -z "$1" ] || [ -z "$2" ] || [ -z "$3" ]; then
	echo
	echo "# Command syntax is : 'sh FASTQ_shuffle.sh [dataset_R1] [dataset_R2] [outfile]'"
	echo "# "
	echo "#        [dataset_R1] & [dataset_R2] : Left & right read files to be shuffled into one FASTQ file."
	echo "#        [outfile]                   : Destination file for FASTQ entries."
	echo "# "
	echo "# This script expects the two input files to have the same number of lines."
	echo "# "
	echo
	exit 1
fi

# Interleave 4-line FASTQ records from R1 and R2 in a single buffered stream,
# verifying equal record counts without a slow full-file pre-scan.
LC_ALL=C stdbuf -o 16M awk -v f2="$2" '
	{
		r1_1 = $0
		if ((getline r1_2) <= 0 || (getline r1_3) <= 0 || (getline r1_4) <= 0) {
			print "## Error: Truncated 4-line FASTQ record in R1." > "/dev/stderr"
			exit 1
		}
		if ((getline r2_1 < f2) <= 0 || (getline r2_2 < f2) <= 0 || (getline r2_3 < f2) <= 0 || (getline r2_4 < f2) <= 0) {
			print "## Input FASTQ files have different numbers of lines." > "/dev/stderr"
			exit 1
		}
		sub(/\r$/, "", r1_1); sub(/\r$/, "", r1_2); sub(/\r$/, "", r1_3); sub(/\r$/, "", r1_4)
		sub(/\r$/, "", r2_1); sub(/\r$/, "", r2_2); sub(/\r$/, "", r2_3); sub(/\r$/, "", r2_4)
		printf "%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n", r1_1, r1_2, r1_3, r1_4, r2_1, r2_2, r2_3, r2_4
	}
	END {
		if ((getline extra < f2) > 0) {
			print "## Input FASTQ files have different numbers of lines." > "/dev/stderr"
			exit 1
		}
		close(f2)
	}
' "$1" > "$3"
