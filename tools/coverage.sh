#!/usr/bin/env bash
# The tests under coverage, and the Hegel properties' own coverage, each failing under its
# thresholds. CI's coverage check. Hegel runs derandomized, so it draws the same cases every run and
# the coverage numbers don't move.
set -euo pipefail
cd "$(dirname "$0")/.."

export HEGEL_DERANDOMIZE=true

# cargo coverage, whose table lists any uncovered lines. With LCOV_DIR set (CI sets it, for the job
# summary and the coverage artifact), the same run is also written to $LCOV_DIR/$1.lcov, under the
# thresholds too, so the summary shows where it fell short, and its totals to $LCOV_DIR/$1.json.
coverage() {
	local name=$1 status=0
	shift
	cargo coverage "$@" || status=$?
	if [[ -n "${LCOV_DIR:-}" ]]; then
		mkdir -p "$LCOV_DIR"
		cargo llvm-cov report --lcov --output-path "$LCOV_DIR/$name.lcov"
		cargo llvm-cov report --json --summary-only --output-path "$LCOV_DIR/$name.json"
	fi
	return "$status"
}
# Everything but the differential tests, which run @microsoft/tsdoc in Node from `npm ci`'s
# node_modules, and so have a job of their own on Linux.
coverage suite -E 'not binary_id(tsdocrs::differential)'
coverage props --test props
# The benchmark harness's statistics and report, which `npm run bench` uses. Its tests need
# `npm ci`'s tinybench and @microsoft/tsdoc.
node --test --experimental-test-coverage --test-coverage-include='tools/bench/lib/**' \
	--test-coverage-exclude='**/*.test.mjs' --test-coverage-lines=100 --test-coverage-functions=100 \
	--test-coverage-branches=100 tools/bench/lib/bench.test.mjs
