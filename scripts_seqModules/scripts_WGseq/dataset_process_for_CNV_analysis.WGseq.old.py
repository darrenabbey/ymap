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


##============================================================================================================
## Process standard-bin fragmented reference genome file.
##------------------------------------------------------------------------------------------------------------
# Example FASTQ header line.
#     >Ca_a.chr1 (9638..10115) (478bp) [*]
# FASTA entries with header lines ending in '[gene]' or '[intergenic]' are usable.
#with open(logName, "a") as myfile:
#	myfile.write("\t\t|\tProcessing fragmented genome file for analysis bins.\n");
#
## Find name of genome FASTA file for species being examined.
##     Read in and parse : "links_dir/main_script_dir/genome_specific/[genome]/reference.txt"
#workingDir     = os.path.join(main_dir, 'users', genomeUser, 'genomes', genome, '');
#reference_file = os.path.join(workingDir, 'reference.txt');
#with open(reference_file, 'r') as refFile:
#	refFASTA = refFile.read().strip();
#
## Open standard-fragmented genome FASTQ file.
#fragments_FASTA_file = os.path.join(workingDir, refFASTA.replace('.fasta', '.standard_bins.fasta'));
#
#fragments = [];
#usable_labels = {'[*]', '[gene]', '[intergenic]'};
#
#current_header = None;  # Tracks the active valid header line.
#
#with open(fragments_FASTA_file, 'r') as fragments_FASTA_data:
#	for line in fragments_FASTA_data:
#		trimmed_line = line.strip();
#
#		# Only process header lines; skip blank lines and sequence lines.
#		if not trimmed_line.startswith(">"):
#			continue;
#
#		line_parts = trimmed_line.split();
#
#		if len(line_parts) > 3:
#			chrGenomeAndNum_string = line_parts[0];
#			bp_coordinate_string   = line_parts[1];
#			fragment_size_string   = line_parts[2];
#			fragment_usable_string = line_parts[3];
#
#			if fragment_usable_string in usable_labels:
#				# Parse chromosome number.
#				string_fragments = chrGenomeAndNum_string.split(".");
#				chrNum_string    = string_fragments[-1];
#				chr_num          = int(chrNum_string.replace("chr", ""));
#
#				# Parse coordinates.
#				coordinates = bp_coordinate_string.replace('(', '').replace(')', '').replace('..', ' ').split();
#				bp_start    = int(coordinates[0]);
#				bp_end      = int(coordinates[1]);
#
#				# Core initialization placeholders for downstream CNV data additions
#				reads_count = 0;  # placeholder value.
#				reads_max   = 0;  # placeholder value.
#				reads_ave   = 0;  # placeholder value.
#
#				fragments.append([
#					chr_num, bp_start, bp_end,
#					reads_count, reads_max, reads_ave
#				]);
#
#fragment_counter = len(fragments);
#
#with open(logName, "a") as myfile:
#	myfile.write("\t\t|\tThe fragmented genome FASTA file has been loaded.\n");
#
## Put fragment counter into a general use variable.
#numFragments = len(fragments);
##------------------------------------------------------------------------------------------------------------
## End of code section to parse restriction fragments from genome.
##============================================================================================================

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


##============================================================================================================
## Process 'SNP_CNV_v1.txt' file to determine read count max and average.
##------------------------------------------------------------------------------------------------------------
#with open(logName, "a") as myfile:
#	myfile.write("\n\t\t|\tProcessing dataset 'SNP_CNV_v1.txt' file -> max and average read counts per fragment.\n")
#
## Look up chromosome name strings for genome in use.
##     Read in and parse : "links_dir/main_script_dir/genome_specific/[genome]/figure_definitions.txt"
#figureDefinition_file  = genomeDirectory + 'figure_definitions.txt'
#figureDefinitionFile   = open(figureDefinition_file,'r')
#figureDefinitionData   = figureDefinitionFile.readlines()
#
## Example lines in figureDefinition_file:
##     Chr  Use   Label   Name                         posX   posY   width   height
##     1    1     Chr1    Ca21chr1_C_albicans_SC5314   0.15   0.8    0.8     0.0625
##     2    1     Chr2    Ca21chr2_C_albicans_SC5314   0.15   0.7    *       0.0625
##     0    0     Mito    Ca19-mtDNA                   0.0    0.0    0.0     0.0
#with open(logName, "a") as myfile:
#	myfile.write("\t\t|\tDetermining number of chromosomes of interest in genome.\n")
#
## Determine the number of chromosomes of interest in genome.
#chrName_maxcount = 0
#for line in figureDefinitionData:
#	if (len(line) > 0):
#		if (line[0] != "#"):
#			line_parts = line.strip().split();
#			if (len(line_parts) > 0):
#				chr_num = line_parts[0]
#				if chr_num.isdigit():
#					chr_num    = int(float(line_parts[0]))
#					chr_use    = int(float(line_parts[1]))
#					chr_label  = line_parts[2]
#					chr_name   = line_parts[3]
#					if chr_num > chrName_maxcount:
#						chrName_maxcount = chr_num
#figureDefinitionFile.close()
#
## Pre-allocate chrName_array
#chrName = []
#for x in range(0, chrName_maxcount):
#	chrName.append([])
#
#with open(logName, "a") as myfile:
#	myfile.write("\t\t|\n");
#	myfile.write("\t\t|\t\tGathering name strings for chromosomes.\n");
#
## Gather name strings for chromosomes, in order.
#figureDefinitionFile  = open(figureDefinition_file,'r')
#chrCounter = 0;
#chrNums    = [];
#chrNames   = [];
#chrLabels  = [];
#chrShorts  = [];
#for line in figureDefinitionData:
#	if (len(line) > 0):
#		if (line[0] != "#"):
#			line_parts = line.strip().split();
#			if (len(line_parts) > 0):
#				chr_num = line_parts[0]
#				if chr_num.isdigit():
#					chr_num                        = int(float(line_parts[0]))
#					chrNums.append(chr_num);
#					chrCounter += chrCounter;
#					chr_use                        = int(float(line_parts[1]))
#					chr_label                      = line_parts[2]
#					chrLabels.append(chr_label);
#					chr_name                       = line_parts[3]
#					chrNames.append(chr_name);
#					chr_nameShort                  = chr_label
#					chrShorts.append(chr_nameShort);
#					if chr_num != 0:
#						chrName[int(float(chr_num))-1] = chr_name
#						with open(logName, "a") as myfile:
#							myfile.write("\t\t|\t\t" + str(chr_num) + " : " + chr_name + " = " + chr_nameShort + "\n")
#figureDefinitionFile.close()
#
## Put the chromosome count into a smaller name for later use.
#chrCount = chrName_maxcount
#with open(logName, "a") as myfile:
#	myfile.write("\t\t|\t\tMax chr string : "+str(chrCount)+"\n")
##............................................................................................................
#
## Open dataset 'SNP_CNV_v1.txt' file.
#print('### InputFile = ' + inputFile)
#datafile      = inputFile;
#data          = open(datafile,'r')
##............................................................................................................
#
#count            = 0
#old_chr          = 0
#fragment_found   = 0
#last_fragment    = 0
#current_fragment = 0
#log_count        = 0
#log_offset       = 0
#
#print('### Number of Chromosomes = ' + str(chrCount))
#for x in range(0,chrCount):
#	if (chrNums[x] != 0):
#		print('### \t' + str(x+1) + ' : ' + str(chrName[x]))
#
#print("### Number of bins across figure: " + str(numFragments))
#
#with open(logName, "a") as myfile:
#	myfile.write("\t\t|\n");
#	myfile.write("\t\t|\tGathering read coverage data for each fragment.");
#
## Process 'SNP_CNV_v1.txt' file, line by line.
#for line in data:
#	# example lines from CNV pileup file:
#	#     chromosomeName			pos	totalReads	Call	A	T	G	C
#	#     Supercontig_3.1_C_tropical	1	1		A	1	0	0	0
#	#     Supercontig_3.1_C_tropical	2	2		A	2	0	0	0
#	count += 1
#	line_parts = line.strip().split()
#	chr_name   = line_parts[0]   # chr name of bp.		: Ca21chrR_C_albicans_SC5314
#	position   = line_parts[1]   # chr position of bp.	: 2286371
#	readCount  = line_parts[2]   # read count at bp.	: 12
#
#	## Attempt to match up current data line with pre-determined restriction/standard fragments.
#	found = 0
#
#	# Identify which chromosome this data line corresponds to.
#	chr = 0
#	for x in range(0,chrCount):
#		#if (chrNums[x] != 0):
#		#	print(str(chrName[x]))
#		if (chrNums[x] != 0):
#			if chrName[x] == chr_name:
#				chr = x+1
#
#	# Convert to integers.
#	pos_point  = int(position)
#	data_point = float(readCount)
#
#	# show per chromosome status header to log.
#	if old_chr != chr:
#		print('### chr change : ' + str(old_chr) + ' -> ' + str(chr) + " = " + chr_name);
#		with open(logName, "a") as myfile:
#			myfile.write("\n\t\t|\n\t\t|\t" + str(old_chr) + " -> " + str(chr) + " = " + chr_name + "\n")
#			myfile.write("\t\t|\t1........01........01........01........01........01........01........01........01........01........0\n")
#
#	if chr!=0:
#		# Writes whitespace to log for each new chromosome to start status dots at next horizontal position.
#		# Resets counters for each chromosome.
#		if old_chr != chr:
#			if log_offset != 0:
#				log_offset_string = " "*((log_offset)%100)
#				with open(logName, "a") as myfile:
#					myfile.write("\t\t|\t" + log_offset_string)
#			count            = 1
#			fragment_found   = 0
#			current_fragment = 0
#
#		# If (fragment_found == 0), look to see if current coordinate matches any defined fragments.
#		if fragment_found == 0:
#			for frag in range(current_fragment,numFragments):
#				# Check if current coordinate is consistent with this fragment : fragments[frag] = [chr_num,bp_start,bp_end,readSum,readMax,readAve]
#				# print(str(chr)+": "+str(pos_point)+"; "+str(fragments[frag][0])+":"+str(fragments[frag][1])+"..."+str(fragments[frag][2]))
#				if chr == fragments[frag][0] and pos_point >= fragments[frag][1] and pos_point <= fragments[frag][2]:
#					fragment_found   = 1
#					current_fragment = frag
#					break
#
#		# If (fragment_found == 1), add current bp coordinate data to fragment data.
#		if fragment_found == 1:
#			if last_fragment != current_fragment:
#				log_count  += 1
#				log_offset += 1
#				if ((log_count-1) % 100) == 0:
#					if (log_count-1) == 0:
#						with open(logName, "a") as myfile:
#							myfile.write("\t\t|\t")
#					else:
#						with open(logName, "a") as myfile:
#							myfile.write(" " + str(log_count-1) + "\n\t\t|\t")
#				with open(logName, "a") as myfile:
#					myfile.write(".")
#
#			# Adds current coordinate read count to fragment total count : fragments[frag] = [chr_num,bp_start,bp_end,readSum,readMax,readAve]
#			fragments[current_fragment][3] += data_point
#
#			# If current coordinate read count is highest so far for fragment, update max : fragments[frag] = [chr_num,bp_start,bp_end,readSum,readMax,readAve]
#			if data_point > fragments[current_fragment][4]:
#				fragments[current_fragment][4] = data_point
#
#			# If current coordinate is at (or after) the end of a fragment, update fragment_found to 0 : fragments[frag] = [chr_num,bp_start,bp_end,readSum,readMax,readAve]
#			if pos_point >= fragments[current_fragment][2]:
#				fragment_found = 0
#
#	# Reset old_chr to current coordinate chromosome before moving to next line in pileup. 
#	old_chr       = chr
#	last_fragment = current_fragment
#
#with open(logName, "a") as myfile:
#	myfile.write("\n\t\t|\tCalculating average read coverage per fragment.\n")
#
## Calculate average read coverage per each fragment.
#for fragment in range(numFragments):
#	# Calculate average read coverage for this fragment.
#	#       fragments[fragment] = [chr_num,bp_start,bp_end, readSum,readMax,readAve]
#	fragments[fragment][5] = fragments[fragment][3]/float(fragments[fragment][2]-fragments[fragment][1]+1)
##------------------------------------------------------------------------------------------------------------
## End of code section to parse read count max/average data.
##============================================================================================================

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


##============================================================================================================
## Code section to output information about read average per standard bin genome fragment.
##------------------------------------------------------------------------------------------------------------
## Output a line for each fragment.
##     fragments[fragment] = [chr_num,bp_start,bp_end, aveDepth]
##     0) chr_num
##     1) bp_start
##     2) bp_end
##     3) average reads
##------------------------------------------------------------------------------------------------------------
#
##with open(logName, "a") as myfile:
##	myfile.write("\t\t|\tOutput condensed CNV per fragment information.\n")
##for fragment in range(numFragments):
##	chr_num         = fragments[fragment][0]
##	bp_start        = fragments[fragment][1]
##	bp_end          = fragments[fragment][2]
##	read_average    = fragments[fragment][5]
##	print(str(chr_num) + '\t' + str(bp_start) + '\t' + str(bp_end) + '\t' + str(read_average))
#
#out_lines = [
#	f"{frag[0]}\t{frag[1]}\t{frag[2]}\t{frag[5]}\n"
#	for frag in fragments
#]
#sys.stdout.write("".join(out_lines));
##------------------------------------------------------------------------------------------------------------
## End of code section to output information about fragments.
##============================================================================================================
#
#
#print("### " + str(time.process_time()-t1) + "seconds to output basic stats of each restriction fragment.")
#print("### " + str(time.process_time()-t0) + "seconds to complete processing of fragment definitions.")
#
#with open(logName, "a") as myfile:
#	myfile.write("\t\t|\tOutput condensed CNV per fragment information.\n");
#	myfile.write("\t\t|\tTime to process = " + str(time.process_time()-t0) +"\n")
#	myfile.write("\t\t*-------------------------------------------------------------------------------------------------------*\n")
#	myfile.write("\t\t| End of Log from 'scripts_seqModules/scripts_WGseq/dataset_process_for_CNV_analysis.WGseq.py'          |\n")
#	myfile.write("\t\t*=======================================================================================================*\n")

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
