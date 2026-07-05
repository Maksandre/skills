# Updating the Issue File

When your POC run finishes, update the issue file at the path you parsed from the invocation prompt — both its contents **and** (if necessary) its location.

## 1. Edit frontmatter and body

YAML frontmatter:

- If reproduced: `status: reproduced`, `poc:` list of test file paths (in the project codebase, not under `.qa/`), `poc-level: 1|2` (the highest level you have a GREEN test file for — L1 = bug exists, L2 = impact proven; see `${CLAUDE_PLUGIN_ROOT}/agents/poc-writer.md` for what each level means), `reasoning`, `updated`.
- If can't reproduce: `status: can't-reproduce`, `reasoning` (what was tried at each level), `updated`. Omit `poc-level:` — nothing was proven.
- If you were in `shared` Execution mode and reproduction requires a global runtime mutation (migration, upgrade, global-param change, halt/restart): set `runtime_exclusive: true`, keep `status: suspected` (do **not** mark `reproduced`), record the L1/L2 progress and the wall you hit in the POC section, and leave the file in place. The orchestrator re-dispatches it alone in `exclusive` mode. See `${CLAUDE_PLUGIN_ROOT}/agents/poc-writer.md` → **Execution mode**.
- If your POC work revealed the severity is wrong (e.g. bug-finder marked it `medium` but the Level 2 impact proof showed it's `high`), update `severity:` to the corrected value and justify the change in `reasoning`.

**Severity is your hypothesis; likelihood and CVSS are the assessor's.** Set `severity:` to your best read of impact and correct it if the climb proves it wrong. The Step 5 assessor owns the final verdict and adds `likelihood:` and `cvss:`, and may downgrade `poc-level:` if your L2 didn't actually drive the bug through the real safeguard chain. Record what you genuinely reached and let the assessor validate.

Append a `## POC` section to the markdown body using the format in SKILL.md.

## 2. Move the file if severity or status requires it

Issue files live in severity-based subdirectories (`.qa/issues/critical/`, `high/`, `medium/`, `low/`, `invalid/`). After editing, move the file if **either** is true:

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
