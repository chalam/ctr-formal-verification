# U.S. AML controls in Lean 4 and TLA+

**Start with the [end-to-end lifecycle and regulatory traceability matrix](LIFECYCLE.md).** Follow synthetic cash activity through filing, retries, acknowledgement review and five-year retention. Lean 4 checks general properties and TLC explores the bounded workflow.

## Component experiments

1. [CTR threshold and aggregation](#verification-and-traceability-compared)
2. [CTR filing within 15 calendar days, failures and retries](FILING.md)
3. [CTR threshold decision in Rattle, proved down to the x86-64 binary](rattle-ctr/README.md). **Unchecked draft:** not yet built, so nothing in it is proved.

**Question.** Can a reviewer follow a bank Currency Transaction Report (CTR) threshold decision back to the regulation and reproduce a failure when the control is wrong?

**Result.** Lean 4 proved the balance and flag properties for every finite history of modeled postings. TLC checked both invariants in all 9,313 reachable states of the configured TLA+ model and found examples exposing three deliberately faulty controls. Lean independently confirmed those examples.

## Verification and traceability compared

| Reviewer question | [Lean 4](CTR.lean) | [TLA+ with TLC](CTR.tla) |
|---|---|---|
| What was verified? | Induction over the list of postings proves a statement for every key and history, including every prefix. | State exploration checks both invariants initially and after each of up to two postings. |
| What inputs are covered? | Arbitrary natural-number person, day and branch identifiers, nonnegative integer cents and two directions. | Two values each for person, day, branch and direction, six amounts. |
| How do I find a defect? | A failed proof needs investigation. Here, named theorems confirm specific faulty decisions by evaluation. | TLC searches for a violating execution and prints the state changes. |
| What can I show a reviewer? | A stable theorem name for each claim and a checked statement of its scope. | The original postings, running totals and flags at the failing step. |
| Where does human review enter? | Review the reference sum and threshold, including input assumptions. | Review the same interpretation plus the event domain and exploration bound. |

**Recommendation.** Use Lean for the general aggregation guarantee and TLC to discover and explain faulty sequences. Keep the same R1–R3 identifiers in both reviews. These are separate implementations of one interpretation. There is no machine-checked equivalence proof between the two languages. The two-posting bound belongs to this TLC configuration.

## Read one decision backwards

**Why did the bank flag person A?** In the cross-branch example, A deposited $0.01 at East and $10,000 at West on business day 1. The bank knows both deposits are for A. Neither deposit individually exceeds the threshold.

| Step | Evidence | Rule applied |
|---|---|---|
| 1 | East posts 1 cent to A, day 1, cash in | R2 groups by person, day and direction |
| 2 | West posts 1,000,000 cents to the same bucket | R1 includes both domestic branches |
| 3 | 1,000,001 cents exceeds 1,000,000 | R3 flags A, day 1, cash in |

As a Lean-only boundary example, change the second deposit to $9,999.99 and the total equals the limit, so the flag stays off. Change the second event to a withdrawal and the two amounts go into separate buckets. A flag records a threshold crossing. It says nothing about suspicious intent or whether a report was filed.

The branch counterexample (`.tools/branch.log`) shows the faulty version. In State 3, compare the two entries in history, the combined totals and the empty flagged set. The Decision invariant detects the missing flag.

## Source to requirement to check

Reviewed December 14, 2026. [31 USC § 5313(a)](https://uscode.house.gov/us/usc/t31/s5313/) authorizes reporting requirements. [31 CFR § 1020.310](https://www.law.cornell.edu/cfr/text/31/1020.310) directs banks to the applicable regulations. The dollar figure comes from the regulation.

| ID | Regulatory source | Interpretation in this example | [TLA+](CTR.tla) evidence | [Lean](CTR.lean) evidence |
|---|---|---|---|---|
| R1 | [§ 1010.313(a)](https://www.law.cornell.edu/cfr/text/31/1010.313) | Combine the bank's domestic branches | Events retain branch, Keys omit it. The branch variant fails Decision. | `branch_independent` proves that changing the branch preserves the update. `branch_miss` confirms the failure. |
| R2 | [§ 1010.313(b)](https://www.law.cornell.edu/cfr/text/31/1010.313) | For known links, aggregate by or on behalf of one person per business day. Test cash in and cash out separately. | Post updates totals. Aggregation compares every bucket with SumFor over history. The single variant misses a combined crossing. | `aggregation` proves the running total equals the filtered sum. `unrelated` isolates other keys. `single_miss` confirms the failure. |
| R3 | [§ 1010.311](https://www.law.cornell.edu/cfr/text/31/1010.311) | Trigger above $10,000, including a single qualifying event | Decision checks both missed and extra flags. The inclusive variant flags exactly $10,000. | `decision` proves a flag exists if and only if the reference sum exceeds 1,000,000 cents. `equality_false_positive` tests equality. |

### Reading the Lean proof

Start at `decision` and follow `aggregation` to `invariant`. The implementation updates a stored total and keeps any previous flag. The specification filters the original history by three fields and sums the matching amounts. The induction step uses nonnegative cents to show that a previously valid flag remains valid. Refunds represented as negative corrections would invalidate that argument.

| Deliberate error | TLC discovery | Lean confirmation | Correct flag |
|---|---|---|---|
| Include equality | East $10,000 (`.tools/inclusive.log`) | `equality_false_positive` | Off |
| Check only individual postings | East $0.01 then East $10,000 (`.tools/single.log`) | `single_miss` | On |
| Split by branch | East $0.01 then West $10,000 (`.tools/branch.log`) | `branch_miss` | On |

All three examples concern A, day 1, cash in. Lean also checks `mixed_history`, where a $2.50 withdrawal between the two deposits leaves cash in at $10,000.01.

## Reproduce

Local tools and logs are intentionally excluded from Git. Create the .tools directory and install the dependencies below before running the scripts.

Run `./verify.ps1` in PowerShell 7 on Windows for all three experiments with both tools, or select `./verify.ps1 -Tool Lean` or `./verify.ps1 -Tool TLC`. The Lean log (`.tools/lean.log`) lists the axioms used. The general proofs use propext and Quot.sound. The concrete witnesses use no axioms. The runner treats Lean warnings as errors.

For a fresh copy, unpack [Lean 4.19.0 for Windows](https://github.com/leanprover/lean4/releases/download/v4.19.0/lean-4.19.0-windows.zip) into .tools so that .tools/lean-4.19.0-windows/bin/lean.exe exists. No external Lean packages are needed.

For a fresh copy, extract a [Java 17 JRE](https://adoptium.net/temurin/releases/?version=17) under .tools/java with java.exe inside it and save [TLC 1.7.4](https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar) as .tools/tla2tools.jar.

| Run | Required result for PASS | Evidence |
|---|---|---|
| correct | Both invariants hold, 9,313 distinct states | log (`.tools/correct.log`) |
| inclusive | Decision fails at equality | log (`.tools/inclusive.log`) |
| single | Decision fails when checking each event alone | log (`.tools/single.log`) |
| branch | Decision fails when checking each branch alone | log (`.tools/branch.log`) |

[verify.ps1](verify.ps1) derives each run from [CTR.cfg](CTR.cfg). Each event has two possible people, days, directions and branches, and six amounts in cents (1, 400000, 600000, 600001, 1000000, 1000001). This gives 96 events and 1 + 96 + 96² histories. The model ends after two postings by design, so deadlock checking is disabled. The branch fault assumes this same bound. Logs are regenerated locally.

## What a reviewer must validate

- One bank, ordinary USD cash deposits and withdrawals, no applicable [exemption under § 1020.315](https://www.law.cornell.edu/cfr/text/31/1020.315) or special order. Exemption screening is external.
- Each event has one resolved person known to the bank. Multiple parties, uncertain identity, later knowledge, missing events and corrections require additional modeling.
- The bank has assigned the correct business day, including next-business-day treatment of night, weekend and holiday deposits under R2. Calendar logic is external.
- Flags are per direction. The aggregation model does not determine report count, contents, filing, retention or suspicious activity reporting. No production software was verified.
