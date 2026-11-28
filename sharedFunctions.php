<?php
function SYSTEM_cleanup($userName,$projectName,$main_dir) {
	// Capture calling script and line number (e.g., sharedFunctions.php:78).
	$trace        = debug_backtrace(DEBUG_BACKTRACE_IGNORE_ARGS, 1);
	$callerScript = isset($trace[0]['file']) ? basename($trace[0]['file']) : 'unknown';
	$callerLine   = isset($trace[0]['line']) ? $trace[0]['line'] : 0;
	$callerTag    = "[$callerScript:$callerLine]";

	if ($userName == "") {
		log_stuff("","","","","","SYSTEM_CLEANER: project:ERROR_CLEANUP failure, user name error.");
	} else {
		if ($projectName == "") {
			log_stuff($userName,$projectName,"","","","SYSTEM_CLEANER: project:ERROR_CLEANUP failure, project name error.");
		} else {
			$dir     = $main_dir."/users/".$userName."/projects/".$projectName;
			$logFile = $main_dir."/users/".$userName."/projects/".$projectName."/process_log.txt";
			if (is_dir($dir)) {
				// DO STUFF HERE.
				if (is_file($dir."/error.txt")) {
					if (is_file($dir."/datafile_*")) {		unlink($dir."/datafile_*");   }
					if (is_file($dir."/data.pileup")) {		unlink($dir."/data.pileup");   }
					if (is_file($dir."/data_sorted.bam")) {		unlink($dir."/data_sorted.bam");   }
					if (is_file($dir."/data.bam")) {		unlink($dir."/data.bam");   }
					if (is_file($dir."/data_sorted.bam.bai")) {	unlink($dir."/data_sorted.bam.bai");   }
					if (is_file($dir."/putative_SNPs_v4.txt")) {
						$txtFile = $dir."/putative_SNPs_v4.txt";
						$zipFile = $dir."/putative_SNPs_v4.zip";
						$zip = new ZipArchive();
						if ($zip->open($zipFile, ZipArchive::CREATE | ZipArchive::OVERWRITE) === true) {
							if (file_exists($txtFile)) {
								// Add the file (source path, name inside the zip)
								$zip->addFile($txtFile, basename($txtFile));
								$zip->close();
								unlink($txtFile);
								file_put_contents($logFile, "Success: '".$txtFile."' compressed into $zipFile.", FILE_APPEND | LOCK_EX);
							} else {
								$zip->close();
								file_put_contents($logFile, "Error $callerTag: '".$txtFile."' not found.", FILE_APPEND | LOCK_EX);
							}
						} else {
							file_put_contents($logFile, "Error $callerTag: Could not create the ZIP archive.", FILE_APPEND | LOCK_EX);
						}
					}
					if (is_file($dir."/SNP_CNV_v1.txt")) {
						$txtFile = $dir."/SNP_CNV_v1.txt";
						$zipFile = $dir."/SNP_CNV_v1.zip";
						$zip = new ZipArchive();
						if ($zip->open($zipFile, ZipArchive::CREATE | ZipArchive::OVERWRITE) === true) {
							if (file_exists($txtFile)) {
								// Add the file (source path, name inside the zip)
								$zip->addFile($txtFile, basename($txtFile));
								$zip->close();
								unlink($txtFile);
								file_put_contents($logFile, "Success: '".$txtFile."' compressed into $zipFile.", FILE_APPEND | LOCK_EX);
							} else {
								$zip->close();
								file_put_contents($logFile, "Error $callerTag: '".$txtFile."' not found.", FILE_APPEND | LOCK_EX);
							}
						} else {
							file_put_contents($logFile, "Error $callerTag: Could not create the ZIP archive.", FILE_APPEND | LOCK_EX);
						}
					}

					log_stuff($userName,$projectName,"","","","SYSTEM_CLEANER: project:ERROR_CLEANUP success");
				} else {
					log_stuff($userName,$projectName,"","","","SYSTEM_CLEANER: project:ERROR_CLEANUP not needed, no error.txt file.");
				}
			} else {
				log_stuff($userName,$projectName,"","","","SYSTEM_CLEANER: project:ERROR_CLEANUP failure, user doesn't own project.");
			}
		}
	}
}
function SYSTEM_force_minimize($userName,$projectName,$main_dir) {
	if ($userName == "") {
		log_stuff("","","","","","SYSTEM_CLEANER: project:MINIMIZE failure, user name error.");
	} else {
		if ($projectName == "") {
			log_stuff($userName,$projectName,"","","","SYSTEM_CLEANER: project:MINIMIZE failure, project name error.");
		} else {
			$dir     = $main_dir."/users/".$userName."/projects/".$projectName;
			if (is_dir($dir)) {
				// DO STUFF HERE.
				minimizeProject($dir);
				log_stuff($userName,$projectName,"","","","SYSTEM_CLEANER: project:MINIMIZE success.");
			} else {
				log_stuff($userName,$projectName,"","","","SYSTEM_CLEANER: project:MINIMIZE failure, user doesn't own project.");
			}
		}
	}
}
function minimizeProject($dir) {
	// Capture calling script and line number (e.g., sharedFunctions.php:78).
	$trace        = debug_backtrace(DEBUG_BACKTRACE_IGNORE_ARGS, 1);
	$callerScript = isset($trace[0]['file']) ? basename($trace[0]['file']) : 'unknown';
	$callerLine   = isset($trace[0]['line']) ? $trace[0]['line'] : 0;
	$callerTag    = "[$callerScript:$callerLine]";

	// Normalize directory path to avoid double slashes ('//').
	$dir = $dir."/";
	$logFile = $dir."/process_log.txt";

	// Compress SNP file.
	$txtFile = $dir . "/putative_SNPs_v4.txt";
	$zipFile = $dir . "/putative_SNPs_v4.zip";
	if (is_file($txtFile)) {
		$zip = new ZipArchive();

		if ($zip->open($zipFile, ZipArchive::CREATE | ZipArchive::OVERWRITE) === true) {
			// Add the file (source path, name inside the zip).
			$zip->addFile($txtFile, basename($txtFile));

			// Only delete the text file if the ZIP actually writes successfully.
			if ($zip->close()) {
				unlink($txtFile);
				file_put_contents($logFile, "Success: '" . $txtFile . "' compressed into $zipFile.\n", FILE_APPEND | LOCK_EX);
			} else {
				file_put_contents($logFile, "Error $callerTag: Failed to write ZIP archive to disk.\n", FILE_APPEND | LOCK_EX);
			}
		} else {
			file_put_contents($logFile, "Error $callerTag: Could not open ZIP archive stream.\n", FILE_APPEND | LOCK_EX);
		}
	}

	// Compress SNP_CNV file.
	$txtFile = $dir . "/SNP_CNV_v1.txt";
	$zipFile = $dir . "/SNP_CNV_v1.zip";
	if (is_file($txtFile)) {
		$zip = new ZipArchive();

		if ($zip->open($zipFile, ZipArchive::CREATE | ZipArchive::OVERWRITE) === true) {
			$zip->addFile($txtFile, basename($txtFile));

			// Only delete the original text file if the ZIP saved successfully
			if ($zip->close()) {
				unlink($txtFile);
				file_put_contents($logFile, "Success: '" . $txtFile . "' compressed into $zipFile.\n", FILE_APPEND | LOCK_EX);
			} else {
				file_put_contents($logFile, "Error $callerTag: Failed to write ZIP archive to disk.\n", FILE_APPEND | LOCK_EX);
			}
		} else {
			file_put_contents($logFile, "Error $callerTag: Could not create the ZIP archive stream.\n", FILE_APPEND | LOCK_EX);
		}
	}

	// Make a temp directory.
	$temp_dir = $dir."temp/";
	mkdir($temp_dir);

	// Get array of all project files
	$files = scandir($dir);

	// Move files we want to keep into temp folder.
	foreach ($files as $file) {
		if (($file == "bulk.txt") 		or ($file == "colors.txt") 	or ($file == "complete.txt") 	or ($file == "dataBiases.txt") 	or ($file == "dataFormat.txt") 	or ($file == "error.txt")
		or ($file == "figure_options.txt") 	or ($file == "figVer.txt") 	or ($file == "genome.txt") 	or ($file == "index.php") 	or ($file == "name.txt") 	or ($file == "parent.txt")
		or ($file == "ploidy.txt") 		or ($file == "process_log.txt") or ($file == "readStats.txt") 	or ($file == "readStats.txt2") 	or ($file == "salt.txt") 	or ($file == "segmental_aneuploidy.txt")
		or ($file == "showAnnotations.txt") 	or ($file == "update_log.txt") 	or ($file == "warning.txt") 	or ($file == "working.txt")) {
			rename($dir.$file, $temp_dir.$file);
		}
		$file_ext  = substr(strrchr($file, '.'), 1);
		if (($file_ext == "png") or ($file_ext == "svg") or ($file_ext == "gff3") or ($file_ext == "log")) {
			if (!str_contains($file,'ChARM_test') and !str_contains($file,'Rsquared') and !str_contains($file,'CNV_GaussFit') and !str_contains($file,'SNP_GaussFit')) {
				rename($dir.$file, $temp_dir.$file);
			}
		}
		if (($file == "SNP_CNV_v1.zip") or ($file == "putative_SNPs_v4.zip") or ($file == "output_figures.zip") or ($file == "fitting_figures.zip") or ($file == "octave_logs.zip")) {
			rename($dir.$file, $temp_dir.$file);
		}
	}

	// Refresh array of all project files
	$files = scandir($dir);

	// Delete remaining project files.
	foreach ($files as $file) {
		if (in_array($file, array(".","..","temp"))) continue;
		unlink($dir.$file);
	}

	//=============================================
	// Move needed files back to project directory.
	//---------------------------------------------

	// Get array of remaining files
	$files = scandir($temp_dir);

	// Move the saved files back to the project directory.
	foreach ($files as $file) {
		if (in_array($file, array(".",".."))) continue;
		rename($temp_dir.$file,$dir.$file);
	}

	// Delete temp directory.
	rmdir($temp_dir);

	// Ensure 'error.txt' permissions are set correctly.
	if (file_exists($dir."error.txt")) {
		chmod($dir."error.txt", 0777);
	}
}



//========================================================================================================================
function getUserUsageSize($userName) {
	// Just looks at total volume of user directory.
	return shell_exec("du -scm users/".$userName."/ | awk 'END{print $1}'") / (1000);
}

// return the size of the user quota in GB
function getUserQuota($userName) {
	// load hardcoded quota from constants
	require('constants.php');
	// check if user has a personal quota if so overriding quota
	if (file_exists($base_dir."/users/".$userName."/quota.txt")) {
		$quota = trim(file_get_contents($base_dir."/users/".$userName."/quota.txt"));
	} else {
		$quota = $QUOTA_GLOBAL;
	}
	return $quota;
}
function secureNewDirectory($dir) {
	// Generate 'index.php' file into each directory, to redirect to main page
	// to prevent users from exploring directory tree.
	$myfile = fopen($dir."/index.php", "w");
	$txt = "<?php\nsession_start();\nerror_reporting(E_ALL);\nini_set('display_errors', 1);\nsession_destroy();\nheader('Location: ../');\n?>";
	fwrite($myfile,$txt);
	fclose($myfile);
}

// YMAP logging function.
function log_stuff($user,$project,$hapmap,$genome,$filename,$message) {
	// find main Ymap directory, by removing possible ymap subdirectories from path of calling script.
	$filePath = getcwd();
	$filePath = str_replace("/scripts_genomes_enhanced_annotations","",$filePath);
	$filePath = str_replace("/scripts_genomes","",$filePath);
	$filePath = str_replace("/scripts_seqModules","",$filePath);
	$filePath = str_replace("/scripts_SnpCghArray","",$filePath);
	$filePath = str_replace("/scripts_WGseq","",$filePath);
	$filePath = str_replace("/scripts_hapmaps","",$filePath);
	$filePath = str_replace("/scripts_ddRADseq","",$filePath);

	// define log file.
	$log_file = $filePath."/logs/".date('Y-m-d')."_activity.log";

	// check if log file exists, create if not.
	if (!file_exists($log_file)) {
		$myfile = fopen($log_file, "w");
		fwrite($myfile, "Initiate log file: ".date('Y-m-d H:i:s')."\n");
		fclose($myfile);
		chmod($log_file, 0666);
	}

	// add comment to log file.
	if ( isset($_SERVER["REMOTE_ADDR"]) && (null !== session_id()) ) {
		$line = date('Y-m-d H:i:s').' - IP:'.$_SERVER["REMOTE_ADDR"].' - SessionID:'.session_id();
		if (!empty($user)) {       $line = $line.' - user:'.$user;         }
		if (!empty($project)) {    $line = $line.' - project:'.$project;   }
		if (!empty($hapmap)) {     $line = $line.' - hapmap:'.$hapmap;     }
		if (!empty($genome)) {     $line = $line.' - genome:'.$genome;     }
		if (!empty($filename)) {   $line = $line.' - '.$filename;          }
		if (!empty($message)) {    $line = $line.' - "'.$message.'"';      }
		file_put_contents($log_file, $line.PHP_EOL, FILE_APPEND);
	} else {
		$line = date('Y-m-d H:i:s').' - IP:[null] - SessionID:[null]';
		if (!empty($user)) {       $line = $line.' - user:'.$user;         }
		if (!empty($project)) {    $line = $line.' - project:'.$project;   }
		if (!empty($hapmap)) {     $line = $line.' - hapmap:'.$hapmap;     }
		if (!empty($genome)) {     $line = $line.' - genome:'.$genome;     }
		if (!empty($filename)) {   $line = $line.' - '.$filename;          }
		if (!empty($message)) {    $line = $line.' - "'.$message.'"';      }
		file_put_contents($log_file, $line.PHP_EOL, FILE_APPEND);
	}
}


//========================================================================================
// YMAP Queue functions.
//----------------------------------------------------------------------------------------
function make_salt($user,$project,$genome,$hapmap) {
	// Clean up path to find install directory.
	$filePath = getcwd();
	$filePath = str_replace("/scripts_genomes_enhanced_annotations","",$filePath);
	$filePath = str_replace("/scripts_genomes","",$filePath);
	$filePath = str_replace("/scripts_seqModules","",$filePath);
	$filePath = str_replace("/scripts_SnpCghArray","",$filePath);
	$filePath = str_replace("/scripts_WGseq","",$filePath);
	$filePath = str_replace("/scripts_hapmaps","",$filePath);
	$filePath = str_replace("/scripts_ddRADseq","",$filePath);

	// Figure out which path it is we're working with.
	if (!empty($project)) {
		$activePath = $filePath."/users/".$user."/projects/".$project;
	} elseif (!empty($genome)) {
		$activePath = $filePath."/users/".$user."/genomes/".$genome;
	} elseif (!empty($hapmap)) {
		$activePath = $filePath."/users/".$user."/hapmaps/".$hapmap;
	}

	// Make a salt string and place it in project/genome/hapmap directory.
	$salt_string = bin2hex(random_bytes(16 / 2));
	file_put_contents($activePath."/salt.txt", $salt_string);

	return $salt_string;
}
function get_salt($user,$project,$genome,$hapmap) {
	// Clean up path to find install directory.
	$filePath = getcwd();
	$filePath = str_replace("/scripts_genomes_enhanced_annotations","",$filePath);
	$filePath = str_replace("/scripts_genomes","",$filePath);
	$filePath = str_replace("/scripts_seqModules","",$filePath);
	$filePath = str_replace("/scripts_SnpCghArray","",$filePath);
	$filePath = str_replace("/scripts_WGseq","",$filePath);
	$filePath = str_replace("/scripts_hapmaps","",$filePath);
	$filePath = str_replace("/scripts_ddRADseq","",$filePath);

	// Figure out which path it is we're working with.
	if (!empty($project)) {
		$activePath = $filePath."/users/".$user."/projects/".$project;
	} elseif (!empty($genome)) {
		$activePath = $filePath."/users/".$user."/genomes/".$genome;
	} elseif (!empty($hapmap)) {
		$activePath = $filePath."/users/".$user."/hapmaps/".$hapmap;
	}

	// Get existing salt string.
	if (file_exists($activePath."/salt.txt")) {
		$salt_string = trim(file_get_contents($activePath."/salt.txt"));
	} else {
		$salt_string = "[no salt]";
	}

	return $salt_string;
}
function queue_init($user,$project,$genome,$hapmap,$message) {
	// find main Ymap directory, by removing possible ymap subdirectories from path of calling script.
	$filePath = getcwd();
	$filePath = str_replace("/scripts_genomes_enhanced_annotations","",$filePath);
	$filePath = str_replace("/scripts_genomes","",$filePath);
	$filePath = str_replace("/scripts_seqModules","",$filePath);
	$filePath = str_replace("/scripts_SnpCghArray","",$filePath);
	$filePath = str_replace("/scripts_WGseq","",$filePath);
	$filePath = str_replace("/scripts_hapmaps","",$filePath);
	$filePath = str_replace("/scripts_ddRADseq","",$filePath);

	// define log file.
	$queueDir = $filePath."/queue";
	$log_file = $queueDir."/".date('Y-m-d')."_queue.log";

	// check if log file exists, create if not.
	if (!file_exists($log_file)) {
		$myfile = fopen($log_file, "w");
		fwrite($myfile, "");
		fclose($myfile);
		chmod($log_file, 0666);
	}

	// Lock queue log updates to prevent same-second race conditions (shared lock with queue_reinit)
	$lockHandle = @fopen($queueDir."/.queue_init.lock", "c");
	if ($lockHandle) {
		flock($lockHandle, LOCK_EX);
	}

	// Prevent duplicate 'init' if an active (non-stale) 'init' for this target has not yet ended
	$targetTag = !empty($project) ? " - project:".$project." - "
		   : (!empty($genome) ? " - genome:".$genome." - "
		   : (!empty($hapmap) ? " - hapmap:".$hapmap." - " : ""));

	if ($targetTag !== "") {
		$queueLogs = glob($queueDir."/*_queue.log") ?: [];
		sort($queueLogs, SORT_STRING);
		$pendingCount = 0;
		$cutoffTs = time() - 86400; // Ignore unclosed 'init' entries older than 24 hours

		foreach ($queueLogs as $qLog) {
			$existingLines = file($qLog, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) ?: [];
			foreach ($existingLines as $existingLine) {
				if (str_contains($existingLine, " - user:".$user.$targetTag)) {
					$lineTs = strtotime(substr($existingLine, 0, 19));
					if ($lineTs !== false && $lineTs < $cutoffTs) { continue; }
					if (str_ends_with($existingLine, " - init") || str_contains($existingLine, " - init - ")) {
						$pendingCount++;
					} elseif (str_ends_with($existingLine, " - end") || str_contains($existingLine, " - end - ")) {
						$pendingCount = max(0, $pendingCount - 1);
					}
				}
			}
		}

		if ($pendingCount > 0) {
			if ($lockHandle) {
				flock($lockHandle, LOCK_UN);
				fclose($lockHandle);
			}
			return; // Currently queued or running; skip duplicate init line
		}
	}

	// add comment to log file.
	$line = date('Y-m-d H:i:s');
	$line = $line.' - user:'.$user;

	// Salt defined during daemon processing.
	$salt_string = get_salt($user,$project,$genome,$hapmap);
	if (!empty($project)) {
		$line = $line.' - project:'.$project.' - '.$salt_string;
	} elseif (!empty($genome)) {
		$line = $line.' - genome:'.$genome.' - '.$salt_string;
	} elseif (!empty($hapmap)) {
		$line = $line.' - hapmap:'.$hapmap.' - '.$salt_string;
	}
	$line = $line.' - init';
	if (!empty($message)) {   $line = $line.' - '.$message;           }
	file_put_contents($log_file, $line.PHP_EOL, FILE_APPEND);

	if ($lockHandle) {
		flock($lockHandle, LOCK_UN);
		fclose($lockHandle);
	}
}
function queue_reinit($user,$project,$genome,$hapmap,$message) {
	// find main Ymap directory, by removing possible ymap subdirectories from path of calling script.
	$filePath = getcwd();
	$filePath = str_replace("/scripts_genomes_enhanced_annotations","",$filePath);
	$filePath = str_replace("/scripts_genomes","",$filePath);
	$filePath = str_replace("/scripts_seqModules","",$filePath);
	$filePath = str_replace("/scripts_SnpCghArray","",$filePath);
	$filePath = str_replace("/scripts_WGseq","",$filePath);
	$filePath = str_replace("/scripts_hapmaps","",$filePath);
	$filePath = str_replace("/scripts_ddRADseq","",$filePath);

	if (!empty($project)) {
		$projDir = $filePath."/users/".$user."/projects/".$project;

		// Prevent duplicate queue entries if project is already actively running
		// (or already queued by a different script than the current caller)
		if (is_file($projDir."/working.txt")) { return; }

		// Add an update.txt file into project to let queue know it is an update process.
		$update_file = $filePath."/users/".$user."/projects/".$project."/update.txt";
		$myfile = fopen($update_file, "w");
		fwrite($myfile, date('Y-m-d'));
		fclose($myfile);
		chmod($update_file, 0774);
	}

	// check if queue log file exists, create if not.
	$queueDir = $filePath."/queue";
	$log_file = $queueDir."/".date('Y-m-d')."_queue.log";
	if (!file_exists($log_file)) {
		$myfile = fopen($log_file, "w");
		fwrite($myfile, "");
		fclose($myfile);
		chmod($log_file, 0666);
	}

	// Lock queue log updates to prevent same-second race conditions
	$lockHandle = @fopen($queueDir."/.queue_reinit.lock", "c");
	if ($lockHandle) {
		flock($lockHandle, LOCK_EX);
	}

	// Prevent duplicate 'init' entries for the same user + target in today's queue log
	$targetTag = !empty($project) ? " - project:".$project." - "
		  : (!empty($genome) ? " - genome:".$genome." - "
		  : (!empty($hapmap) ? " - hapmap:".$hapmap." - " : ""));

	if ($targetTag !== "") {
		$queueLogs = glob($queueDir."/*_queue.log") ?: [];
		sort($queueLogs, SORT_STRING);
		$pendingCount = 0;
		$cutoffTs = time() - 86400; // Ignore unclosed 'init' entries older than 24 hours

		foreach ($queueLogs as $qLog) {
			$existingLines = file($qLog, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) ?: [];
			foreach ($existingLines as $existingLine) {
				if (str_contains($existingLine, " - user:".$user.$targetTag)) {
					$lineTs = strtotime(substr($existingLine, 0, 19));
					if ($lineTs !== false && $lineTs < $cutoffTs) {
						continue;
					}
					if (str_ends_with($existingLine, " - init") || str_contains($existingLine, " - init - ")) {
						$pendingCount++;
					} elseif (str_ends_with($existingLine, " - end") || str_contains($existingLine, " - end - ")) {
						$pendingCount = max(0, $pendingCount - 1);
					}
				}
			}
		}

		if ($pendingCount > 0) {
			if ($lockHandle) {
				flock($lockHandle, LOCK_UN);
				fclose($lockHandle);
			}
			return; // Currently queued or running; skip duplicate init line
		}
	}

	// add comment to log file.
	$line = date('Y-m-d H:i:s');
	$line = $line.' - user:'.$user;

	// Reset salt, as new process is initiated.
	$salt_string = make_salt($user,$project,$genome,$hapmap);
	if (!empty($project)) {
		$line = $line.' - project:'.$project.' - '.$salt_string;
	} elseif (!empty($genome)) {
		$line = $line.' - genome:'.$genome.' - '.$salt_string;
	} elseif (!empty($hapmap)) {
		$line = $line.' - hapmap:'.$hapmap.' - '.$salt_string;
	}
	$line = $line.' - init';
	if (!empty($message)) {   $line = $line.' - '.$message;           }
	file_put_contents($log_file, $line.PHP_EOL, FILE_APPEND);

	if ($lockHandle) {
		flock($lockHandle, LOCK_UN);
		fclose($lockHandle);
	}
}
function queue_start($user,$project,$genome,$hapmap,$message) {
	// find main Ymap directory, by removing possible ymap subdirectories from path of calling script.
	$filePath = getcwd();
	$filePath = str_replace("/scripts_genomes_enhanced_annotations","",$filePath);
	$filePath = str_replace("/scripts_genomes","",$filePath);
	$filePath = str_replace("/scripts_seqModules","",$filePath);
	$filePath = str_replace("/scripts_SnpCghArray","",$filePath);
	$filePath = str_replace("/scripts_WGseq","",$filePath);
	$filePath = str_replace("/scripts_hapmaps","",$filePath);
	$filePath = str_replace("/scripts_ddRADseq","",$filePath);

	// define log file.
	$log_file = $filePath."/queue/".date('Y-m-d')."_queue.log";

	// check if log file exists, create if not.
	if (!file_exists($log_file)) {
		$myfile = fopen($log_file, "w");
		fwrite($myfile, "");
		fclose($myfile);
		chmod($log_file, 0666);
	}

	// add comment to log file.
	$line = date('Y-m-d H:i:s');
	$line = $line.' - user:'.$user;

	// Salt defind during daemon processing.
	$salt_string = get_salt($user,$project,$genome,$hapmap);
	if (!empty($project)) {
		$line = $line.' - project:'.$project.' - '.$salt_string;
	} elseif (!empty($genome)) {
		$line = $line.' - genome:'.$genome.' - '.$salt_string;
	} elseif (!empty($hapmap)) {
		$line = $line.' - hapmap:'.$hapmap.' - '.$salt_string;
	}
	$line = $line.' - start';
	if (!empty($message)) {   $line = $line.' - '.$message;           }
	file_put_contents($log_file, $line.PHP_EOL, FILE_APPEND);
}
function queue_end($user,$project,$genome,$hapmap,$message) {
	// find main Ymap directory, by removing possible ymap subdirectories from path of calling script.
	$filePath = getcwd();
	$filePath = str_replace("/scripts_genomes_enhanced_annotations","",$filePath);
	$filePath = str_replace("/scripts_genomes","",$filePath);
	$filePath = str_replace("/scripts_seqModules","",$filePath);
	$filePath = str_replace("/scripts_SnpCghArray","",$filePath);
	$filePath = str_replace("/scripts_WGseq","",$filePath);
	$filePath = str_replace("/scripts_hapmaps","",$filePath);
	$filePath = str_replace("/scripts_ddRADseq","",$filePath);

	// define log file.
	$log_file = $filePath."/queue/".date('Y-m-d')."_queue.log";

	// check if log file exists, create if not.
	if (!file_exists($log_file)) {
		$myfile = fopen($log_file, "w");
		fwrite($myfile, "");
		fclose($myfile);
		chmod($log_file, 0666);
	}

	// add comment to log file.
	$line = date('Y-m-d H:i:s');
	$line = $line.' - user:'.$user;

	// Salt defind during daemon processing.
	$salt_string = get_salt($user,$project,$genome,$hapmap);
	if (!empty($project)) {
		$line = $line.' - project:'.$project.' - '.$salt_string;
	} elseif (!empty($genome)) {
		$line = $line.' - genome:'.$genome.' - '.$salt_string;
	} elseif (!empty($hapmap)) {
		$line = $line.' - hapmap:'.$hapmap.' - '.$salt_string;
	}
	$line = $line.' - end';
	if (!empty($message)) {
		$line = $line.' - '.$message;
	}
	file_put_contents($log_file, $line.PHP_EOL, FILE_APPEND);
}

function getColors($user,$project) {
	//[$colorString1, $colorString2] = getColors($user,$project);
	$colors_file  = $base_dir."/users/".$user."/projects/".$project."/colors.txt";
	if (file_exists($colors_file)) {
		$handle       = fopen($colors_file,'r');
		$colorString1 = trim(fgets($handle));
		$colorString2 = trim(fgets($handle));
		fclose($handle);
	} else {
		$colorString1 = 'null';
		$colorString2 = 'null';
	}
	return [$colorString1,$colorString2];
}

function deleteDirectory($dirPath) {
	// Check if the directory exists and is a directory
	if (!file_exists($dirPath) || !is_dir($dirPath)) {
		throw new InvalidArgumentException("Directory does not exist or is not a directory: $dirPath");
	}
	// Create recursive iterator to traverse the directory
	$iterator = new RecursiveIteratorIterator(
		new RecursiveDirectoryIterator($dirPath, RecursiveDirectoryIterator::SKIP_DOTS),
		RecursiveIteratorIterator::CHILD_FIRST // Process children before parents (files before dirs)
	);
	foreach ($iterator as $file) {
		if ($file->isDir()) {
			// Delete empty subdirectory
			if (!rmdir($file->getPathname())) {
				throw new RuntimeException("Failed to delete directory: " . $file->getPathname());
			}
		} else {
			// Delete file
			if (!unlink($file->getPathname())) {
				throw new RuntimeException("Failed to delete file: " . $file->getPathname());
			}
		}
	}
	// Delete the now-empty target directory
	if (!rmdir($dirPath)) {
		throw new RuntimeException("Failed to delete target directory: $dirPath");
	}
	return true;
}

?>
