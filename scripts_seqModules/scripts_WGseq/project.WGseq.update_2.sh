#!/bin/bash
#
# project.WGseq.update_2.sh
#
set -eE

## All created files will have permission 760
umask 007;

user="$1";
project="$2";
main_dir=$(pwd)"/../..";


## Error handling in case something crashes.
handle_error() {
	local err_line="$1"
	local err_source="${2:-${BASH_SOURCE[1]:-unknown}}"
	# Disable further ERR traps inside the handler to prevent recursive loops
	trap - ERR
	set +e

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


### define script file locations.
projectDirectory="$main_dir/users/$user/projects/$project";
logName="$projectDirectory/process_log.txt";
local_dir=$(pwd);
script_dir=$(pwd);

. $main_dir/local_installed_programs.sh;

echo -e "" >> $logName;
echo -e "Input to : project.WGseq.update_2.sh" >> $logName;
echo -e "\tuser       = $user" >> $logName;
echo -e "\tproject    = $project" >> $logName;
echo -e "\tmain_dir   = $main_dir" >> $logName;
echo -e "" >> $logName;


run_octave_script() {
	local script_path="$1"
	local octave_exit_code=0

	(
		cd "$projectDirectory" || exit 1
		rm -f "error.txt"

		# Give each Octave job an isolated Qt runtime dir to prevent concurrent collisions.
		local job_runtime_dir
		job_runtime_dir=$(mktemp -d /tmp/octave-qt-XXXXXX)
		trap 'rm -rf "$job_runtime_dir"' EXIT
		export XDG_RUNTIME_DIR="$job_runtime_dir"
		export LIBGL_ALWAYS_SOFTWARE=1

		if [[ "$octave_exec" != *"octave-cli"* ]] && command -v xvfb-run >/dev/null 2>&1; then
			xvfb-run -a $octave_exec "$script_path" 2>> "$logName"
		else
			unset DISPLAY
			$octave_exec "$script_path" 2>> "$logName"
		fi
	) || octave_exit_code=$?

	return "$octave_exit_code"
}


check_octave_crash() {
	local octave_exit_code="${1:-0}"
	local error_file="$projectDirectory/error.txt"
	local caller_script="${BASH_SOURCE[1]##*/}"
	local caller_line="${BASH_LINENO[0]}"

	if [ -f "$error_file" ] || [ "$octave_exit_code" -ne 0 ]; then
		local error_info clean_info failed_message failed_script failed_line

		if [ -f "$error_file" ]; then
			error_info=$(cat "$error_file")
			clean_info="${error_info#*Something went wrong. }"

			if [[ "$clean_info" == *":"*"|"* ]]; then
				failed_message="${clean_info#*|}"
				failed_script="${clean_info%%:*}"
				failed_line="${clean_info%%|*}"
				failed_line="${failed_line#*:}"
			else
				failed_script="unknown"
				failed_line="unknown"
				failed_message="$clean_info"
			fi
		else
			failed_script="octave_runtime"
			failed_line="N/A"
			failed_message="Octave exited abnormally with status $octave_exit_code (check $logName for details)"
		fi

		{
			echo -e "\n[ERROR] Pipeline halted! Octave crashed in script: $failed_script at line: $failed_line"
			echo -e "[ERROR] Invoked from Bash script: $caller_script at line: $caller_line" 
			echo -e "[ERROR] Reason: $failed_message"
			echo -e "[ERROR] Terminating Bash script execution immediately.\n"
		} >> "$logName"

		# Run cleanup safely without letting a non-critical cleanup warning mask the real error.
                (
                        cd "$main_dir/scripts_seqModules/scripts_WGseq/" || exit 1
                        bash cleaning_WGseq.sh "$user" "$project" "$main_dir" >> "$logName" 2>&1 || true
                )

                touch "$projectDirectory/working.txt";  # Prompts the user interface to check for error.txt file.
                rm -f "$projectDirectory/complete.txt"

                # Return non-zero so the caller's ERR trap (handle_error) catches the exact line number.
                return 1
	fi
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

	local tab=$'\t'

	# Log header and indented script contents in a single append stream
	{
		printf "\t|\t=== Compiled script: %s (called from %s:%s) ===\n" \
			"$source_script" "$caller_script" "$caller_line"

		sed -e 's/\\/\\\\/g' -e "s/^/${tab}|${tab}/" "$source_script"
	} >> "$destination_log"
}


##==============================================================================
## Define locations and names to be used later.
##------------------------------------------------------------------------------

# import locations of auxillary software for pipeline analysis.
. $main_dir/local_installed_programs.sh;
. $main_dir/config.sh;

condensedLog="$projectDirectory/condensed_log.txt";

echo -e "#.............................................................................." >> $logName;
echo -e "Running 'scripts_seqModules/scripts_WGseq/project.WGseq.update_2.sh'" >> $logName;
echo -e "Variables passed via command-line from 'scripts_seqModules/scripts_WGseq/project.WGseq.update_2.sh' :" >> $logName;
echo -e "\tuser     = $user" >> $logName;
echo -e "\tproject  = $project" >> $logName;
echo -e "\tmain_dir = $main_dir" >> $logName;
echo -e "#============================================================================== 3" >> $logName;

echo -e "#=====================================#" >> $logName;
echo -e "# Setting up locations and variables. #" >> $logName;
echo -e "#=====================================#" >> $logName;

echo -e "\tprojectDirectory = $projectDirectory" >> $logName;
echo -e "Setting up for processing." >> $condensedLog;

# Get setup information from project files.
# "genome.txt"
#    first line  => genome
#    second line => hapmap
genome=$(head -n 1 "$projectDirectory/genome.txt");
hapmap=$(tail -n 1 "$projectDirectory/genome.txt");
dataFormat=$(head -n 1 "$projectDirectory/dataFormat.txt");
echo -e "\t'genome.txt' file entry." >> $logName;
echo -e "\t\tgenome = $genome" >> $logName;
if [[ "$genome" = "$hapmap" ]]; then
	hapmapInUse=0;
elif [[ "$hapmap" = "none" ]]; then
	hapmapInUse=0;
else
	echo -e "\t\thapmap = $hapmap" >> $logName;
	hapmapInUse=1;
fi
if [[ "$hapmapInUse" = 1 ]]; then
	# Determine location of hapmap being used.
	if [[ -d "$main_dir/users/$user/hapmaps/$hapmap" ]]; then
		hapmapDirectory="$main_dir/users/$user/hapmaps/$hapmap";
		hapmapUser="$user";
	elif [[ -d "$main_dir/users/default/hapmaps/$hapmap" ]]; then
		hapmapDirectory="$main_dir/users/default/hapmaps/$hapmap";
		hapmapUser="default";
	fi
	echo -e "\thapmapDirectory = $hapmapDirectory" >> $logName;
fi

# Determine location of genome being used.
if [[ -d "$main_dir/users/$user/genomes/$genome" ]]; then
	genomeDirectory="$main_dir/users/$user/genomes/$genome";
	genomeUser="$user";
elif [[ -d "$main_dir/users/default/genomes/$genome" ]]; then
	genomeDirectory="$main_dir/users/default/genomes/$genome";
	genomeUser="default";
fi
echo -e "\tgenomeDirectory = $genomeDirectory" >> $logName;

# Get reference FASTA file name from "reference.txt";
genomeFASTA=$(head -n 1 "$genomeDirectory/reference.txt");
echo -e "\tgenomeFASTA = $genomeFASTA" >> $logName;

# Get ploidy estimate from "ploidy.txt" in project directory.
ploidyEstimate=$(head -n 1 "$projectDirectory/ploidy.txt");
echo -e "\tploidyEstimate = $ploidyEstimate" >> $logName;

# Get ploidy baseline from "ploidy.txt" in project directory.
ploidyBase=$(tail -n 1 "$projectDirectory/ploidy.txt");
echo -e "\tploidyBase = $ploidyBase" >> $logName;

# Get parent name from "parent.txt" in project directory.
projectParent=$(head -n 1 "$projectDirectory/parent.txt");
echo -e "\tprojectParent = $projectParent" >> $logName;

# Determine location of project being used.
if [[ -d "$main_dir/users/$user/projects/$projectParent" ]]; then
	projectParentDirectory="$main_dir/users/$user/projects/$projectParent";
	projectParentUser="$user";
elif [[ -d "$main_dir/users/default/projects/$projectParent" ]]; then
	projectParentDirectory="$main_dir/users/default/projects/$projectParent";
	projectParentUser="default";
fi
echo -e "\tmain_dir               = $main_dir" >> $logName;
echo -e "\tprojectParentDirectory = $projectParentDirectory" >> $logName;
echo -e "\tprojectParentUser      = $projectParentUser" >> $logName;

echo -e "#============================================================================== 2" >> $logName;


##==============================================================================
## Unzip SNP archive file: putative_SNPs_v4.zip
##------------------------------------------------------------------------------
if [[ -f "$projectDirectory/putative_SNPs_v4.txt" ]]; then
	echo -e "\tSNP data already decompressed." >> $logName;
else
	echo -e "Decompressing SNP data." >> $condensedLog;
	echo -e "\tDecompressing SNP data." >> $logName;
	echo -e "\t\t$projectDirectory/putative_SNPs_v4.zip" >> $logName;
	cd "$projectDirectory";
	pigz -dc putative_SNPs_v4.zip > putative_SNPs_v4.txt;
	cd "$local_dir";
fi
if [[ -f "$projectDirectory/SNP_CNV_v1.txt" ]]; then
	echo -e "\tSNP data already decompressed." >> $logName;
else
	echo -e "Decompressing CNV/SNP data." >> $condensedLog;
	echo -e "\tDecompressing CNV/SNP data." >> $logName;
	echo -e "\t\t$projectDirectory/SNP_CNV_v1.zip" >> $logName;
	cd "$projectDirectory";
	pigz -dc SNP_CNV_v1.zip > SNP_CNV_v1.txt;
	#unzip -j -o SNP_CNV_v1.zip;
	cd "$local_dir";
fi

##==============================================================================
## Preprocess CNV/SNPs if necessary.
##------------------------------------------------------------------------------
echo -e "#==========================#" >> $logName;
echo -e "# Preprocessing CNV/SNPs.  #" >> $logName;
echo -e "#==========================#" >> $logName;
if [[ -f "$projectDirectory/preprocessed_CNVs.txt" ]]; then
        echo -e "\tCNV data already preprocessed with python script : 'scripts_seqModules/scripts_WGseq/dataset_process_for_CNV_analysis.WGseq.py'" >> $logName;
else
	install /dev/null "$projectDirectory/preprocessed_CNVs.txt";
	echo -e "Preprocessing CNVs." >> $condensedLog;
	echo -e "\tPreprocessing CNV data with python script : 'scripts_seqModules/scripts_WGseq/dataset_process_for_CNV_analysis.WGseq.py'" >> $logName;
	$python_exec "$main_dir/scripts_seqModules/scripts_WGseq/dataset_process_for_CNV_analysis.WGseq.py" "$user" "$project" "$genome" "$genomeUser" "$main_dir" "$logName" > "$projectDirectory/preprocessed_CNVs.txt" 2>> $logName;
	echo -e "\tpre-processing complete." >> $logName;
fi
#if [[ -f "$projectDirectory/preprocessed_SNPs.txt" ]]; then
#        echo -e "\tSNP data already preprocessed with python script : 'scripts_seqModules/scripts_WGseq/dataset_process_for_SNP_analysis.WGseq.py'" >> $logName;
#else
	install /dev/null "$projectDirectory/preprocessed_SNPs.txt";
	echo -e "Preprocessing SNPs." >> $condensedLog;
	if [[ "$hapmapInUse" = 1 ]]; then
		echo -e "\tGrabbing hapmap data from: $hapmapDirectory/" >> $logName;
		cp "$hapmapDirectory/SNPdata_parent.txt" "$projectDirectory/SNPdata_parent.txt";

		#=================================================================================
		# prefilter SNP data vs hapmap. (Used in making fireplot.)
		#---------------------------------------------------------------------------------
		# Loads "SNPdata_parent.txt" from hapmap directory; hapmap file.
		# Loads "SNP_CNV_v1.txt" from project directory; raw putative SNP data from pileup.
		# Outputs "SNPdata_child.txt" in project directory; putative SNP data trimmed to hapmap loci.
		#---------------------------------------------------------------------------------
		echo -e "\tPython : Simplify child putative_SNP list to contain only those loci found in the haplotype map." >> $logName;
		$python_exec "$main_dir/scripts_seqModules/putative_SNPs_from_hapmap_in_child.py" "$genome" "$genomeUser" "$project" "$user" "$hapmap" "$hapmapUser" "$main_dir" > "$projectDirectory/SNPdata_child.temp.txt" 2>> $logName;
		sort -k1,1 -k2,2n "$projectDirectory/SNPdata_child.temp.txt" > "$projectDirectory/SNPdata_child.txt";
		rm "$projectDirectory/SNPdata_child.temp.txt";
		chmod 774 "$projectDirectory/SNPdata_child.txt"; # formerly 'trimmed_SNPs_v5.txt'

		#=================================================================================
		# preprocess SNP data.
		#---------------------------------------------------------------------------------
		# Loads "SNPdata_parent.txt" from hapmap directory; hapmap file.
		# Loads "SNP_CNV_v1.txt" from project directory; raw putative SNP data from pileup.
		# Outputs "preprocessed_SNPs.txt" in project directory.
		#---------------------------------------------------------------------------------
		echo -e "\tPreprocessing SNP data with python script : 'scripts_seqModules/scripts_WGseq/dataset_process_for_SNP_analysis.WGseq.py'" >> $logName;
		$python_exec "$main_dir/scripts_seqModules/scripts_WGseq/dataset_process_for_SNP_analysis.WGseq.py" "$genome" "$genomeUser" "$hapmap" "$hapmapUser" "$project" "$user" "$main_dir" "$logName" hapmap > "$projectDirectory/preprocessed_SNPs.txt" 2>> $logName;
	else
		if [[ -e "$projectParentDirectory/putative_SNPs_v4.txt" ]]; then
			echo -e "\tParent SNP data already decompressed." >> $logName;
			cp "$projectParentDirectory/putative_SNPs_v4.txt" "$projectDirectory/SNPdata_parent.txt";
		else
			echo -e "\tDecompressing parent SNP data." >> $logName;
			echo -e "\t\tpigz -dc '$projectParentDirectory/putative_SNPs_v4.zip' > '$projectDirectory/SNPdata_parent.txt';" >> $logName;
			pigz -dc "$projectParentDirectory/putative_SNPs_v4.zip" > "$projectDirectory/SNPdata_parent.txt";
		fi

		# preprocess parent (or self if no parent) for comparison.
		install /dev/null "$projectDirectory/SNPdata_parent.temp.txt";
		$python_exec "$main_dir/scripts_seqModules/scripts_hapmaps/hapmap.preprocess_parent.py" "$genome" "$genomeUser" "$project" "$user" "$projectParent" "$projectParentUser" "$main_dir" LOH > "$projectDirectory/SNPdata_parent.temp.txt" 2>> $logName;
		mv "$projectDirectory/SNPdata_parent.temp.txt" "$projectDirectory/SNPdata_parent.txt";

		#=================================================================================
		# preprocess SNP data.
		#---------------------------------------------------------------------------------
		# Loads "SNPdata_parent.txt" from parent directory; "hapmap" file.
		# Loads "SNP_CNV_v1.txt" from project directory; raw putative SNP data from pileup.
		# Outputs "preprocessed_SNPs.txt" in project directory.
		#---------------------------------------------------------------------------------
		echo -e "\tPreprocessing SNP data with python script : 'scripts_seqModules/scripts_WGseq/dataset_process_for_SNP_analysis.WGseq.py'" >> $logName;
	        $python_exec "$main_dir/scripts_seqModules/scripts_WGseq/dataset_process_for_SNP_analysis.WGseq.py" "$genome" "$genomeUser" "$project" "$user" "$project" "$user" "$main_dir" "$logName" LOH > "$projectDirectory/preprocessed_SNPs.txt" 2>> $logName;
	fi;
        echo -e "\tpre-processing complete." >> $logName;
#fi


##==============================================================================
## Perform CNV analysis, with GC-correction, on dataset.
##------------------------------------------------------------------------------
echo -e "#==========================#" >> $logName;
echo -e "# CNV analysis of dataset. #" >> $logName;
echo -e "#==========================#" >> $logName;
echo -e "Preprocessing CNV data." >> $condensedLog;
echo -e "Analyzing and mapping CNVs." >> $condensedLog;

echo -e "\tGenerating OCTAVE script to perform CNV analysis of dataset, with GC-correction." >> $logName;
outputName="$projectDirectory/processing1.m";
: > "$outputName";
: > "$projectDirectory/octave.CNV_and_GCbias.log";
echo -e "\toutputName = $outputName" >> $logName;

cat << EOF > "$outputName"
function [] = processing1()
	pkg load io;
	pkg load statistics;
	warning('off', 'Octave:addpath-pkg');
	pkg load matgeom;
	warning('on', 'Octave:addpath-pkg');

	% Use qt if a display (real or xvfb) is active; otherwise fall back to gnuplot.
	if (!isempty(getenv('DISPLAY')) && any(strcmp(available_graphics_toolkits(), 'qt')))
		graphics_toolkit('qt');
		set(0, 'defaultfigurevisible', 'off');
	else
		graphics_toolkit('gnuplot');
		warning('off', 'Octave:gnuplot-graphics-toolkit');
		warning('off', 'Octave:latex-markup-not-supported');
	end;

	diary('$projectDirectory/octave.CNV_and_GCbias.log');
	cd "$main_dir/scripts_seqModules/scripts_WGseq";
	try
		analyze_CNVs_1('$main_dir','$user','$genomeUser','$project','$genome','$ploidyEstimate','$ploidyBase');
	catch err
		fileID = fopen('${projectDirectory//\'/\'\'}/error.txt', 'a');
                if fileID ~= -1
           	             if ~isempty(err.stack)
                                fprintf(fileID, 'Something went wrong. %s.m:%d|%s\n', err.stack(1).name, err.stack(1).line, err.message);
                        else
                                fprintf(fileID, 'Something went wrong. %s\n', err.message);
                        end;
                        fclose(fileID);
                end;
                diary off;
                exit(1);
	end;
	diary off;
endfunction
EOF
log_compiled_script "$outputName" "$logName";

echo -e "\tCalling OCTAVE for CNV analysis." >> $logName;
octave_exit_code=0
run_octave_script "$outputName" || octave_exit_code=$?
check_octave_crash "$octave_exit_code"


##==============================================================================
## Perform ChARM analysis of dataset.
##------------------------------------------------------------------------------
echo -e "#============================#" >> $logName;
echo -e "# ChARM analysis of dataset. #" >> $logName;
echo -e "#============================#" >> $logName;
echo -e "Analyzing CNV edges." >> $condensedLog;

echo -e "\tGenerating OCTAVE script to perform ChARM analysis of dataset." >> $logName;
outputName="$projectDirectory/processing2.m";
: > "$outputName";
: > "$projectDirectory/octave.ChARM.log";
echo -e "\toutputName = $outputName" >> $logName;

cat << EOF > "$outputName"
function [] = processing2()
	warning('off', 'Octave:addpath-pkg');
	pkg load matgeom;
	warning('on', 'Octave:addpath-pkg');

	% Use qt if a display (real or xvfb) is active; otherwise fall back to gnuplot.
	if (!isempty(getenv('DISPLAY')) && any(strcmp(available_graphics_toolkits(), 'qt')))
		graphics_toolkit('qt');
		set(0, 'defaultfigurevisible', 'off');
	else
		graphics_toolkit('gnuplot');
		warning('off', 'Octave:gnuplot-graphics-toolkit');
		warning('off', 'Octave:latex-markup-not-supported');
	end;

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
                diary off;
                exit(1);
        end;
        diary off;
endfunction
EOF
log_compiled_script "$outputName" "$logName";

echo -e "\tCalling OCTAVE for ChARM analysis." >> $logName;
octave_exit_code=0
run_octave_script "$outputName" || octave_exit_code=$?
check_octave_crash "$octave_exit_code"


if (( hapmapInUse == 0 )); then
	##==============================================================================
	## Perform SNP/LOH analysis on dataset.
	##------------------------------------------------------------------------------
	if [[ "$project" = "$projectParent" ]]; then
		echo -e "#==========================#" >> $logName;
		echo -e "# SNP analysis of dataset. #" >> $logName;
		echo -e "#==========================#" >> $logName;
	else
		echo -e "#==========================#" >> $logName;
		echo -e "# LOH analysis of dataset. #" >> $logName;
		echo -e "#==========================#" >> $logName;
	fi

	echo -e "Mapping SNPs." >> $condensedLog;
	echo -e "\tGenerating OCTAVE script to perform SNP analysis of dataset." >> $logName;
	outputName="$projectDirectory/processing3.m";
	: > "$outputName";
	: > "$projectDirectory/octave.SNP_analysis.log";
	echo -e "\toutputName = $outputName" >> $logName;

	cat << EOF > "$outputName"
function [] = processing3()
	warning('off', 'Octave:addpath-pkg');
	pkg load matgeom;
	warning('on', 'Octave:addpath-pkg');

	% Use qt if a display (real or xvfb) is active; otherwise fall back to gnuplot.
	if (!isempty(getenv('DISPLAY')) && any(strcmp(available_graphics_toolkits(), 'qt')))
		graphics_toolkit('qt');
		set(0, 'defaultfigurevisible', 'off');
	else
		graphics_toolkit('gnuplot');
		warning('off', 'Octave:gnuplot-graphics-toolkit');
		warning('off', 'Octave:latex-markup-not-supported');
	end;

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
                diary off;
                exit(1);
        end;
        diary off;
endfunction
EOF
	log_compiled_script "$outputName" "$logName";

	if [[ "$project" = "$projectParent" ]]; then
		echo -e "\tCalling OCTAVE for SNP analysis." >> $logName;
	else
		echo -e "\tCalling OCTAVE for LOH analysis." >> $logName;
	fi
	octave_exit_code=0
	run_octave_script "$outputName" || octave_exit_code=$?
	check_octave_crash "$octave_exit_code"


	##==============================================================================
	## Generate final figures for dataset.
	##------------------------------------------------------------------------------
	echo -e "#==================================#" >> $logName;
	echo -e "# Generate final combined figures. #" >> $logName;
	echo -e "#==================================#" >> $logName;
	echo -e "Generating final figures." >> $condensedLog;

	echo -e "\tGenerating OCTAVE script to generate combined CNV and SNP analysis figures from previous calculations." >> $logName;
	outputName="$projectDirectory/processing4.m";
	: > "$outputName";
	: > "$projectDirectory/octave.final_figs.log";
	echo -e "\toutputName = $outputName" >> $logName;

	cat << EOF > "$outputName"
function [] = processing4()
	warning('off', 'Octave:addpath-pkg');
	pkg load matgeom;
	warning('on', 'Octave:addpath-pkg');

	% Use qt if a display (real or xvfb) is active; otherwise fall back to gnuplot.
	if (!isempty(getenv('DISPLAY')) && any(strcmp(available_graphics_toolkits(), 'qt')))
		graphics_toolkit('qt');
		set(0, 'defaultfigurevisible', 'off');
	else
		graphics_toolkit('gnuplot');
		warning('off', 'Octave:gnuplot-graphics-toolkit');
		warning('off', 'Octave:latex-markup-not-supported');
	end;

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
                diary off;
                exit(1);
        end;
        diary off;
endfunction
EOF
	log_compiled_script "$outputName" "$logName";

	if [[ "$project" = "$projectParent" ]]; then
		echo -e "\tCalling OCTAVE for CNV/SNP analysis." >> $logName;
	else
		echo -e "\tCalling OCTAVE for CNV/LOH analysis." >> $logName;
	fi
	octave_exit_code=0
	run_octave_script "$outputName" || octave_exit_code=$?
	check_octave_crash "$octave_exit_code"
else
	##==============================================================================
	## Perform SNP/hapmap analysis on dataset.
	##------------------------------------------------------------------------------
	echo -e "#=======================================#" >> $logName;
	echo -e "# SNP analysis of dataset, with hapmap. #" >> $logName;
	echo -e "#=======================================#" >> $logName;

	echo -e "Mapping SNPs." >> $condensedLog;
	echo -e "\t\tGenerating OCTAVE script to perform SNP analysis of dataset." >> $logName;
	outputName="$projectDirectory/processing3.m";
	: > "$outputName";
	: > "$projectDirectory/octave.SNP_analysis.log";
	echo -e "\t\toutputName = $outputName" >> $logName;

	cat << EOF > "$outputName"
function [] = processing3()
	warning('off', 'Octave:addpath-pkg');
	pkg load matgeom;
	warning('on', 'Octave:addpath-pkg');

	% Use qt if a display (real or xvfb) is active; otherwise fall back to gnuplot.
	if (!isempty(getenv('DISPLAY')) && any(strcmp(available_graphics_toolkits(), 'qt')))
		graphics_toolkit('qt');
		set(0, 'defaultfigurevisible', 'off');
	else
		graphics_toolkit('gnuplot');
		warning('off', 'Octave:gnuplot-graphics-toolkit');
		warning('off', 'Octave:latex-markup-not-supported');
	end;

	diary('$projectDirectory/octave.SNP_analysis.log');
	cd "$main_dir/scripts_seqModules/scripts_WGseq";
	try
		analyze_SNPs_hapmap('$main_dir','$user','$genomeUser','$project','$hapmap','$genome','$ploidyEstimate','$ploidyBase');
	catch err
		fileID = fopen('$projectDirectory/error.txt', 'a');
		if fileID ~= -1
			fprintf(fileID, 'Something went wrong. %s.m:%d|%s\\n', err.stack(1).name, err.stack(1).line, err.message);
			fclose(fileID);
                end;
                diary off;
                exit(1);
        end;
        diary off;
endfunction
EOF
	log_compiled_script "$outputName" "$logName";

	echo -e "\t\tCalling OCTAVE for SNP/hapmap analysis." >> $logName;
	octave_exit_code=0
	run_octave_script "$outputName" || octave_exit_code=$?
	check_octave_crash "$octave_exit_code"


	##==============================================================================
	## Generate final figures for dataset.
	##------------------------------------------------------------------------------
	echo -e "#==================================#" >> $logName;
	echo -e "# Generate final combined figures. #" >> $logName;
	echo -e "#==================================#" >> $logName;
	echo -e "Generating final figures." >> $condensedLog;

	echo -e "\t\tGenerating OCTAVE script to generate combined CNV and SNP analysis figures from previous calculations." >> $logName;
	outputName="$projectDirectory/processing4.m";
	: > "$outputName";
	: > "$projectDirectory/octave.final_figs.log";
	echo -e "\t\toutputName = $outputName" >> $logName;

	cat << EOF > "$outputName"
function [] = processing4()
	warning('off', 'Octave:addpath-pkg');
	pkg load matgeom;
	warning('on', 'Octave:addpath-pkg');

	% Use qt if a display (real or xvfb) is active; otherwise fall back to gnuplot.
	if (!isempty(getenv('DISPLAY')) && any(strcmp(available_graphics_toolkits(), 'qt')))
		graphics_toolkit('qt');
		set(0, 'defaultfigurevisible', 'off');
	else
		graphics_toolkit('gnuplot');
		warning('off', 'Octave:gnuplot-graphics-toolkit');
		warning('off', 'Octave:latex-markup-not-supported');
	end;

	diary('$projectDirectory/octave.final_figs.log');
	cd "$main_dir/scripts_seqModules/scripts_WGseq";
	try
		analyze_CNV_SNPs_hapmap('$main_dir','$user','$genomeUser','$project','$hapmap','$genome','$ploidyEstimate','$ploidyBase');
	catch err
		fileID = fopen('$projectDirectory/error.txt', 'a');
		if fileID ~= -1
			fprintf(fileID, 'Something went wrong. %s.m:%d|%s\\n', err.stack(1).name, err.stack(1).line, err.message);
			fclose(fileID);
                end;
                diary off;
                exit(1);
        end;
        diary off;
endfunction
EOF
	log_compiled_script "$outputName" "$logName";

	echo -e "\t\tCalling OCTAVE for CNV/SNP/hapmap analysis." >> $logName;
	octave_exit_code=0
	run_octave_script "$outputName" || octave_exit_code=$?
	check_octave_crash "$octave_exit_code"
fi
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
