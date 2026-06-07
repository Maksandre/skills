# QA Skills

Claude Code skills and a plugin for exploring, testing, and auditing software projects.

## `qa` plugin

A Claude Code plugin at `plugins/qa/` bundling three orchestrator skills and the subagents they dispatch. Each skill is an orchestrator — it spawns specialized agents with fresh context and coordinates results, rather than reading code itself.

| Skill | Purpose |
|---|---|
| **onboarding** | Explore a project's toolchain, architecture, product, dependencies, and testing conventions. Creates a `.qa/` knowledge base. Run this first. |
| **find-bugs** | Deep code review and bug hunting with POC verification. Pipeline: explorer → bug-finder → complex-bug correlator → poc-writer → investigator. Supports Solidity, Solana, Sui, and generic codebases. |
| **write-tests** | Design and write tests with a human-approved test plan, then validate and refactor. |

`find-bugs` and `write-tests` require `onboarding` to have been run first (they read `.qa/knowledge/`).

### Layout

```
plugins/qa/
├── .claude-plugin/plugin.json
├── skills/
│   ├── onboarding/   SKILL.md + scripts/init.sh
│   ├── find-bugs/    SKILL.md + scripts/ (preflight, query-issues, migrate-issues) + references/
│   └── write-tests/  SKILL.md
└── agents/           subagents + per-language references (solidity, solana, sui, generic)
```

### Usage

Once the plugin is installed in Claude Code, invoke the skills by name:

```
/onboarding    # first run on any new project
/find-bugs     # find and prove bugs (optionally pass a scope: /find-bugs in /src/foo.sol)
/write-tests   # design a plan, then write and validate tests
```

## Standalone skills

| Skill | Purpose |
|---|---|
| **bounty-setup-project** | Bootstrap a local audit project from an Immunefi audit-competition URL — downloads in-scope source at the pinned commit and writes a README with contest details. |
| **bounty-format-report** | Format final bug findings into a bounty submission. |
