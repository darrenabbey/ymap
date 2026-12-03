#!/bin/sh
set -e

#===================================================================================================================================
# Translate Gareth's pileup format into the pileup formats used by the pipeline.
#-----------------------------------------------------------------------------------------------------------------------------------
user="$1"
project="$2"
inputFile="$3"
main_dir="$(pwd)/../.."

projectDirectory="$main_dir/users/$user/projects/$project"
logFile="$projectDirectory/process_log.txt"
outputFile1="$projectDirectory/putative_SNPs_v4.txt"
outputFile2="$projectDirectory/SNP_CNV_v1.txt"

if [ -f "$inputFile" ]; then
	resolvedInput="$inputFile"
else
	resolvedInput="$projectDirectory/$inputFile"
fi

echo "projectDirectory   = $projectDirectory"
echo "logFile            = $logFile"

# Single buffered write for initial log block
printf '%b' "\t\t| Shell : Convert the uploaded tab-delimited text data to pileup formats used in the pipeline.\n\
\t\t|\t*===========================================================*\n\
\t\t|\t| Log of 'scripts_seqModules/Gareth2pileups.sh'             |\n\
\t\t|\t*-----------------------------------------------------------*\n\
\t\t|\t| Arguments:\n\
\t\t|\t|     user      = $user\n\
\t\t|\t|     project   = $project\n\
\t\t|\t|     main_dir  = $main_dir\n\
\t\t|\t|     inputFile = $inputFile\n\
\t\t|\t| \n\
\t\t|\t| inputFile is a tab-delimited-text file, with optional columns in parentheses.\n\
\t\t|\t|         1\tChromosome name string.\n\
\t\t|\t|         2\tBp coordinate.\n\
\t\t|\t|         3\tPrimary base call.\n\
\t\t|\t|         4\tNumber of reads with primary base call.\n\
\t\t|\t|         (5)\tSecondary base call.\n\
\t\t|\t|         (6)\tNumber of reads with secondary base call.\n\
\t\t|\t|         (7)\tTertiary base call.\n\
\t\t|\t|         (8)\tNumber of reads with tertiary base call.\n\
\t\t|\t|         (9)\tQuaternary base call.\n\
\t\t|\t|         (10)\tNumber of reads with quaternary base call.\n\
\t\t|\t| \n\
\t\t|\t| Output files are placed in the project directory:\n\
\t\t|\t|        putative_SNPs_v4.txt\n\
\t\t|\t|        SNP_CNV_v1.txt\n\
\t\t|\t| \n\
\t\t|\t| Processing txt file to produce pileups.\n" >> "$logFile"

# Single-pass C awk conversion with 16 MB block-buffered output
LC_ALL=C stdbuf -o 16M awk -v out1="$outputFile1" -v out2="$outputFile2" '
	BEGIN {
		FS = "[ \t]+"
		OFS = "\t"
		prev_chr = ""
	}
	{
		sub(/\r$/, "")
		if ($0 == "" || substr($1, 1, 1) == "#") next

		chr   = $1
		coord = $2
		ref   = toupper($3)

		if (chr != prev_chr) {
			print "Current chromosome = " chr
			prev_chr = chr
		}

		c["A"] = 0; c["T"] = 0; c["G"] = 0; c["C"] = 0
		e["A"] = 0; e["T"] = 0; e["G"] = 0; e["C"] = 0

		for (i = 3; i <= 9 && i <= NF; i += 2) {
			b = toupper($i)
			cnt = $(i + 1) + 0
			if (b == "A" || b == "T" || b == "G" || b == "C") {
				c[b] = cnt
				e[b] = 1
			}
		}

		total = c["A"] + c["T"] + c["G"] + c["C"]
		distinct = e["A"] + e["T"] + e["G"] + e["C"]

		if (distinct > 1) {
			print chr, coord, ref, c["A"], c["T"], c["G"], c["C"] > out1
		}
		print chr, coord, total, ref, c["A"], c["T"], c["G"], c["C"] > out2
	}
	END {
		close(out1)
		close(out2)
	}
' "$resolvedInput"

# Ensure both output files exist even if input had zero polymorphic sites
: >> "$outputFile1"
: >> "$outputFile2"

printf '%b' "\t\t|\t*-----------------------------------------------------------*\n\
\t\t|\t| 'scripts_seqModules/Gareth2pileups.sh' has completed.     |\n\
\t\t|\t*===========================================================*\n" >> "$logFile"
