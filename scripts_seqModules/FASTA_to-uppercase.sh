#!/bin/sh
set -e

# If no data file option is given, describe script purpose and input.
if [ -z "$1" ]; then
	echo
	echo "# Command syntax is : 'sh FASTA_to-uppercase.sh [FASTA seq file] > output.fasta'"
	echo "# "
	echo "#        [FASTA seq file] : Genome sequence file in FASTA format."
	echo "# "
	echo "# This script will take a file containing FASTA entries and change any lowercase"
	echo "# bases to uppercase."
	echo "# "
	echo
	exit 1
fi

LC_ALL=C stdbuf -o 16M awk '{ sub(/\r$/, "") } /^>/ { print; next } { print toupper($0) }' "$1"
