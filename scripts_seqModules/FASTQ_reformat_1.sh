#!/bin/sh
set -e

if [ -z "$1" ]; then
	echo
	echo "# Command syntax is : 'sh FASTQ_reformat_1.sh [FASTQ seq file] > output.fastq'"
	echo "# "
	echo "#        [FASTQ seq file] : Sequence file in FASTQ format."
	echo "# "
	echo "# This script will take a file containing multi-line FASTQ entries and reformat"
	echo "# them to have 4 single lines per entry (@header, sequence, +header, quality)."
	echo "# "
	echo
	exit 1
fi

LC_ALL=C stdbuf -o 16M awk '
	BEGIN { state = 0 }
	{
		sub(/\r$/, "")
		if (length($0) == 0) next

		if (state == 0) {
			# Expecting @header line
			header = $0
			seq = ""
			state = 1
		} else if (state == 1) {
			# Accumulating wrapped sequence lines until "+" separator line
			if (substr($0, 1, 1) == "+") {
				plus_line = $0
				qual = ""
				seq_len = length(seq)
				state = 2
			} else {
				seq = seq $0
			}
		} else if (state == 2) {
			# Accumulating wrapped quality lines until length matches sequence length
			qual = qual $0
			if (length(qual) >= seq_len) {
				printf "%s\n%s\n%s\n%s\n", header, seq, plus_line, qual
				state = 0
			}
		}
	}
' "$1"

