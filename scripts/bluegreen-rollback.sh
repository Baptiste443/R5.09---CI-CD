#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Rollback Blue/Green INSTANTANÉ : rebascule le Service task-service vers le
# groupe de pods précédent (mémorisé par bluegreen-switch.sh), qui est
# toujours en ligne. Aucun redéploiement, aucune attente.
# ---------------------------------------------------------------------------
set -euo pipefail
NS=todo

get() { kubectl -n $NS get svc task-service -o jsonpath="$1"; }
CUR_APP=$(get '{.spec.selector.app}')
CUR_TRACK=$(get '{.spec.selector.track}')
PREV_APP=$(get '{.metadata.annotations.bluegreen/previous-app}')
PREV_TRACK=$(get '{.metadata.annotations.bluegreen/previous-track}')

if [ -z "$PREV_TRACK" ]; then
  echo "Aucun groupe précédent mémorisé : rien à annuler."
  exit 1
fi

echo "Rollback Blue/Green : $CUR_TRACK -> $PREV_TRACK"
kubectl -n $NS patch svc task-service --type=merge -p "{
  \"metadata\": {\"annotations\": {
    \"bluegreen/previous-app\": \"$CUR_APP\",
    \"bluegreen/previous-track\": \"$CUR_TRACK\"}},
  \"spec\": {\"selector\": {\"app\": \"$PREV_APP\", \"track\": \"$PREV_TRACK\"}}}"
echo "Trafic task-service rebasculé vers $PREV_TRACK."
