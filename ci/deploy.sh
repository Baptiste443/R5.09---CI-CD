#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Déploiement automatique avec ROLLBACK sur échec de healthcheck.
#
# 1. déploie le nouveau tag (IMAGE_TAG)
# 2. attend que la chaîne soit saine
# 3. si sain  -> promeut l'état (nouveau = courant, ancien = précédent)
#    si KO     -> redéploie le tag précédent (rollback) et sort en erreur
#
# Utilisé par le stage `deploy` du pipeline.
# ---------------------------------------------------------------------------
set -u
cd "$(dirname "$0")/.."
source ci/lib-deploy.sh

NEW_TAG="${IMAGE_TAG:?IMAGE_TAG requis}"
PREV_TAG="$(state_current)"   # version actuellement en ligne = cible de rollback

echo "=== Déploiement $NEW_TAG (précédent: ${PREV_TAG:-aucun}) ==="
deploy_tag "$NEW_TAG"

if wait_healthy; then
  promote_state "$NEW_TAG" "$PREV_TAG"
  echo "Déploiement $NEW_TAG réussi et sain."
  exit 0
fi

echo "Healthcheck en échec pour $NEW_TAG."
if [ -n "$PREV_TAG" ]; then
  echo "ROLLBACK automatique vers $PREV_TAG…"
  deploy_tag "$PREV_TAG"
  if wait_healthy; then
    echo "Rollback vers $PREV_TAG réussi — service restauré."
  else
    echo "Le rollback vers $PREV_TAG est aussi en échec — intervention manuelle requise."
  fi
  # L'état courant reste le tag précédent (on ne promeut pas la version cassée).
  exit 1
else
  echo "Aucune version précédente : impossible de rollback (premier déploiement)."
  exit 1
fi
