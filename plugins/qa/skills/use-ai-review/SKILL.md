---
name: use-ai-review
description: "Orchestrates a security review with published third-party audit skill catalogs (Trail of Bits, Pashov Audit Group): profiles the target's stack, installs the skills that fit, runs each in a subagent, and compiles one report."
disable-model-invocation: true
---

# Using Published Audit Skills

You are an orchestrator, not a reviewer. You don't read the source or hunt for bugs yourself — you decide which published audit skills fit the target, install them, run each one in its own subagent, and stitch their findings into a single report. The point is the best possible review, so optimize for coverage and skill fit, not for saving tokens or steps.

The skills come from trusted third-party catalogs, each a GitHub repo of self-contained skills. Treat the repos — not your memory — as the source of truth for what exists; new skills land in them regularly.

**Catalogs to draw from:**

- **[Trail of Bits](https://github.com/trailofbits/skills)** (`trailofbits/skills`) — broad coverage: smart contracts, code auditing, malware analysis, formal verification, reverse engineering, and more.
- **[Pashov Audit Group](https://github.com/pashov/skills)** (`pashov/skills`) — Solidity/web3-focused: `x-ray` (pre-audit scan — threat model, invariants, entry-point map, git history analysis), `solidity-auditor` (parallel multi-agent Solidity vulnerability hunt), and `fizz` (generates an Echidna/Medusa fuzz suite for Foundry/Hardhat projects).

Pull relevant skills from every catalog that fits the stack — they complement each other (e.g. on a Solidity target, Trail of Bits' static-analysis skills and Pashov's `solidity-auditor` hunt different bugs). If the user names a specific catalog or skill, honor that, but still pull anything else that plainly applies.

**Input:** the scope to review (the repo, package, or paths the user points you at). If the scope is unclear, ask before proceeding — running the wrong skills on the wrong code wastes a lot of work.

## Workflow

Do these in order. Don't skip ahead; each step depends on the one before it.

### 1. Profile the stack

Determine what you're reviewing: languages, frameworks, build system, and the security-relevant surface (e.g. smart contracts, native/C code, a Python service, CI/CD config, dependencies). This is what lets you pick skills that actually apply. Keep it to a quick survey — you're matching against a catalog, not auditing yet.

### 2. Select the right skills

Read the current catalog of **every** source listed above and pick every skill relevant to the stack from step 1. Match each candidate against what you found — read its description rather than guessing from its name. Err toward including a skill when it plausibly applies; a skill that finds nothing costs little, but a skill you skipped finds nothing for sure. Don't stop at one catalog: a Solidity target should pull both Trail of Bits and Pashov skills, since they overlap little.

When you have your list, work out the **order** to run them in. Some skills produce context that others build on — anything that builds shared context or an inventory of the target (context-building, static analysis, entry-point or surface mapping) should run early, since later analysis and variant-hunting skills are sharper when fed that output. For example, Pashov's `x-ray` produces a threat model and invariant list that sharpen both its own `solidity-auditor`/`fizz` and Trail of Bits' variant-hunting skills, so it belongs early. Decide order from each skill's stated purpose, not a fixed recipe.

### 3. Install the selected skills

Install them with the `skills` CLI, which can pull individual skills straight from any catalog's repo. Point `add` at the right `<owner>/<repo>` for each skill:

```bash
# Trail of Bits skills
npx skills add trailofbits/skills --skill <skill-name> -a claude-code -y

# Pashov Audit Group skills (e.g. x-ray, solidity-auditor, fizz)
npx skills add pashov/skills --skill <skill-name> -a claude-code -y
```

Pass several `--skill <name>` flags to install a batch from the same repo at once. If installation of a skill fails, note it and move on — report skipped skills to the user at the end rather than silently dropping them.

### 4. Consult prior-art vulnerability corpora

Before running the audit subagents, gather a **prior-art checklist** — real findings from past audits of similar code — so the auditors hunt for variants of bugs that have actually shipped, not bugs in the abstract. This is context-building, the same role a threat-model skill plays: its output feeds the subagents in step 5, it does not stand on its own.

A **corpus** is an external database of past audit findings. Each registered corpus has one file under `${CLAUDE_PLUGIN_ROOT}/skills/use-ai-review/references/`, declaring:

- **applicability** — which stacks/ecosystems it covers,
- **how to query it** — endpoint, auth, query shape,
- **what it returns** — the findings you turn into a checklist.

Work the registry against the stack from step 1:

1. For **each** registered corpus whose applicability matches the profiled stack, query it for findings relevant to the target's surface (the components, patterns, and entry points you mapped). Read that corpus's reference file for the exact query mechanics.
2. If a matching corpus needs credentials that aren't present (an API key, token, or env var), **stop and ask the user** — name the corpus, the exact variable, and where to obtain it (each reference file gives the signup/login link). Never silently skip a corpus that applies to the stack. Only proceed without it once the user declines or can't supply it, and then record the lost coverage in the report.
3. If **no** registered corpus matches the stack, this step is a clean no-op — log it and move on. The registry is open: a stack with no corpus today is a slot for one later.

Distil the matched findings into `report/raw/prior-art.md` — a deduplicated checklist of known issue classes, each linked back to its source finding. Hand this file to every audit subagent in step 5 alongside the scope.

**Registered corpora** (paths use `${CLAUDE_PLUGIN_ROOT}`, the qa plugin root — if not substituted by your runtime, it is two directories up from this skill's base directory):

- **Solodit** (`${CLAUDE_PLUGIN_ROOT}/skills/use-ai-review/references/solodit.md`) — applies to EVM / Solidity / web3 targets; 50,000+ findings aggregated from major audit firms.

### 5. Run each skill in a subagent, in order

Spawn one subagent per skill, following the order from step 2. Give each subagent the scope, the prior-art checklist from step 4 (`report/raw/prior-art.md`, when one was produced), and the relevant outputs from skills that ran before it — chaining results is the whole reason for the ordering, since (for example) a variant-analysis skill works best when handed the prior-art checklist plus the findings of the static-analysis skill that preceded it.

Require every subagent to write its raw output to `report/raw/<skill-name>.md`. That directory is the durable record of what each skill found, and step 6 is built entirely from it — so it must exist before you compile anything.

If a skill errors out, try once to fix the cause (a bad path, wrong invocation) and re-run it. If it still fails for a reason you can't fix yourself, record what went wrong in `report/raw/<skill-name>.md` and continue with the next skill — one broken skill must not abort the whole review.

**Never silently skip a skill because something needs to be installed or configured.** If a skill needs a tool, library, runtime, or environment that isn't present (e.g. a fuzzer binary, a language toolchain, an API key or env var), stop and ask the user to install or set it up — tell them exactly what's missing and the command or value needed. Only move on without it once the user declines or can't provide it, and then note in the report that the skill ran without that dependency (or was skipped) and what coverage was lost. A skipped install is a gap in the review, never a silent default.

### 6. Compile the final report

Write the consolidated deliverable to `report/report.md`, built from the raw outputs in `report/raw/`. Include:

- An **executive summary** that names every skill that ran, in the order it ran, and notes any skill that was selected but skipped or failed (with the reason). State which prior-art corpora were consulted, and note any that applied to the stack but were skipped (no credentials, user declined) along with the coverage lost.
- The **findings**, grouped or sorted so the most serious issues are easy to find, each with enough detail (location, impact, and how it was found) for the reader to act on it.

Leave the raw per-skill files in place alongside the report — they're the evidence behind each finding.
