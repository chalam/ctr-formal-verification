# CTR filing by day 15

**Finding.** A workflow can guarantee eventual filing and still miss the deadline. Starting on day 1 and trying once per calendar day allows 14 consecutive failures if the next attempt succeeds. Starting on day 2 reduces that margin to 13. These numbers describe our example schedule.

## Follow a late filing back to the rule

One required bank CTR enters the model on the transaction date. The filing service fails on every attempt through day 15 and succeeds on day 16.

| Close of day | Failures | Successful filing | Next scheduled attempt | Assessment |
|---|---:|---|---|---|
| 0 | 0 | None | Day 1 | Obligation open |
| 14 | 14 | None | Day 15 | One daily attempt left |
| 15 | 15 | None | Day 16 | Deadline missed |
| 16 | 15 | Day 16 | None | Filed late |

Read TLC's deadline trace (`.tools/filing-outage.log`) at State 16. The state number is one ahead of the day because initialization is State 1. The late filing trace (`.tools/filing-late.log`) continues the same scenario to State 17. Lean's `outage` proves the day-16 outcome and the failed deadline test together.

## Regulatory traceability

[31 CFR § 1010.311](https://www.law.cornell.edu/cfr/text/31/1010.311) supplies the underlying bank reporting obligation in this example. The [aggregation experiment](README.md) handles threshold flags. Here we assume a reviewer has established one required report and its reportable transaction date. A direction flag alone does not determine the number of filings.

| ID | Source and interpretation | [Lean 4](Filing.lean) | [TLA+](Filing.tla) |
|---|---|---|---|
| F1 | [31 CFR § 1010.306(a)(1)](https://www.law.cornell.edu/cfr/text/31/1010.306) and [FinCEN CTR FAQ 12](https://www.fincen.gov/resources/frequently-asked-questions-regarding-fincen-currency-transaction-report-ctr). Count 15 calendar days following transaction day 0. Include day 15. | `timely`, `deadline_snapshot`, `last_day`, `outage` | `day`, `Tick`, `Timely` |
| F2 | [§ 1010.306(a)(3)](https://www.law.cornell.edu/cfr/text/31/1010.306) identifies FinCEN as the ordinary recipient. We assume a successful filing with FinCEN is known. A failed attempt supplies no filing date. | `some d` records success, `none` records no success | `Success` records the date, `Failure` preserves the unfiled state |
| P1 | Experimental bank policy. Start on day 1, retry daily after failure and stop on success. The cited provisions do not prescribe this schedule. | `attempt`, `retry_date`, `retry_deadline` | `Start`, `Retry`, `nextDue`, `Schedule` |
| A1 | Environmental assumptions. Time advances and an enabled retry succeeds after a finite number of failures. | `eventual_recovery` assumes a finite failure count | `WF_vars(Tick)` prevents indefinite clock stalls before day 16. `MaxFailures` forces the next scheduled attempt to succeed once the bound is reached. |

## Verification evidence

Lean proves that for any natural-number start day, fixed retry gap and finite number of failures before success, enabled retries are timely exactly when

    start + failures × gap ≤ 15

The proof proceeds by induction over failures. `daily_guarantee` specializes this result to the day-1 daily schedule. `deadline_snapshot` connects a success visible at the end of day 15 to the deadline predicate. See the checked theorem dependencies (`.tools/filing-lean.log`).

TLC explores every allowed success or failure at each scheduled attempt through day 16. After that the state stays fixed. Its deadline invariant checks every state from the close of day 15 onward. Its separate temporal property asks whether success eventually occurs on every fair execution.

| Scenario | Lean evidence | TLC result and trace |
|---|---|---|
| Start day 1, at most 14 failures | `daily_guarantee`, `last_day` | 150 states (`.tools/filing-daily.log`), schedule, deadline and eventual filing all hold |
| Allow 15 failures | `outage` | Deadline violated (`.tools/filing-outage.log`) on day 15 |
| Continue after 15 failures | `outage`, `eventual_recovery` | Day-16 success (`.tools/filing-late.log`) violates NoLateSuccess. 152 states (`.tools/filing-recovery.log`) confirm eventual filing when checked separately. |
| Start day 2, allow 14 failures | `delayed` | Deadline violated (`.tools/filing-delayed.log`) with retry scheduled for day 16 |
| Disable retries, fail once | `abandoned` | Deadline violated (`.tools/filing-stopped.log`). Eventual filing fails (`.tools/filing-abandoned.log`) because no further attempt is scheduled. |

**Comparison.** Lean gives a reusable formula for changing the start date or retry interval. TLC makes the missed step visible and checks progress under an explicit clock assumption. The models are independently written. Their shared cases provide comparison evidence without a formal proof of equivalence.

## Reproduce and review

Run `./verify.ps1` from PowerShell with the [project dependencies](README.md#reproduce). The runner checks both experiments. Select `-Tool Lean` or `-Tool TLC` to run one tool. [Filing.cfg](Filing.cfg) defines the daily baseline. [verify.ps1](verify.ps1) writes scenario configurations and logs under .tools. PASS for a negative scenario means the specified violation was reproduced. TLC stops at an invariant failure, so separate runs omit Timely to examine later outcomes.

The shared cases start on day 1 or 2. Lean permits same-day success, while TLC reserves zero for no filing. The day-16 horizon covers these schedules only. Neither tool guarantees service availability. Reviewers must validate the transaction date, time zone, cutoff, applicable relief and evidence of successful filing. The models do not settle how to treat a pending acknowledgement, rejection, correction or duplicate. They omit form contents, retention, competing reports and production integrations.
