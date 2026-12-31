#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../lib/common.sh"

require_commands bash cat chmod mkdir mktemp rm sh sha256sum

TEST_ROOT=$(mktemp -d)
cleanup() {
	rm -rf -- "$TEST_ROOT"
}
trap cleanup EXIT

TEST_HOME="$TEST_ROOT/home"
MOCK_BIN="$TEST_ROOT/bin"
TEST_PATH="$MOCK_BIN:/usr/bin:/bin"
mkdir -p "$TEST_HOME" "$MOCK_BIN"

assert_contains() {
	local output=$1
	local expected=$2
	[[ $output == *"$expected"* ]] || die "Expected output not found: $expected"
}

MOCK_INSTALLER="$TEST_ROOT/mock-install.sh"
cat >"$MOCK_INSTALLER" <<'INSTALLER_EOF'
set -eu
mkdir -p "$HOME/.local/bin"
cat >"$HOME/.local/bin/herdr" <<'SCRIPT_EOF'
#!/usr/bin/env bash
case ${1:-} in
	--version)
		printf 'herdr 1.2.3-test\n'
		;;
	completion)
		[[ ${2:-} == zsh ]] || exit 2
		if [[ ${HERDR_EMPTY_COMPLETION:-0} == 1 ]]; then
			printf '\n'
		else
			printf '#compdef herdr\n'
		fi
		;;
	*)
		exit 2
		;;
esac
SCRIPT_EOF
chmod 700 "$HOME/.local/bin/herdr"
INSTALLER_EOF
INSTALLER_SHA=$(sha256sum "$MOCK_INSTALLER")
INSTALLER_SHA=${INSTALLER_SHA%% *}

cat >"$MOCK_BIN/curl" <<CURL_EOF
#!/usr/bin/env bash
set -euo pipefail
output=
url=
while ((\$# > 0)); do
	case \$1 in
		--output)
			output=\$2
			shift 2
			;;
		http://* | https://*)
			url=\$1
			shift
			;;
		*)
			shift
			;;
	esac
done
[[ \$url == https://herdr.dev/install.sh ]]
[[ -n \$output ]]
cp '$MOCK_INSTALLER' "\$output"
CURL_EOF
chmod 700 "$MOCK_BIN/curl"

print_section 'Herdr unpinned rejection'
set +e
output=$(HOME="$TEST_HOME" PATH="$TEST_PATH" NO_COLOR=1 bash "$REPO_DIR/tools/herdr.sh" 2>&1)
status=$?
set -e
((status != 0)) || die 'Unpinned Herdr installer incorrectly executed'
assert_contains "$output" 'Refusing to execute unverified remote installer'

print_section 'Herdr fresh pinned installation'
if ! output=$(HERDR_INSTALLER_SHA256="$INSTALLER_SHA" HOME="$TEST_HOME" PATH="$TEST_PATH" NO_COLOR=1 bash "$REPO_DIR/tools/herdr.sh" 2>&1); then
	printf '%s\n' "$output" >&2
	die 'Pinned Herdr installation simulation failed'
fi
[[ -x $TEST_HOME/.local/bin/herdr ]] || die 'Mocked installer did not create Herdr in ~/.local/bin'
assert_contains "$output" 'herdr: herdr 1.2.3-test'
assert_contains "$output" 'Herdr Zsh completions verified.'

print_section 'Herdr empty completion rejection'
set +e
output=$(HERDR_EMPTY_COMPLETION=1 HOME="$TEST_HOME" PATH="$TEST_PATH" NO_COLOR=1 \
	bash "$REPO_DIR/tools/herdr.sh" 2>&1)
status=$?
set -e
((status != 0)) || die 'Empty Herdr completion output incorrectly succeeded'
assert_contains "$output" 'Herdr Zsh completion output is empty.'

print_success 'Herdr tool tests passed.'
