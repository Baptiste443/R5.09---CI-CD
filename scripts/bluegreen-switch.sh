#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Déploiement BLUE/GREEN de task-service.
#
# 1. vérifie que les Deployments bleu/vert existent (créés à la main, replicas 0)
# 2. déploie la nouvelle version (IMAGE_TAG) sur la couleur INACTIVE
# 3. attend qu'elle soit saine ; sinon : aucune bascule, on reste en place
# 4. bascule le Service task-service vers cette couleur (trafic instantané)
#    et mémorise le groupe précédent (annotations) pour le rollback
#
# L'ancien groupe (rolling ou autre couleur) reste en ligne -> rollback
# instantané avec scripts/bluegreen-rollback.sh.
#
# Variables : REGISTRY_IMAGE, IMAGE_TAG (nouvelle version).
# ---------------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")/.."
: "${REGISTRY_IMAGE:?REGISTRY_IMAGE requis}" "${IMAGE_TAG:?IMAGE_TAG requis}"
NS=todo

# 1. Les deux couleurs sont préparées à la main par l'administrateur :
#    le pipeline ne fait que les utiliser.
if ! kubectl -n $NS get deploy task-service-blue task-service-green >/dev/null 2>&1; then
  echo "Deployments task-service-blue / task-service-green absents."
  echo "   Les créer à la main, puis relancer le job."
  exit 1
fi

# Groupe actuellement servi par le Service : rolling, blue ou green
ACTIVE_APP=$(kubectl -n $NS get svc task-service -o jsonpath='{.spec.selector.app}')
ACTIVE=$(kubectl -n $NS get svc task-service -o jsonpath='{.spec.selector.track}')
ACTIVE=${ACTIVE:-rolling}
if [ "$ACTIVE" = "green" ]; then TARGET=blue; else TARGET=green; fi

echo "Groupe actif : $ACTIVE  ->  déploiement de $IMAGE_TAG sur : $TARGET"

# 2. Nouvelle version sur la couleur inactive
kubectl -n $NS set image "deploy/task-service-$TARGET" \
  "task-service=$REGISTRY_IMAGE/task-service:$IMAGE_TAG"
kubectl -n $NS scale "deploy/task-service-$TARGET" --replicas=2

# 3. Healthcheck : la nouvelle couleur doit devenir saine
if ! kubectl -n $NS rollout status "deploy/task-service-$TARGET" --timeout="${ROLLOUT_TIMEOUT:-120s}"; then
  echo "$TARGET n'est pas saine — PAS de bascule, le trafic reste sur $ACTIVE."
  kubectl -n $NS scale "deploy/task-service-$TARGET" --replicas=0
  exit 1
fi

# 4. BASCULE du trafic + mémorisation du groupe précédent
kubectl -n $NS patch svc task-service --type=merge -p "{
  \"metadata\": {\"annotations\": {
    \"bluegreen/previous-app\": \"$ACTIVE_APP\",
    \"bluegreen/previous-track\": \"$ACTIVE\"}},
  \"spec\": {\"selector\": {\"app\": \"task-service-bg\", \"track\": \"$TARGET\"}}}"

echo "Bascule Blue/Green effectuée : trafic task-service -> $TARGET ($IMAGE_TAG)"
echo "   Le groupe précédent ($ACTIVE) reste en ligne : rollback instantané possible."
