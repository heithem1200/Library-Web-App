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
  curl -s "${BUILD_URL}stages/tree" | jq -r '
    def verdict: if . == "success" then "PASSED"
                 elif . == "failure" then "FAILED"
                 elif . == "skipped" or . == "not_built" then "SKIPPED"
                 else ascii_upcase end;
    def secs: ((. // 0) / 1000 | floor | tostring) + " s";
    .data.stages[] | select(.name != "Post Actions")
    | ([.name, (.state | verdict), (.totalDurationMillis | secs)] | @tsv),
      (.children[]? | ["  - " + .name, (.state | verdict), (.totalDurationMillis | secs)] | @tsv)' \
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
