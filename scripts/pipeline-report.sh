#!/usr/bin/env bash
set -u

RESULT=${1:-UNKNOWN}
OUT_DIR=${REPORT_DIR:-reports}
OUT="$OUT_DIR/pipeline-report.txt"
mkdir -p "$OUT_DIR"

if [ "$RESULT" = SUCCESS ]; then STATUS=PASSED; else STATUS=FAILED; fi
CAUSE=$(curl -s "${BUILD_URL}api/json?tree=actions%5Bcauses%5BshortDescription%5D%5D" \
  | jq -r '[.actions[]?.causes[]?.shortDescription] | join(", ")' 2>/dev/null)

{
  echo "RAPPORT DE PIPELINE"
  echo "==================="
  printf '%-13s %s\n' "Job" "${JOB_NAME:-local}"
  printf '%-13s %s\n' "Build" "#${BUILD_NUMBER:-0}"
  printf '%-13s %s\n' "Declencheur" "${CAUSE:-inconnu}"
  printf '%-13s %s\n' "Version" "${APP_VERSION:-dev}"
  printf '%-13s %s\n' "Commit" "$(git log -1 --format='%h %s')"
  printf '%-13s %s\n' "Date" "$(date '+%Y-%m-%d %H:%M:%S')"
  printf '%-13s %s\n' "Statut" "$STATUS ($RESULT)"
  echo
  echo "STATUT DES STAGES"
  echo "-----------------"
  curl -s "${BUILD_URL}wfapi/describe" | jq -r '
    def branch: test("^(Backend Node [0-9]+|Frontend|Stack Node [0-9]+|Smoke Node [0-9]+)$");
    def verdict: if . == "SUCCESS" then "PASSED"
               elif . == "NOT_EXECUTED" then "SKIPPED"
               elif . == "IN_PROGRESS" then "RUNNING"
               else "FAILED" end;
    [.stages[] | select(.name | startswith("Declarative") | not)] as $s
    | range(0; $s | length) as $i
    | $s[$i] as $st
    | ($st.name | branch) as $child
    | (($child | not) and $i + 1 < ($s | length) and ($s[$i + 1].name | branch)) as $parent
    | [
        (if $child then "  - " + $st.name else $st.name end),
        ($st.status | verdict),
        (if $parent then "parallele" else (($st.durationMillis / 1000 | floor | tostring) + " s") end)
      ] | @tsv' \
    | while IFS=$'\t' read -r name status duration; do
        printf '%-22s %-8s %s\n' "$name" "$status" "$duration"
      done
  echo
  echo "SMOKE TESTS"
  echo "-----------"
  for f in "$OUT_DIR"/smoke-*.txt; do
    [ -f "$f" ] && tail -n 1 "$f"
  done
  echo
  echo "ARTEFACTS"
  echo "---------"
  find "$OUT_DIR" dist -type f ! -name '.*' 2>/dev/null | sort
} > "$OUT"

cat "$OUT"
