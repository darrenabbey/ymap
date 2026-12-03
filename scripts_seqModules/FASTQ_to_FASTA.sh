#!/bin/sh
set -e

# If no data file option is given, describe script purpose and input.
if [ -z "$1" ]; then
	echo
	echo "# Command syntax is : 'sh FASTQ_to_FASTA.sh [FASTQ seq file] > output.fasta'"
	echo "# "
	echo "#        [FASTQ seq file] : DNA sequence data in FASTQ format."
	echo "# "
	echo "# This script will take a FASTQ file as input and convert it into a FASTA file."
	echo "# It does this by discarding the quality score data in the FASTQ file."
	echo "# "
	echo
	exit 1
fi

LC_ALL=C stdbuf -o 16M awk '
	{
		sub(/\r$/, "")
	}
	NR % 4 == 1 {
		sub(/^@/, ">")
		print
		next
	}
	NR % 4 == 2 {
		print
	}
' "$1"
