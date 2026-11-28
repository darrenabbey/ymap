<?php
function getDynamicQueueTimeEstimates($base_dir, $fallback_minutes = 15, $target_samples = 20) {
        $base_dir  = rtrim($base_dir, '/');
        $logDir    = $base_dir . '/logs';
        $cacheFile = $base_dir . '/queue/runtime_estimate_cache.json';
        $cacheTtl  = 300; // Refresh every 5 minutes

        if (is_file($cacheFile) && (time() - filemtime($cacheFile)) < $cacheTtl) {
                $cached = json_decode(@file_get_contents($cacheFile), true);
                if (is_array($cached) && isset($cached['install_min'], $cached['update_min'])) {
                        return $cached;
                }
        }

        $logFiles = glob($logDir . '/*_activity.log') ?: [];
        // Scan newest -> oldest until we collect $target_samples of installs and $target_samples of updates
        rsort($logFiles, SORT_STRING);

        $completedEnds    = []; // jobId => ['ts' => int, 'is_update' => bool]
        $installDurations = []; // minutes
        $updateDurations  = []; // minutes

        $pattern = '/^(\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}:\d{2})\s+-\s+IP:\[[^\]]*\]\s+-\s+SessionID:\[[^\]]*\]\s+-\s+user:(\S+)\s+-\s+project:(\S+)\s+-\s+([0-9a-f]{16})\s+-\s+"([^"]+)"/';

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
                                $isUpdate = (stripos($message, 'update') !== false);
                                if (($isUpdate && count($updateDurations) < $target_samples) ||
                                    (!$isUpdate && count($installDurations) < $target_samples)) {
                                        $completedEnds[$jobId] = [
                                                'ts'        => $ts,
                                                'is_update' => $isUpdate
                                        ];
                                }
                        } elseif (str_contains($message, 'project started.') && isset($completedEnds[$jobId])) {
                                $endInfo     = $completedEnds[$jobId];
                                $durationMin = ($endInfo['ts'] - $ts) / 60.0;
                                unset($completedEnds[$jobId]);

                                // Filter out invalid/outlier durations (5 sec to 24 hrs)
                                if ($durationMin >= 0.08 && $durationMin <= 1440) {
                                        if ($endInfo['is_update'] && count($updateDurations) < $target_samples) {
                                                $updateDurations[] = $durationMin;
                                        } elseif (!$endInfo['is_update'] && count($installDurations) < $target_samples) {
                                                $installDurations[] = $durationMin;
                                        }
                                }

                                if (count($installDurations) >= $target_samples && count($updateDurations) >= $target_samples) {
                                        break;
                                }
                        }
                }
        }

        $calcMedian = function(array $vals, $default) {
                if (empty($vals)) return $default;
                sort($vals, SORT_NUMERIC);
                $n   = count($vals);
                $mid = intdiv($n, 2);
                $med = ($n % 2 === 0) ? (($vals[$mid - 1] + $vals[$mid]) / 2.0) : $vals[$mid];
                return max(1, (int)round($med));
        };

        $installEst = $calcMedian($installDurations, (int)$fallback_minutes);
        $updateEst  = $calcMedian($updateDurations, (int)$fallback_minutes);

        $result = [
                'install_min'   => $installEst,
                'update_min'    => $updateEst,
                'install_count' => count($installDurations),
                'update_count'  => count($updateDurations),
                'updated_at'    => date('Y-m-d H:i:s')
        ];

	// Atomic write via temp file + rename so concurrent users never read a partial JSON file
	$tmpFile = $cacheFile . '.' . getmypid() . '.tmp';
	if (@file_put_contents($tmpFile, json_encode($result), LOCK_EX) !== false) {
		@chmod($tmpFile, 0664);
		@rename($tmpFile, $cacheFile);
	}

        return $result;
}

