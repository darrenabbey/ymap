# Input Arguments
#	1) genome	: name of the genome being used.
#	2) genome user	: user who installed the genome, usually "default".
#	3) hapmap	: name of the hapmap or parent project dataset (both contain a "SNPdata_parent.txt" file).
#	4) hapmap user	: user who created the hapmap, usually "default".
#	5) project	: name of the current project.
#	6) project user	: user who created the current project.
#	7) main_dir	: '/home/darren/public_html/Ymap/'
#	8) log Name	:
#	9) run mode	: "hapmap" or "LOH" modes.
#
# Process input files:
#	1) Raw SNP data         	        : $main_dir"/users/"$user"/projects/"$project"/SNP_CNV_v1.txt".
#	2) Hapmap file				: $main_dir"/users/"$hapmapUser"/hapmaps/"$hapmap"/SNPdata_parent.txt"
#	2) file containing name of genome	: $main_dir"/users/default/genomes/default/reference.txt" or $main_dir"/users/"$user"/genomes/default/reference.txt"
#	3) FASTA file with bin coordinates	: $main_dir"/users/default/genomes/"$genome"/"$FastaName".standard_bins.fasta" or $main_dir"/users/"$user"/genomes/"$genome"/"$FastaName".standard_bins.fasta"

# Generate output file:
#	1) a simplified pileup file containing number of parental het loci that are [HOM, HET, oddHET] in dataset per standard bin.
#		0) chr_num  : Numerical chromosome identifier, defined for each genome in "figure_details.txt".
#		1) bp_start : Start bp coordinate along chromosome.
#		2) bp_end   : End bp coordinate along chromosome.
#		3) list of phased data ratios.
#		4) list of unphased data ratios.
#		5) list of phased data coordinates.
#		6) list of unphased data coordinates.
#		7) list of phased data alleles.
#		8) list of unphased data alleles.
#		Comment lines in output begin with '#'.
#

#!/usr/bin/env python3
import os
import sys
import time

genome      = sys.argv[1]
genomeUser  = sys.argv[2]
hapmap      = sys.argv[3]  # 'hapmap' or 'parent project'
hapmapUser  = sys.argv[4]  # 'hapmap user' or 'parent project user'
project     = sys.argv[5]  # 'child project'
projectUser = sys.argv[6]  # 'child project user'
main_dir    = sys.argv[7]
logName     = sys.argv[8]
runMode     = sys.argv[9]  # 'hapmap' or 'LOH' modes

# Cache all log lines in memory and write once at completion
log_buffer = [
	"\t\t*=======================================================================================*\n",
	"\t\t| Log of 'scripts_seqModules/scripts_WGseq/dataset_process_for_SNP_analysis.WGseq.py'   |\n",
	"\t\t*---------------------------------------------------------------------------------------*\n",
	"\t\t| Input arguments:\n",
	f"\t\t|     genome      = {genome}\n",
	f"\t\t|     genomeUser  = {genomeUser}\n",
]

if runMode == "hapmap":
	log_buffer.append(f"\t\t|     hapmap      = {hapmap}\n")
	log_buffer.append(f"\t\t|     hapmapUser  = {hapmapUser}\n")
else:
	log_buffer.append(f"\t\t|     parent      = {hapmap}\n")
	log_buffer.append(f"\t\t|     parentUser  = {hapmapUser}\n")

log_buffer.extend([
	f"\t\t|     project     = {project}\n",
	f"\t\t|     projectUser = {projectUser}\n",
	f"\t\t|     main_dir    = {main_dir}\n",
	f"\t\t|     logName     = {logName}\n",
	f"\t\t|     runMode     = {runMode}\n",
	"\t\t*---------------------------------------------------------------------------------------*\n",
])

if runMode == "hapmap":
	parentDatafile = os.path.join(main_dir, "users", hapmapUser, "hapmaps", hapmap, "SNPdata_parent.txt")
	log_buffer.append("\t\t|\trunMode = 'hapmap'\n")
	log_buffer.append(f"\t\t|\t    Comparing project '{project}' to hapmap '{hapmap}'.\n")
elif runMode == "LOH":
	parentDatafile = os.path.join(main_dir, "users", projectUser, "projects", project, "SNPdata_parent.txt")
	log_buffer.append("\t\t|\trunMode = 'LOH'\n")
	log_buffer.append(f"\t\t|\t    Comparing project '{project}' to parent project '{hapmap}'.\n")

childDatafile = os.path.join(main_dir, "users", projectUser, "projects", project, "SNP_CNV_v1.txt")

t0 = time.process_time()


#============================================================================================================
# Find location of genome and load FastaName from 'reference.txt'.
#------------------------------------------------------------------------------------------------------------
genomeDirectory = os.path.join(main_dir, "users", genomeUser, "genomes", genome)
log_buffer.append("\t\t|\tIdentifying name of reference FASTA file.\n")

reference_file = os.path.join(genomeDirectory, "reference.txt")
with open(reference_file, "r") as refFile:
	refFASTA = refFile.read().strip()

FastaName = refFASTA.replace(".fasta", "")
log_buffer.append(f"\t\t|\t\t'{FastaName}'\n")


#============================================================================================================
# Process standard-bin fragmented reference genome file.
#------------------------------------------------------------------------------------------------------------
log_buffer.append("\t\t|\tProcessing standard bin fragmented genome file.\n")

fragments_FASTA_file = os.path.join(genomeDirectory, f"{FastaName}.standard_bins.fasta")
fragments = []
usable_labels = {"[*]", "[gene]", "[intergenic]"}

with open(fragments_FASTA_file, "r") as fragments_FASTA_data:
	for line in fragments_FASTA_data:
		trimmed_line = line.strip()
		if not trimmed_line.startswith(">"):
			continue

		line_parts = trimmed_line.split()
		if len(line_parts) > 3 and line_parts[3] in usable_labels:
			chr_num = int(line_parts[0].split(".")[-1].replace("chr", ""))
			coordinates = line_parts[1].replace("(", "").replace(")", "").replace("..", " ").split()
			bp_start = int(coordinates[0])
			bp_end   = int(coordinates[1])

			# [chr_num, bp_start, bp_end, phasedData, unphasedData, phasedCoord, unphasedCoord, phasedAllele, unphasedAllele]
			fragments.append([chr_num, bp_start, bp_end, [], [], [], [], [], []])

numFragments = len(fragments)
log_buffer.append("\t\t|\tThe standard bin fragmented genome FASTA file has been loaded.\n")

print(f"### {time.process_time() - t0}seconds to parse fragments from genome.")
t1 = time.process_time()
print("### Starting read count data processing.")

#============================================================================================================
# Look up chromosome name strings for genome in use from 'figure_definitions.txt'.
#------------------------------------------------------------------------------------------------------------
log_buffer.append("\t\t|\tProcessing 'SNPdata_parent.txt' file -> het loci.\n")
log_buffer.append("\t\t|\tDetermining number of chromosomes of interest in genome.\n")

figureDefinition_file = os.path.join(genomeDirectory, "figure_definitions.txt")
with open(figureDefinition_file, "r") as f:
        figureDefinitionData = f.readlines()

chrName_maxcount = 0
chrNums          = []
chrNames         = []
chrLabels        = []
chrShorts        = []
chrName          = []
chr_name_to_num  = {}

log_buffer.append("\t\t|\tGathering name strings for chromosomes.\n")

for line in figureDefinitionData:
	trimmed = line.strip()
	if trimmed and not trimmed.startswith("#"):
		line_parts = trimmed.split()
		if line_parts and line_parts[0].isdigit():
			chr_num   = int(line_parts[0])
			chr_label = line_parts[2]
			chr_name  = line_parts[3]

			if chr_num > chrName_maxcount:
				chrName_maxcount = chr_num

			chrNums.append(chr_num)
			chrLabels.append(chr_label)
			chrNames.append(chr_name)
			chrShorts.append(chr_label)
			chrName.append(chr_name)

			if chr_num != 0:
				chr_name_to_num[chr_name] = chr_num

			log_buffer.append(f"\t\t|\t\t{chr_num} : {chr_name} = {chr_label}\n")

chrCount = chrName_maxcount
log_buffer.append(f"\t\t|\t\tMax chr string : {chrCount}\n")
log_buffer.append("\t\t|\tProcessing datasetParent 'SNPdata_parent.txt' file => het loci.\n")

print(f"### Number of Chromosomes = {chrCount}")
for x in range(len(chrNums)):
	if chrNums[x] != 0:
		print(f"### \t{chrNums[x]} : {chrNames[x]}")
print(f"###{numFragments}")

log_buffer.append("\t\t|\tGathering read coverage data for each fragment.\n")
log_buffer.append(f"\t\t|\tparent data file = '{parentDatafile}'\n")
log_buffer.append(f"\t\t|\tchild data file  = '{childDatafile}'")

print(f"### parentDatafile = {parentDatafile}")


def next_valid_child_line(fh):
	while True:
		raw = fh.readline()
		if not raw:
			return ""
		cleaned = raw.strip()
		if cleaned and not cleaned.startswith("#"):
			return cleaned


#============================================================================================================
# Process 'SNPdata_parent.txt' against 'SNP_CNV_v1.txt'.
#------------------------------------------------------------------------------------------------------------
count            = 0
old_chr          = 0
fragment_found   = 0
current_fragment = 0
log_count        = 0
log_offset       = 0
childLine        = ""
empty_line_count = 0

with open(parentDatafile, "r") as data, open(childDatafile, "r") as searchTarget:
	for line in data:
		if line.startswith("#") or not line.strip():
			continue

		count += 1
		parentLine  = line.strip().split("\t")
		P_chr_name  = parentLine[0]
		P_position  = int(parentLine[1])
		P_allele1   = parentLine[2]
		P_allele2   = parentLine[3]
		phasingData = [int(x) for x in parentLine[4:] if x.strip()]

		if any(x in (11, 12) for x in phasingData):
			continue

		if len(phasingData) == 0 or 10 in phasingData:
			phaseCall = 10
		else:
			phaseAvg = sum(phasingData) / len(phasingData)
			if phaseAvg <= 0.25:
				phaseCall = 0
			elif phaseAvg >= 0.75:
				phaseCall = 1
			else:
				phaseCall = 10

		P_chr = chr_name_to_num.get(P_chr_name, 0)
		if P_chr == 0:
			continue

		if old_chr != P_chr:
			print(f"### chr change : {old_chr} -> {P_chr}")
			log_buffer.append(f"\n\t\t|\n\t\t|\t{old_chr} -> {P_chr} = {P_chr_name}\n")
			log_buffer.append("\t\t|\t1........01........01........01........01........01........01........01........01........01........0")
			log_offset_string = " " * (log_offset % 100)
			log_buffer.append(f"\n\t\t|\t{log_offset_string}")

			old_chr          = P_chr
			count            = 1
			fragment_found   = 0
			current_fragment = 0

		if fragment_found == 1:
			if P_chr != fragments[current_fragment][0] or P_position > fragments[current_fragment][2]:
				fragment_found = 0

		if fragment_found == 0:
			for frag in range(current_fragment, numFragments):
				frag_chr, frag_start, frag_end = fragments[frag][:3]

				if frag_chr > P_chr or (frag_chr == P_chr and frag_start > P_position):
					current_fragment = frag
					break

				if frag_chr == P_chr and frag_start <= P_position <= frag_end:
					fragment_found = 1
					current_fragment = frag
					break

		if fragment_found == 1:
			if count % 10 == 0:
				log_count  += 1
				log_offset += 1
				log_buffer.append(".")
				if log_count % 100 == 0:
					log_buffer.append("\n\t\t|\t")

		if not childLine:
			childLine = next_valid_child_line(searchTarget)
			if not childLine:
				empty_line_count += 1

		if childLine and empty_line_count < 2:
			childLine_parts = childLine.split("\t")
			C_chr_name      = childLine_parts[0]
			C_position      = int(childLine_parts[1])
			C_chr           = chr_name_to_num.get(C_chr_name, 0)

			while childLine and (C_chr == 0 or P_chr > C_chr):
				childLine = next_valid_child_line(searchTarget)
				if not childLine:
					empty_line_count += 1
					break
				childLine_parts = childLine.split("\t")
				C_chr_name      = childLine_parts[0]
				C_position      = int(childLine_parts[1])
				C_chr           = chr_name_to_num.get(C_chr_name, 0)

			while childLine and P_chr == C_chr and P_position > C_position:
				childLine = next_valid_child_line(searchTarget)
				if not childLine:
					empty_line_count += 1
					break
				childLine_parts = childLine.split("\t")
				C_chr_name      = childLine_parts[0]
				C_position      = int(childLine_parts[1])
				C_chr           = chr_name_to_num.get(C_chr_name, 0)

			result = ""
			if childLine and P_chr == C_chr and P_position == C_position:
				result    = childLine
				childLine = ""

			C_ratio = 0.0
			C_valid = 0
			if result != "":
				C_countA = int(float(childLine_parts[4]))
				C_countT = int(float(childLine_parts[5]))
				C_countG = int(float(childLine_parts[6]))
				C_countC = int(float(childLine_parts[7]))

				total_sum = C_countA + C_countT + C_countG + C_countC
				if total_sum > 0:
					alleleData    = [(C_countA, "A"), (C_countT, "T"), (C_countG, "G"), (C_countC, "C")]
					sortedAlleles = sorted(alleleData, key=lambda x: x[0])
					C_maxCount    = sortedAlleles[3][0]
					C_maxAllele   = sortedAlleles[3][1]

					C_ratio = float(C_maxCount) / float(total_sum)

					if phaseCall == 1:
						P_allele1, P_allele2 = P_allele2, P_allele1
						if C_maxAllele == P_allele1:
							C_ratio = 1.0 - C_ratio
					elif phaseCall == 0:
						if C_maxAllele == P_allele1:
							C_ratio = 1.0 - C_ratio
					else:
						C_maxAllele = "Z"

					C_valid       = 1
					allele_string = f"{C_maxAllele}:{P_allele1}/{P_allele2}"

			if fragment_found == 1 and C_valid == 1:
				curr_frag = fragments[current_fragment]
				if phaseCall in (0, 1):
					curr_frag[3].append(str(C_ratio))
					curr_frag[5].append(str(C_position))
					curr_frag[7].append(allele_string)
				else:
					curr_frag[4].append(str(C_ratio))
					curr_frag[6].append(str(C_position))
					curr_frag[8].append(allele_string)

			if P_position >= fragments[current_fragment][2]:
				fragment_found = 0

print(f"### {time.process_time() - t1:.4f} seconds to parse project SNP data.")
t2 = time.process_time()
print(f"### Number of fragments = {numFragments}")
print("### Data from each fragment: [chrNum, bpStart, bpEnd, Max, Ave, Length]")


#============================================================================================================
# Output data per standard-bin fragment in a single buffered write.
#------------------------------------------------------------------------------------------------------------
log_buffer.append("\n\t\t|\tOutputting LOH status counts of standard-bin fragmented genome.\n")
out_lines = [
	"# chr_num\tbp_start\tbp_end\tphasedData\tunphasedData\tphasedCoordinate\tunphasedCoordinate\tphasedAllele\tunphasedAllele\n"
]
for frag in fragments:
	out_lines.append(
		f"{frag[0]}\t{frag[1]}\t{frag[2]}\t"
		f"({','.join(frag[3])})\t({','.join(frag[4])})\t"
		f"({','.join(frag[5])})\t({','.join(frag[6])})\t"
		f"({','.join(frag[7])})\t({','.join(frag[8])})\n"
	)
sys.stdout.write("".join(out_lines))
print("###", time.process_time() - t1, "seconds to output basic stats of each fragment.")
print("###", time.process_time() - t0, "seconds to complete processing of fragment definitions.")
log_buffer.append(f"\t\t|\tTime to process = {time.process_time() - t0}\n")
log_buffer.append("\t\t*-----------------------------------------------------------------------------------------*\n")
log_buffer.append("\t\t| 'scripts_seqModules/scripts_WGseq/dataset_process_for_SNP_analysis.WGseq.py' completed. |\n")
log_buffer.append("\t\t*=========================================================================================*\n")


#============================================================================================================
# Flush entire cached log to disk in one single write
#------------------------------------------------------------------------------------------------------------
with open(logName, "a") as myfile:
	myfile.write("".join(log_buffer))
