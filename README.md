# QA Skills

Claude Code skills for exploring, testing, and auditing software projects.

## Skills

| Skill | Purpose |
|---|---|
| **bounty-setup-project** | Bootstrap a local audit project from an Immunefi audit-competition URL — downloads in-scope source at the pinned commit and writes a README with contest details. |
| **qa-explore** | Explore a project's toolchain, architecture, and conventions. Creates a `.qa/` knowledge base. Run this first. |
| **qa-find-bugs** | Deep code review and bug hunting with POC verification. Supports Solidity, Solana, Sui, and generic codebases. |
| **qa-write-tests** | Design and write tests with human-approved test plans. |

## Usage

```
/qa-explore    # Run first on any new project
/qa-find-bugs  # Find and prove bugs
/qa-write-tests # Write tests with a plan
```

`qa-find-bugs` and `qa-write-tests` require `qa-explore` to have been run first.
