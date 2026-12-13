#!/usr/bin/env bash
# Deploy a CI-built backend image on EC2: pull from ECR, swap the container, health-check, auto-rollback on failure.
# Usage (repo already checked out at <sha>): AWS_REGION=<region> BACKEND_IMAGE=<ecr-repo-uri> bash deploy/deploy.sh <sha>
set -euo pipefail

readonly LOCAL_IMAGE="smartspace-backend"
readonly HEALTH_TIMEOUT_SECONDS=300
readonly KEEP_REGISTRY_IMAGES=3

log() { printf '[%s] %s\n' "$(date '+%F %T')" "$*"; }
die() { printf '[%s] ERROR: %s\n' "$(date '+%F %T')" "$*" >&2; exit 1; }

compose() { docker compose -f "$DEPLOY_DIR/docker-compose.prod.yml" --project-directory "$DEPLOY_DIR" "$@"; }

image_exists() { docker image inspect "$1" >/dev/null 2>&1; }

# Recreate only the backend container and block until Docker reports it healthy (set -e is off here: called via ||/if)
switch_backend() {
  compose up -d --no-deps --force-recreate backend || { log "docker compose up failed"; return 1; }

  local cid status="starting" deadline=$((SECONDS + HEALTH_TIMEOUT_SECONDS))
  cid="$(compose ps -q backend)"
  [[ -n "$cid" ]] || { log "backend container was not created"; return 1; }

  while (( SECONDS < deadline )); do
    status="$(docker inspect -f '{{.State.Health.Status}}' "$cid" 2>/dev/null || echo missing)"
    case "$status" in
      healthy) log "backend is healthy"; return 0 ;;
      unhealthy|missing) break ;;
    esac
    sleep 5
  done

  log "backend did not become healthy (status: $status). Last logs:"
  docker logs --tail 80 "$cid" 2>&1 || true
  return 1
}

# Remember what is running now so a failed deploy can return to it
snapshot_previous() {
  if image_exists "$LOCAL_IMAGE:current"; then
    docker tag "$LOCAL_IMAGE:current" "$LOCAL_IMAGE:previous"
    return
  fi
  # First CI deploy: the running container still uses the image built on the server
  local cid running_image
  cid="$(compose ps -q backend 2>/dev/null || true)"
  if [[ -n "$cid" ]]; then
    running_image="$(docker inspect -f '{{.Image}}' "$cid")"
    docker tag "$running_image" "$LOCAL_IMAGE:previous"
  fi
}

rollback() {
  local failed_sha="$1" prev_sha="$2"
  image_exists "$LOCAL_IMAGE:previous" || die "deploy of $failed_sha failed and there is no previous image to roll back to"

  log "Rolling back to previous version${prev_sha:+ ($prev_sha)}"
  if [[ -n "$prev_sha" ]]; then
    git -C "$REPO_DIR" checkout --quiet --detach "$prev_sha"
  fi
  docker tag "$LOCAL_IMAGE:previous" "$LOCAL_IMAGE:current"

  if switch_backend; then
    die "deploy of $failed_sha failed; rolled back to the previous version"
  fi
  die "deploy of $failed_sha failed AND rollback failed; manual intervention required"
}

# Keep a few registry images locally for fast manual rollback, drop the rest
prune_images() {
  docker images "$BACKEND_IMAGE" --format '{{.Repository}}:{{.Tag}}' \
    | tail -n +$((KEEP_REGISTRY_IMAGES + 1)) \
    | xargs -r docker rmi >/dev/null 2>&1 || true
  docker image prune -f >/dev/null 2>&1 || true
}

main() {
  local sha="${1:-}"
  [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || die "usage: deploy.sh <full-commit-sha>"
  : "${BACKEND_IMAGE:?BACKEND_IMAGE is required}"
  : "${AWS_REGION:?AWS_REGION is required}"
  command -v aws >/dev/null || die "aws CLI not found (install: sudo snap install aws-cli --classic)"

  DEPLOY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  REPO_DIR="$(dirname "$DEPLOY_DIR")"
  local state_dir="$DEPLOY_DIR/.state"
  mkdir -p "$state_dir"

  exec 9>"$state_dir/deploy.lock"
  flock -w 600 9 || die "another deploy is still running"

  local prev_sha registry="${BACKEND_IMAGE%%/*}"
  prev_sha="$(cat "$state_dir/last_good_sha" 2>/dev/null || true)"

  log "Deploying $sha (previous: ${prev_sha:-none})"
  aws ecr get-login-password --region "$AWS_REGION" \
    | docker login --username AWS --password-stdin "$registry" >/dev/null
  docker pull --quiet "$BACKEND_IMAGE:$sha"
  docker logout "$registry" >/dev/null 2>&1 || true

  snapshot_previous
  docker tag "$BACKEND_IMAGE:$sha" "$LOCAL_IMAGE:current"

  switch_backend || rollback "$sha" "$prev_sha"

  # Apply compose/Caddyfile changes to the other services; a bad Caddyfile keeps the old config running
  compose up -d --remove-orphans
  compose exec -T caddy caddy reload --config /etc/caddy/Caddyfile \
    || die "backend deployed, but Caddy rejected the new Caddyfile (old config still active)"

  echo "$sha" > "$state_dir/last_good_sha"
  prune_images
  log "Deployed $sha successfully"
}

# Single line so bash parses everything before git checkout can replace this file mid-run
main "$@"; exit $?
