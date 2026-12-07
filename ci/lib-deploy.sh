#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Fonctions partagées de déploiement (utilisées par deploy.sh et rollback.sh).
#
# Stratégie : déploiement d'un tag d'image versionné, puis vérification de
# santé (healthcheck applicatif). En cas d'échec, retour automatique au tag
# précédent (rollback). L'état (tag courant / précédent) est persisté sur
# l'hôte, car le runner tourne toujours sur le même Raspberry Pi.
#
# Points d'extension pour les tests :
#   COMPOSE_BIN   commande compose (def. "docker compose") — remplaçable par un stub
#   HEALTH_BASE   URL de base des healthchecks (def. http://localhost:8081)
# ---------------------------------------------------------------------------

COMPOSE_BIN="${COMPOSE_BIN:-docker compose}"
COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.yml}"
HEALTH_BASE="${HEALTH_BASE:-http://localhost:8081}"
HEALTH_RETRIES="${HEALTH_RETRIES:-30}"
HEALTH_INTERVAL="${HEALTH_INTERVAL:-4}"
DEPLOY_STATE_DIR="${DEPLOY_STATE_DIR:-$HOME/todo-deploy}"

mkdir -p "$DEPLOY_STATE_DIR"
CURRENT_FILE="$DEPLOY_STATE_DIR/current_tag"
PREVIOUS_FILE="$DEPLOY_STATE_DIR/previous_tag"

state_current()  { cat "$CURRENT_FILE"  2>/dev/null || echo ""; }
state_previous() { cat "$PREVIOUS_FILE" 2>/dev/null || echo ""; }

# Déploie un tag d'image donné (pull depuis le Registry puis up -d).
deploy_tag() {
  local tag="$1"
  echo ">> Déploiement du tag : $tag"
  IMAGE_TAG="$tag" REGISTRY_IMAGE="${REGISTRY_IMAGE:-todo}" \
    $COMPOSE_BIN -f "$COMPOSE_FILE" pull
  IMAGE_TAG="$tag" REGISTRY_IMAGE="${REGISTRY_IMAGE:-todo}" \
    $COMPOSE_BIN -f "$COMPOSE_FILE" up -d
}

# Vérifie la santé de toute la chaîne à travers Nginx.
# frontend: 200 sur / ; auth-service: 401 sur /auth/me ; task-service: 401 sur /api/tasks
# (401 = service joignable mais pas de session => la chaîne répond).
wait_healthy() {
  echo ">> Vérification de santé (jusqu'à $((HEALTH_RETRIES * HEALTH_INTERVAL))s)…"
  local i front auth task
  for i in $(seq 1 "$HEALTH_RETRIES"); do
    front=$(curl -s -o /dev/null -w '%{http_code}' "$HEALTH_BASE/")
    auth=$(curl -s -o /dev/null -w '%{http_code}' "$HEALTH_BASE/auth/me")
    task=$(curl -s -o /dev/null -w '%{http_code}' "$HEALTH_BASE/api/tasks")
    if [ "$front" = "200" ] && [ "$auth" = "401" ] && [ "$task" = "401" ]; then
      echo "   ✓ santé OK (front=$front auth=$auth task=$task)"
      return 0
    fi
    sleep "$HEALTH_INTERVAL"
  done
  echo "   ✗ santé KO (front=$front auth=$auth task=$task)"
  return 1
}

# Enregistre le nouvel état après un déploiement sain.
promote_state() {
  local new_tag="$1" old_tag="$2"
  echo "$old_tag" > "$PREVIOUS_FILE"
  echo "$new_tag" > "$CURRENT_FILE"
}
