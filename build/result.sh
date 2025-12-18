#!/bin/bash

# 결과 저장 경로
DEST_BASE="/home/jaewan7567/실험결과"

# 날짜 기반 폴더 이름 생성 (예: 2025-10-10_2030)
TIMESTAMP=$(date +"%Y-%m-%d_%H%M")
DEST_DIR="$DEST_BASE/$TIMESTAMP"

# 새 폴더 생성
mkdir -p "$DEST_DIR"

# 현재 디렉토리의 png, csv, run_v2.sh 파일 복사
cp -v ./*.png "$DEST_DIR" 2>/dev/null
cp -v ./*.csv "$DEST_DIR" 2>/dev/null
cp -v ./*.sh "$DEST_DIR" 2>/dev/null

# /data/rocks/logs/*.log 파일 복사
cp -v /data/rocks/logs/*.log "$DEST_DIR" 2>/dev/null

# /data/rocks/LOG 파일 복사
cp -v /data/rocks/LOG "$DEST_DIR" 2>/dev/null

# 완료 메시지
echo "✅ 모든 파일이 $DEST_DIR 에 복사되었습니다."


