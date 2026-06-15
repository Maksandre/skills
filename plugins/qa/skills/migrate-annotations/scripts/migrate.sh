#!/usr/bin/env bash
# migrate.sh — reconcile @qa-review annotations after a tree-changing git op.
#
# Usage:
#   scripts/migrate.sh <snapshot-id>    # run from project root
#   scripts/migrate.sh --help
#
# <snapshot-id> is a directory name under .qa/annotations-snapshots/ (see list.sh).
# The caller (qa-migrate-annotations) lists snapshots, asks the user which to apply,
# and passes the chosen id here.
#
# Reads:    .qa/annotations-snapshots/<id>/manifest.json + the snapshot's files
# Writes:   reconciled source files in-place; a drop report to a temp file (path
#           printed in the summary). Does NOT write to .qa/ and does NOT snapshot —
#           the chosen snapshot is left intact, and only qa-find-bugs creates snapshots.
#
# Exit codes:
#   0 — migration completed (clean or with stale/drops in the report)
#   1 — preflight failed (no such snapshot, missing tools, etc.)
#   2 — script invoked incorrectly

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/_snaplib.sh"

case "${1:-}" in
  --help|-h) sed -n '2,22p' "$0"; exit 0 ;;
  "")        echo "error: missing <snapshot-id> argument (run list.sh to see ids)" >&2; exit 2 ;;
  -*)        echo "error: unknown flag $1" >&2; exit 2 ;;
esac

adopt_legacy

SNAP_ID="$1"
SNAP_DIR="$SNAP_ROOT/$SNAP_ID"
MANIFEST="$SNAP_DIR/manifest.json"

# --- Preflight ---
if [ ! -f "$MANIFEST" ]; then
  echo "error: no snapshot '$SNAP_ID' under $SNAP_ROOT (run list.sh to see ids)" >&2
  exit 1
fi
for tool in diff patch grep awk sed; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "error: required tool '$tool' not on PATH" >&2
    exit 1
  fi
done
HAS_GIT=0
if command -v git >/dev/null 2>&1 && git rev-parse --git-dir >/dev/null 2>&1; then
  HAS_GIT=1
fi

# --- Counters for end-of-run summary ---
files_processed=0
files_unlocatable=0
annotations_clean=0
annotations_stale=0
annotations_dropped=0

# Shared records log: every migrate_file appends here.
# Format (tab-separated): TYPE\tsnap_rel\t<args>
#   CLEAN\tsnap_rel\tsnap_anchor_line\tcur_target_line
#   STALE\tsnap_rel\tsnap_anchor_line\tcur_target_line
#   DROP\tsnap_rel\tsnap_anchor_line\tannotation_line_text
#   UNLOC\tsnap_rel
RECORDS_LOG="$(mktemp)"
trap 'rm -f "$RECORDS_LOG"' EXIT

# --- Per-file migration ---
locate_current_path() {
  # Args: snap_rel_path
  # Echoes the current path or empty string if not found.
  # 1) Exact path match.
  # 2) Git rename detection: scan rename commits between manifest.git_head..HEAD
  #    for an R<score> row whose source side matches snap.
  local snap="$1"
  if [ -f "$snap" ]; then echo "$snap"; return; fi
  if [ "$HAS_GIT" -ne 1 ]; then echo ""; return; fi
  local head_before; head_before="$(manifest_git_head "$MANIFEST")"
  if [ -z "$head_before" ]; then echo ""; return; fi
  # Use --follow so a chain of renames resolves transitively.
  local renamed
  renamed="$(git log --diff-filter=R --name-status --pretty=format: --follow \
              "${head_before}..HEAD" -- "$snap" 2>/dev/null \
            | awk -v src="$snap" '$1 ~ /^R[0-9]+$/ && $2 == src { print $3; exit }')"
  if [ -n "$renamed" ] && [ -f "$renamed" ]; then
    echo "$renamed"
    return
  fi
  # Fallback: a generic rename scan without anchoring to snap (catches multi-step renames
  # where --follow may have already collapsed history).
  renamed="$(git log --diff-filter=R --name-status --pretty=format: \
              "${head_before}..HEAD" 2>/dev/null \
            | awk -v src="$snap" '$1 ~ /^R[0-9]+$/ && $2 == src { print $3; exit }')"
  if [ -n "$renamed" ] && [ -f "$renamed" ]; then
    echo "$renamed"
    return
  fi
  echo ""
}

migrate_file() {
  # Anchor-based placement (language-agnostic, no `patch` dependency).
  #
  # Algorithm per file:
  #   1. Strip @qa-review[*]: lines from current source → cur_unanno.
  #   2. Walk snapshot file; group consecutive @qa-review[*]: lines into "annotation
  #      blocks", each with an "anchor" = the first non-annotation line below it.
  #   3. For each block, search cur_unanno for the line with longest common prefix
  #      to the anchor. If best LCP >= threshold → place block above that line.
  #      Otherwise → DROP (anchor disappeared / was renamed beyond recognition).
  #   4. Body comparison: the BODY_LINES lines after the anchor in snapshot must
  #      match the BODY_LINES lines after the matched position in current. Any
  #      mismatch → mark all annotations in the block as @qa-review-stale: instead
  #      of @qa-review:.

  local snap_rel="$1"
  local snap_abs="$SNAP_DIR/$snap_rel"
  local current
  current="$(locate_current_path "$snap_rel")"
  if [ -z "$current" ]; then
    files_unlocatable=$(( files_unlocatable + 1 ))
    printf 'UNLOC\t%s\n' "$snap_rel" >> "$RECORDS_LOG"
    return
  fi
  files_processed=$(( files_processed + 1 ))

  if cmp -s "$snap_abs" "$current"; then
    return
  fi

  local cur_unanno; cur_unanno="$(mktemp)"
  grep -vE "$ANNO_REGEX" "$current" > "$cur_unanno" || true

  local records; records="$(mktemp)"
  local migrated; migrated="$(mktemp)"

  # NOTE: awk regex literals can't share the shell ANNO_REGEX (backslashes get
  # unescaped when passed via -v). For detecting annotation lines INSIDE awk we
  # use a simpler check: presence of @qa-review<word>: anywhere in the line.
  # The snapshot was written by find-bugs / snapshot.sh so we trust its format.
  awk -v body_lines=4 \
      -v lcp_min=10 \
      -v snap_rel="$snap_rel" \
      -v snap_abs_file="$snap_abs" \
      -v cur_unanno_file="$cur_unanno" \
      -v migrated_file="$migrated" \
      -v records_file="$records" '
    function is_anno(line) { return (line ~ /@qa-review[A-Za-z0-9_-]*:/) }
    # Remap inner Lnn / line nn / Line nn citations by adding offset.
    # Token must be preceded by a non-word character (or start of line, simulated
    # by prepending a sentinel space). We process the line iteratively.
    function remap_line_refs(line, offset,    out, rest, t, num, new_num, new_t, prefix_char) {
      out = ""
      rest = " " line
      while (match(rest, /[^A-Za-z0-9_]L[0-9]+|[^A-Za-z0-9_]line [0-9]+|[^A-Za-z0-9_]Line [0-9]+/)) {
        prefix_char = substr(rest, RSTART, 1)
        t = substr(rest, RSTART + 1, RLENGTH - 1)
        num = t
        sub(/^L/, "", num); sub(/^line /, "", num); sub(/^Line /, "", num)
        new_num = num + offset
        if (new_num < 1) new_num = num   # do not produce nonsensical line refs
        if (t ~ /^L/)        new_t = "L"    new_num
        else if (t ~ /^line /) new_t = "line " new_num
        else                   new_t = "Line " new_num
        out = out substr(rest, 1, RSTART - 1) prefix_char new_t
        rest = substr(rest, RSTART + RLENGTH)
      }
      out = out rest
      if (substr(out, 1, 1) == " ") out = substr(out, 2)
      return out
    }
    function lcp(a, b,    i, na, nb, lim) {
      na = length(a); nb = length(b)
      lim = (na < nb) ? na : nb
      for (i = 1; i <= lim; i++) {
        if (substr(a, i, 1) != substr(b, i, 1)) return i - 1
      }
      return lim
    }
    function abs_int(x) { return (x < 0) ? -x : x }
    BEGIN {
      # Read cur_unanno
      n_cur = 0
      while ((getline ln < cur_unanno_file) > 0) {
        n_cur++; cur[n_cur] = ln
      }
      close(cur_unanno_file)

      # Read snapshot
      n_snap = 0
      while ((getline ln < snap_abs_file) > 0) {
        n_snap++; snap[n_snap] = ln
      }
      close(snap_abs_file)

      # Identify annotation blocks: consecutive @qa-review[*]: lines followed by an anchor line.
      n_blocks = 0
      blk_start = 0
      for (i = 1; i <= n_snap; i++) {
        if (is_anno(snap[i])) {
          if (blk_start == 0) blk_start = i
        } else {
          if (blk_start > 0) {
            n_blocks++
            B_start[n_blocks]  = blk_start
            B_end[n_blocks]    = i - 1
            B_anchor[n_blocks] = i
            blk_start = 0
          }
        }
      }
      # EOF-trailing block (annotations with no following non-annotation line) → drop them all
      if (blk_start > 0) {
        for (k = blk_start; k <= n_snap; k++) {
          if (is_anno(snap[k])) {
            printf "DROP\t%s\t%d\t%s\n", snap_rel, blk_start, snap[k] >> records_file
          }
        }
      }

      # Decide placement per block
      for (b = 1; b <= n_blocks; b++) {
        anchor_text = snap[B_anchor[b]]
        snap_line   = B_anchor[b]
        anchor_len  = length(anchor_text)
        # Threshold scales: short anchors require shorter LCP, long anchors require lcp_min
        threshold   = (anchor_len < lcp_min * 2) ? int(anchor_len / 2) : lcp_min
        if (threshold < 1) threshold = 1

        # Find best LCP match in cur (ties broken by closeness to original line number)
        best_score = -1
        best_line  = 0
        for (i = 1; i <= n_cur; i++) {
          s = lcp(anchor_text, cur[i])
          if (s > best_score) {
            best_score = s; best_line = i
          } else if (s == best_score && best_line > 0) {
            if (abs_int(snap_line - i) < abs_int(snap_line - best_line)) {
              best_line = i
            }
          }
        }

        if (best_score < threshold) {
          # DROP — anchor has no acceptable home in current
          for (k = B_start[b]; k <= B_end[b]; k++) {
            printf "DROP\t%s\t%d\t%s\n", snap_rel, B_anchor[b], snap[k] >> records_file
          }
          continue
        }

        # Body comparison: snap lines after anchor vs cur lines after best
        is_stale = 0
        # If the anchor itself was inexact (LCP < anchor_len), that already counts as stale.
        if (best_score < anchor_len) is_stale = 1
        for (i = 1; i <= body_lines && is_stale == 0; i++) {
          ss = (snap_line + i <= n_snap) ? snap[snap_line + i] : ""
          cs = (best_line + i <= n_cur)  ? cur[best_line + i]  : ""
          if (ss != cs) is_stale = 1
        }

        # Build annotation lines, applying stale rewrite and inner L-num remap.
        offset = best_line - snap_line
        for (k = B_start[b]; k <= B_end[b]; k++) {
          ln = snap[k]
          if (is_stale) sub(/@qa-review:/, "@qa-review-stale:", ln)
          if (offset != 0) ln = remap_line_refs(ln, offset)
          P[best_line] = (best_line in P) ? P[best_line] "\n" ln : ln
        }

        if (is_stale) {
          printf "STALE\t%s\t%d\t%d\n", snap_rel, snap_line, best_line >> records_file
        } else {
          printf "CLEAN\t%s\t%d\t%d\n", snap_rel, snap_line, best_line >> records_file
        }
      }

      # Emit migrated file: cur_unanno with placements inserted ABOVE their target lines
      for (i = 1; i <= n_cur; i++) {
        if (i in P) print P[i] > migrated_file
        print cur[i] > migrated_file
      }
      close(migrated_file)
    }
  ' </dev/null

  # Roll up the records into counters.
  # NOTE: `grep -c` exits 1 when count is 0 — don't fall through to `|| echo 0`
  # (that would emit two lines). Use a single grep with `|| true` and a trailing
  # `head -1` to keep the value single-line.
  local n_clean n_stale n_drop
  n_clean="$(grep -c '^CLEAN' "$records" 2>/dev/null | head -1 || true)"
  n_stale="$(grep -c '^STALE' "$records" 2>/dev/null | head -1 || true)"
  # DROP records are one-per-line; group by (snap_rel, anchor_line) so a multi-line
  # annotation block counts as 1 dropped annotation, not N.
  n_drop="$(awk '$1=="DROP"{print $2"\t"$3}' "$records" 2>/dev/null | sort -u | wc -l | tr -d ' ')"
  annotations_clean=$(( annotations_clean + ${n_clean:-0} ))
  annotations_stale=$(( annotations_stale + ${n_stale:-0} ))
  annotations_dropped=$(( annotations_dropped + ${n_drop:-0} ))

  # Aggregate this file's records into the global log (for report writing)
  if [ -s "$records" ]; then
    cat "$records" >> "$RECORDS_LOG"
  fi

  if [ -s "$migrated" ]; then
    mv "$migrated" "$current"
  fi

  rm -f "$cur_unanno" "$records" "$migrated"
}

write_report() {
  # Generate an ephemeral drop/stale report in a temp file (NOT under .qa/) only if
  # there is something to report. The chosen snapshot is still intact on disk, so
  # AI triage (SKILL.md Step 4) reads code context straight from $SNAP_DIR — this
  # report just enumerates what was dropped / went stale / could not be located.
  # Sets report_summary_line for the end-of-run summary.
  if [ "$annotations_stale" -eq 0 ] && [ "$annotations_dropped" -eq 0 ] && [ "$files_unlocatable" -eq 0 ]; then
    report_summary_line="  report:                   none — clean run"
    return
  fi
  local report; report="$(mktemp "${TMPDIR:-/tmp}/qa-migration-report.XXXXXX")"
  local iso; iso="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  local head_before head_after manifest_created branch
  head_before="$(manifest_git_head "$MANIFEST")"
  if [ -z "$head_before" ]; then head_before="unknown"; fi
  if [ "$HAS_GIT" -eq 1 ]; then
    head_after="$(git rev-parse HEAD 2>/dev/null || echo uncommitted)"
  else
    head_after="uncommitted"
  fi
  manifest_created="$(manifest_field "$MANIFEST" created_at)"
  if [ -z "$manifest_created" ]; then manifest_created="unknown"; fi
  branch="$(manifest_field "$MANIFEST" branch)"
  if [ -z "$branch" ]; then branch="unknown"; fi

  {
    printf -- '---\n'
    printf 'snapshot_id: %s\n' "$SNAP_ID"
    printf 'snapshot_dir: %s\n' "$SNAP_DIR"
    printf 'created_at: %s\n' "$iso"
    printf 'snapshot_branch: %s\n' "$branch"
    printf 'git_head_before: %s\n' "$head_before"
    printf 'git_head_after: %s\n' "$head_after"
    printf 'snapshot_manifest_created_at: %s\n' "$manifest_created"
    printf 'counts:\n'
    printf '  files_processed: %s\n' "$files_processed"
    printf '  files_unlocatable: %s\n' "$files_unlocatable"
    printf '  annotations_clean: %s\n' "$annotations_clean"
    printf '  annotations_stale: %s\n' "$annotations_stale"
    printf '  annotations_dropped: %s\n' "$annotations_dropped"
    printf -- '---\n\n'

    # Dropped annotations — group by (snap_rel, anchor_line)
    if grep -q '^DROP' "$RECORDS_LOG" 2>/dev/null; then
      printf '## Dropped annotations\n\n'
      awk -F'\t' '$1=="DROP" { print $2 "\t" $3 }' "$RECORDS_LOG" | sort -u | while IFS=$'\t' read -r snap_rel anchor_line; do
        printf '### %s — original anchor at L%s in snapshot\n\n' "$snap_rel" "$anchor_line"
        printf '```\n'
        awk -F'\t' -v sr="$snap_rel" -v al="$anchor_line" \
          '$1=="DROP" && $2==sr && $3==al { print $4 }' "$RECORDS_LOG"
        printf '```\n\n'
        # Snapshot code context around the old anchor. The snapshot persists, so this
        # is a convenience copy; triage may also read $SNAP_DIR/<snap_rel> directly.
        if [ -f "$SNAP_DIR/$snap_rel" ]; then
          printf 'Snapshot context:\n\n```\n'
          awk -v a="$anchor_line" 'NR >= a-8 && NR <= a+6 { printf "%5d  %s\n", NR, $0 }' "$SNAP_DIR/$snap_rel"
          printf '```\n\n'
        fi
      done
    fi

    # Stale annotations
    if grep -q '^STALE' "$RECORDS_LOG" 2>/dev/null; then
      printf '## Stale annotations\n\n'
      awk -F'\t' '$1=="STALE" { printf "- `%s` snapshot L%s → current L%s\n", $2, $3, $4 }' "$RECORDS_LOG"
      printf '\n'
    fi

    # Files that could not be located
    if grep -q '^UNLOC' "$RECORDS_LOG" 2>/dev/null; then
      printf '## Files that could not be located\n\n'
      awk -F'\t' '$1=="UNLOC" { printf "- `%s` — not found in current source and no rename detected\n", $2 }' "$RECORDS_LOG"
      printf '\n'
      awk -F'\t' '$1=="UNLOC" { print $2 }' "$RECORDS_LOG" | while IFS= read -r snap_rel; do
        [ -f "$SNAP_DIR/$snap_rel" ] || continue
        printf '### %s — annotations from snapshot\n\n```\n' "$snap_rel"
        grep -nE -A 2 "$ANNO_REGEX" "$SNAP_DIR/$snap_rel" || true
        printf '```\n\n'
      done
    fi
  } > "$report"

  report_summary_line="  report:                   $report"
}

while IFS= read -r f; do
  [ -z "$f" ] && continue
  migrate_file "$f"
done < <(manifest_files "$MANIFEST")

snapshot_file_count="$(manifest_files "$MANIFEST" | grep -c .)"
report_summary_line=""
write_report

# --- Summary ---
# NOTE: migrate.sh does NOT refresh or create a snapshot. The chosen snapshot is
# left intact, and only qa-find-bugs creates snapshots.
echo "qa-migrate-annotations done"
echo "  snapshot applied:         $SNAP_ID"
echo "  files in snapshot:        $snapshot_file_count"
echo "  files unlocatable:        $files_unlocatable"
echo "  annotations migrated:     $annotations_clean clean + $annotations_stale stale"
echo "  annotations dropped:      $annotations_dropped"
echo "$report_summary_line"
exit 0
