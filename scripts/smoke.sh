#!/usr/bin/env bash
set -u

BASE_URL=${1:?usage: smoke.sh BASE_URL LABEL [VERSION] [NODE_MAJOR]}
LABEL=${2:-local}
EXPECTED_VERSION=${3:-}
EXPECTED_NODE=${4:-}
OUT_DIR=${REPORT_DIR:-reports}
TXT="$OUT_DIR/smoke-$LABEL.txt"
XML="$OUT_DIR/smoke-$LABEL.xml"
BODY="$OUT_DIR/.smoke-$LABEL.body"

mkdir -p "$OUT_DIR"
PASSED=0
FAILED=0
CASES=""

echo "Smoke tests [$LABEL] sur $BASE_URL" | tee "$TXT"

xml_escape() {
  printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g'
}

record() {
  local name=$1 code=$2 detail=$3
  local esc_name esc_detail
  esc_name=$(xml_escape "$name")
  esc_detail=$(xml_escape "$detail")
  if [ "$code" -eq 0 ]; then
    PASSED=$((PASSED + 1))
    printf '[PASSED] [%s] %-26s %s\n' "$LABEL" "$name" "$detail" | tee -a "$TXT"
    CASES+="<testcase classname=\"smoke.$LABEL\" name=\"$esc_name\"/>"
  else
    FAILED=$((FAILED + 1))
    printf '[FAILED] [%s] %-26s %s\n' "$LABEL" "$name" "$detail" | tee -a "$TXT"
    CASES+="<testcase classname=\"smoke.$LABEL\" name=\"$esc_name\"><failure message=\"$esc_detail\"/></testcase>"
  fi
}

call() {
  local args=(-s -m 10 -o "$BODY" -w '%{http_code}' -X "$1" -H 'Content-Type: application/json')
  [ -n "${3:-}" ] && args+=(--data "$3")
  CODE=$(curl "${args[@]}" "$BASE_URL$2")
}

call GET /
[ "$CODE" = 200 ] && grep -q 'Gestion de Biblioth' "$BODY"
record "Frontend accessible" $? "GET / -> HTTP $CODE"

call GET /api/health
[ "$CODE" = 200 ] && [ "$(jq -r .status "$BODY")" = ok ]
record "API health" $? "GET /api/health -> HTTP $CODE"
VERSION=$(jq -r .version "$BODY" 2>/dev/null)
NODE=$(jq -r .node "$BODY" 2>/dev/null)

if [ -n "$EXPECTED_VERSION" ]; then
  [ "$VERSION" = "$EXPECTED_VERSION" ]
  record "Version de l'application" $? "attendu $EXPECTED_VERSION, obtenu $VERSION"
fi

if [ -n "$EXPECTED_NODE" ]; then
  [[ "$NODE" == "v$EXPECTED_NODE."* ]]
  record "Runtime Node.js" $? "attendu v$EXPECTED_NODE.x, obtenu $NODE"
fi

STAMP=$(date +%s)
TITLE="Livre smoke $LABEL $STAMP"
call POST /api/books "{\"title\":\"$TITLE\",\"author\":\"Jenkins\"}"
ID=$(jq -r '._id // empty' "$BODY" 2>/dev/null)
[ "$CODE" = 201 ] && [ -n "$ID" ]
record "Ajout d'un livre" $? "POST /api/books -> HTTP $CODE"

call GET /api/books
[ "$CODE" = 200 ] && jq -e --arg id "$ID" 'any(.[]; ._id == $id)' "$BODY" >/dev/null
record "Liste des livres" $? "GET /api/books -> HTTP $CODE"

call GET "/api/books?q=$STAMP"
[ "$CODE" = 200 ] && jq -e --arg id "$ID" 'any(.[]; ._id == $id)' "$BODY" >/dev/null
record "Recherche d'un livre" $? "GET /api/books?q=$STAMP -> HTTP $CODE"

call PUT "/api/books/$ID" '{"available":false}'
[ "$CODE" = 200 ] && [ "$(jq -r .available "$BODY")" = false ]
record "Emprunt d'un livre" $? "PUT /api/books/:id -> HTTP $CODE"

call POST /api/books '{"title":"Sans auteur"}'
[ "$CODE" = 400 ]
record "Validation des champs" $? "POST sans auteur -> HTTP $CODE"

call DELETE "/api/books/$ID"
[ "$CODE" = 204 ]
record "Suppression d'un livre" $? "DELETE /api/books/:id -> HTTP $CODE"

TOTAL=$((PASSED + FAILED))
if [ "$FAILED" -eq 0 ]; then STATUS=PASSED; else STATUS=FAILED; fi
printf -- '-----\nResultat [%s] : %d/%d verifications OK -> %s\n' "$LABEL" "$PASSED" "$TOTAL" "$STATUS" | tee -a "$TXT"
printf '<?xml version="1.0" encoding="UTF-8"?>\n<testsuite name="smoke-%s" tests="%d" failures="%d">%s</testsuite>\n' "$LABEL" "$TOTAL" "$FAILED" "$CASES" > "$XML"
rm -f "$BODY"

[ "$FAILED" -eq 0 ]
