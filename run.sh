#!/bin/bash

# Stop Docker Desktop printing its "What's next" tips after each command.
export DOCKER_CLI_HINTS=false

# The id and the globals derived from it (see arg parsing at the bottom).
ID=""
COMMAND=""
IMAGE=""
CTR_NAME=""

# Display usage instructions
usage() {
  echo "Usage: $0 <id>           Open a shell in that devcontainer (start it if stopped)"
  echo "       $0 up <id>        Build and start a devcontainer with that id"
  echo "       $0 down <id>      Delete that devcontainer"
  echo "       $0 ls             List all devcontainers, running or stopped"
  echo "       $0 --help         Display usage instructions"
  echo
  echo "  id names the container (devcontainer-<id>) and its image (devcontainer:<id>),"
  echo "  for example \"work\" or a client's name. The first container gets host port"
  echo "  8001 for HTTP; later ones get a random port, shown by ls."
}

# Update changes from remote repository
update_repository() {
  if ! command -v git &> /dev/null; then
    echo "Error: git is not installed. Please install git."
    exit 1
  fi
  git pull origin main
}

# Enable PulseAudio with TCP support for audio forwarding to container
enable_pulseaudio() {
  if ! command -v pulseaudio &> /dev/null; then
    echo "PulseAudio not found. Installing via Homebrew..."
    if ! command -v brew &> /dev/null; then
      echo "Error: Homebrew is not installed. Please install Homebrew."
      exit 1
    fi
    brew install pulseaudio
  fi
  if ! pulseaudio --check 2>/dev/null; then
    pulseaudio --load="module-native-protocol-tcp auth-anonymous=1" --exit-idle-time=-1 --daemon
  fi
}

# Resolve container id by exact name. Pass "all" to include stopped containers.
container_id() {
  if [ "$1" = "all" ]; then
    docker ps -aq --filter "name=^${CTR_NAME}$"
  else
    docker ps -q --filter "name=^${CTR_NAME}$"
  fi
}

# The repository this script runs from, as owner/name. Each container is
# labelled with it when created.
repo_name() {
  git remote get-url origin 2>/dev/null | sed -E 's#^.*github\.com[:/]##; s#\.git$##'
}

# Refuse to touch a container another dotfiles repository built: opening it from
# here would hand it this folder's .env. A container with no label was created
# before labels existed and is let through.
check_owner() {
  local cid owner
  cid=$(container_id all)
  [ -z "$cid" ] && return 0
  owner=$(docker inspect --format '{{ index .Config.Labels "dotfiles.repo" }}' "$cid" 2>/dev/null)
  if [ -n "$owner" ] && [ "$owner" != "$(repo_name)" ]; then
    echo "Error: devcontainer \"$ID\" was built from $owner. Run this from that folder." >&2
    exit 1
  fi
}

# Look up the host port mapped to the given container port (e.g. 8001 -> 49152).
host_port() {
  docker port "$1" "$2" 2>/dev/null | head -1 | sed 's/.*://'
}

# Fix Docker socket permissions inside the container
prepare_container() {
  docker exec "$1" sudo sh -c '
    usermod -aG docker codespace
    chown root:docker /var/run/docker.sock
    chmod 660 /var/run/docker.sock
  '
}

# Print connection info for the user
print_connection_info() {
  local http_port="$1"
  echo
  echo "Devcontainer \"$ID\" running:"
  echo "  Shell: ./run.sh $ID"
  echo "  HTTP:  http://localhost:${http_port}"
  echo
}

# Open a login shell in the running devcontainer.
#
# .env, when there is one, is read here on every connect, so a changed variable
# only needs a new shell, not a rebuild. DEVCONTAINER_LOGIN marks this as the
# shell a person opened, which is what bash/.bash_first_login waits for. The
# terminal variables let programs inside see which terminal they are drawing to.
connect_container() {
  local cid env_file=()
  cid=$(container_id)
  prepare_container "$cid"
  [ -f .env ] && env_file=(--env-file .env)
  docker exec -it \
    -u codespace \
    -w /home/codespace \
    "${env_file[@]}" \
    -e DEVCONTAINER_LOGIN=1 \
    -e TERM -e COLORTERM -e LC_TERMINAL -e LC_TERMINAL_VERSION \
    "$cid" bash -l
}

# Start devcontainer if it exists
start_container() {
  if [ -n "$(container_id)" ]; then
    connect_container
  elif [ -n "$(container_id all)" ]; then
    local cid
    cid=$(container_id all)
    if ! docker start "$cid" &> /dev/null; then
      echo "Error: Failed to start the devcontainer."
      exit 1
    fi
    # wait for the devcontainer to start before connecting
    sleep 2 && connect_container
  else
    echo "Error: devcontainer \"$ID\" does not exist, nothing to start."
    exit 1
  fi
}

# Build & run the devcontainer for $ID
build_container() {
  if [ -n "$(container_id all)" ]; then
    echo "Error: devcontainer \"$ID\" already exists, skipping build."
    exit 1
  fi
  if [ -z "$HOME" ]; then
    echo "Error: \$HOME is not set."
    exit 1
  fi
  # --provenance=false: skip buildx attestation manifests. With them, the
  # build produces a manifest list that Docker Desktop's legacy image store
  # indexes (so `docker images` shows it) but `docker run` can't resolve,
  # falling back to a Docker Hub pull. See docker/buildx#1813.
  if ! docker build --provenance=false -t "$IMAGE" .; then
    echo "Error: Failed to build the devcontainer."
    exit 1
  fi

  # Host port 8001 goes to whichever container asks first. While another one
  # holds it, Docker's `0:` form picks a random free port.
  local publish
  if docker ps --format '{{.Ports}}' | grep -q ':8001->'; then
    publish=(-p 0:8001)
  else
    publish=(-p 8001:8001)
  fi

  # Each container gets its own folder under ~/data on the Mac, so one
  # container's files are not visible to another. Created here so it belongs
  # to the Mac user and not to root.
  local data_dir="$HOME/data/$ID"
  mkdir -p "$data_dir"

  local cid
  cid=$(docker run --privileged -d \
      --name "$CTR_NAME" \
      --label "dotfiles.repo=$(repo_name)" \
      -v /var/run/docker.sock:/var/run/docker.sock \
      -v "$data_dir":/home/codespace/data \
      "${publish[@]}" \
      "$IMAGE")
  if [ -z "$cid" ]; then
    echo "Error: Failed to run the devcontainer."
    exit 1
  fi
  sleep 2
  prepare_container "$cid"
  print_connection_info "$(host_port "$cid" 8001)"
}

# List every devcontainer, running or stopped, with its id and HTTP address
list_containers() {
  local rows name status port
  rows=$(docker ps -a --filter "name=^devcontainer-" --format '{{.Names}}|{{.Status}}')
  if [ -z "$rows" ]; then
    echo "No devcontainers yet. Create one with: $0 up [id]"
    return
  fi
  printf '%-16s %-28s %s\n' "ID" "STATUS" "HTTP"
  while IFS='|' read -r name status; do
    port=$(host_port "$name" 8001)
    printf '%-16s %-28s %s\n' "${name#devcontainer-}" "$status" "${port:+http://localhost:$port}"
  done <<< "$rows"
}

# Delete the devcontainer if it exists
delete_container() {
  local cid
  cid=$(container_id all)
  if [ -z "$cid" ]; then
    echo "Error: devcontainer \"$ID\" does not exist, nothing to delete."
    exit 1
  fi
  if ! docker rm -f "$cid" > /dev/null; then
    echo "Error: Failed to remove the devcontainer"
    exit 1
  fi
}

# --- arg parsing ---
while [[ "$#" -gt 0 ]]; do
  case "$1" in
    --help)
      usage
      exit 0
      ;;
    -*)
      echo "Invalid option: $1" >&2
      usage
      exit 1
      ;;
    *)
      break
      ;;
  esac
done

if [[ "$#" -gt 0 ]]; then
  case "$1" in
    up|down) COMMAND="$1"; shift ;;
    ls)
      if [[ "$#" -gt 1 ]]; then
        echo "Error: ls takes no arguments." >&2
        usage
        exit 1
      fi
      list_containers
      exit 0
      ;;
  esac
fi

if [[ "$#" -gt 0 ]]; then
  ID="$1"
  shift
fi

if [[ "$#" -gt 0 ]]; then
  echo "Error: unexpected argument: $1" >&2
  usage
  exit 1
fi

if [ -z "$ID" ]; then
  if [ -n "$COMMAND" ]; then
    echo "Error: \"$COMMAND\" needs an id, for example: $0 $COMMAND work" >&2
    exit 1
  fi
  usage
  echo
  list_containers
  exit 0
fi

if ! [[ "$ID" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]]; then
  echo "Error: invalid id \"$ID\". Must start with a letter/digit and contain only [a-zA-Z0-9_.-]." >&2
  exit 1
fi

IMAGE="devcontainer:${ID}"
CTR_NAME="devcontainer-${ID}"

check_owner

case "$COMMAND" in
  up)
    enable_pulseaudio
    update_repository
    build_container
    ;;
  down)
    delete_container
    ;;
  "")
    enable_pulseaudio
    update_repository
    start_container
    ;;
esac
