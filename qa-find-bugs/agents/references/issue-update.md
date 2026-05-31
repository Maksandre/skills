# Updating the Issue File

When your POC run finishes, update the issue file at the path you parsed from the invocation prompt — both its contents **and** (if necessary) its location.

## 1. Edit frontmatter and body

YAML frontmatter:

- If reproduced: `status: reproduced`, `poc:` list of test file paths (in the project codebase, not under `.qa/`), `poc-level: 1|2|3` (the highest escalation level you have a GREEN test file for — see `agents/poc-writer.md` for what each level means), `reasoning`, `updated`.
- If can't reproduce: `status: can't-reproduce`, `reasoning` (what was tried at each level), `updated`. Omit `poc-level:` — nothing was proven.
- If your POC work revealed the severity is wrong (e.g. bug-finder marked it `medium` but Level 3 proved it's `high`), update `severity:` to the corrected value and justify the change in `reasoning`.

The investigator may later downgrade `poc-level:` if it judges that what you called L3 was actually a direct in-process call when the project documents an external-driver setup. That is normal — write down the level you genuinely reached and let the investigator validate.

Append a `## POC` section to the markdown body using the format in SKILL.md.

## 2. Move the file if severity or status requires it

Issue files live in severity-based subdirectories (`.qa/issues/high/`, `medium/`, `low/`, `invalid/`). After editing, move the file if **either** is true:

| Outcome                                       | Destination                            |
|---                                            |---                                     |
| `status: can't-reproduce`                     | `.qa/issues/invalid/<filename>`        |
| `severity:` changed from what bug-finder set  | `.qa/issues/<new-severity>/<filename>` |
| reproduced AND severity unchanged             | leave in place                         |

When moving:

- Use `git mv` if the file is tracked (`git ls-files --error-unmatch <path>`), otherwise plain `mv`.
- Keep the filename intact — only the parent directory changes.
- `mkdir -p` the destination directory first.
- After moving, update **all references** to the old path (e.g. in your POC section links, if you wrote the original path there).

If `status: can't-reproduce` AND severity also changed, the non-reproducible outcome wins: move to `invalid/`, not to the new-severity dir.
