---
name: project-constitution
description: Create or edit a project's constitution with operator review. Use to draft constitution.md, add, change, merge or retire project principles, resolve conflicting rules, review proposed amendments, or connect the constitution to AGENTS.md. Skip when the task only requires applying existing rules.
---

# Project constitution

Maintain the project's `constitution.md` and one instruction in root `AGENTS.md`. **Write the draft or proposed amendments before interviewing the operator.** Request review of the actual text and wait for explicit approval before adopting it.

## Read the project

Use the project the operator identified. If unclear, use the current repository root when unambiguous. Resolve a genuinely ambiguous target before writing. Load applicable instructions first. Look for an existing constitution, including case variants, other locations, or an authoritative external source. Respect its amendment process. Avoid creating a competing authority.

Read enough evidence to understand who uses the project, what it promises, and how it can fail. Prefer the product description, user workflows, accepted decisions, tests, and examples of past corrections. Distinguish commitments from incidental behavior, implementation choices and known defects. Use the project's documentation language for the files and the operator's language for the conversation.

Choose the mode from the request and existing files. Create when there is no constitution. Edit when one exists, even if the request says “create”. Continue a pending review from the latest draft. If asked to edit a missing document, locate the original or ask for it before inventing a replacement.

## Create a constitution

Infer useful principles from the evidence **and your own informed expectations**. In a sparse project, propose a small coherent starting point and make uncertainty visible. Avoid an empty outline or a questionnaire in place of the draft. Never invent stakeholder decisions, legal duties, metrics, or citations.

- For a new document, use a project-specific title, **Draft — awaiting operator review**, a short purpose and scope, and numbered sections with stable principle IDs such as `2.1`. Mark inferred rules inline as **Proposed**. Briefly identify the basis for consequential assumptions and the decision they affect. Use relative links for real sources when helpful.
- Organize principles around the project's users and outcomes. Consider what enters the project, what must be handled, how to judge quality, what users receive, what must remain trustworthy, and what resource or predictability promises matter. Keep only relevant sections. Include tradeoffs the operator must settle.
- Write each rule so someone can recognize a violation and show evidence of compliance. For example, “After a failed import, users can reopen the previous collection intact. Verify with a malformed file.” Keep current architecture replaceable unless a genuine obligation requires it.
- Explain how the people or agents doing the work use the IDs in design, implementation, verification and review. Cover conflicts, who can approve amendments, and how to verify adherence. Treat unknown governance as a proposal.

## Edit a constitution

1. Read the current text, approval status, pending amendments and operator edits. Find related principles and references. Limit changes to the request and necessary consistency fixes. For an open-ended revision, propose the highest-impact gaps or contradictions first.
2. Revise unapproved draft passages in place. For effective rules, preserve the current text until approval. Put proposed amendments in a separate nonbinding section or use the project's required review mechanism. If status is unclear, preserve the existing text and flag the uncertainty.
3. Give each amendment a target ID, the proposed wording or retirement, and a reason. Keep IDs stable for edits. Assign fresh IDs to new principles. For merges or removals, identify affected references and the replacement, if any. Never reassign a retired ID to a different principle.
4. Show the operator a concise comparison of current rule, proposed change and practical consequence. Ask for review of the changed points only. On approval, integrate accepted changes once, update affected references within scope and retain unrelated text and pending proposals. Flag any references outside the editable scope.

## Link the constitution

Create root `AGENTS.md` if absent. Otherwise edit the relevant passage in place, preserving unrelated instructions, links, formatting and project conventions. Reuse an equivalent existing directive. Do not copy the principles into this file. Adapt this instruction to the project and its language.

> Read [the project constitution](./constitution.md) before working on this project. Follow its approved principles throughout the work and check the result against the relevant IDs before handoff. Flag conflicts and describe their impact before proceeding with the affected change. Pending proposals do not override existing obligations.

If the project already uses a different authoritative constitution, use the root file as a reference to it and a place for review proposals only where permitted. Do not silently relocate, override or duplicate protected text. If even a reference is prohibited, explain the conflict and draft the permissible proposal for review without changing the existing authority.

## Interview and review

After saving the draft and checking both files, link them in the conversation. Summarize the most consequential assumptions and **explicitly ask the operator to review the draft**. Ask a small batch of specific questions tied to principle IDs. Prioritize decisions that change acceptable outcomes, resolve conflicts or distinguish a hard guarantee from an aspiration. Offer a recommendation and its tradeoff when useful. Invite corrections, missing principles and removals. Never ask the operator to restate facts you can verify.

Apply answers to the draft, summarize changes by ID and ask for review of the revised text. Keep unresolved points visible. An answer to one question, silence, or permission to draft is not approval of the document. Stop at a review request while decisions are pending. On resumption, reread the files and continue with outstanding decisions only.

Once the authorized operator explicitly approves the current text, apply the accepted amendments, remove rejected proposals, resolve draft labels and mark the approved scope clearly. Respect partial approvals. Keep anything still pending separate and nonbinding. Preserve stable IDs and never invent an approver or date.

## Verify the handoff

Check the diff, exact filenames, relative links and ID references. Verify there is one effective directive, existing rules remain intact, and a second run would not append duplicate content. Walk through a representative change and a conflicting one to test whether the principles guide decisions. Report the two paths, review status and remaining decisions. Commit or publish project changes only when authorized.
