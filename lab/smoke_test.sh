#!/usr/bin/env bash
set -euo pipefail

runtime=${LAB_RUNTIME:-docker}
case "$runtime" in
    docker) ;;
    # Otherwise `podman compose` prefers docker-compose when it is installed.
    podman) export PODMAN_COMPOSE_PROVIDER=podman-compose ;;
    *) echo 'LAB_RUNTIME must be docker or podman.' >&2; exit 1 ;;
esac

prerequisites_ok=true
if ! command -v "$runtime" >/dev/null; then
    echo "$runtime CLI is missing." >&2
    prerequisites_ok=false
elif ! "$runtime" compose version >/dev/null 2>&1; then
    echo "$runtime Compose is missing or unavailable." >&2
    prerequisites_ok=false
elif ! "$runtime" info >/dev/null 2>&1; then
    echo "$runtime is inaccessible to this user." >&2
    prerequisites_ok=false
fi

if [[ ! -c /dev/net/tun ]]; then
    echo 'The Linux host must provide /dev/net/tun.' >&2
    prerequisites_ok=false
fi

if [[ $prerequisites_ok == false ]]; then
    exit 1
fi

lab_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
project="sdr-5gtool-smoke-$$"
compose=("$runtime" compose -f "$lab_dir/compose.yaml" -p "$project")
source_dir=
started=false
up_pid=

# Invoked by the EXIT trap.
# shellcheck disable=SC2329
cleanup() {
    trap '' INT TERM
    local status=$1
    if [[ -n $up_pid ]]; then
        # timeout passes the signal on to its whole process group.
        kill "$up_pid" 2>/dev/null || true
        wait "$up_pid" 2>/dev/null || true
    fi
    if [[ $started == true ]]; then
        if (( status != 0 )); then
            "$runtime" ps -a --filter "label=com.docker.compose.project=$project" || true
            "${compose[@]}" logs --tail=100 || true
        fi
        # Podman still reacts to an ignored SIGINT. timeout runs it in a separate
        # process group, out of reach of a second Ctrl-C, and bounds a hang.
        if ! timeout --kill-after=10 120 "${compose[@]}" down --remove-orphans </dev/null; then
            status=1
        fi
    fi
    if [[ -n $source_dir ]]; then
        rm -rf -- "$source_dir"
    fi
    exit "$status"
}
trap 'cleanup "$?"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [[ $runtime == podman ]]; then
    # Use a local context for the Open5GS subdirectory with Podman.
    source_dir=$(mktemp -d)
    git -C "$source_dir" init -q
    git -C "$source_dir" fetch -q --depth 1 https://github.com/ocudu/ocudu.git \
        76a15775c97010b58276f3cd8aed433620cdcce9
    git -C "$source_dir" checkout -q --detach FETCH_HEAD
    export LAB_CORE_CONTEXT="$source_dir/docker/open5gs"
fi

# Build first so image compilation does not count against the startup deadline.
"${compose[@]}" build
started=true
# Wait on a background job so that the INT and TERM traps run without delay.
timeout 150 "${compose[@]}" up -d --no-build &
up_pid=$!
wait "$up_pid"
up_pid=

deadline=$((SECONDS + 90))
while (( SECONDS < deadline )); do
    if "${compose[@]}" exec -T ue ip -4 -o addr show dev tun_srsue 2>/dev/null |
        grep -E ' inet 10\.45\.1\.2/[0-9]+ ' >/dev/null &&
        "${compose[@]}" exec -T ue ping -I tun_srsue -c 1 -W 2 10.45.1.1; then
        echo 'PASS: srsUE has a PDU session and can reach the Open5GS gateway.'
        exit 0
    fi

    running_services=$("$runtime" ps --filter "label=com.docker.compose.project=$project" \
        --format '{{.Label "com.docker.compose.service"}}')
    if ! grep -Fxq ue <<<"$running_services" || ! grep -Fxq gnb <<<"$running_services"; then
        echo 'The UE or gNB stopped before the smoke test passed.' >&2
        exit 1
    fi
    sleep 2
done

echo 'Timed out waiting for the UE address and a reply through its tunnel.' >&2
exit 1
