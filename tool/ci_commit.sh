#!/usr/bin/env bash
# Commits generated screenshots and the lock file back to the working branch.
set -ex
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git add pubspec.lock
[ -d store/screenshots ] && git add store/screenshots
git diff --cached --quiet && exit 0
git commit -m "Update screenshots and lock file [skip ci]"
git fetch origin "$GITHUB_REF_NAME"
git rebase --autostash "origin/$GITHUB_REF_NAME" || git rebase --autostash FETCH_HEAD
git push origin "HEAD:$GITHUB_REF_NAME"
