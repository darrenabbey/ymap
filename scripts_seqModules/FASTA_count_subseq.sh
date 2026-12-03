#!/bin/sh
set -e

##---------------------------------------------------------------------------------------------
## Count subseq : counts the number of times a sequence string is found in a file.
##---------------------------------------------------------------------------------------------
# Called like : "sh FASTA_count_subseq.sh [string] [file.fa]"

# If sequence or data file option is missing, describe script purpose and input.
if [ -z "$1" ] || [ -z "$2" ]
then
	echo
	echo "# Command syntax is : 'sh FASTA_count_subseq.sh [sequence] [FASTA seq file]'"
	echo "# "
	echo "#        [sequence]       : Short DNA sequence string."
	echo "#        [FASTA seq file] : Genome sequence file in FASTA format."
	echo "# "
	echo "# This script will count the incidence of the target sequence in the FASTA file."
	echo "# The FASTA file should be reformated to single-line entries using FASTA_reformat_1.sh first."
	echo "# "
	echo
	exit 1
fi

subseq=$(printf '%s' "$1" | LC_ALL=C tr -d '\r')

LC_ALL=C awk -v pat="$subseq" '
	function count_seq(s,    c, pos, plen) {
		plen = length(pat)
		if (plen == 0 || length(s) < plen) return 0
		c = 0
		while ((pos = index(s, pat)) > 0) {
			c++
			s = substr(s, pos + plen)
		}
		return c
	}
	BEGIN {
		total = 0
		seq = ""
	}
	{
		sub(/\r$/, "")
	}
	/^>/ {
		total += count_seq(seq)
		seq = ""
		next
	}
	{
		seq = seq $0
	}
	END {
		total += count_seq(seq)
		print total
	}
' "$2"
