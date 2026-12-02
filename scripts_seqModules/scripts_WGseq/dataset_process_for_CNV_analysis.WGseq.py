# Input Arguments
#	1) user       : 'darren'
#	2) project    : 'test_Ca'
#	3) genome     : 'Candida_albicans_SC5314_etc'
#	4) genomeUser : ''
#	5) main_dir   : '/home/darren/public_html/Ymap/'
#	6) logName    :
#
# Process input files:
#	1) Raw CNV data                 : $main_dir"/users/"$user"/projects/"$project"/SNP_CNV_v1.txt".
#	2) FASTA file name              : $main_dir"/users/default/genomes/default/reference.txt",
#	                               or $main_dir"/users/"$user"/genomes/default/reference.txt" as $FastaName.
#	3) Coordinates of standard bins : $main_dir"/users/default/genomes/"$genome"/"$FastaName".standard_bins.fasta",
#	                               or $main_dir"/users/"$user"/genomes/"$genome"/"$FastaName".standard_bins.fasta".

# Generate output file:
#	1) a simplified pileup file containing average read counts per standard bin.   [chr_num,bp_start,bp_end, data_ave]
#		0) chr_num   : Numerical chromosome identifier, defined for each genome in "figure_details.txt".
#		1) bp_start  : Start bp coordinate along chromosome.
#		2) bp_end    : End bp coordinate along chromosome.
#		3) reads_ave : Average reads across fragment.
#		Comment lines in output begin with '#'.
#

import string, sys, re, time, os;
user       = sys.argv[1]
project    = sys.argv[2]
genome     = sys.argv[3]
genomeUser = sys.argv[4]
main_dir   = sys.argv[5]
logName    = sys.argv[6]
inputFile  = main_dir+"/users/"+user+"/projects/"+project+"/SNP_CNV_v1.txt"

t0 = time.process_time();

# Cache all log output in memory and write once at the end
log_buffer = [
	"\t\t*=======================================================================================================*\n",
	"\t\t| Log of 'scripts_seqModules/scripts_WGseq/dataset_process_for_CNV_analysis.WGseq.py'                   |\n",
	"\t\t*-------------------------------------------------------------------------------------------------------*\n",
	"\t\t|\n",
	"\t\t|\tIdentifying name of reference FASTA file.\n"
]


#============================================================================================================
# Find location of genome being used.
#------------------------------------------------------------------------------------------------------------
#genomeDirectory = main_dir+"/users/"+genomeUser+"/genomes/"+genome+"/"
#
#with open(logName, "a") as myfile:
#	myfile.write("\t\t|\n")
#
##============================================================================================================
## Load FastaName from 'reference.txt' for genome in use.
##------------------------------------------------------------------------------------------------------------
#with open(logName, "a") as myfile:
#	myfile.write("\t\t|\tIdentifying name of reference FASTA file.\n");
#reference_file = genomeDirectory + 'reference.txt';
#refFile        = open(reference_file,'r');
#FastaName      = refFile.read().strip();
#refFile.close();
#FastaName      = FastaName.replace(".fasta", "");
#with open(logName, "a") as myfile:
#	myfile.write("\t\t|\t\t'"+FastaName+"'\n");

genomeDirectory = os.path.join(main_dir, "users", genomeUser, "genomes", genome, "")
reference_file  = os.path.join(genomeDirectory, "reference.txt")

with open(reference_file, "r") as refFile:
	refFASTA = refFile.read().strip()

FastaName = refFASTA.replace(".fasta", "")
log_buffer.append(f"\t\t|\t\t'{FastaName}'\n")


#============================================================================================================
# Process standard-bin fragmented reference genome file.
#------------------------------------------------------------------------------------------------------------
log_buffer.append("\t\t|\tProcessing fragmented genome file for analysis bins.\n")

fragments_FASTA_file = os.path.join(genomeDirectory, FastaName + ".standard_bins.fasta")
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

			# [chr_num, bp_start, bp_end, reads_count, reads_max, reads_ave]
			fragments.append([chr_num, bp_start, bp_end, 0, 0, 0])

numFragments = len(fragments)
log_buffer.append("\t\t|\tThe fragmented genome FASTA file has been loaded.\n")

print("### " + str(time.process_time() - t0) + "seconds to parse restriction fragments from digested genome.")
t1 = time.process_time()
print("### Starting read count data processing.")


#============================================================================================================
# Process 'SNP_CNV_v1.txt' file to determine read count max and average.
#------------------------------------------------------------------------------------------------------------
log_buffer.append("\n\t\t|\tProcessing dataset 'SNP_CNV_v1.txt' file -> max and average read counts per fragment.\n")
log_buffer.append("\t\t|\tDetermining number of chromosomes of interest in genome.\n")

figureDefinition_file = os.path.join(genomeDirectory, "figure_definitions.txt")
with open(figureDefinition_file, "r") as figureDefinitionFile:
	figureDefinitionData = figureDefinitionFile.readlines()

chrName_maxcount = 0
for line in figureDefinitionData:
	if line and line[0] != "#":
		line_parts = line.strip().split()
		if line_parts and line_parts[0].isdigit():
			chr_num = int(float(line_parts[0]))
			if chr_num > chrName_maxcount:
				chrName_maxcount = chr_num

chrName = [[] for _ in range(chrName_maxcount)]
log_buffer.append("\t\t|\n")
log_buffer.append("\t\t|\t\tGathering name strings for chromosomes.\n")

chrNums   = []
chrNames  = []
chrLabels = []
chrShorts = []

for line in figureDefinitionData:
	if line and line[0] != "#":
		line_parts = line.strip().split()
		if line_parts and line_parts[0].isdigit():
			chr_num       = int(float(line_parts[0]))
			chr_label     = line_parts[2]
			chr_name      = line_parts[3]
			chr_nameShort = chr_label

			chrNums.append(chr_num)
			chrLabels.append(chr_label)
			chrNames.append(chr_name)
			chrShorts.append(chr_nameShort)

			if chr_num != 0:
				chrName[chr_num - 1] = chr_name
				log_buffer.append(f"\t\t|\t\t{chr_num} : {chr_name} = {chr_nameShort}\n")

chrCount = chrName_maxcount
log_buffer.append(f"\t\t|\t\tMax chr string : {chrCount}\n")

print("### InputFile = " + inputFile)
print("### Number of Chromosomes = " + str(chrCount))
for x in range(chrCount):
	if chrNums[x] != 0:
		print(f"### \t{x + 1} : {chrName[x]}")
print("### Number of bins across figure: " + str(numFragments))

log_buffer.append("\t\t|\n")
log_buffer.append("\t\t|\tGathering read coverage data for each fragment.")

# Build O(1) chromosome lookup and per-chromosome fragment lists
chr_to_num = {
	chrName[x]: x + 1
	for x in range(chrCount)
	if chrNums[x] != 0 and chrName[x]
}

frags_by_chr = {}
for frag in fragments:
	frags_by_chr.setdefault(frag[0], []).append(frag)

old_chr       = 0
last_frag_obj = None
log_count     = 0
log_offset    = 0
chr_frags     = []
frag_idx      = 0
num_chr_frags = 0

with open(inputFile, "r") as data:
	for line in data:
		parts = line.split("\t", 3)
		if len(parts) < 3:
			continue

		chr_name = parts[0]
		chr_num  = chr_to_num.get(chr_name, 0)

		if old_chr != chr_num:
			print(f"### chr change : {old_chr} -> {chr_num} = {chr_name}")
			log_buffer.append(f"\n\t\t|\n\t\t|\t{old_chr} -> {chr_num} = {chr_name}\n")
			log_buffer.append("\t\t|\t1........01........01........01........01........01........01........01........01........01........0\n")

			if chr_num != 0:
				if log_offset != 0:
					log_buffer.append("\t\t|\t" + (" " * (log_offset % 100)))
				chr_frags     = frags_by_chr.get(chr_num, [])
				num_chr_frags = len(chr_frags)
				frag_idx      = 0
			old_chr = chr_num

		if chr_num == 0 or frag_idx >= num_chr_frags:
			continue

		pos_point = int(parts[1])

		# Advance past bins ending before current position (O(1) amortized).
		while frag_idx < num_chr_frags and pos_point > chr_frags[frag_idx][2]:
			frag_idx += 1

		if frag_idx >= num_chr_frags:
			continue

		curr_frag = chr_frags[frag_idx]
		if curr_frag[1] <= pos_point <= curr_frag[2]:
			if last_frag_obj is not curr_frag:
				log_count  += 1
				log_offset += 1
				if ((log_count - 1) % 100) == 0:
					if (log_count - 1) == 0:
						log_buffer.append("\t\t|\t")
					else:
						log_buffer.append(f" {log_count - 1}\n\t\t|\t")
				log_buffer.append(".")
				last_frag_obj = curr_frag

			data_point = float(parts[2])
			curr_frag[3] += data_point
			if data_point > curr_frag[4]:
				curr_frag[4] = data_point

log_buffer.append("\n\t\t|\tCalculating average read coverage per fragment.\n")

for fragment in fragments:
	fragment[5] = fragment[3] / float(fragment[2] - fragment[1] + 1)

print("### " + str(time.process_time() - t1) + "seconds to process the pileup file.")
t2 = time.process_time()
print("### Number of fragments = " + str(numFragments))
print("### Data from each fragment: [chrNum, bpStart, bpEnd, aveDepth]")


#============================================================================================================
# Output condensed CNV per fragment information in a single buffered write.
#------------------------------------------------------------------------------------------------------------
out_lines = [
	f"{frag[0]}\t{frag[1]}\t{frag[2]}\t{frag[5]}\n"
	for frag in fragments
]
sys.stdout.write("".join(out_lines))

print("### " + str(time.process_time() - t1) + "seconds to output basic stats of each restriction fragment.")
print("### " + str(time.process_time() - t0) + "seconds to complete processing of fragment definitions.")

log_buffer.append("\t\t|\tOutput condensed CNV per fragment information.\n")
log_buffer.append("\t\t|\tTime to process = " + str(time.process_time() - t0) + "\n")
log_buffer.append("\t\t*-------------------------------------------------------------------------------------------------------*\n")
log_buffer.append("\t\t| End of Log from 'scripts_seqModules/scripts_WGseq/dataset_process_for_CNV_analysis.WGseq.py'          |\n")
log_buffer.append("\t\t*=======================================================================================================*\n")

with open(logName, "a") as myfile:
	myfile.write("".join(log_buffer))
