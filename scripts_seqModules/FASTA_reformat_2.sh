#!/bin/sh
set -e

##---------------------------------------------------------------------------------------------
## Reformat fasta 2 : converts single-line FASTA entries into multi-line entries.
##---------------------------------------------------------------------------------------------
# 0) Called like : "sh FASTA_reformat_2.sh file.fa"
# 1) Splits FASTA entries onto separate lines if concatenated.
# 2) Wraps sequence lines to 100bp per line with no extra blank lines.

if [ -z "$1" ]
then
	echo
	echo "# Command syntax is : 'sh FASTA_reformat_2.sh [FASTA seq file]'"
	echo "# "
	echo "#        [FASTA seq file] : Genome sequence file in FASTA format."
	echo "# "
	echo "# This script will take a file containing single-line FASTA entries and reformat"
	echo "# them to have one header line and many sequence lines 100bp long per entry."
	echo
	exit 1
else
	tmpFile="${1}.temp.$$"
	LC_ALL=C stdbuf -o 16M awk '
		{
			sub(/\r$/, "")
		}
		/^>/ {
			print $0
			next
		}
		{
			# Handle any concatenated ">header" attached to the end of a sequence line
			n = split($0, parts, ">")
			seq = parts[1]
			gsub(/[ \t\r]+/, "", seq)
			len = length(seq)
			for (i = 1; i <= len; i += 100) {
				print substr(seq, i, 100)
			}
			for (j = 2; j <= n; j++) {
				print ">" parts[j]
			}
		}
	' "$1" > "$tmpFile"
	mv -f "$tmpFile" "$1"
fi
