#!/bin/sh
set -e

# If no data file option is given, describe script purpose and input.
if [ -z "$1" ] || [ -z "$2" ]; then
	echo
	echo "# Command syntax is : 'sh FASTQ_ambiguousToN.sh [dataset] [outfile]'"
	echo "# "
	echo "#        [dataset] : FASTQ read file input."
	echo "#        [outfile] : Destination file for FASTQ entries."
	echo "# "
	echo "# This script converts non-ATCG characters in sequence lines to N."
	echo "# "
	echo
	exit 1
fi

LC_ALL=C stdbuf -o 16M awk '
	NR % 4 == 2 {
		gsub(/[^ATCGatcg\r]/, "N")
	}
	{
		print
	}
' "$1" > "$2"

