#!/usr/bin/env bash
# Driver for the live lab run. Usage: driver.sh <marked-lab-home>, from the worktree root.
set -u
LAB=$1
URL=https://github.com/example/repo/pull/71
HEAD=7171717171717171717171717171717171717171
RID=repo-pr71-review
G="$LAB/forge-guard"; mkdir -p "$G"
for t in gh gh-axi glab tea; do
  printf '#!/bin/sh\necho "$(basename "$0") $*" >> "%s/forge-calls.log"\necho "forge-guard: no forge is reachable in this lab" >&2\nexit 1\n' "$LAB" > "$G/$t"; chmod +x "$G/$t"
done
: > "$LAB/forge-calls.log"
rm -rf "$LAB/data/$RID" "$LAB/data/own-ship" "$LAB/data/elsewhere.md"
run() {
  local rc
  echo; echo "\$ $*"
  env -u NO_MISTAKES_GATE -u FM_GATE_REFUSE_BYPASS -u FM_ROOT_OVERRIDE -u FM_STATE_OVERRIDE -u FM_DATA_OVERRIDE -u FM_CONFIG_OVERRIDE -u FM_PROJECTS_OVERRIDE \
    FM_HOME="$LAB" PATH="$G:$PATH" "$@" > "$LAB/out.txt" 2>&1; rc=$?
  sed "s#$LAB#<LAB>#g" "$LAB/out.txt"; echo "[exit $rc]"
}
snap() {
  echo "--- files under <LAB>/state:"; (cd "$LAB/state" && find . -type f | LC_ALL=C sort | sed 's/^/    /')
  echo "--- <LAB>/data/backlog.md: $( [ -e "$LAB/data/backlog.md" ] && cat "$LAB/data/backlog.md" || echo '(absent)')"
  echo "--- forge calls so far: $(wc -l < "$LAB/forge-calls.log" | tr -d ' ')"
}
echo "# Live drive of the real bin/fm-pr-merge.sh / bin/fm-pr-check.sh in a disposable marked lab home."
echo "# Placeholder PR $URL; gh/gh-axi/glab/tea are replaced by a guard that logs and fails, so no forge is contacted."
echo; echo "## 1. The original gap: ordinary path, no task record in the reviewing home"
run bin/fm-pr-merge.sh repo-first-slice "$URL"
echo; echo "## 2. --routed-review with no review report"
run bin/fm-pr-merge.sh $RID "$URL" --routed-review --expected-head $HEAD
echo; echo "## 3. --routed-review without --expected-head, and with options that outlive the run"
run bin/fm-pr-merge.sh $RID "$URL" --routed-review
run bin/fm-pr-merge.sh $RID "$URL" --routed-review --expected-head $HEAD --attended-override
run bin/fm-pr-merge.sh $RID "$URL" --routed-review --expected-head $HEAD --update-branch
echo; echo "## 4. report names a different PR (pull/717; pull/71 appears only as a prefix)"
mkdir -p "$LAB/data/$RID"
printf '%s\n' "# Review" "PR: ${URL}7" "Reviewed head: $HEAD" "Clean and in scope. Ready to merge." > "$LAB/data/$RID/report.md"
run bin/fm-pr-merge.sh $RID "$URL" --routed-review --expected-head $HEAD
echo; echo "## 5. report names the PR but not the commit (sha appears only inside a longer hex run)"
printf '%s\n' "# Review" "PR: $URL" "Reviewed head: ${HEAD}ab" > "$LAB/data/$RID/report.md"
run bin/fm-pr-merge.sh $RID "$URL" --routed-review --expected-head $HEAD
echo; echo "## 6. report.md is a symlink to a valid report elsewhere"
printf '%s\n' "PR: $URL" "Reviewed head: $HEAD" > "$LAB/data/elsewhere.md"; rm "$LAB/data/$RID/report.md"; ln -s "$LAB/data/elsewhere.md" "$LAB/data/$RID/report.md"
run bin/fm-pr-merge.sh $RID "$URL" --routed-review --expected-head $HEAD
rm "$LAB/data/$RID/report.md"
echo; echo "## 7. id is one of this home's own ship tasks, with a valid report"
printf '%s\n' "kind=ship" "mode=no-mistakes" "window=fm-own-ship" > "$LAB/state/own-ship.meta"; mkdir -p "$LAB/data/own-ship"
printf '%s\n' "PR: $URL" "Reviewed head: $HEAD" > "$LAB/data/own-ship/report.md"
before=$(shasum < "$LAB/state/own-ship.meta")
run bin/fm-pr-merge.sh own-ship "$URL" --routed-review --expected-head $HEAD
[ "$before" = "$(shasum < "$LAB/state/own-ship.meta")" ] && echo "own-ship.meta unchanged"
rm "$LAB/state/own-ship.meta"
snap
echo; echo "## 8. scout record: fm-pr-check.sh refuses to register a PR on it"
printf '%s\n' "kind=scout" "window=fm-scout" > "$LAB/state/$RID.meta"; before=$(shasum < "$LAB/state/$RID.meta")
run bin/fm-pr-check.sh $RID "$URL"
[ "$before" = "$(shasum < "$LAB/state/$RID.meta")" ] && echo "scout meta unchanged"
rm "$LAB/state/$RID.meta"
snap
echo; echo "## 9. valid review report, no task record: the routed gate passes and the run proceeds to read the forge (guarded here)"
printf '%s\n' "# Review: example/repo PR #71" "" "PR: $URL" "Reviewed head: $HEAD" "" "Clean and in scope. Ready to merge." > "$LAB/data/$RID/report.md"
sed 's/^/    | /' "$LAB/data/$RID/report.md"
run bin/fm-pr-merge.sh $RID "$URL" --routed-review --expected-head $HEAD
echo "--- forge calls the run attempted:"; sed 's/^/    /' "$LAB/forge-calls.log"
snap
