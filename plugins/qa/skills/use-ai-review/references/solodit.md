# Corpus: Solodit

A registered prior-art vulnerability corpus for the `use-ai-review` skill (step 4). Solodit (by Cyfrin) aggregates 50,000+ real audit findings from major firms — Cyfrin, Sherlock, Code4rena, Trail of Bits, OpenZeppelin, and others. Use it to build a variant-analysis checklist of bugs that have actually shipped in similar code.

## Applicability

**EVM / Solidity / web3 targets only.** The corpus is smart-contract findings; it has no coverage of non-blockchain stacks. If the stack profiled in step 1 is not Solidity/EVM (or another web3 ecosystem the findings cover), this corpus does **not** match — skip it cleanly and log the skip. Do not query it for a Rust service, a web2 backend, mobile, etc.

## Credentials

Querying requires a Cyfrin API key, passed in the `X-Cyfrin-API-Key` request header. The skill reads it from the `CYFRIN_API_KEY` environment variable.

If `CYFRIN_API_KEY` is unset when this corpus applies to the stack, **stop and ask the user** for it (per step 4's rule — never silently skip an applicable corpus). Give them these instructions:

1. Log in or sign up at **https://solodit.cyfrin.io/**.
2. Open the profile dropdown (top-right) → **API Keys** → generate a key.
3. Provide it to the session, or export it: `export CYFRIN_API_KEY="<key>"`.

Only proceed without the corpus if the user declines or cannot supply a key — then record the lost coverage in the report.

## API

**Endpoint:** `POST https://solodit.cyfrin.io/api/v1/solodit/findings`

**Headers:**

| Header | Value |
| --- | --- |
| `Content-Type` | `application/json` |
| `X-Cyfrin-API-Key` | `$CYFRIN_API_KEY` |

**Request body** (JSON):

| Field | Type | Notes |
| --- | --- | --- |
| `page` | number | Default `1`. |
| `pageSize` | number | Default `20`, max `100`. |
| `filters` | object | The search filters (below). |

**`filters` object:**

| Field | Type | Example | Notes |
| --- | --- | --- | --- |
| `keywords` | string | `"reentrancy"` | Free-text search over titles/bodies. |
| `impact` | string[] | `["HIGH","MEDIUM"]` | Severity levels (`HIGH`/`MEDIUM`/`LOW`/…). |
| `firms` | object[] | `[{"value":"Cyfrin"}]` | Restrict to specific audit firms. |
| `tags` | string[] | `["Access Control"]` | Vulnerability categories. |
| `protocol` | string | `"Uniswap"` | Protocol name. |
| `languages` | string[] | `["Solidity"]` | Source languages. |
| `sortField` | string | `"Quality"` | Sort key. |
| `sortDirection` | string | `"Desc"` | `"Desc"` or `"Asc"`. |

### Example

```bash
curl -X POST https://solodit.cyfrin.io/api/v1/solodit/findings \
  -H "Content-Type: application/json" \
  -H "X-Cyfrin-API-Key: $CYFRIN_API_KEY" \
  -d '{
        "page": 1,
        "pageSize": 50,
        "filters": {
          "keywords": "reentrancy",
          "impact": ["HIGH"],
          "sortField": "Quality",
          "sortDirection": "Desc"
        }
      }'
```

## How to query for a review

Don't run one broad query. Derive search terms from the target's surface mapped in step 1 — the patterns, components, and entry points that carry risk (e.g. for an AMM: `swap`, `reentrancy`, `slippage`, `price oracle`, `fee-on-transfer`). Run one query per risk theme, favour high/medium impact and high `sortField: "Quality"`, and page through enough results to cover the theme.

## Output

Distil the matched findings into `report/raw/prior-art.md` — a deduplicated checklist grouped by issue class. For each entry keep: the issue class, a one-line description of the bug pattern, and a link back to the source finding. This file is handed to every audit subagent in step 5 as a variant-analysis checklist.
