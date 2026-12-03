#!/bin/bash
set -e

# If no data file option is given, describe script purpose and input.
if [ -z "$1" ]; then
	echo
	echo -e "# Command syntax is : 'bash FASTQ_trimming.sh [dataset] [userName] [projectName] [main_dir]'"
	echo -e "# "
	echo -e "#      [dataset] : read file to be trimmed of incomplete final read."
	echo -e "#      [userName] & [projectName] & [main_dir] : YMAP pipeline specific variables for error catching."
	echo -e "# "
	echo -e "# This script attempts to cleanup a FASTQ file which is not validly formatted due to early"
	echo -e "#      termination of data transfer.  This formatting problem results in FASTQC crashing."
	echo -e "# "
	echo
	exit 1
fi

dataset="$1"
# Support both 4-arg ([dataset] [user] [project] [main_dir]) and legacy 5-arg callers
if [ -n "$5" ]; then
	user="$3"
	project="$4"
	main_dir="$5"
else
	user="$2"
	project="$3"
	main_dir="$4"
fi

projectDirectory="$main_dir/users/$user/projects/$project"
logName="$projectDirectory/process_log.txt"

## Error handling in case something crashes.
handle_error() {
	local err_line="$1"
	local err_source="${2:-${BASH_SOURCE[1]:-unknown}}"
	trap - ERR
	set +e

	local err_msg="Something went wrong. ${err_source##*/}:${err_line}"
	printf '%s\n' "$err_msg" >> "${projectDirectory}/error.txt"

	(
		cd "${main_dir}/scripts_seqModules/scripts_WGseq/" || exit 1
		bash queue_end.sh "$user" "$project" "$main_dir" "$logName" "$err_msg"
	)

	cd "$main_dir" || true
	exit 1
}
trap 'handle_error "$LINENO" "${BASH_SOURCE[0]}"' ERR

residueName1="${dataset%.fastq}.residue.fastq"
if [ "$residueName1" = "${dataset}.residue.fastq" ]; then
	residueName1="${dataset}.residue"
fi

# If residue file is already found, don't re-process this dataset.
if [ -f "$residueName1" ]; then
	echo
	echo -e "# "
	echo -e "# Trimming of incomplete read entries in FASTQs has already been run on this dataset."
	echo -e "# "
	exit 0
fi

# Normalize Windows CRLF (\r\n) to Unix LF (\n) only if CR (0x0d) is detected in the first 4 KB
if [ -s "$dataset" ] && head -c 4096 "$dataset" | LC_ALL=C grep -q $'\r'; then
	echo -e "#\tDetected Windows CRLF line endings; converting to Unix LF."
	tmp_lf="${dataset}.lf.$$"
	LC_ALL=C stdbuf -o 16M tr -d '\r' < "$dataset" > "$tmp_lf"
	mv -f "$tmp_lf" "$dataset"
fi

# Check if file is non-empty and whether it ends with a newline (mid-line transfer cutoff)
has_incomplete_last_line=0
if [ -s "$dataset" ]; then
	last_hex=$(tail -c 1 "$dataset" | od -An -tx1 | tr -d ' \n')
	if [ "$last_hex" != "0a" ]; then
		has_incomplete_last_line=1
	fi
fi

echo -e "#\tTotal number of complete lines in file:"
newline_count=$(LC_ALL=C wc -l < "$dataset")
length_full1=$((newline_count + has_incomplete_last_line))
echo -e "#\t\tFile1: $length_full1"

echo -e "#\tLines at end of each file suggestive of a cropped entry:"
length_extra1=$((length_full1 % 4))
echo -e "#\t\tFile1: $length_extra1"

if [ "$length_extra1" -gt 0 ]; then
	length_base1=$((length_full1 - length_extra1))
	echo -e "#\tNumber of properly formatted lines per file:"
	echo -e "#\t\tFile1: $length_base1"
	echo -e "#\tNumber of lines at the end of file to be removed:"
	echo -e "#\t\tFile1: $length_extra1"

	# Save the 1-3 trailing incomplete lines to residue file
	echo -e "#\tMaking file containing residual lines:"
	echo -e "#\t\tFile1: $residueName1"
	tail -n "$length_extra1" "$dataset" > "$residueName1"

	# Truncate those exact trailing bytes in-place (instantaneous, zero full-file copy)
	echo -e "#\tTrimming original file in-place."
	residue_bytes=$(wc -c < "$residueName1")
	if [ "$residue_bytes" -gt 0 ]; then
		truncate -s "-$residue_bytes" "$dataset"
	fi
else
	echo -e "#\tFile trimming does not need performed on this dataset."
fi
