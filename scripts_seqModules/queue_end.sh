#!/bin/bash
set -e

user="$1"
project="$2"
genome=""
hapmap=""
main_dir="$3"
logName="$4"
message="$5"

Directory="$main_dir/users/$user/projects/$project"

##==============================================================================
## Add project end to queue log file.
##------------------------------------------------------------------------------
if [ -n "$logName" ] && [ -d "$(dirname "$logName")" ]; then
	printf '\tEnding queue processing.\n' >> "$logName"
fi

# Execute finalization directly via PHP CLI arguments (no temp file or quote-escaping risk)
php -r '
	$main_dir = $argv[1];
	$user     = $argv[2];
	$project  = $argv[3];
	$genome   = $argv[4];
	$hapmap   = $argv[5];
	$message  = $argv[6];

	chdir($main_dir);
	require_once "constants.php";
	require_once "sharedFunctions.php";

	queue_end($user, $project, $genome, $hapmap, $message);
	$salt_string = get_salt($user, $project, $genome, $hapmap);
	log_stuff($user, $project, $genome, $hapmap, $salt_string, "YMAP_daemon: " . $message);

	if ($MINIMIZE_WHEN_DONE == true) {
		SYSTEM_force_minimize($user, $project, $main_dir);
	}
	SYSTEM_cleanup($user, $project, $main_dir);
' -- "$main_dir" "$user" "$project" "$genome" "$hapmap" "$message"

if [ -n "$logName" ] && [ -d "$(dirname "$logName")" ]; then
	printf '\tConclusion of processing data: %s\n' "$message" >> "$logName"
fi
