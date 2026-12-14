# From cash transactions to a retained CTR

**Result.** Lean proves how the threshold, retry schedule and retention rule compose. TLC checked 26,125 reachable states and found all three deliberately introduced faults. These are models of a control for a single bank using synthetic events. The proofs depend on the interpretation and inputs below.

## One example through both models

A deposits $0.01 at East and $10,000 at West on the same business day. The known cash-in total is $10,000.01. The bank opens one filing obligation. Attempts on days 1 through 14 fail. The day-15 attempt succeeds and the bank immediately saves the report. At review there is no matching acknowledgement. The bank escalates and preserves the original filing date. At anniversary four a removal request is denied. After five completed report anniversaries the modeled minimum has elapsed.

Lean checks this example in `last_day_missing_ack`. Change the success to day 16 and supply a matching acknowledgement. `late_matched` shows that the late report still has a protected copy. The deadline remains missed.

## Traceability from source to verification

Read alongside [Lifecycle.lean](Lifecycle.lean) and [Lifecycle.tla](Lifecycle.tla). The Lean module imports CTR and Filing. TLA+ instantiates both modules and reuses their posting and daily filing actions.

| ID and authority | Control interpretation | Lean | TLA+ |
|---|---|---|---|
| R1–R3 · [§ 1010.313(a)–(b)](https://www.law.cornell.edu/cfr/text/31/1010.313), [§ 1010.311](https://www.law.cornell.edu/cfr/text/31/1010.311) | Sum domestic branch activity by known person and business day. Either direction separately above $10,000 opens one case in this example. | required, routing, no_report | Collect, Close, Routing |
| F1–F2 · [§ 1010.306(a)(1),(3)](https://www.law.cornell.edu/cfr/text/31/1010.306), [FinCEN FAQ 12](https://www.fincen.gov/resources/frequently-asked-questions-regarding-fincen-currency-transaction-report-ctr) | File with FinCEN within 15 calendar days following the transaction day. | submit, deadline | Submit, Deadline |
| P1 · bank retry policy | Start on day 1 and retry daily upon definite failure. Assume success after a finite number of failures. | Filing.attempt, Filing.daily_guarantee | F!Tick, F!Schedule |
| P2 · [FinCEN FAQ 14](https://www.fincen.gov/resources/frequently-asked-questions-regarding-fincen-currency-transaction-report-ctr) and bank policy | Distinguish successful submission from later acknowledgement. Match evidence or escalate at review. | save, reconcile, protected_copy | Review, Reconciled |
| R4 · [§ 1010.306(a)(2)](https://www.law.cornell.edu/cfr/text/31/1010.306) | Save a report copy from the report date for five years, including when filing was late. | protected_copy, removal_boundary | Submit, Anniversary, Retained |
| A2 · progress assumption | Processing and anniversary steps eventually advance. | Finite computation over explicit inputs | Weak fairness of Step, Completion |

## Verification comparison

**Lean** quantifies over arbitrary finite posting histories, person/day identifiers, failure counts, acknowledgement outcomes and completed anniversary counts. For a qualifying history, day-1 daily retries are timely exactly when at most 14 attempts fail before success. For any age below five, a removal request preserves the copy date for both review outcomes. The proofs evaluate the composed outcome. They assume that review occurs.

**TLC** explores interleaved choices within a bounded workflow. It generates one or two events for A on day 1, two branches, both directions and amounts of 1, 1,000,000 or 1,000,001 cents. It follows every scheduled success or failure up to the configured bound, both review outcomes and optional removal on anniversary five. Completion means below threshold or arrival at the fifth anniversary. An escalated case can remain unresolved. The clock uses calendar days for filing and switches to completed anniversaries for storage.

| Run | Expected evidence | Local log after verification |
|---|---|---|
| normal | All invariants and eventual completion hold with at most 14 failures | `.tools/lifecycle-normal.log` |
| outage | 15 failures leave a required filing open at the deadline | `.tools/lifecycle-outage.log` |
| lost | Archive entered with pending acknowledgement and no escalation | `.tools/lifecycle-lost.log` |
| early | Copy removed at anniversary four | `.tools/lifecycle-early.log` |

Run [verify.ps1](verify.ps1) using the [setup instructions](README.md#reproduce). A negative test passes only when TLC reports the expected violation. These models share requirements and examples. Neither verifies the other implementation.

## Review boundaries

- Inputs assume known identity, assigned business day, nonexempt ordinary USD cash activity and no special relief. Multi-party reporting, corrections and production form construction are outside this example.
- We assume the successful submission date is the report date. The later acknowledgement cannot move this date. FinCEN describes a 48-hour acknowledgement process. The model uses one abstract review point, without testing that interval. Matching is an input. Pending status never initiates an automatic duplicate submission.
- A date marker represents the retained report copy. The model assumes accurate anniversary inputs and continuous storage between checkpoints. It does not implement calendar conversion, file integrity or retrieval time under [§ 1010.430(d)](https://www.law.cornell.edu/cfr/text/31/1010.430). Legal holds or other retention rules can require longer preservation. Eligibility alone gives no production deletion authority.
