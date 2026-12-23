#!/bin/sh

set -eu

TEST_SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
INSTALLER_DIR=$(CDPATH= cd "$TEST_SCRIPT_DIR/.." && pwd)
MANAGER_FILE="$INSTALLER_DIR/gml-manager.sh"

GML_MANAGER_SKIP_MAIN=1
export GML_MANAGER_SKIP_MAIN
. "$MANAGER_FILE"

detect_language --lang ru
test "$GML_MANAGER_LANGUAGE" = ru
test "$GML_MANAGER_LANGUAGE_EXPLICIT" -eq 1

GML_MANAGER_LANGUAGE=ru
read_prompt_answer() { PROMPT_ANSWER=; }
prompt_language >/dev/null 2>&1
test "$GML_MANAGER_LANGUAGE" = ru

GML_MANAGER_LANGUAGE=en
read_prompt_answer() { PROMPT_ANSWER=; }
prompt_language >/dev/null 2>&1
test "$GML_MANAGER_LANGUAGE" = en

GML_MANAGER_LANGUAGE=ru
read_prompt_answer() { PROMPT_ANSWER=en; }
prompt_language >/dev/null 2>&1
test "$GML_MANAGER_LANGUAGE" = en

GML_MANAGER_LANGUAGE=en
read_prompt_answer() { PROMPT_ANSWER=1; }
prompt_language >/dev/null 2>&1
test "$GML_MANAGER_LANGUAGE" = ru

GML_MANAGER_LANGUAGE=ru
read_prompt_answer() { PROMPT_ANSWER=de; }
! (prompt_language >/dev/null 2>&1)

INTERACTIVE_MODE=1
GML_MANAGER_LANGUAGE=en
GML_MANAGER_LANGUAGE_EXPLICIT=1
read_prompt_answer() { PROMPT_ANSWER=1; }
resolve_language_input >/dev/null 2>&1
test "$GML_MANAGER_LANGUAGE" = en

GML_MANAGER_LANGUAGE=ru
message compose_overwrite_warning | grep "docker-compose.yml будет заменён" >/dev/null
read_prompt_answer() { PROMPT_ANSWER=да; }
confirm_compose_overwrite >/dev/null 2>&1
read_prompt_answer() { PROMPT_ANSWER=n; }
! confirm_compose_overwrite >/dev/null 2>&1

parse_args --lang ru install --version v1.2.3 --dir /tmp/gml \
    --proxy-mode global --domain gml.example.com --accept-acme-terms
test "$ACTION" = install
test "$VERSION" = v1.2.3
test "$BASE_DIR" = /tmp/gml
test "$PROXY_MODE" = global
test "$PROXY_DOMAIN" = gml.example.com
test "$ACCEPT_ACME_TERMS" = 1
test "$BREAK_VERSION" -eq 0
(
    ACTION=
    parse_args update --version v2025.3.3.2 --break-version
    test "$BREAK_VERSION" -eq 1
    test "$ACTION" = update
)

validate_proxy_domain gml.example.com
! validate_proxy_domain "*.example.com"
! validate_proxy_domain "-gml.example.com"
! validate_proxy_domain "gml..example.com"
multiline_domain=$(printf "gml.example.com\nother.example.com")
! validate_proxy_domain "$multiline_domain"

(
    INTERACTIVE_MODE=0
    PROXY_DOMAIN=8.8.8.8
    resolve_proxy_inputs
    test "$PROXY_ADDRESS_TYPE" = ipv4
    test "$PROXY_DOMAIN" = 8.8.8.8

    PROXY_DOMAIN=2606:4700:4700::1111
    resolve_proxy_inputs
    test "$PROXY_ADDRESS_TYPE" = ipv6
    test "$PROXY_DOMAIN" = 2606:4700:4700::1111
    test "$(canonical_ipv6 2606:4700:4700:0000:0:0:0:1111)" = "$PROXY_DOMAIN"
    test "$(canonical_ipv6 2001:0:0:1:0:0:2:3)" = 2001::1:0:0:2:3
    test "$(canonical_ipv6 2001:db8:0:0:0:0:0:0)" = 2001:db8::

    check_global_dns() { return 1; }
    detect_public_ipv6() { echo 2606:4700:4700::1001; }
    check_global_address 2>/dev/null

    curl() {
        test "$*" = "-q --globoff --noproxy * --silent --show-error --output /dev/null --connect-timeout 3 --max-time 8 --connect-to :443:[::1]:443 https://[2606:4700:4700::1111]/" || exit 1
    }
    wait_for_global_certificate
)

for invalid_address in 192.168.1.1 100.64.0.1 8.8.8.999 008.8.8.8 203.0.113.10 \
    ::1 fd00::1 fe80::1%eth0 2001:db8::1 2001:10::1 3fff:123::1 2606:::1 2606::1::2 \
    '2606:4700:4700:0:0:0:0:0::' '[2606:4700:4700::1111]' https://example.com; do
    if (PROXY_DOMAIN="$invalid_address"; resolve_global_address); then
        echo "Unexpectedly accepted proxy address $invalid_address" >&2
        exit 1
    fi
done

is_valid_port 1
is_valid_port 65535
! is_valid_port 0
! is_valid_port 65536
! is_valid_port invalid

test "$(compare_release_versions v2025.3.3.2 v2025.3.3.1)" = -1
test "$(compare_release_versions v2025.3.9 v2025.3.10)" = 1
test "$(compare_release_versions v2025.10.0 v2025.9.99)" = -1
test "$(compare_release_versions v2026.0 v2025.99.99.99)" = -1
test "$(compare_release_versions v1.2 1.2.0.0)" = 0
test "$(compare_release_versions v01.002.0 v1.2)" = 0
test "$(compare_release_versions v1.2 v1.2.0.1)" = 1
test "$(compare_release_versions v1.99999999999999999998 v1.99999999999999999999)" = 1
test "$(compare_release_versions master master)" = 0
! compare_release_versions master v2025.3.3.2
! compare_release_versions v2025.3.3.2 master
! compare_release_versions v1.2-beta v1.2
! compare_release_versions "" v1.2
! compare_release_versions "" ""

# Reject unsupported installations before any system preparation, even with
# --break-version. Accepted versions reach the first installation step.
(
    BREAK_VERSION=1
    detect_os() { exit 42; }
    run_step() { shift; "$@"; }
    for VERSION in v2025.3.3.2 v2026.1 v2026.1.999 other-tag v2026.2-beta; do
        install_status=0
        (run_install >/dev/null 2>&1) || install_status=$?
        test "$install_status" -eq 1
    done
    for VERSION in v2026.2 2026.2.0 v2026.2.1 v2026.10 v2027.0 master dev develop; do
        install_status=0
        (run_install >/dev/null 2>&1) || install_status=$?
        test "$install_status" -eq 42
    done
)

doh_json='{"Status":0,"Question":[{"name":"gml.example.com.","type":1}],"Answer":[{"name":"gml.example.com.","type":5,"TTL":60,"data":"alias.example.com."},{"name":"alias.example.com.","type":1,"TTL":60,"data":"203.0.113.10"}]}'
test "$(parse_doh_records "$doh_json" 1)" = 203.0.113.10
test -z "$(parse_doh_records "$doh_json" 28)"

DNS_DOH_URLS=https://dns.test/resolve
PROXY_DOMAIN=gml.example.com
curl() { printf "%s" "$doh_json"; }
test "$(query_doh_records A 1)" = 203.0.113.10
unset -f curl

legacy_dir=$(mktemp -d)
transaction_dir=$(mktemp -d)
cleanup_test_directories() {
    rm -rf "$legacy_dir" "$transaction_dir"
}
trap cleanup_test_directories 0
trap 'exit 1' 1 2 15

ACTION=update
BASE_DIR="$legacy_dir"
INTERACTIVE_MODE=0
PROXY_MODE=
PROXY_DOMAIN=
ACCEPT_ACME_TERMS=0
resolve_proxy_inputs
test "$CURRENT_PROXY_MODE" = external
test "$PROXY_MODE" = external

(
    printf '%s\n' 'GML_PROXY_MODE=global' 'GML_PROXY_DOMAIN=2606:4700:4700::1111' > "$legacy_dir/.env"
    PROXY_MODE=
    PROXY_DOMAIN=
    resolve_proxy_inputs
    test "$PROXY_MODE" = global
    test "$PROXY_ADDRESS_TYPE" = ipv6
    test "$PROXY_DOMAIN" = 2606:4700:4700::1111
)
printf '%s\n' 'GML_PROXY_MODE=external' > "$legacy_dir/.env"

VERSION=v2025.3.3.2
! ensure_no_version_downgrade >/dev/null 2>&1
printf '%s\n' 'GML_VERSION="v2025.3.3.1"' > "$legacy_dir/.env"
ensure_no_version_downgrade
printf "%s\n" "GML_VERSION='v2025.3.3.3'" > "$legacy_dir/.env"
! ensure_no_version_downgrade >/dev/null 2>&1
(BREAK_VERSION=1; ensure_no_version_downgrade)
printf '%s\n' 'GML_VERSION=master' > "$legacy_dir/.env"
! ensure_no_version_downgrade >/dev/null 2>&1
(BREAK_VERSION=1; ensure_no_version_downgrade)
VERSION=master
ensure_no_version_downgrade

printf "%s\n" old-compose > "$transaction_dir/docker-compose.yml"
printf "%s\n" "GML_VERSION=v2025.3.3.2" > "$transaction_dir/.env"
printf "%s\n" new-compose > "$transaction_dir/source-compose.yml"
BASE_DIR="$transaction_dir"
COMPOSE_URL=https://compose.test/docker-compose.yml
VERSION=v2025.3.3.3
PROXY_MODE=external
PROXY_DOMAIN=
PROXY_HTTPS_PORT=0
TARGET_FRONTEND_PORT=5003
transaction_log="$transaction_dir/operations.log"
transaction_up_count="$transaction_dir/up-count"

curl() {
    echo download >> "$transaction_log"
    mock_output=
    while [ "$#" -gt 0 ]; do
        if [ "$1" = -o ]; then
            mock_output="$2"
            break
        fi
        shift
    done
    cp "$transaction_dir/source-compose.yml" "$mock_output"
}

docker() {
    case " $* " in
        *" config "*) echo config >> "$transaction_log" ;;
        *" pull "*) echo pull >> "$transaction_log" ;;
        *) return 1 ;;
    esac
}

docker_compose_down() {
    echo down >> "$transaction_log"
}

docker_compose_up() {
    mock_count=$(cat "$transaction_up_count" 2>/dev/null || echo 0)
    mock_count=$((mock_count + 1))
    printf "%s\n" "$mock_count" > "$transaction_up_count"
    echo "up-$mock_count" >> "$transaction_log"
    [ "$mock_count" -gt 1 ]
}

wait_for_global_certificate() { return 0; }

# Downgrades stop before confirmation, downloads, staging files, or Docker calls.
VERSION=v2025.3.3.1
! (
    run_step() { shift; "$@"; }
    confirm_compose_overwrite() { echo confirm >> "$transaction_log"; }
    run_update
) >/dev/null 2>&1
! update_stack_transaction >/dev/null 2>&1
test ! -e "$transaction_log"
test "$(cat "$transaction_dir/docker-compose.yml")" = old-compose
grep -qx "GML_VERSION=v2025.3.3.2" "$transaction_dir/.env"
test "$(find "$transaction_dir" -name '.*' -type f | wc -l)" -eq 1

# Explicit bypass reaches the download stage even for a numeric downgrade.
(
    BREAK_VERSION=1
    curl() { echo bypass-download >> "$transaction_log"; return 1; }
    ! update_stack_transaction
)
grep -qx bypass-download "$transaction_log"
rm -f "$transaction_log"

VERSION=v2025.3.3.3
PROXY_MODE=global
PROXY_DOMAIN=2606:4700:4700::1111
PROXY_ADDRESS_TYPE=ipv6
PROXY_HTTPS_PORT=443
TARGET_FRONTEND_PORT=80
docker_compose_up() {
    mock_count=$(cat "$transaction_up_count" 2>/dev/null || echo 0)
    mock_count=$((mock_count + 1))
    printf "%s\n" "$mock_count" > "$transaction_up_count"
    echo "up-$mock_count" >> "$transaction_log"
}
wait_for_global_certificate() {
    if grep -qx "GML_PROXY_ADDRESS_TYPE=ipv6" "$transaction_dir/.env" &&
        grep -qx "GML_PROXY_ENABLE_IPV6=true" "$transaction_dir/.env" &&
        grep -qx "GML_PROXY_DOMAIN=$PROXY_DOMAIN" "$transaction_dir/.env"; then
        echo certificate-failed >> "$transaction_log"
    fi
    return 1
}
if update_stack_transaction; then
    echo "Update succeeded despite certificate failure" >&2
    exit 1
fi
test "$(cat "$transaction_dir/docker-compose.yml")" = old-compose
grep -qx "GML_VERSION=v2025.3.3.2" "$transaction_dir/.env"
grep -qx certificate-failed "$transaction_log"
pull_line=$(awk '$0 == "pull" { print NR; exit }' "$transaction_log")
down_line=$(awk '$0 == "down" { print NR; exit }' "$transaction_log")
test "$pull_line" -lt "$down_line"
grep -qx up-2 "$transaction_log"

cleanup_test_directories
trap - 0 1 2 15
