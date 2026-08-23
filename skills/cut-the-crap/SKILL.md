---
name: cut-the-crap
description: "Agents write shitty prompts. This skill removes the crap and makes them concise, structured, and straightforward."
---

# Cut the Crap

Read the prompt and understand its meaning. Find:
  1. intent
  2. action order
  3. limits
  4. output needs.

Rewrite the prompt. Keep these four parts. Remove anything extra, unclear, repeated, copied, or not useful.

## Method

1. Use words, phrases, and sentence forms at B1 level or lower in the language of the prompt.
2. Use a clear structure. Split the prompt into sections, points, lists, and tables.
3. Find all repeated instructions. Choose one place for each instruction and remove all other copies.

**Example 1.**

Before:
```
It does **not** tell you which files to read — that is your first task per property (see Review Methodology below).
```

Problem: The method below gives the same instruction. This copy adds nothing.

After: Delete it.


4. Remove extra explanations, details, and examples that add no useful meaning.

**Example 1.**

Before:
```
Do ALL review yourself. You **MUST NOT** use the Agent tool (or any subagent — `Explore`, `general-purpose`, or otherwise) for any purpose: not to read code, not to summarize files, and **not to fetch the contents of your reference files** (a spawned agent has no access to "your" references — it can only guess). Delegation silently hands your analysis to a weaker model and strips it of your context. Use Read, Grep, and Glob directly, with your own eyes, for every step below.
```

Problem: We understand the rule: do the review yourself and do not use agents. The reason does not matter.

After:
```
Do all review yourself. Never use the Agent tool or any subagent for any purpose.
```

**Example 2.**

Before:
```
Your prompt names one **component** from the review coverage matrix. A property is **functionality, not code** — a user scenario, business rule, cross-component flow, system invariant, privileged operation, or boundary behavior. It tells you *what behavior* to validate. It does **not** tell you which files to read
```

Problem: The agent already has the prompt. It can see that the component is "**functionality, not code**" and that it does **not** name files to read. Do not explain this.

After: Delete it.
