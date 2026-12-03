#!/bin/sh
set -e

if [ -z "$1" ]; then
        echo "Usage: sh reformat_fasta.sh [FASTA seq file]" >&2
        exit 1
fi

echo "[[=- Reformatting FASTA entries, computing reverse-complement, and wrapping at 100 bp. -=]]"

python3 - "$1" << 'EOF'
import os
import sys

fasta_path = sys.argv[1]
tmp_path = f"{fasta_path}.temp.{os.getpid()}"

# Complete IUPAC complement translation table (matches all bases in original script)
COMPLEMENT_TABLE = str.maketrans(
	"ATGCYRSWKMBVDHNatgcyrswkmbvdhn",
	"TACGRYSWMKVBHDNtacgryswmkvbhdn"
)

def write_wrapped_rc(out_fh, header, seq_chunks):
	if header is None:
		return
	full_seq = "".join(seq_chunks)
	rc_seq = full_seq.translate(COMPLEMENT_TABLE)[::-1]
	out_fh.write(header + "\n")
	for i in range(0, len(rc_seq), 100):
		out_fh.write(rc_seq[i:i + 100] + "\n")

with open(fasta_path, "r") as in_fh, open(tmp_path, "w", buffering=16 * 1024 * 1024) as out_fh:
	current_header = None
	seq_chunks = []

	for raw_line in in_fh:
		line = raw_line.strip()
		if not line:
			continue
		if line.startswith(">"):
			write_wrapped_rc(out_fh, current_header, seq_chunks)
			current_header = line
			seq_chunks = []
		else:
			seq_chunks.append(line)

	write_wrapped_rc(out_fh, current_header, seq_chunks)

os.replace(tmp_path, fasta_path)
EOF
