#!/usr/bin/env bash
# Records a performance baseline for MacScope.
# Usage: ./script/measure_performance.sh [duration_seconds]
set -euo pipefail

DURATION="${1:-120}"
LOG_FILE="/tmp/macscope_perf_baseline_$(date +%Y%m%d_%H%M%S).csv"

echo "Measuring MacScope performance for ${DURATION}s..."
echo "Results: $LOG_FILE"
echo "timestamp,cpu_percent,memory_bytes,rss_mb" > "$LOG_FILE"

for i in $(seq 1 "$DURATION"); do
  PID=$(pgrep -x "MacScope" | head -1 || echo "")
  if [[ -n "$PID" ]]; then
    STATS=$(ps -p "$PID" -o %cpu,rss= 2>/dev/null || echo "")
    CPU=$(echo "$STATS" | awk '{print $1}')
    RSS=$(echo "$STATS" | awk '{print $2}')
    RSS_MB=$(echo "scale=1; $RSS / 1024" | bc 2>/dev/null || echo "0")
    echo "$(date +%H:%M:%S),$CPU,$RSS,$RSS_MB" >> "$LOG_FILE"
  fi
  sleep 1
done

echo ""
echo "== Summary =="
awk -F',' '
  NR>1 && $2 != "" {
    cpu_sum+=$2; cpu_n++;
    rss_sum+=$3; rss_n++;
  }
  END {
    if (cpu_n > 0) {
      printf "  Avg CPU:   %.1f%%\n", cpu_sum/cpu_n;
      printf "  Avg RSS:   %.0f KB (%.1f MB)\n", rss_sum/rss_n, rss_sum/rss_n/1024;
      printf "  Samples:   %d\n", cpu_n;
    }
  }
' "$LOG_FILE"

echo ""
echo "Raw data saved to: $LOG_FILE"
