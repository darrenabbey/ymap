#!/bin/bash
#
# project.WGseq.install_4.sh
#
set -e;

## All created files will have permission 760
umask 007;

user=$1;
project=$2;
main_dir=$3;

## Error handling in case something crashes.
trap 'cd $main_dir"/scripts_seqModules/scripts_WGseq/"; bash queue_end.sh "$user" "$project" "$main_dir" "$logName" "Something went wrong. project.WGseq.install_4.sh:$LINENO"; install /dev/null "$projectDirectory/error.txt"; echo -e "Something went wrong. project.WGseq.install_4.sh:$LINENO" >> $projectDirectory"/error.txt"; cd $main_dir; exit 1;' ERR;

projectDirectory="$main_dir/users/$user/projects/$project";
logName="$projectDirectory/process_log.txt";

echo -e "" >> $logName;
echo -e "Input to : project.WGseq.install_4.sh" >> $logName;
echo -e "\tuser       = $user" >> $logName;
echo -e "\tproject    = $project" >> $logName;
echo -e "\tmain_dir   = $main_dir" >> $logName;
echo -e "" >> $logName;

. $main_dir/local_installed_programs.sh;

check_octave_crash() {
	local error_file="$projectDirectory/error.txt";
	if [ -f "$error_file" ]; then
		local error_info clean_info failed_message failed_script failed_line;

		error_info=$(cat "$error_file");
		clean_info="${error_info#*Something went wrong. }";

		failed_message="${clean_info#*|}";
		failed_script="${clean_info%%:*}";

		failed_line="${clean_info%%|*}";
		failed_line="${failed_line#*:}";

		echo -e "\n[ERROR] Pipeline halted! Octave crashed in script: $failed_script at line: $failed_line" >> "$logName";
		echo -e "[ERROR] Reason: $failed_message" >> "$logName";
		echo -e "[ERROR] Terminating Bash script execution immediately.\n";

		cd $main_dir"/scripts_seqModules/scripts_WGseq/";
		bash cleaning_WGseq.sh "$user" "$project" "$main_dir" 2>> $logName;
		bash queue_end.sh "$user" "$project" "$main_dir" "$logName" "project.WGseq.install_4.sh completed.";
		cd $main_dur;
		touch $projectDirectory/working.txt;
		rm $projectDirectory/complete.txt;

		exit 1
	fi;
}

log_compiled_script() {
	local source_script="${1:-}";
	local destination_log="${2:-}";
	local caller_script="${BASH_SOURCE[1]:-unknown}"
	local caller_line="${BASH_LINENO[0]:-0}"

	if [[ -z "$source_script" || -z "$destination_log" ]]; then
		echo "Error [${caller_script}:${caller_line}]: Usage: log_compiled_script <source_script> <destination_log>" >&2
		return 1;
	fi;

	if [[ ! -f "$source_script" ]]; then
		echo "Error [${caller_script}:${caller_line}]: Source script '$source_script' not found to log." >&2
		return 1;
	fi;

	# Log a header showing which script/line triggered this dump, then log the file contents
	printf "\t|\t=== Compiled script: %s (called from %s:%s) ===\n" \
		"$source_script" "$caller_script" "$caller_line" >> "$destination_log"

		# Double backslashes and prepend the '\t|\t' log prefix in a single pass.
	sed -e 's/\\/\\\\/g' -e "s/^/$'\t'|$'\t'/" "$source_script" >> "$destination_log";
}

##==============================================================================
## Define locations and names to be used later.
##------------------------------------------------------------------------------

condensedLog="$projectDirectory/condensed_log.txt";

# Get genome name used from project's "genome.txt" file.
genome=$(head -n 1 "$projectDirectory/genome.txt");
echo -e "\tgenome = $genome" >> $logName;

# Determine location of genome being used.
if [[ -d "$main_dir/users/$user/genomes/$genome" ]]
then
    genomeDirectory="$main_dir/users/$user/genomes/$genome";
    genomeUser="$user";
elif [[ -d "$main_dir/users/default/genomes/$genome" ]]
then
    genomeDirectory="$main_dir/users/default/genomes/$genome";
    genomeUser="default";
fi
echo -e "\tgenomeDirectory = $genomeDirectory" >> $logName;

# Get ploidy estimate from "ploidy.txt" in project directory.
ploidyEstimate=$(head -n 1 "$projectDirectory/ploidy.txt");
echo -e "\tploidyEstimate = $ploidyEstimate" >> $logName;

# Get ploidy baseline from "ploidy.txt" in project directory.
ploidyBase=$(tail -n 1 "$projectDirectory/ploidy.txt");
echo -e "\tploidyBase = $ploidyBase" >> $logName;

# Get parent name from "parent.txt" in project directory.
projectParent=$(head -n 1 "$projectDirectory/parent.txt");
echo -e "\tparentProject = $projectParent" >> $logName;

# Determine location of project being used.
if [[ -d "$main_dir/users/$user/projects/$projectParent" ]]
then
	projectParentDirectory="$main_dir/users/$user/projects/$projectParent";
	projectParentUser="$user";
elif [[ -d "$main_dir/users/default/projects/$projectParent" ]]
then
	projectParentDirectory="$main_dir/users/default/projects/$projectParent";
	projectParentUser="default";
fi
echo -e "\tprojectParentDirectory = $projectParentDirectory" >> $logName;


##==============================================================================
## Perform CNV analysis, with GC-correction, on dataset.
##------------------------------------------------------------------------------
echo -e "#==========================#" >> $logName;
echo -e "# CNV analysis of dataset. #" >> $logName;
echo -e "#==========================#" >> $logName;
echo -e "Preprocessing CNV data." >> $condensedLog;

if [[ -e "$projectDirectory/preprocessed_CNVs.txt" ]]
then
	echo -e "\tCNV data already preprocessed with python script : 'scripts_seqModules/scripts_WGseq/dataset_process_for_CNV_analysis.WGseq.py'" >> $logName;
else
	install /dev/null "$projectDirectory/preprocessed_CNVs.txt";
	echo -e "\tPreprocessing CNV data with python script : 'scripts_seqModules/scripts_WGseq/dataset_process_for_CNV_analysis.WGseq.py'" >> $logName;
	$python_exec "$main_dir/scripts_seqModules/scripts_WGseq/dataset_process_for_CNV_analysis.WGseq.py" "$user" "$project" "$genome" "$genomeUser" "$main_dir" "$logName" > "$projectDirectory/preprocessed_CNVs.txt" 2>> $logName;
	echo -e "\tpre-processing complete." >> $logName;
fi

echo -e "Analyzing and mapping CNVs." >> $condensedLog;

echo -e "\tGenerating OCTAVE script to perform CNV analysis of dataset, with GC-correction." >> $logName;
outputName="$projectDirectory/processing1.m";
install /dev/null "$outputName";
install /dev/null "$projectDirectory/octave.CNV_and_GCbias.log";
echo -e "\toutputName = $outputName" >> $logName;

cat << EOF > "$outputName"
function [] = processing1()
	pkg load io;
	pkg load statistics;
	pkg load matgeom;
	diary('$projectDirectory/octave.CNV_and_GCbias.log');
	cd "$main_dir/scripts_seqModules/scripts_WGseq";
	try
		analyze_CNVs_1('$main_dir','$user','$genomeUser','$project','$genome','$ploidyEstimate','$ploidyBase');
	catch err
		fileID = fopen('$projectDirectory/error.txt', 'a');
		if fileID ~= -1
			fprintf(fileID, 'Something went wrong. %s.m:%d|%s\\n', err.stack(1).name, err.stack(1).line, err.message);
			fclose(fileID);
		end;
	end;
end
EOF
log_compiled_script "$outputName" "$logName";

echo -e "\tCalling OCTAVE for CNV analysis." >> $logName;
cd "$projectDirectory";
$octave_exec "$outputName" 2>> $logName;
cd "$main_dir";
check_octave_crash;


##==============================================================================
## Perform ChARM analysis of dataset.
##------------------------------------------------------------------------------
echo -e "#============================#" >> $logName;
echo -e "# ChARM analysis of dataset. #" >> $logName;
echo -e "#============================#" >> $logName;
echo -e "Analyzing CNV edges." >> $condensedLog;

echo -e "\tGenerating OCTAVE script to perform ChARM analysis of dataset." >> $logName;
outputName="$projectDirectory/processing2.m";
install /dev/null "$outputName";
install /dev/null "$projectDirectory/octave.ChARM.log";
echo -e "\toutputName = $outputName" >> $logName;

cat << EOF > "$outputName"
function [] = processing2()
	pkg load matgeom;
	diary('$projectDirectory/octave.ChARM.log');
	cd "$main_dir/scripts_seqModules/scripts_WGseq";
	try
		ChARM_v4('$project','$user','$genome','$genomeUser','$main_dir');
	catch err
		fileID = fopen('$projectDirectory/error.txt', 'a');
		if fileID ~= -1
			fprintf(fileID, 'Something went wrong. %s.m:%d|%s\\n', err.stack(1).name, err.stack(1).line, err.message);
			fclose(fileID);
		end;
	end;
end
EOF
log_compiled_script "$outputName" "$logName";

echo -e "\tCalling OCTAVE for ChARM analysis." >> $logName;
cd "$projectDirectory";
$octave_exec "$outputName" 2>> $logName;
cd "$main_dir";
check_octave_crash;


##==============================================================================
## Perform SNP/LOH analysis on dataset.
##------------------------------------------------------------------------------
if [[ "$project" = "$projectParent" ]]; then
	echo -e "#==========================#" >> $logName;
	echo -e "# SNP analysis of dataset. #" >> $logName;
	echo -e "#==========================#" >> $logName;
	echo -e "Preprocessing SNP data." >> $condensedLog;
else
	echo -e "#==========================#" >> $logName;
	echo -e "# LOH analysis of dataset. #" >> $logName;
	echo -e "#==========================#" >> $logName;
	echo -e "Preprocessing SNP data, with reference." >> $condensedLog;
fi

if [[ -e "$projectDirectory/preprocessed_SNPs.txt" ]]
then
	echo -e "\tSNP data already preprocessed with python script : 'scripts_seqModules/scripts_WGseq/dataset_process_for_SNP_analysis.WGseq.py'" >> $logName;
else

	install /dev/null "$projectDirectory/preprocessed_SNPs.txt";
	echo -e "\tPreprocessing SNP data with python script : 'scripts_seqModules/scripts_WGseq/dataset_process_for_SNP_analysis.WGseq.py'" >> $logName;
	if [[ -e "$projectParentDirectory/putative_SNPs_v4.txt" ]]; then
		echo -e "\tParent SNP data already decompressed." >> $logName;
		cp "$projectParentDirectory/putative_SNPs_v4.txt" "$projectDirectory/SNPdata_parent.txt";
	else
		echo -e "\tDecompressing parent SNP data." >> $logName;
		pigz -dc "$projectParentDirectory/putative_SNPs_v4.zip" > "$projectDirectory/SNPdata_parent.txt";
	fi

	# preprocess parent (or self if no parent) for comparison.
	install /dev/null "$projectDirectory/SNPdata_parent.temp.txt";
	$python_exec "$main_dir/scripts_seqModules/scripts_hapmaps/hapmap.preprocess_parent.py" "$genome" "$genomeUser" "$project" "$user" "$projectParent" "$projectParentUser" "$main_dir" LOH > "$projectDirectory/SNPdata_parent.temp.txt" 2>> $logName;
	mv "$projectDirectory/SNPdata_parent.temp.txt" "$projectDirectory/SNPdata_parent.txt";

	#=========================================================================================
	# preprocess SNP data.
	#-----------------------------------------------------------------------------------------
	# Loads "SNPdata_parent.txt" from parent directory; "hapmap" file.
	# Loads "SNP_CNV_v1.txt" from project directory; raw putative SNP data from pileup.
	# Outputs "preprocessed_SNPs.txt" in project directory.
	#-----------------------------------------------------------------------------------------
	$python_exec "$main_dir/scripts_seqModules/scripts_WGseq/dataset_process_for_SNP_analysis.WGseq.py" "$genome" "$genomeUser" "$projectParent" "$projectParentUser" "$project" "$user" "$main_dir" "$logName" LOH > "$projectDirectory/preprocessed_SNPs.txt" 2>> $logName;
	echo -e "\tpre-processing complete." >> $logName;
fi

echo -e "Mapping SNPs." >> $condensedLog;
echo -e "\tGenerating OCTAVE script to perform SNP analysis of dataset." >> $logName;
outputName="$projectDirectory/processing3.m";
install /dev/null "$outputName";
install /dev/null "$projectDirectory/octave.SNP_analysis.log";
echo -e "\toutputName = $outputName" >> $logName;

cat << EOF > "$outputName"
function [] = processing3()
	pkg load matgeom;
	diary('$projectDirectory/octave.SNP_analysis.log');
	cd "$main_dir/scripts_seqModules/scripts_WGseq";
	try
		analyze_SNPs_hapmap('$main_dir','$user','$genomeUser','$project','$projectParent','$genome','$ploidyEstimate','$ploidyBase');
	catch err
		fileID = fopen('$projectDirectory/error.txt', 'a');
		if fileID ~= -1
			fprintf(fileID, 'Something went wrong. %s.m:%d|%s\\n', err.stack(1).name, err.stack(1).line, err.message);
			fclose(fileID);
		end;
	end;
end
EOF
log_compiled_script "$outputName" "$logName";

if [[ "$project" = "$projectParent" ]]; then
	echo -e "\tCalling OCTAVE for SNP analysis." >> $logName;
else
	echo -e "\tCalling OCTAVE for LOH analysis." >> $logName;
fi
cd "$projectDirectory";
$octave_exec "$outputName" 2>> $logName;
cd "$main_dir";
check_octave_crash;


##==============================================================================
## Generate final figures for dataset.
##------------------------------------------------------------------------------
echo -e "#==================================#" >> $logName;
echo -e "# Generate final combined figures. #" >> $logName;
echo -e "#==================================#" >> $logName;
echo -e "Generating final figures." >> $condensedLog;

echo -e "\tGenerating OCTAVE script to generate combined CNV and SNP analysis figures from previous calculations." >> $logName;
outputName="$projectDirectory/processing4.m";
install /dev/null "$outputName";
install /dev/null "$projectDirectory/octave.final_figs.log";
echo -e "\toutputName = $outputName" >> $logName;

cat << EOF > "$outputName"
function [] = processing4()
	pkg load matgeom;
	diary('$projectDirectory/octave.final_figs.log');
	cd "$main_dir/scripts_seqModules/scripts_WGseq";
	try
		analyze_CNV_SNPs_hapmap('$main_dir','$user','$genomeUser','$project','$projectParent','$genome','$ploidyEstimate','$ploidyBase');
	catch err
		fileID = fopen('$projectDirectory/error.txt', 'a');
		if fileID ~= -1
			fprintf(fileID, 'Something went wrong. %s.m:%d|%s\\n', err.stack(1).name, err.stack(1).line, err.message);
			fclose(fileID);
		end;
	end;
end
EOF
log_compiled_script "$outputName" "$logName";

if [[ "$project" = "$projectParent" ]]; then
	echo -e "\tCalling OCTAVE for CNV/SNP analysis." >> $logName;
else
	echo -e "\tCalling OCTAVE for CNV/LOH analysis." >> $logName;
fi
cd "$projectDirectory";
$octave_exec "$outputName" 2>> $logName;
cd "$main_dir";
check_octave_crash;

echo -e "Finished final figure processing." >> $condensedLog;


##==============================================================================
## Update new *.gff annotation file to include gene annotations if available.
##------------------------------------------------------------------------------
projectName="${project##*/}";  # Extracts everything after the / in a project name, if found.
projectCNVannotation="$projectDirectory/cnv.ID5273.CNVs.gff3";
if [[ -f "$genomeDirectory/genome_annotations.gff" ]]
then
	echo -e "Updating output GFF file." >> $condensedLog;
	echo -e "\t\tGenome annotation file (genome_annotations.gff) file installed in used genome, updating project generated GFF file to include overlapping annotations." >> $logName;
	cd $main_dir"/scripts_seqModules/scripts_WGseq/";
	python3 findOverlappingAnnotations.py "$projectDirectory/cnv.$projectName.CNVs.gff3" "$genomeDirectory/genome_annotations.gff" > "$projectDirectory/cnv.$projectName.CNVs.gff3.temp" 2>> $logName;
	cd $main_dir;
	mv "$projectDirectory/cnv.$projectName.CNVs.gff3.temp" "$projectDirectory/cnv.$projectName.CNVs.gff3";
else
	echo -e "\t\tGenome annotation file (genome_annotations.gff) file not installed in used genome; project generated GFF not updated." >> $logName;
fi


##==============================================================================
## Update new *.svg figure files to include gene annotations if available.
##------------------------------------------------------------------------------
projectName="${project##*/}";  # Extracts everything after the / in a project name, if found.
if [[ -f "$genomeDirectory/genome_annotations.gff" ]]
then
	echo -e "Updating SVG files for user interface." >> $condensedLog;
	echo -e "\t\tGenome annotation file (genome_annotations.gff) installed in used genome, updating project generated SVG files to include overlapping annotations." >> "$logName";
	cd "$main_dir/scripts_seqModules/scripts_WGseq/";

	GFF_FILE="${genomeDirectory}/genome_annotations.gff"
	FIG_DEFS="${genomeDirectory}/figure_definitions.txt"

	# Determine figure version suffix from figVer.txt if present (e.g., ".v4")
	FIG_VER_SUFFIX=""
	if [[ -f "${projectDirectory}/figVer.txt" ]]; then
		FIG_VER=$(tr -d '[:space:]' < "${projectDirectory}/figVer.txt")
		if [[ -n "${FIG_VER}" && "${FIG_VER}" != "0" ]]; then
			FIG_VER_SUFFIX=".v${FIG_VER}"
		fi
	fi

	# Loop over active chromosomes (Use == 1, column 3 = Label) from figure_definitions.txt
	awk '!/^#/ && NF >= 3 && $2 == 1 {print $3}' "${FIG_DEFS}" | while read -r CHR_LABEL; do
		SVG_FILE="${projectDirectory}/fig.CNV-SNP-map.chr_${CHR_LABEL}${FIG_VER_SUFFIX}.svg"
		META_TSV="${projectDirectory}/cnv_bins_meta.${CHR_LABEL}.tsv"

		if [[ -f "${SVG_FILE}" && -f "${META_TSV}" ]]; then
			echo -e "\t\t\tAnnotating SVG for ${CHR_LABEL} (${SVG_FILE##*/})..." >> "$logName";
			python3 annotate_cnv_svg.py \
				"${SVG_FILE}" \
				"${GFF_FILE}" \
				"${genomeDirectory}" \
				"${META_TSV}" \
				"${SVG_FILE}"
			chmod 774 "${SVG_FILE}"
		else
			echo -e "\t\t\t[WARNING] Missing SVG (${SVG_FILE##*/}) or metadata TSV for ${CHR_LABEL}, skipping." >> "$logName";
		fi
	done
	cd "$main_dir";
else
	echo -e "\t\tGenome annotation file (genome_annotations.gff) not installed in used genome; project generated SVGs not updated." >> "$logName";
fi


##==============================================================================
## Cleanup intermediate processing files.
##------------------------------------------------------------------------------
echo -e "running: " "$main_dir/scripts_seqModules/scripts_WGseq/cleaning_WGseq.sh" "$user" "$project" "$main_dir" >> $logName;
cd $main_dir"/scripts_seqModules/scripts_WGseq/";
bash cleaning_WGseq.sh "$user" "$project" "$main_dir" 2>> $logName;
cd $main_dir;


##==============================================================================
## Add project end to queue log file.
##------------------------------------------------------------------------------
cd $main_dir"/scripts_seqModules/scripts_WGseq/";
bash queue_end.sh "$user" "$project" "$main_dir" "$logName" "project.WGseq.install_4.sh completed.";
cd $main_dur;
