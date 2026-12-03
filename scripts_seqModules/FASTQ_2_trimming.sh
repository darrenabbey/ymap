#!/bin/bash
set -e

# If required arguments are missing, describe script purpose and input.
if [ -z "$5" ]; then
	echo
	echo -e "# Command syntax is : 'sh FASTQ_2_trimming.sh [dataset_R1] [dataset_R2] [userName] [projectName] [main_dir]'"
	echo -e "# "
	echo -e "#      [dataset_R1] & [dataset_R2] : Left & right read files to be trimmed of unbalanced reads."
	echo -e "#      [userName] & [projectName] & [main_dir] : YMAP pipeline specific variables for error catching."
	echo -e "# "
	echo -e "# This file attempts to cleanup a pair of FASTQ files which are not validly formatted due to extra"
	echo -e "#      and/or unbalanced lines.  This formatting problem results in FASTQC crashing."
	echo -e "# "
	echo
	exit 1
fi

dataset1="$1"
dataset2="$2"
user="$3"
project="$4"
main_dir="$5"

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

residueName1="${dataset1%.fastq}.residue.fastq"
[ "$residueName1" = "${dataset1}.residue.fastq" ] && residueName1="${dataset1}.residue"

residueName2="${dataset2%.fastq}.residue.fastq"
[ "$residueName2" = "${dataset2}.residue.fastq" ] && residueName2="${dataset2}.residue"

# If residue files are already found, don't re-process these data files.
if [ -f "$residueName1" ] || [ -f "$residueName2" ]; then
	echo -e "# "
	echo -e "# Trimming of unbalanced read pairs has already been run on this dataset."
	echo -e "# "
	exit 0
fi

# Normalize Windows CRLF (\r\n) to Unix LF (\n) only if CR (0x0d) is detected in the first 4 KB
strip_crlf_if_needed() {
	local f="$1"
	if [ -s "$f" ] && head -c 4096 "$f" | LC_ALL=C grep -q $'\r'; then
		echo -e "\tDetected Windows CRLF line endings in $f; converting to Unix LF."
		local tmp_lf="${f}.lf.$$"
		LC_ALL=C stdbuf -o 16M tr -d '\r' < "$f" > "$tmp_lf"
		mv -f "$tmp_lf" "$f"
	fi
}

strip_crlf_if_needed "$dataset1" &
strip_crlf_if_needed "$dataset2" &
wait

# Helper to count total lines (including any truncated final line missing a trailing newline)
count_fastq_lines() {
	local f="$1"
	local nl_count
	nl_count=$(LC_ALL=C wc -l < "$f")
	if [ -s "$f" ]; then
		local last_hex
		last_hex=$(tail -c 1 "$f" | od -An -tx1 | tr -d ' \n')
		if [ "$last_hex" != "0a" ]; then
			nl_count=$((nl_count + 1))
		fi
	fi
	printf '%s\n' "$nl_count"
}

# Count lines in both FASTQ files in parallel
tmp_c1="/dev/shm/ymap_wc1_$$"
tmp_c2="/dev/shm/ymap_wc2_$$"
trap 'rm -f "$tmp_c1" "$tmp_c2"' EXIT

count_fastq_lines "$dataset1" > "$tmp_c1" &
count_fastq_lines "$dataset2" > "$tmp_c2" &
wait

length_full1=$(<"$tmp_c1")
length_full2=$(<"$tmp_c2")
rm -f "$tmp_c1" "$tmp_c2"

echo -e "\tTotal number of lines in each file:"
echo -e "\t\tFile1: $length_full1"
echo -e "\t\tFile2: $length_full2"

length_extra1=$((length_full1 % 4))
length_extra2=$((length_full2 % 4))
echo -e "\tLines at end of each file suggestive of a cropped entry:"
echo -e "\t\tFile1: $length_extra1"
echo -e "\t\tFile2: $length_extra2"

length_base1=$((length_full1 - length_extra1))
length_base2=$((length_full2 - length_extra2))
echo -e "\tNumber of properly formatted lines per file:"
echo -e "\t\tFile1: $length_base1"
echo -e "\t\tFile2: $length_base2"

if [ "$length_base1" -lt "$length_base2" ]; then
	lesser_length_base=$length_base1
else
	lesser_length_base=$length_base2
fi
echo -e "\tNumber of lines for paired-end reads in files:"
echo -e "\t\t$lesser_length_base"

length_residue1=$((length_full1 - lesser_length_base))
length_residue2=$((length_full2 - lesser_length_base))
echo -e "\tNumber of lines at the end of each file to be removed:"
echo -e "\t\tFile1: $length_residue1"
echo -e "\t\tFile2: $length_residue2"

if [ "$length_residue1" -eq 0 ] && [ "$length_residue2" -eq 0 ]; then
	echo -e "\tPaired-end FASTQ files are already balanced and properly formatted; no trimming needed."
	echo
	exit 0
fi

# Save trailing residue lines and truncate original files in-place (instantaneous, zero full-file copies)
echo -e "\tTrimming original files in-place and saving residual lines:"
if [ "$length_residue1" -gt 0 ]; then
	echo -e "\t\tFile1 residue: $residueName1"
	tail -n "$length_residue1" "$dataset1" > "$residueName1"
	res_bytes1=$(wc -c < "$residueName1")
	[ "$res_bytes1" -gt 0 ] && truncate -s "-$res_bytes1" "$dataset1"
fi

if [ "$length_residue2" -gt 0 ]; then
	echo -e "\t\tFile2 residue: $residueName2"
	tail -n "$length_residue2" "$dataset2" > "$residueName2"
	res_bytes2=$(wc -c < "$residueName2")
	[ "$res_bytes2" -gt 0 ] && truncate -s "-$res_bytes2" "$dataset2"
fi

echo
