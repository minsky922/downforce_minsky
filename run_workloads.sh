#!/bin/bash

# =========================================================
# DownForce Workload Benchmark Script (Uniform & Zipfian)
# =========================================================

set -e  # 에러 발생 시 즉시 종료

# 0. Root 권한 체크
if [ "$EUID" -ne 0 ]; then
  echo "Please run as root (sudo ./run_workloads.sh)"
  exit 1
fi

# 1. 기본 경로 및 설정
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
RESULT_ROOT="/home/jaewan7567/DownForce/results/${TIMESTAMP}"
DB_BENCH="/home/jaewan7567/DownForce/build/db_bench"
DB_DIR="/data/rocks"
CLEAN_SSD_SCRIPT="/home/jaewan7567/clean_ssd.sh"

# 벤치마크 설정
NUM_KEYS=100000000          # 100M keys (YCSB와 유사)
KEY_SIZE=20                 # 20 bytes
VALUE_SIZE=400              # 400 bytes
NUM_THREADS=16              # 스레드 수
WRITES=100000000            # write 작업 수

# 워크로드 타입
WORKLOADS=(
  "uniform"
  "zipfian"
)

# 실험 모드
MODES=(
  "Baseline"
  "Downforce"
)

echo "=========================================="
echo "DownForce Benchmark Started at $(date)"
echo "Result Dir: ${RESULT_ROOT}"
echo "DB Bench: ${DB_BENCH}"
echo "=========================================="

mkdir -p "${RESULT_ROOT}"

# 2. 벤치마크 루프
for mode in "${MODES[@]}"; do
    echo ""
    echo "##########################################"
    echo "Running Mode: [ ${mode} ]"
    echo "##########################################"

    for workload in "${WORKLOADS[@]}"; do
        echo ""
        echo "------------------------------------------"
        echo "Running [ ${mode} ] - [ ${workload} ]"
        echo "------------------------------------------"

        WORKLOAD_RESULT_DIR="${RESULT_ROOT}/${mode}/${workload}"
        mkdir -p "${WORKLOAD_RESULT_DIR}"

        # SSD 초기화
        if [ -f "${CLEAN_SSD_SCRIPT}" ]; then
            echo "[*] Cleaning SSD..."
            pushd "$(dirname "${CLEAN_SSD_SCRIPT}")" > /dev/null
            ./$(basename "${CLEAN_SSD_SCRIPT}")
            popd > /dev/null
        fi

        # DB 삭제
        echo "[*] Removing DB dir ${DB_DIR} ..."
        rm -rf "${DB_DIR:?}/"*
        mkdir -p "${DB_DIR}"

        # 워크로드별 옵션 설정
        WORKLOAD_OPTS=""
        case "${workload}" in
            "uniform")
                # Uniform distribution: read_random_exp_range=0 (균등 분포)
                WORKLOAD_OPTS="--read_random_exp_range=0"
                ;;
            "zipfian")
                # Zipfian distribution: 0.99의 요청이 1%의 키에 집중
                # read_random_exp_range > 0으로 설정 (지수 분포로 근사)
                WORKLOAD_OPTS="--read_random_exp_range=10"
                ;;
        esac

        # Mode별 옵션 설정
        MODE_OPTS=""
        case "${mode}" in
            "Baseline")
                MODE_OPTS="--use_new_flush=0 --enable_intra_l0_compaction=false"
                ;;
            "Downforce")
                MODE_OPTS="--use_new_flush=2"
                ;;
        esac

        echo "[*] Executing fillrandom..."

        # Phase 1: fillrandom (데이터 로드)
        ${DB_BENCH} \
            --benchmarks=fillrandom \
            --db="${DB_DIR}" \
            --num=${NUM_KEYS} \
            --key_size=${KEY_SIZE} \
            --value_size=${VALUE_SIZE} \
            --threads=${NUM_THREADS} \
            --writes=${WRITES} \
            --compression_type=none \
            --bloom_bits=10 \
            --cache_size=8589934592 \
            --open_files=500000 \
            ${MODE_OPTS} \
            2>&1 | tee "${WORKLOAD_RESULT_DIR}/fillrandom.txt"

        echo "[*] Executing readrandom with ${workload} distribution..."

        # Phase 2: readrandom (읽기 워크로드)
        ${DB_BENCH} \
            --benchmarks=readrandom \
            --db="${DB_DIR}" \
            --use_existing_db=1 \
            --num=${NUM_KEYS} \
            --key_size=${KEY_SIZE} \
            --value_size=${VALUE_SIZE} \
            --threads=${NUM_THREADS} \
            --reads=${WRITES} \
            --compression_type=none \
            --bloom_bits=10 \
            --cache_size=8589934592 \
            --open_files=500000 \
            ${MODE_OPTS} \
            ${WORKLOAD_OPTS} \
            2>&1 | tee "${WORKLOAD_RESULT_DIR}/readrandom.txt"

        # LOG 수집
        echo "[*] Collecting LOG files..."
        if [ -d "${DB_DIR}" ]; then
            cp "${DB_DIR}"/LOG* "${WORKLOAD_RESULT_DIR}/" 2>/dev/null || echo "No LOG files found."
        fi

        # 실험 정보 저장
        echo "Mode: ${mode}" > "${WORKLOAD_RESULT_DIR}/config.txt"
        echo "Workload: ${workload}" >> "${WORKLOAD_RESULT_DIR}/config.txt"
        echo "NUM_KEYS: ${NUM_KEYS}" >> "${WORKLOAD_RESULT_DIR}/config.txt"
        echo "KEY_SIZE: ${KEY_SIZE}" >> "${WORKLOAD_RESULT_DIR}/config.txt"
        echo "VALUE_SIZE: ${VALUE_SIZE}" >> "${WORKLOAD_RESULT_DIR}/config.txt"
        echo "NUM_THREADS: ${NUM_THREADS}" >> "${WORKLOAD_RESULT_DIR}/config.txt"
        echo "WORKLOAD_OPTS: ${WORKLOAD_OPTS}" >> "${WORKLOAD_RESULT_DIR}/config.txt"
        echo "MODE_OPTS: ${MODE_OPTS}" >> "${WORKLOAD_RESULT_DIR}/config.txt"

        echo "[✓] Finished: ${mode} / ${workload}"
    done
done

echo ""
echo "=========================================="
echo "All benchmarks completed!"
echo "Results saved to: ${RESULT_ROOT}"
echo "=========================================="
