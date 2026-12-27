#!/bin/bash
# Regression checks for the EXIT trap when PIPELINE_LOG_FILE_PATH is not set yet.
set -euo pipefail

cd "$(dirname "$0")/.."

fail() {
	echo "FAIL: $1" >&2
	exit 1
}

run_execute() {
	local stdout_file="$1"
	local stderr_file="$2"
	shift 2
	set +e
	"$@" >"$stdout_file" 2>"$stderr_file"
	local status=$?
	set -e
	echo "$status"
}

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

status=$(run_execute "$tmpdir/unset.out" "$tmpdir/unset.err" env -u ML_HOMELAB_ROOT bash execute.sh dummy_project dev)
[[ "$status" -eq 1 ]] || fail "unset ML_HOMELAB_ROOT should exit 1, got $status"
grep -q "Error: ML_HOMELAB_ROOT is not set. Exiting." "$tmpdir/unset.out" || fail "unset ML_HOMELAB_ROOT should print the intended error"
if grep -q "PIPELINE_LOG_FILE_PATH: unbound variable" "$tmpdir/unset.err"; then
	fail "unset ML_HOMELAB_ROOT should not hit an unbound PIPELINE_LOG_FILE_PATH"
fi
grep -q "Pipeline failed (1)" "$tmpdir/unset.out" || fail "unset ML_HOMELAB_ROOT should report pipeline failure"
grep -q "Last command:" "$tmpdir/unset.out" || fail "unset ML_HOMELAB_ROOT should report the last command"

status=$(run_execute "$tmpdir/empty.out" "$tmpdir/empty.err" env ML_HOMELAB_ROOT= bash execute.sh dummy_project dev)
[[ "$status" -eq 1 ]] || fail "empty ML_HOMELAB_ROOT should exit 1, got $status"
grep -q "Error: ML_HOMELAB_ROOT is not set. Exiting." "$tmpdir/empty.out" || fail "empty ML_HOMELAB_ROOT should print the intended error"
if grep -q "PIPELINE_LOG_FILE_PATH: unbound variable" "$tmpdir/empty.err"; then
	fail "empty ML_HOMELAB_ROOT should not hit an unbound PIPELINE_LOG_FILE_PATH"
fi
grep -q "Last command:" "$tmpdir/empty.out" || fail "empty ML_HOMELAB_ROOT should report the last command"

root="$tmpdir/root"
mkdir -p "$root"
status=$(run_execute "$tmpdir/args.out" "$tmpdir/args.err" env ML_HOMELAB_ROOT="$root" bash execute.sh)
[[ "$status" -eq 1 ]] || fail "missing arguments should exit 1, got $status"
grep -q "Pipeline failed (1)" "$tmpdir/args.out" || fail "missing arguments should report pipeline failure"
grep -q "Last command:" "$tmpdir/args.out" || fail "missing arguments should report the last command"
grep -q "Pipeline failed (1)" "$root/unknown-pipeline.log" || fail "missing arguments should write the failure to the pipeline log"
grep -q "Last command:" "$root/unknown-pipeline.log" || fail "missing arguments should write the last command to the pipeline log"
if grep -q "unbound variable" "$tmpdir/args.err"; then
	fail "missing arguments should not hit an unbound variable"
fi

echo "PASS"
