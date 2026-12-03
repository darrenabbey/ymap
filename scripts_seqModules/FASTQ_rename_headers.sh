#!/bin/sh
set -e

# If no data file option is given, describe script purpose and input.
if [ -z "$1" ]; then
	echo
	echo "# Command syntax is : 'sh FASTQ_rename_headers.sh [FASTQ seq file] > output.fastq'"
	echo "# "
	echo "#        [FASTQ seq file] : DNA sequence data in FASTQ format."
	echo "# "
	echo "# This script will take a FASTQ file as input and replace headers with a simple incrementing value."
	echo "# "
	echo
	exit 1
fi

LC_ALL=C stdbuf -o 16M awk '
	{
		sub(/\r$/, "")
	}
	NR % 4 == 1 {
		n++
		printf "@%d\n", n
		next
	}
	NR % 4 == 3 {
		printf "+\n"
		next
	}
	{
		print
	}
' "$1"
