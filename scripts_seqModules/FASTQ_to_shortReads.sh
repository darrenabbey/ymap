#!/bin/sh
set -e

if [ -z "$1" ]; then
	echo
	echo "# Command syntax is : 'sh FASTQ_to_Illumina [FASTQ seq file] (output.fastq)'"
	echo "# "
	echo "#        [FASTQ seq file] : Long-read sequence file in FASTQ format (single-line or multi-line)."
	echo "#        (output.fastq)   : Optional output file (defaults to 'output.fastq' in current directory)."
	echo "# "
	echo "# This script fragments long-read FASTQ entries into <=300bp simulated"
	echo "# Illumina reads (>=20bp) while preserving original Phred quality scores."
	echo "#"
	echo
	exit 1
fi

CALLDIR=${PWD}
outFile="${2:-$CALLDIR/output.fastq}"

LC_ALL=C stdbuf -o 16M awk -v read_len=300 -v min_len=20 '
	BEGIN { state = 0 }
	{
		sub(/\r$/, "")
		if (length($0) == 0) next

		if (state == 0) {
			# @header line
			seq = ""
			state = 1
		} else if (state == 1) {
			# Accumulate sequence lines until "+" separator
			if (substr($0, 1, 1) == "+") {
				qual = ""
				seq_len = length(seq)
				state = 2
			} else {
				seq = seq $0
			}
		} else if (state == 2) {
			# Accumulate quality lines until length matches sequence length
			qual = qual $0
			if (length(qual) >= seq_len) {
				for (start = 1; start <= seq_len; start += read_len) {
					sub_seq = substr(seq, start, read_len)
					if (length(sub_seq) < min_len) continue
					sub_qual = substr(qual, start, read_len)
					n++
					printf "@%d\n%s\n+%d\n%s\n", n, sub_seq, n, sub_qual
				}
				state = 0
			}
		}
	}
' "$1" > "$outFile"
