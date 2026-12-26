#!/usr/bin/env bash
set -euo pipefail

container="${ORACLE_CONTAINER:-oracle-free}"
pdb="${ORACLE_PDB:-FREEPDB1}"
output_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/backups"
timestamp="$(date -u +%Y%m%dT%H%M%SZ)"
dump_name="AdventureWorks2025_Oracle_${timestamp}.dmp"
log_name="${dump_name%.dmp}.log"

if [[ ! "$pdb" =~ ^[A-Za-z0-9_#$]+$ ]]; then
  printf 'Invalid Oracle PDB name: %s\n' "$pdb" >&2
  exit 2
fi

if [[ "$(docker inspect --format '{{.State.Running}}' "$container" 2>/dev/null || true)" != "true" ]]; then
  printf 'Oracle container is not running: %s\n' "$container" >&2
  exit 1
fi

mkdir -p "$output_dir"

docker exec -it "$container" expdp "SYSTEM@${pdb}" \
  SCHEMAS=DBO,HUMANRESOURCES,PERSON,PRODUCTION,PURCHASING,SALES \
  EXCLUDE=USER \
  DIRECTORY=DATA_PUMP_DIR \
  DUMPFILE="$dump_name" \
  LOGFILE="$log_name" \
  METRICS=YES

directory_output="$(
  docker exec -i "$container" bash -lc "sqlplus -s '/ as sysdba'" <<SQL
SET HEADING OFF FEEDBACK OFF PAGESIZE 0 VERIFY OFF ECHO OFF
ALTER SESSION SET CONTAINER = ${pdb};
SELECT directory_path FROM dba_directories WHERE directory_name = 'DATA_PUMP_DIR';
EXIT
SQL
)"
directory_path="$(printf '%s\n' "$directory_output" | awk '/^\/opt\// { print; exit }')"
if [[ -z "$directory_path" ]]; then
  printf 'Could not resolve Oracle DATA_PUMP_DIR for PDB %s.\n' "$pdb" >&2
  exit 1
fi

docker cp "${container}:${directory_path}/${dump_name}" "${output_dir}/${dump_name}"
docker cp "${container}:${directory_path}/${log_name}" "${output_dir}/${log_name}"

printf 'Export: %s\n' "${output_dir}/${dump_name}"
du -h "${output_dir}/${dump_name}"
shasum -a 256 "${output_dir}/${dump_name}"
