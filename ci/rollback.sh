#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Rollback MANUEL vers la version précédente.
#
# Déclenché à la main depuis GitLab (job `rollback`, when: manual). Redéploie
# le tag « previous_tag » et vérifie sa santé.
# ---------------------------------------------------------------------------
set -u
cd "$(dirname "$0")/.."
source ci/lib-deploy.sh

TARGET="$(state_previous)"
CURRENT="$(state_current)"

if [ -z "$TARGET" ]; then
  echo "Aucune version précédente enregistrée — rien vers quoi revenir."
  exit 1
fi

echo "=== Rollback manuel : $CURRENT -> $TARGET ==="
deploy_tag "$TARGET"

if wait_healthy; then
  # On inverse : la cible devient courante, l'ancienne courante devient le précédent.
  promote_state "$TARGET" "$CURRENT"
  echo "Rollback manuel vers $TARGET réussi."
  exit 0
else
  echo "Rollback vers $TARGET en échec — intervention manuelle requise."
  exit 1
fi
