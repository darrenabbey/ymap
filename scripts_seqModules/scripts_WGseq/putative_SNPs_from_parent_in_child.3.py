#!/usr/bin/env python3
###
### Simplify child putative_SNP list to contain only those loci with an allelic ratio on range [0.25 .. 0.75] in the parent dataset.
###
### Uses genome definition files to only output data lines for chromosomes of interest.
###

import os
import sys
import time

genome           = sys.argv[1]
genomeUser       = sys.argv[2]
projectChild     = sys.argv[3]
projectChildUser = sys.argv[4]
main_dir         = sys.argv[5]

logName            = os.path.join(main_dir, "users", projectChildUser, "projects", projectChild, "process_log.txt")
inputFile_trimmedP = os.path.join(main_dir, "users", projectChildUser, "projects", projectChild, "trimmed_SNPs_v5.parent.txt")
inputFile_C        = os.path.join(main_dir, "users", projectChildUser, "projects", projectChild, "SNP_CNV_v1.txt")

t0 = time.process_time()

# Cache all log lines in memory and write once at completion
log_buffer = [
	"\t\t*======================================================================================*\n",
	"\t\t| Log of 'scripts_seqModules/scripts_ddRADseq/putative_SNPs_from_parent_in_child.3.py' |\n",
	"\t\t*--------------------------------------------------------------------------------------*\n",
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
log_buffer.append("\t\t|\tProcessing 'putative_SNPs_v5' file -> het loci.\n")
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
log_buffer.append("\t\t|\tOpen 'trimmed_SNPs_v5.parent.txt' file.\n")

print("### Chromosomes of interest : ")
for x in range(chrCount):
	if chrNums[x] != 0:
		print(f"### \t{x + 1} : {chrName[x]}")

# O(1) set of valid nuclear chromosome names
valid_chrs = {
	chrName[x]
	for x in range(chrCount)
	if chrNums[x] != 0 and chrName[x]
}

# Process "trimmed_SNPs_v5.parent.txt" file containing SNP position data from the parent.
log_buffer.append("\t\t|\tLoading SNP coordinates from parent dataset.\n")
print("### Data lines for each het locus in parent : [chromosome_name, bp_coordinate, countA, countT, countG, countC]")

parent_SNPs    = []
parent_SNP_set = set()
old_P_chrName  = None

with open(inputFile_trimmedP, "r") as data_P:
	for line_P in data_P:
		if not line_P or line_P[0] == "#":
			continue
		parts = line_P.strip().split("\t")
		if len(parts) < 2:
			continue
		P_chrName = parts[0]
		if P_chrName not in valid_chrs:
			continue
		P_position = parts[1]

		if P_chrName != old_P_chrName:
			log_buffer.append(f"\t\t|\t\tchr = {P_chrName}\n")
			old_P_chrName = P_chrName

		key = (P_chrName, P_position)
		parent_SNPs.append(key)
		parent_SNP_set.add(key)

# Process child dataset for matches to parent (O(1) set lookup per line).
log_buffer.append("\t\t|\tScreening through child dataset for coordinates matching parental SNP coordinates.\n")
child_SNP_map = {}
old_C_chrName = None

with open(inputFile_C, "r") as data_C:
	for line_C in data_C:
		if not line_C or line_C[0] == "#":
			continue
		parts = line_C.strip().split("\t")
		if len(parts) < 8:
			continue
		C_chrName = parts[0]
		if C_chrName not in valid_chrs:
			continue

		if C_chrName != old_C_chrName:
			log_buffer.append(f"\t\t|\t\tchr = {C_chrName}\n")
			old_C_chrName = C_chrName

		key = (C_chrName, parts[1])
		if key in parent_SNP_set:
			# Store tab-joined counts [A, T, G, C] directly
			child_SNP_map[key] = f"{parts[4]}\t{parts[5]}\t{parts[6]}\t{parts[7]}"

# Output child lines from parent positions (O(1) dict lookup + buffered stdout).
log_buffer.append("\t\t|\tOutputting lines from child dataset that match coordinates of parental SNP coordinates.\n")

out_lines = []
for key in parent_SNPs:
	counts_str = child_SNP_map.get(key, "0\t0\t0\t0")
	out_lines.append(f"{key[0]}\t{key[1]}\t{counts_str}\n")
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
log_buffer.append("\t\t*--------------------------------------------------------------------------------------*\n")
log_buffer.append("\t\t| End of 'scripts_seqModules/scripts_ddRADseq/putative_SNPs_from_parent_in_child.3.py' |\n")
log_buffer.append("\t\t*======================================================================================*\n")

# Flush entire cached log to disk in one single write
with open(logName, "a") as myfile:
	myfile.write("".join(log_buffer))
