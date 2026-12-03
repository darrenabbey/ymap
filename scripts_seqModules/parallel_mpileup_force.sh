#!/bin/bash
set -e

user="$1"        # e.g. "darren2"
project="$2"     # e.g. "test"
main_dir="$3"    # e.g. "/var/www/html/ymap"
projectDirectory="$main_dir/users/$user/projects/$project"
logName="$projectDirectory/process_log.txt"

# Temporary RAM directory for per-contig pileup chunks
tmp_pileup_dir="/dev/shm/ymap_mpileup_${user}_${project//\//_}"

cleanup_tmp() {
	rm -rf "$tmp_pileup_dir"
}
trap cleanup_tmp EXIT

## Error handling in case something crashes.
handle_error() {
	local err_line="$1"
	local err_source="${2:-${BASH_SOURCE[1]:-unknown}}"
	# Disable further ERR traps inside the handler to prevent recursive loops
	trap - ERR
	set +e

	cleanup_tmp

	local err_msg="Something went wrong. ${err_source##*/}:${err_line}"

	# Write error.txt safely inside the isolated project directory
	printf '%s\n' "$err_msg" >> "${projectDirectory}/error.txt"

	# Run queue_end.sh inside a subshell so directory changes don't affect the main shell
	(
		cd "${main_dir}/scripts_seqModules/scripts_WGseq/" || exit 1
		bash queue_end.sh "$user" "$project" "$main_dir" "$logName" "$err_msg"
	)

	cd "$main_dir" || true
	exit 1
}
trap 'handle_error "$LINENO" "${BASH_SOURCE[0]}"' ERR

# Import locations of auxiliary software for pipeline analysis.
. "$main_dir/local_installed_programs.sh"
. "$main_dir/config.sh"

BAMfile="$projectDirectory/data_sorted.bam"

# Get setup information from project files : "genome.txt" : first line => genome
genome=$(head -n 1 "$projectDirectory/genome.txt")
if [ -d "$main_dir/users/$user/genomes/$genome" ]; then
	genomeDirectory="$main_dir/users/$user/genomes/$genome"
else
	genomeDirectory="$main_dir/users/default/genomes/$genome"
fi

### Load used contig names from $genomeDirectory/figure_definitions.txt
echo -e "identifying which contigs are used."
figureDefinitions="$genomeDirectory/figure_definitions.txt"
contigNames=()
while read -r col1 useContig _ contigName _; do
	[[ -z "$col1" || "$col1" == \#* ]] && continue
	if [ "$useContig" = "1" ]; then
		echo "$contigName"
		contigNames+=("$contigName")
	fi
done < "$figureDefinitions"

### Fire off samtools mpileup processes throttled to $cores (2) per Ymap job
max_jobs="${cores:-2}"
mkdir -p "$tmp_pileup_dir"

### Fire off unfiltered samtools mpileup processes throttled to $cores (2) per Ymap job
echo -e "generating temporary '*.pileup2_' files in RAM for each used contig (up to $max_jobs at a time)."
ordered_pileups2=()
for contig in "${contigNames[@]}"; do
	out_chunk2="$tmp_pileup_dir/${contig}.pileup2_"
	ordered_pileups2+=("$out_chunk2")

	while [ "$(jobs -rp | wc -l)" -ge "$max_jobs" ]; do
		sleep 0.2
	done

	"$samtools_exec" mpileup -a -A -B -q 0 -Q 0 --ff 0 -f "$genomeDirectory/datafile_g_0.fasta" -r "$contig" "$BAMfile" | \
		LC_ALL=C cut -f1-5 --output-delimiter=' ' > "$out_chunk2" &
done
wait

# Concatenate in exact figure_definitions.txt chromosome order and write to disk in 16 MB blocks
echo -e "concatenating temporary '*.pileup2_' files to 'data.pileup2'."
if [ "${#ordered_pileups2[@]}" -gt 0 ]; then
	stdbuf -o 16M cat "${ordered_pileups2[@]}" > "$projectDirectory/data.pileup2"
else
	: > "$projectDirectory/data.pileup2"
fi

echo -e "removing temporary '*.pileup2_' files."
cleanup_tmp
cd "$main_dir" || true
