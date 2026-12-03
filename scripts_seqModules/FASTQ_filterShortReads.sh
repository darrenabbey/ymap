#!/bin/sh
set -e

# If no data file option is given, describe script purpose and input.
if [ -z "$1" ] || [ -z "$2" ] || [ -z "$3" ]; then
	echo
	echo "# Command syntax is : 'sh FASTQ_filterShortReads.sh [dataset] [cutoff] [outfile]'"
	echo "# "
	echo "#        [dataset] : FASTQ read file input."
	echo "#        [cutoff]  : Reads shorter than this are discarded."
	echo "#        [outfile] : Destination file for FASTQ entries."
	echo "# "
	echo "# This script expects the input FASTQ to be well-formatted."
	echo "# "
	echo
	exit 1
fi

LC_ALL=C stdbuf -o 16M awk -v cutoff="$2" '
	NR % 4 == 1 { h = $0; next }
	NR % 4 == 2 {
		s = $0
		seq_len = length(s)
		if (sub(/\r$/, "", s)) seq_len--
		next
	}
	NR % 4 == 3 { p = $0; next }
	NR % 4 == 0 {
		if (seq_len >= cutoff) {
			printf "%s\n%s\n%s\n%s\n", h, $0 ~ /\r$/ ? s "\r" : s, p, $0
		}
	}
' "$1" > "$3"
