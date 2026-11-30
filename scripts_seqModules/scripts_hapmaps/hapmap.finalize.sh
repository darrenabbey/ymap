#!/bin/bash
#
# Initialization of genome into pipeline
#   $1 : user
#   $2 : hapmap
set -e;

## All created files will have permission 760
umask 007;

### define script file locations.
user=$1;
hapmap=$2;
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


# import locations of auxillary software for pipeline analysis.
. $main_dir"/local_installed_programs.sh";

##============================================================================================================
## Define locations and names to be used later.
##------------------------------------------------------------------------------------------------------------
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


## Error handling in case something crashes.
trap 'bash queue_end.sh $user $hapmap $main_dir $logName "Something went wrong. hapmap.finalize.sh:$LINENO"; echo -e "Something went wrong. hapmap.finalize.sh:$LINENO" >> $projectDirectory"error.txt"; exit 1;' ERR;


echo -e "" >> $logName;
echo -e "Running 'scripts_seqModules/scripts_hapmaps/hapmap.finalize.sh'" >> $logName;
echo -e "    user              = "$user >> $logName;
echo -e "    hapmap            = "$hapmap >> $logName;
echo -e "    hapmapUser        = '"$hapmapUser"'" >> $logName;
echo -e "    hapmapDirectory   = '"$hapmapDirectory"'" >> $logName;

##============================================================================================================
## Read in 'SNPdata_parent.txt' file from Ymap-internal representation and output hapmap definition files.
##------------------------------------------------------------------------------------------------------------
$python_exec $main_dir"/scripts_seqModules/scripts_hapmaps/process_hapmap.output_cleaned.py" $hapmapDirectory"SNPdata_parent.txt" > $hapmapDirectory"hapmap_final.txt" 2>> $logName;
$python_exec $main_dir"/scripts_seqModules/scripts_hapmaps/process_hapmap.output_errors.py"  $hapmapDirectory"SNPdata_parent.txt" > $hapmapDirectory"hapmap_errors.txt" 2>> $logName;


##==============================================================================
## Add project end to queue log file.
##------------------------------------------------------------------------------
bash queue_end.sh $user $hapmap $main_dir $logName "hapmap.finalize.sh completed.";
