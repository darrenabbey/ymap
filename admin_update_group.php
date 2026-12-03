<?php
session_start();
header('Content-Type: application/json');

require_once 'constants.php';
require_once 'sharedFunctions.php';

if (empty($_SESSION['logged_on']) || empty($_SESSION['user'])) {
        http_response_code(403);
        echo json_encode(['ok' => false, 'error' => 'Not logged in.']);
        exit;
}

$user      = basename($_SESSION['user']);
$groupName = isset($_POST['group']) ? trim($_POST['group'], '/') : '';

// Verify admin privilege via users/$user/admin.txt
if (!file_exists("users/{$user}/admin.txt")) {
        http_response_code(403);
        echo json_encode(['ok' => false, 'error' => 'Admin privileges required.']);
        exit;
}

if ($groupName === '' || strpos($groupName, '..') !== false) {
        http_response_code(400);
        echo json_encode(['ok' => false, 'error' => 'Invalid project group name.']);
        exit;
}

$groupDir = "users/{$user}/projects/{$groupName}";
if (!is_dir($groupDir)) {
        http_response_code(404);
        echo json_encode(['ok' => false, 'error' => "Group directory not found: {$groupName}"]);
        exit;
}

// Acquire non-blocking exclusive lock to prevent concurrent double-submissions on the same group
$lockFile   = "{$groupDir}/.admin_update.lock";
$lockHandle = @fopen($lockFile, 'c');
if (!$lockHandle || !flock($lockHandle, LOCK_EX | LOCK_NB)) {
	http_response_code(409);
	echo json_encode(['ok' => false, 'error' => 'A group update for this folder is already in progress.']);
	exit;
}

$queued = [];
foreach (scandir($groupDir) as $entry) {
        if ($entry === '.' || $entry === '..') continue;
        $project_dir = "{$groupDir}/{$entry}";
        if (!is_dir($project_dir)) continue;

        // Match eligibility checks from printProjectInfo()
        if (file_exists("{$project_dir}/locked.txt")) continue;
        if (!file_exists("{$project_dir}/complete.txt")) continue;
        if (!file_exists("{$project_dir}/putative_SNPs_v4.zip") || !file_exists("{$project_dir}/SNP_CNV_v1.zip")) continue;

	// Check to see if already queued before queuing $project:
	//if (file_exists("{$project_dir}/bulk.txt") || file_exists("{$project_dir}/working.txt")) { continue; }

        $project = "{$groupName}/{$entry}";

	// Check dataType in dataFormat.txt (types 1, 2, and 4 use YMAP's queue_reinit)
	$dataType = 1;
	if (file_exists("{$project_dir}/dataFormat.txt")) {
		$dataStrings = explode(":", trim(file_get_contents("{$project_dir}/dataFormat.txt")));
		$dataType    = (int)$dataStrings[0];
	}
	if (!in_array($dataType, [1, 2, 4], true)) continue;

        // 1. Update logs
        $logOutput = fopen("{$project_dir}/update_log.txt", 'a');
        if ($logOutput) {
                fwrite($logOutput, "#============================================================================== 1\n");
                fwrite($logOutput, "Log file restarted.\n");
                fwrite($logOutput, "Running 'admin_update_group.php' (admin group update).\n");
                fwrite($logOutput, "\tuser    = '{$user}'\n");
                fwrite($logOutput, "\tproject = '{$project}'\n");
                fwrite($logOutput, "Update task added to the processing queue.\n");
                fclose($logOutput);
        }

        $condensedLog = fopen("{$project_dir}/condensed_log.txt", 'w');
        if ($condensedLog) {
                fwrite($condensedLog, "Added to processing queue.\n");
                fclose($condensedLog);
        }

        // 2. Increment figVer.txt so browsers load refreshed figures
        $figVerFile = "{$project_dir}/figVer.txt";
        $figVer = file_exists($figVerFile) ? intval(trim(file_get_contents($figVerFile))) : 0;
        file_put_contents($figVerFile, (string)($figVer + 1));
        @chmod($figVerFile, 0774);

        // 3. Clear completion/working flags and queue via bulk.txt
        if (file_exists("{$project_dir}/working_done.txt")) { @unlink("{$project_dir}/working_done.txt"); }
        if (file_exists("{$project_dir}/complete.txt"))     { @unlink("{$project_dir}/complete.txt"); }
        if (file_exists("{$project_dir}/working.txt"))      { @unlink("{$project_dir}/working.txt"); }

        file_put_contents("{$project_dir}/bulk.txt", "updating");
        @chmod("{$project_dir}/bulk.txt", 0774);

        // 4. Register with YMAP queue system
        queue_reinit($user, $project, "", "", "admin_update_group.php");
	$salt_string = get_salt($user,$project,'','');
        log_stuff($user, $project, "", "", $salt_string, "project:ADMIN_GROUP_UPDATE initiated.");

        $queued[] = $project;
}

// Release group lock
flock($lockHandle, LOCK_UN);
fclose($lockHandle);
@unlink($lockFile);

echo json_encode([
        'ok'     => true,
        'count'  => count($queued),
        'queued' => $queued
]);
