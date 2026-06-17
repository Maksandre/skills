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
- **PARALLEL** — spawn agents concurrently, **all in the foreground** (never `run_in_background`). The pattern is a *bounded foreground batch*: in a single message spawn a batch of up to the concurrency cap, **WAIT** for the whole batch to return, then spawn the next batch (e.g. find-bugs Step 2 bug-finders, Step 4 poc-writers, write-tests Step 3 designers). The batch advances only as fast as its slowest member; there is no 1-for-1 replenishment.
