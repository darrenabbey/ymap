#!/bin/sh
set -e

# If no data file option is given, describe script purpose and input.
if [ -z "$1" ]; then
	echo
	echo "# Command syntax is : 'sh FASTA_to_Illumina [FASTA seq file] (FASTQ or FASTQ.GZ file)'"
	echo "# "
	echo "#        [FASTA seq file] : Genome sequence file in FASTA format."
	echo "#        (FASTQ.GZ file)  : Optional output file (defaults to 'output.fastq')."
	echo "# "
	echo "# This script will take a file containing FASTA entries and fragment"
	echo "# them into 300bp simulated Illumina reads with unique FASTQ headers."
	echo "#"
	echo
	exit 1
fi

CALLDIR=${PWD}
outFile="${2:-$CALLDIR/output.fastq}"

python3 - "$1" "$outFile" << 'EOF'
import gzip
import sys

fasta_path = sys.argv[1]
out_path = sys.argv[2]

READ_LEN = 300
QUAL_STR = "I" * READ_LEN  # Phred+33 Q40 quality string (300bp)

def open_out(path):
	if path.endswith(".gz"):
		return gzip.open(path, "wt", compresslevel=1)
	return open(path, "w", buffering=16 * 1024 * 1024)

with open(fasta_path, "r") as in_fh, open_out(out_path) as out_fh:
	read_idx = 0
	seq_buf = []
	out_chunks = []

	def flush_seq():
		global read_idx
		if not seq_buf:
			return
		seq = "".join(seq_buf)
		seq_buf.clear()
		seq_len = len(seq)
		for start in range(0, seq_len - READ_LEN + 1, READ_LEN):
			read_idx += 1
			subseq = seq[start:start + READ_LEN]
			out_chunks.append(f"@sim_read_{read_idx}\n{subseq}\n+\n{QUAL_STR}\n")
			if len(out_chunks) >= 10000:
				out_fh.write("".join(out_chunks))
				out_chunks.clear()

	for raw_line in in_fh:
		line = raw_line.strip()
		if not line:
			continue
		if line.startswith(">"):
			flush_seq()
		else:
			seq_buf.append(line)

	flush_seq()
	if out_chunks:
		out_fh.write("".join(out_chunks))
EOF
