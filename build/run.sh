#!/bin/bash

echo "RocksDB Baseline Benchmark - WITH L0 Intra-Compaction"
echo "======================================================"
echo ""

# Create result directory with timestamp
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
RESULT_DIR="/home/jaewan7567/실험결과/downforce_${TIMESTAMP}"
mkdir -p "$RESULT_DIR"

echo "Results will be saved to: $RESULT_DIR"
echo ""

# Clean up
sudo rm -rf /data/rocks/*
sudo mkdir -p /data/rocks/logs
sudo chown "$USER":"$USER" /data/rocks/logs

# Clear previous performance logs
rm -f flush_perf_baseline.csv
rm -f buildtable_perf.csv

echo "Running benchmark..."
echo "--------------------"

# Store log filename for analysis
LOG_FILE="${RESULT_DIR}/downforce_$(date +%Y-%m-%d_%H%M%S).log"

# --enable_l0_intra_compaction=true \
MAX_BG_JOBS=40
MAX_FLUSH_JOBS=8
#--max_background_flushes=1 \
#--max_background_compactions=7 \
#--max_background_jobs=$MAX_BG_JOBS \
#--max_bytes_for_level_base=2684354560 \
#--subcompactions=4 \

/home/jaewan7567/GAFS/clean_ssd.sh
 sudo sh -c "ulimit -n 1000000 && ./db_bench \
    --db=/data/rocks \
    --benchmarks="fillrandom,stats" \
    --num=100000000 \
    --value_size=1024\
    --subcompactions=8\
    --key_size=16 \
    --open_files=-1 \
    --write_buffer_size=268435456  \
    --target_file_size_base=67108864 \
    --max_background_compactions=$MAX_BG_JOBS \
    --max_background_flushes=$MAX_FLUSH_JOBS \
    --max_write_buffer_number=8 \
    --min_write_buffer_number_to_merge=1 \
    --level_compaction_dynamic_level_bytes=false \
    --compression_type=none \
    --level0_slowdown_writes_trigger=8 \
    --level0_stop_writes_trigger=8 \
    --hard_pending_compaction_bytes_limit=67645734912 \
    --statistics \
    --histogram \
    --disable_wal=true \
    --cache_size=0 \
    --use_direct_reads=1 \
    --use_direct_io_for_flush_and_compaction=1 \
    --seed=432555 \
    2>&1 | tee $LOG_FILE"

echo ""

# Save and analyze performance data
if [ -f "flush_perf_baseline.csv" ] || [ -f "buildtable_perf.csv" ]; then
    # Save CSV files with appropriate names
    if [ -f "flush_perf_baseline.csv" ]; then
        cp flush_perf_baseline.csv "flush_perf_with_intra.csv"
        cp flush_perf_baseline.csv "${RESULT_DIR}/flush_perf_with_intra.csv"
        echo "✅ Flush performance data saved: flush_perf_with_intra.csv"
    fi

    if [ -f "buildtable_perf.csv" ]; then
        cp buildtable_perf.csv "buildtable_perf_with_intra.csv"
        cp buildtable_perf.csv "${RESULT_DIR}/buildtable_perf_with_intra.csv"
        echo "✅ BuildTable performance data saved: buildtable_perf_with_intra.csv"
    fi
    
    echo ""
    echo "Running enhanced analysis with analyze_rocksdb_perf.py..."
    echo "--------------------------------------------"
    
    # Run the new comprehensive analysis script
    python3 analyze_rocksdb_perf.py \
        --db-bench-log "$LOG_FILE" \
        --rocksdb-log /data/rocks/LOG \
        --build-csv buildtable_perf_with_intra.csv \
        --output baseline_with_intra_analysis
    
    echo ""
    echo "Running thread activity visualization..."
    echo "--------------------------------------------"
    
    # Check if CSV files exist
    echo "Checking for CSV files..."
    if [ -f "thread_activity.csv" ] && [ -f "write_throughput.csv" ]; then
        echo "CSV files found! Running thread activity visualization..."
        ls -la *.csv | grep -E "thread_activity|write_throughput"
        # Run visualization
        python3 visualize_thread_activity.py thread_activity.csv write_throughput.csv $MAX_BG_JOBS

        # Rename output file if it was created
        if [ -f "thread_activity_analysis.png" ]; then
            mv thread_activity_analysis.png thread_activity_with_intra.png
            cp thread_activity_with_intra.png "${RESULT_DIR}/"
            echo "✅ Thread activity visualization saved: thread_activity_with_intra.png"
        fi
    else
        echo "⚠️  Thread activity CSV files not found. Skipping visualization."
        echo "Looking for files in current directory:"
        ls -la *.csv 2>/dev/null || echo "No CSV files found"
    fi

    # Copy all generated PNG files to result directory
    echo ""
    echo "Copying analysis results to result directory..."
    cp -f baseline_with_intra_analysis*.png "${RESULT_DIR}/" 2>/dev/null
    cp -f flush_*_with_intra*.png "${RESULT_DIR}/" 2>/dev/null
    cp -f thread_activity*.csv "${RESULT_DIR}/" 2>/dev/null
    cp -f write_throughput.csv "${RESULT_DIR}/" 2>/dev/null

    echo ""
    echo "✨ Analysis complete! All results saved to:"
    echo "  📁 ${RESULT_DIR}/"
    echo ""
    echo "  📊 Data files:"
    echo "     - flush_perf_with_intra.csv"
    echo "     - buildtable_perf_with_intra.csv"
    echo "  📈 Analysis graphs:"
    echo "     - baseline_with_intra_analysis_throughput_compaction.png"
    echo "     - baseline_with_intra_analysis_buildtable.png"
    echo "     - thread_activity_with_intra.png (thread activity visualization)"
    if [ -f "flush_analysis_timeline_with_intra_v2.png" ]; then
        echo "     - flush_*_with_intra_v2.png (from v2 analysis)"
    fi
    echo "  📝 Log file:"
    echo "     - downforce_*.log"
else
    echo "⚠️  No performance data collected. Check if monitoring code is active."
    echo "    Make sure the modified flush_job.cc and builder.cc are compiled."
fi

echo ""
echo "🎉 Done!"

./result.sh
