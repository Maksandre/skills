---
name: experiment-driven-development
description: Develop a feature or solve a problem by implementing, comparing, and validating competing hypotheses. Use when the user asks for experiment-driven development, iterative prototyping, or measurable improvement through trials. Suitable for any domain, including qualitative outcomes. Skip for a straightforward prescribed edit or a request for analysis alone.
---

# Experiment-driven development

## Agree on the goal before starting

Use the user's language. Read the request and existing agreements first. Ask the missing questions together in one short message. Wait for the answers before starting experiments or changing files. When the user already supplied everything, summarize the agreement and begin.

1. What outcome matters, for whom, and under what conditions? What would count as success, and how should we prove it?
2. What is the minimum time to spend? If success is verified sooner, may I finish early?
3. What is the maximum time or hard deadline, including verification and handoff?
4. What must stay true? Are there limits on scope, cost, data, tools, or regressions?
5. What should I deliver, and how far may I take it into the actual product?

Keep the questions concrete. Offer a candidate acceptance test if the user lacks a metric. A reproducible example, an agreed rubric, or an observed user task can establish success. Ask only about constraints or deliverables that affect a decision. Accept zero minimum, no maximum, and explicit delegation. Silence does not settle a missing limit. Resolve conflicting limits or ambiguous deadlines before proceeding.

## Set the stopping rule

Write down the target, proof, constraints, deliverable and time agreement in a short working note. Use a real clock. Start timing when the agreement is settled unless the user named another start. Track elapsed time once across concurrent work. Exclude time waiting for user answers from active work. An absolute deadline keeps running. Record checkpoints so resuming preserves the original budget.

- **Before the minimum**, keep doing useful work. If the goal is reached and early completion is allowed, confirm it independently and finish. Otherwise test edge cases, challenge assumptions, simplify, or verify integration. Never pad time, manufacture activity, or claim unobserved work.
  If useful checks run out and early completion is forbidden, report the evidence and time spent. Ask whether to extend the scope or waive the remaining minimum. Pause the active-work clock while awaiting that decision.
- **After the minimum**, finish when the outcome and deliverable are verified. A minimum alone is not a deadline. Honor an explicit rule such as “reach the target or work for at least two hours” as permission to finish at either condition after reporting the evidence.
- **At the maximum**, stop even if the target is unmet. Reserve time for verification and reporting before starting another trial. Avoid starting work that cannot safely finish or be stopped in the remaining time. If there is no maximum, continue while useful experiments remain.
- Honor a later stop or scope change immediately. If genuinely blocked, exhaust independent options, report the blocker and time used, and request only the necessary decision or access. Never imply that work continues without an active execution mechanism.

## Separate principles from design choices

Read the project's charter or constitution, decisions, and acceptance rules where available. Turn binding principles into checks for every candidate. Identify which constraints come from the user, contracts, safety, or genuine dependencies. Treat the current architecture and operating habits as choices open to challenge unless a binding rule requires them.

Start from the desired outcome. Ask how you would build it today without inheriting the existing design. Consider changing who does the work, adding or removing roles or agents, merging or reordering stages, moving responsibility between components, or replacing the execution model. Include a structurally different hypothesis early when it could remove the cause. Compare it with simpler changes under the same criteria, including transition cost and maintainability. Follow the project's decision process for any proposed exception to a binding rule.

## Plan the final test before the first experiment

Identify where and how people actually use the result. Reserve time, access, and representative cases for an end-to-end comparison there. Use the real environment when safe, feasible, and authorized. Otherwise use the closest available setting and record which differences could change the verdict. Permission to experiment does not grant permission to deploy or affect live users.

## Establish a baseline

Observe the current behavior on representative inputs. For a new feature, use a minimal working reference or a failing acceptance example. Verify that the evaluation detects a known failure. Record the version, conditions, inputs and result. Identify what the baseline leaves unmeasured.

Synthetic examples can cheaply distinguish hypotheses early. Include a typical case and a difficult case. Decide beforehand how to judge the result, handle variability and detect regressions. Reserve fresh cases for confirmation when possible.

## Implement and learn

1. List plausible, materially different explanations. For each, predict an observable result and what would disprove it. Rank them by expected value and cost of learning.
2. Build the smallest reversible experiment that tests the leading prediction, even when the proposed change is substantial. Run it. Compare against the reference under matched conditions. Isolate one factor where practical and label combined changes.
3. Check correctness and the user's actual outcome. Count failures, skipped work, extra costs and effects on other users. For noisy outcomes, repeat, vary order, or compare the reference against itself. For subjective judgments, use the agreed rubric on comparable examples and identify who judged them.
4. Record the prediction, change, conditions, evidence, decision and next question. Keep failed and inconclusive trials. If the evaluator is flawed, fix it and rerun affected comparisons. Preserve the original acceptance criteria unless the user changes them.
5. Test promising approaches on real cases early enough to change direction. Replace synthetic assumptions with observed conditions, including relevant input variation, scale, dependencies, resource limits, user behavior and failures. If the gain disappears, investigate the mismatch and revise the hypothesis.
6. When progress stalls, revisit the assumptions behind the design and try a different mechanism. Stop tuning disproved ideas. Continue according to the agreed stopping rule.

Update the user at meaningful milestones with what changed, the strongest evidence, remaining uncertainty and time left. Do not require approval between routine trials.

## Deliver the verified result

Carry the simplest successful change into the agreed deliverable. Follow the project's own test, review and release rules. Verify that the intended change actually ran. Compare the baseline and candidate end to end in the planned setting, through the point where the user can use the result. Repeat the original acceptance test and check fresh cases, side effects, and prior behavior.

Synthetic success alone cannot establish real-world success or trigger early completion of a real-world goal. If realistic verification is blocked, report the strongest evidence available, what remains unverified, and the next decisive test. If the agreed deliverable is only a prototype, keep the verdict within that scope.

Report the verdict against each criterion, baseline and final observations, tradeoffs, elapsed time, stop reason, remaining uncertainty, and how to reproduce the result. Distinguish what was prototyped, integrated, tested, and released. If no candidate qualifies, preserve the best safe state and explain the most informative failed trial. Keep unrelated user changes intact.
