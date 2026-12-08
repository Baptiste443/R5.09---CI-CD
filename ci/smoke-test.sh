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

# --- VERSION N+1 : priorité des tâches ---------------------------------------
# 5b. Une tâche sans priorité explicite est MEDIUM par défaut
echo "$created" | grep -q '"priority":"MEDIUM"' \
  && record "priorite_par_defaut_medium" 0 "" \
  || record "priorite_par_defaut_medium" 1 "réponse: $created"

# 5c. Création avec priorité HIGH
high=$(printf '%s' '{"title":"Tâche urgente CI","priority":"HIGH"}' | curl -s -b "$COOKIES" \
  -H 'Content-Type: application/json; charset=utf-8' \
  --data-binary @- "$BASE_URL/api/tasks")
# high=$(curl -s -b "$COOKIES" \
#   -H 'Content-Type: application/json; charset=utf-8' \
#   -d '{"title":"Tâche urgente CI","priority":"HIGH"}' "$BASE_URL/api/tasks")
echo "$high" | grep -q '"priority":"HIGH"' \
  && record "creation_priorite_haute" 0 "" || record "creation_priorite_haute" 1 "réponse: $high"

# 5d. La liste est triée : la tâche HIGH arrive en premier
list=$(curl -s -b "$COOKIES" "$BASE_URL/api/tasks")
# (positions dans la réponse JSON ; awk est portable macOS/Linux)
p_high=$(awk -v s="$list" 'BEGIN{print index(s,"Tâche urgente CI")}')
p_med=$(awk -v s="$list" 'BEGIN{print index(s,"Tâche de test CI")}')
[ "$p_high" -gt 0 ] && [ "$p_high" -lt "$p_med" ] \
  && record "tri_par_priorite" 0 "" || record "tri_par_priorite" 1 "réponse: $list"

# 5e. Filtre ?priority=HIGH : uniquement la tâche urgente
filtered=$(curl -s -b "$COOKIES" "$BASE_URL/api/tasks?priority=HIGH")
if echo "$filtered" | grep -q "Tâche urgente CI" && ! echo "$filtered" | grep -q "Tâche de test CI"; then
  record "filtre_priorite" 0 ""
else
  record "filtre_priorite" 1 "réponse: $filtered"
fi

# 5f. Une priorité inconnue est refusée (400)
code=$(curl -s -o /dev/null -w '%{http_code}' -b "$COOKIES" -H 'Content-Type: application/json' \
  -d '{"title":"x","priority":"URGENT"}' "$BASE_URL/api/tasks")
[ "$code" = "400" ] && record "priorite_invalide_refusee" 0 "" \
  || record "priorite_invalide_refusee" 1 "attendu 400, reçu $code"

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
