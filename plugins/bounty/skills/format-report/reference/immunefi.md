# Immunefi Format

Immunefi is a continuous bug bounty platform, not a time-boxed contest. A report is submitted through the project's bug bounty page on the Immunefi Dashboard and reviewed by the project plus Immunefi mediation. There is no numeric filename convention and no single contest commit: the asset in scope is whatever the program lists (a deployed address, a repo, a commit, or a branch), and severity follows the program's stated classification system.

Produce one self-contained markdown file. The project's reviewer pastes nothing from your machine; they read your report and reproduce it against the in-scope asset. If they cannot, the report is closed.

## Output Format

The Immunefi Dashboard submission has four parts: a **Title**, a **Description** (four subsections), a **Proof of Concept**, and an **Acknowledgment**. Produce one markdown file that mirrors them so each part pastes straight into the form. Severity, the in-scope impact, and the affected asset are dropdown selections in the Dashboard, not body sections — see "Form selections" below.

### Form selections (set in the Dashboard, not in the markdown body)

- **Severity** — pick the level from the program's severity classification (most use the Immunefi Vulnerability Severity Classification System; some pin their own table). Do not inflate. Misrepresenting severity is a platform-rule violation and grounds for action against the reporter.
- **Impact in scope** — select the exact impact from the program's "Impacts in Scope" list that this bug realizes (e.g. `Permanent freezing of funds`, `Direct theft of user funds`, `Protocol insolvency`), using the program's wording. It MUST match the Impact Details subsection. Selecting an impact that does not apply is a rule violation. If the bug maps to no listed impact, it is likely out of scope — say so plainly rather than forcing a fit.
- **Affected asset(s)** — select the exact in-scope asset(s) this report targets (deployed contract address and chain, or repo path and commit). Claiming an asset is in scope when it is not is a rule violation.

### 1. Title

Lead with the vulnerability class and the impact, so the program grasps the basics from the title alone. Pattern: `{vulnerability class} in {location} leads to {impact}`. Examples: `Reentrancy in the withdraw function leads to total loss of funds`; `Lack of access control in the update function leads to griefing`. No severity prefix — severity is its own dropdown.

### 2. Description

Four subsections, in this order. The more accurate detail you give, the faster and more correctly the program assesses the report. Put yourself in the program team's shoes: is the vulnerability and its impact described clearly, accurately, and without unnecessary assumptions?

#### Brief/Intro

One short, concise paragraph: what the problem is, and what the consequences would be if the bug were exploited in production/mainnet.

#### Vulnerability Details

A detailed explanation of the vulnerability itself. Leave out no relevant information. Supply code snippets where they help, without overcrowding the report with unnecessary detail. By the end of this subsection it must be obvious you understand exactly what you are describing and clear that the vulnerability does exist. Reference code with verified remote permalinks (see `links.md` and the remote-verification rule below); walk the reviewer from entry point to the faulty line, and use math notation for any calculation that drives the impact. A concise fix suggestion may be appended here.

#### Impact Details

A detailed breakdown of the possible losses from an exploit, especially funds at risk: amount at risk, scope and duration of any freeze or denial of service, who can trigger it and at what cost. This shows the severity and makes the best case for the correct payout. The impact described MUST be within the program's in-scope impacts and MUST match the impact selected in the form. Attacker economics matter — if no party profits at reasonable cost, severity drops; state that honestly.

#### References

Verified remote permalinks to relevant documentation or code (per `links.md`). Cite nothing that lives only on your machine.

### 3. Proof of Concept

A runnable PoC is crucial — it shows the vulnerability is real. For Solidity smart contracts you may use Immunefi's PoC templates (`immunefi-team/forge-poc-templates`). For standard bug bounty programs every PoC MUST follow the PoC Guidelines and Rules; breaking them can get the report rejected and action taken against the account. See "PoC requirements" and "PoC must be copy-pasteable" below.

If the audit produced several PoC tests for this finding (a minimal proof that the bug exists, a fuller proof of its impact, or several variants), include only the single most significant one — the test that most directly demonstrates the highest-impact, in-scope consequence (the worst realistic outcome: funds drained over a reachability check, permanent freeze over a recoverable revert). Do not dump every test into the report. One decisive PoC reads better and assesses faster than a pile of partial ones; you may note in a single line that other variants exist, but inline only the one that proves the most.

Optionally attach a secret Gist to help the program evaluate the report. A Gist supplements, never replaces, the PoC, and it MUST be secret. The report must still reproduce on its own without it.

### 4. Acknowledgment

End with a one-line confirmation that the report contains a clear, original explanation and a working PoC. New-account submissions without these are routinely flagged as AI-generated or low-quality and rejected. Example: `I confirm that my submission includes a clear, original explanation and a working PoC.`

## PoC requirements

Immunefi's PoC rules are strict and enforced with bans, follow them exactly.

- **Fork the chain locally.** The smart-contract PoC is built by forking mainnet (or the relevant network) with Foundry or Hardhat. Unit-test-only PoCs against mocks are not accepted, the PoC must demonstrate the impact against the real in-scope code in a forked environment.
- **Never touch mainnet or public testnet.** "Testing on mainnet or public testnet is grounds for an immediate and permanent ban." Run the PoC only against a local fork.
- **No-harm / minimally invasive.** A PoC demonstrates the vulnerability, it does not exploit it live. Do not access, disclose, or alter anything beyond what is necessary to prove the bug.
- **Demonstrate the impact, not just the bug.** The PoC must show the claimed impact concretely (e.g. attacker balance up by X, vault permanently unable to pay out), not merely that a line is reachable.
- **Show the profit/effect.** Print before/after state so the reviewer sees the impact without re-deriving it.

### forge-poc-templates

Immunefi maintains Foundry PoC scaffolding at `immunefi-team/forge-poc-templates`. When a Foundry fork PoC fits, prefer this scaffold:

1. Bootstrap from a template branch: `forge init --template immunefi-team/forge-poc-templates --branch [template]`. The available branches are `default` (the base scaffold), `reentrancy`, `flash_loan`, `price_manipulation`, and `sandwich`. Mock and oracle helpers are not separate branches — they ship inside the templates under `src/mocks` and `src/oracle`.
2. Pull interfaces for the in-scope contracts with `cast interface [address]` or `cast etherscan-source [address]`.
3. Write the test under `test/` extending the `PoC` base contract (`src/PoC.sol`); put preconditions in `setUp()` and the exploit in the test function.
4. Apply the `snapshot(address _user, IERC20[] memory _tokens)` modifier to the test function so it prints pre-attack balances, post-attack balances, and profit automatically. Per the templates' docs, a token of `address(0x0)` denotes the chain's native token.
5. Run: `forge test -vv --match-path test/[test_name]`.

Inline the full PoC in the report (every import, helper, constant, the fork URL placeholder, and the exact command and output). The reviewer must reproduce it from the report alone.

## PoC must be copy-pasteable (CRITICAL — apply every time, do not need to be reminded)

The reviewer has ONLY the public in-scope asset (the deployed contract or the public repo at the in-scope commit). They do not have your working copy, any local annotations, or helper files you wrote during the audit. If they cannot reproduce the bug by following the report verbatim, the finding is invalid.

**Mandatory PoC checklist:**

1. **Inline the full test code.** Every import, helper function, constant, fork setup, and assertion the test needs goes inside the report's PoC fenced block. Never write `// ... see local file ...`, never reference functions, structs, or constants you wrote yourself unless you also inline them. Link only to public remote code, never to a local PoC file.

2. **Verify every symbol exists in the public remote** before using it. For each interface, helper, struct, or constant you reference, confirm it exists at the in-scope address/commit on the remote (block explorer source, or `git show <remote-commit>:<path>` against a fetched remote ref). If a symbol exists only on your machine, inline its body or rewrite the PoC against a public alternative.

3. **Pin the in-scope code precisely.** Use the deployed address and chain, or the exact commit the program lists in scope, for both the fork target and every permalink. Verify all references against THAT remote state, not your working tree.

4. **Reproduction steps are a numbered list** starting with bootstrap/clone (and the fork command with the network and block) and ending with the expected output. The reviewer follows it linearly with zero prior context.

5. **Run the PoC at least once before writing the report.** Copy the output verbatim, pass/fail line, printed balances, profit, do not invent or paraphrase.

6. **Avoid name collisions.** If you add a top-level `const` or function to a file, pick a name not already present. When unsure, scope it to a `let`/local binding inside the test.

7. **Self-check before saving.** Ask: "is every identifier in this PoC block defined either in the public in-scope code OR inside the block itself?" If not, fix it before saving the report.

## Verify all line references against the REMOTE, not local (CRITICAL)

Build and verify every code reference, line number, and permalink against the remote in-scope state, never against the local working tree.

The working copy may carry inserted review-annotation comments that shift line numbers, so a line you read locally will not match the line a reviewer sees, and a permalink built from a local line number points at the wrong code. The fix:

1. Identify every `file:line` reference in the finding.
2. Fetch the pristine in-scope remote and resolve its commit:
   ```bash
   git fetch origin
   git rev-parse origin/<in-scope-branch>   # or use the exact commit the program lists in scope
   ```
   Use the program's in-scope commit when it pins one; otherwise use the tip of the in-scope remote branch. Never use a local commit or branch that may carry annotations.
3. Verify each line against the remote commit, not the working tree:
   ```bash
   git show <remote-commit>:<path> | sed -n '<line>p'
   ```
4. Build permalinks from the remote, derived from `git remote get-url origin` (convert SSH to HTTPS):
   ```
   https://github.com/<owner>/<repo>/blob/<remote-commit>/<path>#L<line>
   ```
   Use `#L<start>-L<end>` for ranges.
5. If a local line number does not match the remote at that commit, the local file drifted (annotations or edits), recompute the line from the remote content and use that.

For deployed-only assets with no public repo, anchor references to the verified on-chain source on the block explorer at the in-scope address and chain.

See `links.md` for the shared link-verification procedure.

## Responsible Publication

What you may publish about a paid report is set by the program's Responsible Publication category, not by you. Respect it.

- **Category 1:** payout amount, severity, and project name may be published immediately; full details once the report is paid and fixed or closed.
- **Category 2:** payout amount and severity may be published immediately; to name the project or write up the bug you must give the project a 21-day review period first.
- **Category 3:** only severity may be published immediately; the project's explicit permission (via the Dashboard) is required to publish the payout amount, project name, or any write-up.

Programs without an explicit Responsible Publication designation fall under legacy disclosure rules. When in doubt, do not publish. Publicly disclosing a bug before it is resolved, or outside the applicable category, can forfeit the reward and lead to a ban.

## Submission rules (Immunefi platform)

- Submit only through the Immunefi Dashboard for the program, in English, as substantially your own work.
- No placeholder or spam reports: vague title, few details, no reproducible steps, all rejected.
- No AI-generated or scanner output that lacks the concrete impact and reproduction the program requires. A report that asserts a vulnerability without demonstrating its impact is rejected.
- Do not misrepresent severity, impact, or which asset is in scope.
- Do not report already-publicly-disclosed bugs, and do not split one bug into duplicate reports to farm extra rewards.
- Provide authentic KYC when the program requires it for payment.

## Rules (formatting)

- All four form parts must be present: Title, Description (Brief/Intro, Vulnerability Details, Impact Details, References), Proof of Concept, and the Acknowledgment line.
- All code references in Vulnerability Details and References are markdown permalinks verified against the remote (see `links.md` and the remote-verification rule above).
- Every code block has an explicit language tag. No bare ``` blocks.
- All file paths in prose are relative to the repo root of the in-scope asset.
- No emojis, no em-dashes, no arrows or other non-keyboard unicode.
- Bold sparingly, only for genuinely load-bearing terms. Do not bold-prefix every list item.
- Reference only code and material that exists on the public remote in scope. Do not name, quote, or rely on any local-only file, directory, or note, the reviewer cannot see it and it does not belong in the report.
- **Never leak internal audit vocabulary (HARD BAN).** `L1`, `L2`, "test layer", `.qa`, "target"/"target group", `@qa-review`/"annotation", internal agent names, internal issue statuses, issue-file names, ticket IDs — none of these may appear in the report. Call a proof of concept "a PoC" or "a test", describe the bug by its behavior. Scan the finished report and remove every such term before saving.

## No AI slop (apply to every line of prose)

Write like a security researcher, not a template filler. Before saving, strip the AI tells:

- Cut filler and throat-clearing openers ("It is important to note", "In order to", "Here's what happens"). State the fact.
- No "not X, but Y" contrasts, no rhetorical setups, no negative-listing for drama. Say Y directly.
- Active voice with a real subject. No inanimate actors ("the vulnerability allows", "the flaw enables"), name who does what ("any caller can drain the vault").
- Be specific. No vague declaratives ("the implications are significant"), name the exact funds, amount, or path.
- Vary sentence length and rhythm. Two items beat three. No metronomic lists.
- Kill adverbs and hedging. Trust the reviewer to read.
- No em-dashes, no pull-quote one-liners, no emojis.

## Sources

Verify these against the live pages before relying on them; they are Immunefi's official policy and tooling references.

- Immunefi bug bounty rules: https://immunefi.com/rules/
- PoC Guidelines and Rules: https://immunefisupport.zendesk.com/hc/en-us/articles/9946217628561-Proof-of-Concept-PoC-Guidelines-and-Rules
- Web3 PoC guidelines: https://immunefisupport.zendesk.com/hc/en-us/articles/18722863230353-Web3-PoC-guidelines
- Responsible Publication: https://immunefi.com/responsible-publication/
- Foundry PoC templates: https://github.com/immunefi-team/forge-poc-templates
