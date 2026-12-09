#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
log_file="$repo_root/logs/lab3.log"
data_dir="$repo_root/data"

dad_joke_url='https://icanhazdadjoke.com/'
deck_create_url='https://deckofcardsapi.com/api/deck/new/shuffle/?deck_count=1'

dad_joke_file="$data_dir/dad_joke.json"
deck_create_file="$data_dir/deck_create.json"

log() {
    printf '%s\n' "$*" >> "$log_file"
}

cleanup() {
    local exit_status=$?
    if (( exit_status != 0 )); then
        printf 'api_lab.sh exited with status %s\n' "$exit_status" >&2
    fi
    return "$exit_status"
}

trap cleanup EXIT

precheck() {
    local tool
    for tool in curl jq; do
        if ! command -v "$tool" >/dev/null 2>&1; then
            printf 'Missing required command: %s\n' "$tool" >&2
            return 1
        fi
    done

    mkdir -p -- "$data_dir" "$(dirname -- "$log_file")"
}

fetch_json() {
    local url="$1"
    local output_file="$2"
    local http_status

    http_status="$(curl -sS -H 'Accept: application/json' \
        -w '%{http_code}' -o "$output_file" "$url")" || return "$?"

    printf '%s\n' "$http_status"
}

precheck
log '[BASH_OK]'
printf 'Lab 3 prechecks passed.\n'

dad_joke_text="$data_dir/dad_joke.txt"

if ! joke_status="$(fetch_json "$dad_joke_url" "$dad_joke_file")"; then
    log '[CURL_JOKE_FAIL] cURL request failed'
    exit 1
fi

if [[ "$joke_status" != 200 || ! -s "$dad_joke_file" ]]; then
    log "[CURL_JOKE_FAIL] HTTP $joke_status or empty response body"
    exit 1
fi

log '[CURL_JOKE_OK]'

jq -er '.id, .joke' "$dad_joke_file" > "$dad_joke_text"
test -s "$dad_joke_text"
log '[JQ_JOKE_OK]'

deck_draw_file="$data_dir/deck_draw.json"
deck_summary_file="$data_dir/deck_summary.txt"

if ! deck_create_status="$(fetch_json "$deck_create_url" "$deck_create_file")"; then
    log '[DECK_CREATE_FAIL] cURL request failed'
    exit 1
fi

if [[ "$deck_create_status" != 200 ]]; then
    log "[DECK_CREATE_FAIL] HTTP $deck_create_status"
    exit 1
fi
log '[DECK_CREATE_OK]'

deck_id="$(jq -er '.deck_id | strings | select(length > 0)' "$deck_create_file")"
deck_draw_url="https://deckofcardsapi.com/api/deck/$deck_id/draw/?count=2"

if ! deck_draw_status="$(fetch_json "$deck_draw_url" "$deck_draw_file")"; then
    log '[DECK_DRAW_FAIL] cURL request failed'
    exit 1
fi

if [[ "$deck_draw_status" != 200 ]]; then
    log "[DECK_DRAW_FAIL] HTTP $deck_draw_status"
    exit 1
fi
log '[DECK_DRAW_OK]'

jq -er '
    select(.success == true and (.cards | length) == 2 and (.remaining | type) == "number")
    | (.cards[] | "\(.value) of \(.suit)"), "Remaining cards: \(.remaining)"
' "$deck_draw_file" > "$deck_summary_file"

log '[JQ_DECK_OK]'
log '[LAB3_END]'
