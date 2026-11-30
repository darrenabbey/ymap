#!/bin/bash
set -e;

## All created files will have permission 760
umask 007;

### define script file locations.
user=$1;
project1=$2;
project2=$3;
hapmap=$4;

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


# load local installed program location variables.
. $main_dir/local_installed_programs.sh;


##==============================================================================
## Define locations and names to be used later.
##------------------------------------------------------------------------------
# Determine location of hapmap.
if [[ -d $main_dir"/users/"$user"/hapmaps/"$hapmap"/" ]]
then
	hapmapDirectory=$main_dir"/users/"$user"/hapmaps/"$hapmap"/";
	hapmapUser=$user;
elif [[ -d $main_dir"/users/default/hapmaps/"$hapmap"/" ]]
then
	hapmapDirectory=$main_dir"/users/default/hapmaps/"$hapmap"/";
	hapmapUser="default";
fi
logName=$hapmapDirectory"process_log.txt";
condensedLog=$hapmapDirectory"condensed_log.txt";

echo -e "" >> $logName;
echo -e "Running 'scripts_seqModules/scripts_hapmaps/hapmap.update_4.sh'" >> $logName;
echo -e "Variables passed via command-line from 'scripts_seqModules/scripts_hapmaps/hapmap.update_3.php' :" >> $logName;
echo -e "    user                        = "$user >> $logName;
echo -e "    project1 (parent)           = "$project1 >> $logName;
echo -e "    project2 (child)            = "$project2 >> $logName;
echo -e "    hapmap                      = "$hapmap >> $logName;
echo -e "    main_dir                    = "$main_dir >> $logName;
echo -e "#.............................................................................." >> $logName;
echo -e "" >> $logName;
echo -e "#=====================================#" >> $logName;
echo -e "# Setting up locations and variables. #" >> $logName;
echo -e "#=====================================#" >> $logName;
echo -e "Setting up for processing." >> $condensedLog;
echo -e "Important variables :" >> $logName;
echo -e "    hapmap user                 = '"$hapmapUser"'" >> $logName;
echo -e "    hapmap directory            = '"$hapmapDirectory"'" >> $logName;

# Determine location of project1 (parent).  Is it in user or default account?
if [[ -d $main_dir"/users/"$user"/projects/"$project1"/" ]]
then
	project1Directory=$main_dir"/users/"$user"/projects/"$project1"/";
	project1User=$user;
elif [[ -d $main_dir"/users/default/projects/"$project1"/" ]]
then
	project1Directory=$main_dir"/users/default/projects/"$project1"/";
	project1User="default";
fi
echo -e "    project1 (parent) directory = '"$project1Directory"'" >> $logName;

# Determine location of project2 (child).  Is it in user or default account?
if [[ -d $main_dir"/users/"$user"/projects/"$project2"/" ]]
then
	project2Directory=$main_dir"/users/"$user"/projects/"$project2"/";
	project2User=$user;
elif [[ -d $main_dir"/users/default/projects/"$project2"/" ]]
then
	projcet2Directory=$main_dir"/users/default/projects/"$project2"/";
	project2User="default";
fi
echo -e "    project2 (child) directory  = '"$project2Directory"'" >> $logName;

# Get genome name from project1's "genome.txt" file.
# ...both project1 and project2 will have the same genome, as only projects matching the genome
# chosen for the hapmap are given as selection options.
genome=$(head -n 1 $project1Directory"genome.txt");
echo -e "    genome                      = '"$genome"'" >> $logName;

# Determine location of project1 genome.
if [[ -d $main_dir"/users/"$user"/genomes/"$genome"/" ]]
then
	genomeDirectory=$main_dir"/users/"$user"/genomes/"$genome"/";
	genomeUser=$user;
elif [[ -d $main_dir"/users/default/genomes/"$genome"/" ]]
then
	genomeDirectory=$main_dir"/users/default/genomes/"$genome"/";
	genomeUser="default";
fi
echo -e "    genome directory            = '"$genomeDirectory"'" >> $logName;

# Get reference FASTA file name from "reference.txt";
genomeFASTA=$(head -n 1 $genomeDirectory"reference.txt");
echo -e "    genome FASTA file           = '"$genomeFASTA"'" >> $logName;

##==============================================================================
## Move parent SNP data to hapmap directory and preprocess it for analysis.
##------------------------------------------------------------------------------
## Pre-existing phased hapmap will result in this block being skipped.
echo -e "Move SNP data files to hapmap directory." >> $logName;
if [[ ! -f $hapmapDirectory"SNPdata_parent.txt" ]]
then
	echo -e "\tCopy parent : 'putative_SNPs_v4.txt'" >> $logName;
	echo -e "\t\t to : '"$hapmapDirectory"SNPdata_parent.txt'" >> $logName;
	cp $project1Directory"putative_SNPs_v4.zip" $hapmapDirectory"SNPdata_parent.zip";
	echo -e "\tDecompressing parent data." >> $logName;
	cd $hapmapDirectory;
	unzip -j SNPdata_parent.zip;
	rm SNPdata_parent.zip;
	mv putative_SNPs_v4.txt SNPdata_parent.txt;
	cd $main_dir;

	# Process parent SNP file 'SNPdata_parent.txt' into condensed het SNP information.
	$python_exec $main_dir"/scripts_seqModules/scripts_hapmaps/hapmap.preprocess_parent.py" $genome $genomeUser $project1 $project1User $hapmap $hapmapUser $main_dir hapmap > $hapmapDirectory"SNPdata_parent.temp.txt" 2>> $logName;
	rm $hapmapDirectory"SNPdata_parent.txt"
	mv $hapmapDirectory"SNPdata_parent.temp.txt" $hapmapDirectory"SNPdata_parent.txt"
else
	echo -e "\tParent data already preprocessed for use in hapmap." >> $logName;
fi


##==============================================================================
## Read hapmap entries from 'haplotypeMap.txt' and output fragment definition files.
##------------------------------------------------------------------------------
## generate haplotypeFragments.#.txt files.
$python_exec $main_dir"/scripts_seqModules/scripts_hapmaps/hapmap.expand_definitions.py" $user $hapmap $main_dir 2>> $logName;


##==============================================================================
## Deal with installing and processing child/project2 datasets.
##------------------------------------------------------------------------------
# Determine number of child datasets in hapmap.
echo -e "\tDetermining number of child datasets in hapmap." >> $logName;
childNum=0;
while [[ -f $hapmapDirectory"haplotypeFragments."$childNum".txt" ]]
do
	childNum=`expr $childNum + 1`;
done
echo -e "\t\tThere are "$childNum" child datasets used in hapmap." >> $logName;
childNum=`expr $childNum - 1`;   # at least one will always be found, but counting of map entries is zero based.
echo -e "\t\tFile counter is:"$childNum >> $logName;

# Copy most recent child SNP dataset to hapmap directory.
echo -e "\tCopy child : 'SNP_CNV_v1.zip'" >> $logName;
echo -e "\t\t from : '"$project2Directory"SNP_CNV_v1.zip'" >> $logName;
echo -e "\t\t to   : '"$hapmapDirectory"SNPdata_child."$childNum".zip'" >> $logName;
cp $project2Directory"SNP_CNV_v1.zip" $hapmapDirectory"SNPdata_child."$childNum".zip";
echo -e "\tDecompressing child data." >> $logName;
cd $hapmapDirectory;
unzip -j "SNPdata_child."$childNum".zip";
rm "SNPdata_child."$childNum".zip";
mv SNP_CNV_v1.txt "SNPdata_child."$childNum".txt";
cd $main_dir

# Process most recent child dataset vs parental SNPs and haplotype map definitions.
$python_exec $main_dir"/scripts_seqModules/scripts_hapmaps/hapmap.process_child.py" $genome $genomeUser $project2 $user $hapmap $main_dir $childNum > $hapmapDirectory"SNPdata_parent.temp.txt" 2>> $logName;

## Delete original 'SNPdata_parent.txt' file.
rm $hapmapDirectory"SNPdata_parent.txt";
## Then copy 'SNPdata_parent.temp.txt' to 'SNPdata_parent.txt', as it now contains phasing information from ONLY MOST RECENT child.
mv $hapmapDirectory"SNPdata_parent.temp.txt" $hapmapDirectory"SNPdata_parent.txt";
## Delete child dataset, as no longer needed.
rm "SNPdata_child."$childNum".txt";

echo -e "Concluding analysis." >> $condensedLog;

## Delete 'working.txt' file to let pipeline know that processing has completed, but hapmap is available for additional entries.
rm $main_dir"/users/"$user"/hapmaps/"$hapmap"/working.txt";

bash queue_end.sh $user $hapmap $main_dir $logName "hapmap.update_4.sh completed.";
