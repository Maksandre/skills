# Keywords

Every instruction in the qa-* skills (onboarding, find-bugs, write-tests) is tagged with one of these keywords. Obey them literally — they are the contract between the skill and the user.

- **MUST** — mandatory. If it cannot be completed, report the error and **STOP**.
- **MUST NOT** — prohibited. If it occurs, report the error and **STOP**.
- **SHOULD** — recommended. If it cannot be completed, report a warning and continue.
- **MAY** — optional. Doing it or not doing it are both acceptable outcomes; choose based on context.
- **STOP** — immediately halt the workflow and report the reason to the user.
- **LOOP** — repeat the referenced steps until the exit condition is met.
- **LOOP EXIT** — the condition that causes the loop to exit.
- **VERIFY** — a checklist of conditions. You **MUST NOT** proceed to the next step until every condition is satisfied. If any condition cannot be satisfied, create a human ticket at `.qa/tickets/human-<timestamp>.md` describing the blocker and **STOP**.
- **WAIT** — block until the named event happens (an agent completes, or the user approves). Do not proceed until it does.
- **PARALLEL** — spawn agents concurrently. Two patterns are used; each step says which it means:
  - *background sliding-window* — dispatch with `run_in_background: true` up to a concurrency cap, replenishing as agents return (e.g. find-bugs Step 2 bug-finders).
  - *bounded batch* — spawn a fixed-size batch and **WAIT** for the whole batch before the next (e.g. find-bugs Step 4 poc-writers, write-tests Step 3 designers).
