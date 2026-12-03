<?php
function getDynamicQueueTimeEstimates($base_dir, $target_samples = 20) {
	$base_dir  = rtrim($base_dir, '/');
	$logDir    = $base_dir . '/logs';
	$cacheFile = $base_dir . '/queue/runtime_estimate_cache.json';
	$cacheTtl  = 300; // Refresh every 5 minutes

	if (is_file($cacheFile) && (time() - filemtime($cacheFile)) < $cacheTtl) {
		$cached = json_decode(@file_get_contents($cacheFile), true);
		if (is_array($cached) && array_key_exists('install_min', $cached) && array_key_exists('update_min', $cached)) {
			return $cached;
		}
	}

	$logFiles = glob($logDir . '/*_activity.log') ?: [];
	rsort($logFiles, SORT_STRING);

	$completedEnds    = []; // jobId => end_ts
	$startedRuns      = []; // user:project => duration_min
	$installDurations = []; // minutes
	$updateDurations  = []; // minutes

	// Matches both bracketed daemon lines (with optional 16-hex jobId) and unbracketed web UI lines
	$pattern = '/^(\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}:\d{2})\s+-\s+IP:\S+\s+-\s+SessionID:\S+\s+-\s+user:(\S+)\s+-\s+project:(\S+)\s+-\s+(?:([0-9a-f]{16})\s+-\s+)?"([^"]+)"/';

	foreach ($logFiles as $logPath) {
		if (count($installDurations) >= $target_samples && count($updateDurations) >= $target_samples) {
			break;
		}

		$lines = @file($logPath, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES);
		if ($lines === false) continue;

		for ($i = count($lines) - 1; $i >= 0; $i--) {
			if (!preg_match($pattern, trim($lines[$i]), $m)) continue;

			$ts         = strtotime($m[1]);
			$projectKey = $m[2] . ':' . $m[3]; // user:project
			$jobId      = $m[4];               // 16-hex ID or ''
			$message    = $m[5];
			if ($ts === false) continue;

			if ($jobId !== '' && str_contains($message, 'completed.')) {
				$completedEnds[$jobId] = $ts;
			} elseif ($jobId !== '' && str_contains($message, 'project started.') && isset($completedEnds[$jobId])) {
				$durationMin = ($completedEnds[$jobId] - $ts) / 60.0;
				unset($completedEnds[$jobId]);

				if ($durationMin >= 0.08 && $durationMin <= 1440) {
					// Hold by user:project until its matching "initiated." line is found
					$startedRuns[$projectKey] = $durationMin;
				}
			} elseif (str_contains($message, 'initiated.') && isset($startedRuns[$projectKey])) {
				$durationMin = $startedRuns[$projectKey];
				unset($startedRuns[$projectKey]);

				if (stripos($message, 'UPDATE') !== false) {
					if (count($updateDurations) < $target_samples) {
						$updateDurations[] = $durationMin;
					}
				} else {
					if (count($installDurations) < $target_samples) {
						$installDurations[] = $durationMin;
					}
				}
			}

			if (count($installDurations) >= $target_samples && count($updateDurations) >= $target_samples) {
				break;
			}
		}
	}

	// Any remaining $startedRuns had no matching "initiated." line—discard them completely.

	$calcMedian = function(array $vals) {
		if (empty($vals)) return null;
		sort($vals, SORT_NUMERIC);
		$n   = count($vals);
		$mid = intdiv($n, 2);
		$med = ($n % 2 === 0) ? (($vals[$mid - 1] + $vals[$mid]) / 2.0) : $vals[$mid];
		return max(1, (int)round($med));
	};

	$installEst = $calcMedian($installDurations);
	$updateEst  = $calcMedian($updateDurations);

	$result = [
		'install_min'   => $installEst,
		'update_min'    => $updateEst,
		'install_count' => count($installDurations),
		'update_count'  => count($updateDurations),
		'updated_at'    => date('Y-m-d H:i:s')
	];

	$tmpFile = $cacheFile . '.' . getmypid() . '.tmp';
	if (@file_put_contents($tmpFile, json_encode($result), LOCK_EX) !== false) {
		@chmod($tmpFile, 0664);
		@rename($tmpFile, $cacheFile);
	}

	return $result;
}
