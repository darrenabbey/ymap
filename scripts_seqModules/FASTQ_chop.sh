#!/bin/bash
set -e

# If no data file option is given, describe script purpose and input.
if [ -z "$1" ] || [ -z "$2" ]; then
	echo
	echo "# Command syntax is : 'bash FASTQ_chop.sh [dataset] [length]'"
	echo "# "
	echo "#        [dataset] : File containing FASTQ entries."
	echo "#        [length]  : Number of lines at which to cut file in two."
	echo "# "
	echo "# This function is useful in trouble-shooting FASTQ file formatting issues."
	echo "# "
	echo
	exit 1
fi

out1="${1//.fastq/.1.fastq}"
out2="${1//.fastq/.2.fastq}"

# Fallback if input filename does not contain '.fastq'
if [ "$out1" = "$1" ]; then
	out1="${1}.1"
	out2="${1}.2"
fi

LC_ALL=C stdbuf -o 16M awk -v split_line="$2" -v f1="$out1" -v f2="$out2" '
	{ sub(/\r$/, "") }
	NR <= split_line { print > f1; next }
	{ print > f2 }
' "$1"

rm -f "$1"
