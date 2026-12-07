#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Déploiement Kubernetes avec ROLLING UPDATE et ROLLBACK automatique.
#
# 1. vérifie que le cluster a été préparé à la main (secrets présents)
# 2. applique les manifests (image versionnée injectée par sed)
# 3. attend le rollout ; si un déploiement ne devient pas sain (readiness KO),
#    `kubectl rollout undo` restaure automatiquement la version précédente.
#
# Le pipeline ne fait QUE déployer l'application. Le namespace todo et les
# secrets mongo-secret (mot de passe MongoDB) et regcred (accès au Registry)
# sont créés une seule fois, à la main, par l'administrateur du cluster :
# aucun secret ne transite par le pipeline.
#
# Variables : REGISTRY_IMAGE, IMAGE_TAG (obligatoires, fournies par la CI).
# ---------------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")/.."
: "${REGISTRY_IMAGE:?REGISTRY_IMAGE requis}"
: "${IMAGE_TAG:?IMAGE_TAG requis}"
export REGISTRY_IMAGE IMAGE_TAG
NS=todo

# Pré-requis préparés à la main : on vérifie, on ne crée rien.
for s in mongo-secret regcred; do
  if ! kubectl -n $NS get secret "$s" >/dev/null 2>&1; then
    echo "Secret $s absent du namespace $NS : le cluster n'a pas été préparé."
    echo "   Le créer à la main, puis relancer le job."
    exit 1
  fi
done

# Bases de données
kubectl apply -f k8s/10-data.yaml

# Rend un manifest en remplaçant les placeholders d'image (sans dépendre d'envsubst).
render() {
  sed -e "s|\${REGISTRY_IMAGE}|$REGISTRY_IMAGE|g" -e "s|\${IMAGE_TAG}|$IMAGE_TAG|g" "$1"
}

# Services applicatifs (image versionnée injectée)
for f in k8s/20-auth-service.yaml k8s/30-task-service.yaml k8s/40-frontend.yaml; do
  render "$f" | kubectl apply -f -
done

# Attente du rollout (les 3 en PARALLÈLE) + rollback automatique en cas d'échec.
# ROLLOUT_TIMEOUT : délai max pour qu'une nouvelle version devienne saine.
ROLLOUT_TIMEOUT="${ROLLOUT_TIMEOUT:-120s}"
SERVICES="auth-service task-service frontend"
STATUS_DIR=$(mktemp -d)
for d in $SERVICES; do
  ( if kubectl -n $NS rollout status "deploy/$d" --timeout="$ROLLOUT_TIMEOUT" >/dev/null 2>&1; then
      echo ok > "$STATUS_DIR/$d"
    else
      echo ko > "$STATUS_DIR/$d"
    fi ) &
done
echo ">> attente des rollouts ($SERVICES), délai max $ROLLOUT_TIMEOUT…"
wait

FAILED=""
for d in $SERVICES; do
  if [ "$(cat "$STATUS_DIR/$d")" = ok ]; then
    echo "   ✓ $d sain"
  else
    echo "   ✗ $d n'est pas devenu sain"
    FAILED="$FAILED $d"
  fi
done
rm -rf "$STATUS_DIR"

if [ -n "$FAILED" ]; then
  echo "Rollout en échec pour :$FAILED — ROLLBACK automatique…"
  for d in $FAILED; do kubectl -n $NS rollout undo "deploy/$d" || true; done
  exit 1
fi

# Le trafic est revenu sur le déploiement standard (sélecteur track=rolling
# réappliqué) : on éteint d'éventuels pods Blue/Green et on oublie l'ancien
# groupe mémorisé pour le rollback Blue/Green.
kubectl -n $NS annotate svc task-service bluegreen/previous-app- bluegreen/previous-track- >/dev/null 2>&1 || true
kubectl -n $NS scale deploy -l app=task-service-bg --replicas=0 >/dev/null 2>&1 || true

echo "Déploiement Kubernetes sain (rolling update terminé)."
kubectl -n $NS get pods
