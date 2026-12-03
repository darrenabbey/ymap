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
	$startedRuns      = []; // jobId => duration_min (strictly project started. -> completed.)
	$installDurations = []; // minutes
	$updateDurations  = []; // minutes

	// Matches lines containing a 16-character hex jobId
	$pattern = '/^(\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}:\d{2})\s+-\s+IP:\S+\s+-\s+SessionID:\S+\s+-\s+user:(\S+)\s+-\s+project:(\S+)\s+-\s+([0-9a-f]{16})\s+-\s+"([^"]+)"/';

	foreach ($logFiles as $logPath) {
		if (count($installDurations) >= $target_samples && count($updateDurations) >= $target_samples) {
			break;
		}

		$lines = @file($logPath, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES);
		if ($lines === false) continue;

		for ($i = count($lines) - 1; $i >= 0; $i--) {
			if (!preg_match($pattern, trim($lines[$i]), $m)) continue;

			$ts      = strtotime($m[1]);
			$jobId   = $m[4];
			$message = $m[5];
			if ($ts === false) continue;

			if (str_contains($message, 'completed.')) {
				$completedEnds[$jobId] = $ts;
			} elseif (str_contains($message, 'project started.') && isset($completedEnds[$jobId])) {
				$durationMin = ($completedEnds[$jobId] - $ts) / 60.0;
				unset($completedEnds[$jobId]);

				if ($durationMin >= 0.08 && $durationMin <= 1440) {
					$startedRuns[$jobId] = $durationMin;
				}
			} elseif (str_starts_with($message, 'project:') && str_contains($message, 'initiated.') && isset($startedRuns[$jobId])) {
				$durationMin = $startedRuns[$jobId];
				unset($startedRuns[$jobId]);

				if (stripos($message, 'UPDATE') !== false) {
					if (count($updateDurations) < $target_samples) {
						$updateDurations[] = $durationMin;
					}
				} elseif (stripos($message, 'INSTALL') !== false) {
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

	// Any remaining $startedRuns had no matching project: UPDATE/INSTALL initiated. line—discard them.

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

