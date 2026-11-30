#!/bin/bash
#
# cleaning_WGseq.sh
set -e

## All created files will have permission 760
umask 007;

user="$1";
project="$2";
main_dir="$3";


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


projectDirectory="$main_dir/users/$user/projects/$project";
scriptDirectory=$PWD;
logName="$projectDirectory/process_log.txt";
condensedLog="$projectDirectory/condensed_log.txt";

##==============================================================================
## Cleanup intermediate processing files.
##------------------------------------------------------------------------------

. $main_dir"/config.sh";
if [[ "$debug" -eq 1 ]]; then
	echo -e "\tReached cleanup stage, but skipping it because the debug flag is on." >> $logName;
	echo -e "\tCreating complete.txt, so that the front-end recognizes the completion." >> $logName;

	completeFile="$projectDirectory/complete.txt";
	echo -e "complete" > "$completeFile";
	timestamp=$(date +%T);
	echo "$timestamp" >> "$completeFile";
	echo -e "\tGenerated 'complete.txt' file." >> $logName;
	chmod 0774 "$completeFile";

	## changing working.txt to working_done.txt
	if [[ -f "$projectDirectory/working.txt" ]]
	then
		mv "$projectDirectory/working.txt" "$projectDirectory/working_done.txt";
		echo -e "\t changed working.txt to working_done.txt" >> $logName;
	fi

	exit 0;
fi

echo -e "#=======================================#" >> $logName;
echo -e "# Cleaning up intermediate WGseq files. #" >> $logName;
echo -e "#=======================================#" >> $logName;
echo -e "Cleaning and archiving." >> $condensedLog;

if [[ -f "$projectDirectory/update_log.txt" ]]; then
	## Trim log file to a max of two update entries.
	tac "$projectDirectory/update_log.txt" | awk '/#============================================================================== 1/{count++} count==2{exit} {print}' | tac > "$projectDirectory/update_log.txt.temp";
	mv "$projectDirectory/update_log.txt.temp" "$projectDirectory/update_log.txt";
	echo -e "\t'update_log.txt' trimmed." >> $logName;
fi
if [[ -f "$projectDirectory/zipTemp.txt" ]]; then
	rm "$projectDirectory/zipTemp.txt";
	echo -e "\t'zipTemp.txt' removed." >> $logName;
fi
if [[ -f "$projectDirectory/processing1.m" ]]; then
	rm "$projectDirectory/processing1.m";
	echo -e "\t'processing1.m' removed." >> $logName;
fi
if [[ -f "$projectDirectory/processing2.m" ]]; then
	rm "$projectDirectory/processing2.m";
	echo -e "\t'processing2.m' removed." >> $logName;
fi
if [[ -f "$projectDirectory/processing3.m" ]]; then
	rm "$projectDirectory/processing3.m";
	echo -e "\t'processing3.m' removed." >> $logName;
fi
if [[ -f "$projectDirectory/processing4.m" ]]; then
	rm "$projectDirectory/processing4.m";
	echo -e "\t'processing4.m' removed." >> $logName;
fi
if [[ -f "$projectDirectory/data_sorted.bam.bai" ]]; then
	rm "$projectDirectory/data_sorted.bam.bai";
	echo -e "\t'data_sorted.bam.bai' removed." >> $logName;
fi
if [[ -f "$projectDirectory/data_sorted.bam" ]]; then
	rm "$projectDirectory/data_sorted.bam";
	echo -e "\t'data_sorted.bam' removed." >> $logName;
fi
if [[ -f "$projectDirectory/data.bam" ]]; then
	rm "$projectDirectory/data.bam";
	echo -e "\t'data.bam' removed." >> $logName;
fi
if [[ -f "$projectDirectory/data.pileup" ]]; then
	rm "$projectDirectory/data.pileup";
	echo -e "\t'data.pileup' removed." >> $logName;
fi
if [[ -f "$projectDirectory/data_indelRealigned.bam" ]]; then
	rm "$projectDirectory/data_indelRealigned.bam";
	echo -e "\t'data_indelRealigned.bam' removed." >> $logName;
fi
if [[ -f "$projectDirectory/data_indelRealigned.bai" ]]; then
	rm "$projectDirectory/data_indelRealigned.bai";
	echo -e "\t'data_indelRealigned.bai' removed." >> $logName;
fi
if [[ -d "$projectDirectory/fastqc_temp/" ]]; then
	rm -rf "$projectDirectory/fastqc_temp/";
	echo -e "\t'fastqc_temp/' removed." >> $logName;
fi
if [[ -f "$projectDirectory/datafiles.txt" ]]; then
	# Get first data file name from "datafiles.txt";
	datafile1=$(head -n 1 "$projectDirectory/datafiles.txt");
	echo -e "\tdatafile 1 = $datafile1" >> $logName;
	# Get second data file name from "datafiles.txt";
	datafile2=$(tail -n 1 "$projectDirectory/datafiles.txt");
	echo -e "\tdatafile 2 = $datafile2" >> $logName;
	if [[ "$datafile1" = "$datafile2" ]]
	then
		# deleting only if a valid file name is written
		if [[ "$datafile1" != "null1" ]]
		then
			if [[ -f "$projectDirectory/$datafile1" ]]
			then
				rm "$projectDirectory/$datafile1";
				echo -e "\t'$datafile1' removed." >> $logName;
			fi
		fi
	else
		if [[ -f "$projectDirectory/$datafile1" ]]
		then
			rm "$projectDirectory/$datafile1";
			echo -e "\t'$datafile1' removed." >> $logName;
		fi
		if [[ -f "$projectDirectory/$datafile2" ]]
		then
			rm "$projectDirectory/$datafile2";
			echo -e "\t'$datafile2' removed." >> $logName;
		fi
	fi
	rm "$projectDirectory/datafiles.txt";
	echo -e "\t'datafiles.txt' removed." >> $logName;
fi


##==============================================================================
## Generate ZIP archives
##------------------------------------------------------------------------------
cd "$projectDirectory";

# Compress log files.
if [[ -f octave_logs.zip ]]; then
        rm octave_logs.zip;
fi
zip -j -9 octave_logs.zip octave.*.log;
echo -e "\toctave.*.log => octave_logs.zip" >> $logName;
if [[ -f octave.ChARM.log ]]; then
	rm octave.ChARM.log;
fi
if [[ -f octave.CNV_and_GCbias.log ]]; then
	rm octave.CNV_and_GCbias.log;
fi
if [[ -f octave.final_figs.log ]]; then
	rm octave.final_figs.log;
fi
if [[ -f octave.SNP_analysis.log ]]; then
	rm octave.SNP_analysis.log;
fi

# Compress 'putative_SNPs_v1.txt' and 'SNP_CNVs_v1.txt'.
if [[ -f putative_SNPs_v4.zip ]]; then
	rm putative_SNPs_v4.zip;
fi
if [[ -f putative_SNPs_v4.txt ]]; then
	zip -j -9 putative_SNPs_v4.zip putative_SNPs_v4.txt;
	rm putative_SNPs_v4.txt;
	echo -e "\tputative_SNPs_v4.txt => putative_SNPs_v4.zip" >> $logName;
fi
if [[ -f SNP_CNV_v1.zip ]]; then
        rm SNP_CNV_v1.zip;
fi
if [[ -f SNP_CNV_v1.txt ]]; then
	zip -j -9 SNP_CNV_v1.zip SNP_CNV_v1.txt;
	rm SNP_CNV_v1.txt;
	echo -e "\tSNP_CNV_v1.txt => SNP_CNV_v1.zip" >> $logName;
fi

# Compress output files.
if [[ -f output_figures.zip ]]; then
	rm output_figures.zip;
fi
zip -j output_figures.zip fig.*.eps fig.*.png *.bed *.gff3 *.tif -x "fig.Rsquared*" "fig.Charm*" @;
echo -e "\t[fig.*.eps; fig.*.png; *.bed; *.gff3; *.tif] => output_figures.zip" >> $logName;

# Compress fitting figures.
if [[ -f fitting_figures.zip ]]; then
	rm fitting_figures.zip;
fi
zip -j fitting_figures.zip CNV_Gauss*.png SNP_Gauss*.png @;
echo -e "\t[CNV_Gauss*.png; SNP_Gauss*.png] => fitting_figures.zip" >> $logName;

cd "$scriptDirectory";


##==============================================================================
## Further cleanup.
##------------------------------------------------------------------------------
if [[ -f "$projectDirectory/cnv.$project.gff3" ]]; then
        rm "$projectDirectory/cnv.$project.gff3";
        echo -e "\t'cnv.$project.gff3' removed." >> $logName;
fi
if [[ -f "$projectDirectory/cnv.$project.CNVs.gff3" ]]; then
        rm "$projectDirectory/cnv.$project.CNVs.gff3";
        echo -e "\t'cnv.$project.CNVs.gff3' removed." >> $logName;
fi

##==============================================================================
## Generate "complete.txt" to indicate processing has completed normally.
##------------------------------------------------------------------------------
timestamp=$(date +%T);
completeFile="$projectDirectory/complete.txt";
echo -e "complete" > $completeFile;
echo -e "$timestamp" >> $completeFile;
echo -e "\t'complete.txt' generated." >> $logName;
chmod 0774 "$completeFile";

if [[ -f "$projectDirectory/working.txt" ]]; then
	rm "$projectDirectory/working.txt";
	echo -e "\t'working.txt' removed." >> $logName;
fi
