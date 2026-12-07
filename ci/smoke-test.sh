#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Test de fumée de bout en bout, exécuté par le pipeline GitLab.
#
# Il valide le parcours complet À TRAVERS le reverse-proxy Nginx :
#   register (auth-service Node) -> me -> create task (task-service Spring)
# Ce faisant, il PROUVE le partage de session déporté (Redis) : la tâche n'est
# créée que si Spring a bien relu la session écrite par Node.
#
# Produit un rapport JUnit (reports/smoke-junit.xml) affiché dans GitLab.
# ---------------------------------------------------------------------------
set -u

BASE_URL="${BASE_URL:-http://localhost:8081}"
COOKIES="$(mktemp)"
USER="ci_$(date +%s)_$RANDOM"
PASS="ci-secret"
REPORT_DIR="reports"
REPORT="$REPORT_DIR/smoke-junit.xml"
mkdir -p "$REPORT_DIR"

FAILURES=0
CASES=""

write_report() {
  {
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo "<testsuite name=\"smoke\" failures=\"$FAILURES\">"
    printf "%b" "$CASES"
    echo "</testsuite>"
  } > "$REPORT"
}

record() {           # record <nom> <ok:0/1> <message>
  local name="$1" ok="$2" msg="$3"
  if [ "$ok" -eq 0 ]; then
    echo "  ✓ $name"
    CASES="$CASES  <testcase name=\"$name\"/>\n"
  else
    echo "  ✗ $name — $msg"
    # Échapper le message pour produire un XML JUnit valide.
    local esc
    esc=$(printf '%s' "$msg" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g')
    CASES="$CASES  <testcase name=\"$name\"><failure message=\"$esc\"/></testcase>\n"
    FAILURES=$((FAILURES + 1))
  fi
}

# --- 1. Attendre que la stack soit prête -----------------------------------
echo "Attente de la disponibilité de $BASE_URL ..."
READY=1
for i in $(seq 1 60); do
  # 401 sans session = service joignable. On attend LES DEUX back-ends :
  # Spring Boot (task-service) démarre nettement plus lentement que Node.
  auth=$(curl -s -o /dev/null -w '%{http_code}' "$BASE_URL/auth/me")
  task=$(curl -s -o /dev/null -w '%{http_code}' "$BASE_URL/api/tasks")
  if [ "$auth" = "401" ] && [ "$task" = "401" ]; then READY=0; break; fi
  sleep 3
done
record "stack_disponible" "$READY" "l'application n'a pas répondu à temps"
if [ "$READY" -ne 0 ]; then
  write_report; exit 1
fi

# --- 2. Inscription (auth-service Node) ------------------------------------
code=$(curl -s -o /dev/null -w '%{http_code}' -c "$COOKIES" \
  -H 'Content-Type: application/json' \
  -d "{\"username\":\"$USER\",\"password\":\"$PASS\"}" \
  "$BASE_URL/auth/register")
[ "$code" = "201" ] && record "inscription" 0 "" || record "inscription" 1 "HTTP $code"

# --- 3. Session courante (lecture Redis via Node) --------------------------
who=$(curl -s -b "$COOKIES" "$BASE_URL/auth/me")
echo "$who" | grep -q "\"username\":\"$USER\"" \
  && record "session_active" 0 "" || record "session_active" 1 "réponse: $who"

# --- 4. Création d'une tâche (task-service Spring lit la MEME session) ------
# Le corps passe par l'entrée standard (@-) : sous Windows (Git Bash), curl.exe
# convertit ses ARGUMENTS dans l'encodage Windows et « â » n'arrive plus en
# UTF-8 (Spring répond 400 « Invalid UTF-8 »). L'entrée standard garde les octets.
created=$(printf '%s' '{"title":"Tâche de test CI"}' | curl -s -b "$COOKIES" \
  -H 'Content-Type: application/json; charset=utf-8' \
  --data-binary @- "$BASE_URL/api/tasks")
echo "$created" | grep -q '"id"' \
  && record "creation_tache_session_partagee" 0 "" \
  || record "creation_tache_session_partagee" 1 "réponse: $created"

# --- 5. La tâche apparaît bien dans la liste -------------------------------
list=$(curl -s -b "$COOKIES" "$BASE_URL/api/tasks")
echo "$list" | grep -q "Tâche de test CI" \
  && record "lecture_taches" 0 "" || record "lecture_taches" 1 "réponse: $list"

# --- 6. Un appel /api SANS session doit être refusé (401) ------------------
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE_URL/api/tasks")
[ "$code" = "401" ] && record "acces_refuse_sans_session" 0 "" \
  || record "acces_refuse_sans_session" 1 "attendu 401, reçu $code"

write_report

echo "----------------------------------------"
if [ "$FAILURES" -eq 0 ]; then
  echo "Tous les tests de fumée passent."
  exit 0
else
  echo "$FAILURES test(s) en échec."
  exit 1
fi
