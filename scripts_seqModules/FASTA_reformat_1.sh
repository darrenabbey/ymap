#!/bin/bash
set -e

if [ -z "$1" ]
then
	echo
	echo "# Command syntax is : 'bash FASTA_reformat_1.sh [FASTA seq file] > output.fasta'"
	echo "# "
	echo "#        [FASTA seq file] : Genome sequence file in FASTA format."
	echo "# "
	echo "# This script will take a file containing multi-line FASTA entries and reformat"
	echo "# them to have only one line for the header and for the sequence for each entry."
	echo "# "
	echo
	exit 1
else
	LC_ALL=C stdbuf -o 16M awk '
		/^>/ {
			sub(/\r$/, "")
			if (seen_header) printf "\n"
			print $0
			seen_header = 1
			next
		}
		{
			gsub(/[ \t\r]+/, "")
			if (length($0) > 0) printf "%s", $0
		}
		END {
			if (seen_header) printf "\n"
		}
	' "$1"
fi

