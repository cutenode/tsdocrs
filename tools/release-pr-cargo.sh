#!/usr/bin/env bash
# Bumps Cargo.toml, npm/tsdocrs/Cargo.toml's tsdocrs dependency, and the Cargo.lock files that record
# tsdocrs to npm/tsdocrs/package.json's version on each open release PR (release/v* in this
# repository) and pushes the commit. uppt/pr only bumps package.json, so release.yml runs this after
# it. uppt keeps the extra commit when it updates the PR, but won't rebuild a branch that carries it
# once main moves on, so a branch behind main is rebuilt on it first: its own commits, then a fresh
# bump. A branch already on main and at that version is left alone.
#
# Needs GH_TOKEN, allowed to push and to read pull requests, and a checkout with main's history.
set -euo pipefail
cd "$(dirname "$0")/.."

gh auth setup-git
bot=(-c user.name='github-actions[bot]' -c user.email='41898282+github-actions[bot]@users.noreply.github.com')
bump='chore(release): bump the crate to v'
branches=$(gh pr list --state open --json headRefName,isCrossRepository \
	-q '.[] | select(.isCrossRepository | not) | .headRefName | select(startswith("release/v"))')
for branch in $branches; do
	# A worktree per branch, so this script isn't swapped for the branch's copy while it runs.
	dir=$(mktemp -d)
	git fetch -q origin +main:refs/remotes/origin/main "+$branch:refs/remotes/origin/$branch"
	tip=$(git rev-parse "origin/$branch")
	git worktree add -q --detach "$dir" "$tip"
	(
		cd "$dir"
		if ! git merge-base --is-ancestor origin/main HEAD; then
			# The old bump's lockfiles were resolved against an older main, so only the other commits
			# carry over.
			mapfile -t picks < <(git log --reverse --no-merges --format=%H --invert-grep --grep="^$bump" origin/main..HEAD)
			git checkout -q --detach origin/main
			if ((${#picks[@]})); then
				git "${bot[@]}" cherry-pick "${picks[@]}"
			fi
		fi
		version=$(jq -r .version npm/tsdocrs/package.json)
		# [package]'s version is the first in the file.
		perl -0777 -pi -e "s/^version = \".*?\"/version = \"$version\"/m" Cargo.toml
		perl -pi -e "s/^(tsdocrs = \{ version = )\"[^\"]*\"/\$1\"$version\"/" npm/tsdocrs/Cargo.toml
		if ! git diff --quiet; then
			# npm/tsdocrs and fuzz/ are workspaces of their own, each with a Cargo.lock that takes the
			# crate by path.
			for manifest in Cargo.toml npm/tsdocrs/Cargo.toml fuzz/Cargo.toml; do
				cargo update -p tsdocrs --manifest-path "$manifest"
			done
			if [[ $(cargo metadata --no-deps --format-version 1 | jq -r '.packages[0].version') != "$version" ]]; then
				echo "::error::couldn't set Cargo.toml's version to $version on $branch"
				exit 1
			fi
			git "${bot[@]}" commit -qam "$bump$version"
		fi
		if [[ $(git rev-parse HEAD) == "$tip" ]]; then
			echo "$branch: already at $version"
			exit
		fi
		# A rebuild replaces the branch, and the lease keeps it from replacing a push made meanwhile.
		git push -q --force-with-lease="refs/heads/$branch:$tip" origin "HEAD:refs/heads/$branch"
		echo "$branch: bumped the crate to $version on main"
	)
	git worktree remove --force "$dir"
done
