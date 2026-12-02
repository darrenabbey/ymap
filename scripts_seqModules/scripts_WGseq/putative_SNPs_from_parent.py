k#!/usr/bin/env python3
###
### Simplify parental putative_SNP list to contain only those loci with an allelic ratio on range [0.25 .. 0.75].
###
### Uses genome definition files to only output data lines for chromosomes of interest.
###
###     genome            = sys.argv[ 1]
###     genomeUser        = sys.argv[ 2]
###     projectChild      = sys.argv[ 3]
###     projectChildUser  = sys.argv[ 4]
###     projectParent     = sys.argv[ 5]
###     projectParentUser = sys.argv[ 6]
###     main_dir          = sys.argv[ 7]

import os
import sys
import time

genome            = sys.argv[1]
genomeUser        = sys.argv[2]
projectChild      = sys.argv[3]
projectChildUser  = sys.argv[4]
projectParent     = sys.argv[5]
projectParentUser = sys.argv[6]
main_dir          = sys.argv[7]

logName     = os.path.join(main_dir, "users", projectChildUser, "projects", projectChild, "process_log.txt")
inputFile_P = os.path.join(main_dir, "users", projectParentUser, "projects", projectParent, "putative_SNPs_v4.txt")

t0 = time.process_time()

# Cache all log lines in memory and write once at completion
log_buffer = [
	"\t\t*====================================================================================*\n",
	"\t\t| Log of 'scripts_seqModules/scripts_ddRADseq/putative_SNPs_from_parent.py'          |\n",
	"\t\t*------------------------------------------------------------------------------------*\n",
	"\t\t|\tIdentifying name of reference FASTA file.\n",
]

#============================================================================================================
# Find location of genome and load FastaName from 'reference.txt'.
#------------------------------------------------------------------------------------------------------------
genomeDirectory = os.path.join(main_dir, "users", genomeUser, "genomes", genome)
reference_file  = os.path.join(genomeDirectory, "reference.txt")

with open(reference_file, "r") as refFile:
	FastaName = refFile.read().strip().replace(".fasta", "")

#============================================================================================================
# Process 'figure_definitions.txt' for chromosomes of interest.
#------------------------------------------------------------------------------------------------------------
log_buffer.append("\t\t|\tProcessing parent 'putative_SNPs_v4' file -> het loci.\n")
log_buffer.append("\t\t|\tDetermining number of chromosomes of interest in genome.\n")

figureDefinition_file = os.path.join(genomeDirectory, "figure_definitions.txt")
with open(figureDefinition_file, "r") as figureDefinitionFile:
	figureDefinitionData = figureDefinitionFile.readlines()

chrName_maxcount = 0
parsed_defs = []
for line in figureDefinitionData:
	if line and not line.startswith("#"):
		line_parts = line.strip().split()
		if line_parts and line_parts[0].isdigit():
			chr_num   = int(float(line_parts[0]))
			chr_label = line_parts[2]
			chr_name  = line_parts[3]
			parsed_defs.append((chr_num, chr_label, chr_name))
			if chr_num > chrName_maxcount:
				chrName_maxcount = chr_num

chrName = [[] for _ in range(chrName_maxcount)]
log_buffer.append("\t\t|\tGathering name strings for chromosomes.\n")

chrNums = []
for chr_num, chr_label, chr_name in parsed_defs:
	chrNums.append(chr_num)
	if chr_num != 0:
		chrName[chr_num - 1] = chr_name
		log_buffer.append(f"\t\t|\t\t{chr_num} : {chr_name} = {chr_label}\n")

chrCount = chrName_maxcount
log_buffer.append(f"\t\t|\t\tMax chr string : {chrCount}\n")
log_buffer.append("\t\t|\tOpen parent 'putative_SNPs_v4.txt' file.\n")

print("### Chromosomes of interest : ")
for x in range(chrCount):
	if chrNums[x] != 0:
		print(f"### \t{x + 1} : {chrName[x]}")

log_buffer.append("\t\t|\tGathering data from putative SNP loci in parent.\n")

print("### Data lines for each het locus in parent : [chromosome_name, bp_coordinate, countA, countT, countG, countC]")

#============================================================================================================
# Output section, using caching to reduce file system calls.
#------------------------------------------------------------------------------------------------------------
valid_chrs = {
	chrName[x]
	for x in range(chrCount)
	if chrNums[x] != 0 and chrName[x]
}

out_lines = []

with open(inputFile_P, "r") as data_P:
	for line_P in data_P:
		parts = line_P.strip().split("\t")
		if len(parts) < 7:
			continue

		P_chr_name = parts[0]
		if P_chr_name not in valid_chrs:
			continue

		cA = int(float(parts[3]))
		cT = int(float(parts[4]))
		cG = int(float(parts[5]))
		cC = int(float(parts[6]))

		total = cA + cT + cG + cC
		if total > 20:
			max_count = max(cA, cT, cG, cC)
			ratio = max_count / float(total)
			if 0.25 < ratio < 0.75:
				out_lines.append(
					f"{P_chr_name}\t{parts[1]}\t{parts[3]}\t{parts[4]}\t{parts[5]}\t{parts[6]}\n"
				)
				if len(out_lines) >= 10000:
					sys.stdout.write("".join(out_lines))
					out_lines.clear()

if out_lines:
	sys.stdout.write("".join(out_lines))

#------------------------------------------------------------------------------------------------------------
# End of main code block.
#============================================================================================================


print("### End of preprocessed parental SNP, child SNP data.")

log_buffer.append(f"\t\t|\tTime to process = {time.process_time() - t0}\n")
log_buffer.append("\t\t*---------------------------------------------------------------------------*\n")
log_buffer.append("\t\t| End of 'scripts_seqModules/scripts_ddRADseq/putative_SNPs_from_parent.py' |\n")
log_buffer.append("\t\t*===========================================================================*\n")

# Flush entire cached log to disk in one single write
with open(logName, "a") as myfile:
	myfile.write("".join(log_buffer))

