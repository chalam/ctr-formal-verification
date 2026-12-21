# CTR threshold decision in Rattle

> **Status: unchecked draft.** None of these files has been through a Rattle build. Until `python3 verify_rattle.py` prints four PASS lines, nothing in this folder is proved. Expect open goals and syntax errors on the first build: Rattle's own skill guide says a proof usually takes twenty or more check runs.

[Rattle](https://github.com/anthropics/rattle) is Anthropic's Rust-like verified language, released as a research preview on December 17, 2026. Here it proves a property of the compiled code, where [CTR.lean](../CTR.lean) proves it of a model. The contract of `decide` is lowered to proof obligations on the compiler's intermediate form (MIR), and the verified backends carry it down to the x86-64 Linux executable.

## What the contract says

`decide(events, person, day, direction)` in [ctr/src/lib.rt](ctr/src/lib.rt) returns `Some((total, flagged))` or `None`.

| ID | Clause or lemma | Lean counterpart |
|---|---|---|
| R1 | No test of the branch in `decide`. `sum_for-branch` shows that a posting's branch never changes a sum. | `branch_independent` |
| R2 | `decided`: the total equals `specs.sum_for`, which filters by person, day and direction. `sum_for-unrelated` shows other buckets add nothing. | `aggregation`, `unrelated` |
| R3 | `decided`: the flag is set exactly when the total is strictly greater than `LIMIT`, which is 1,000,000 cents. | `decision` |
| — | `overflow`: `None` only when the true sum needs more than 64 bits. | None: Lean's naturals are unbounded |

[ctr/proofs/Witnesses.antt](ctr/proofs/Witnesses.antt) evaluates the README's concrete cases: cross-branch, equality, combined equality and the mixed history with a withdrawal.

## The three deliberate faults

[verify_rattle.py](../verify_rattle.py) copies the crate, applies one textual change and expects the build to be refused with an open goal. That checks that the contract is strong enough to catch each fault.

| Fault | Change in `src/lib.rt` |
|---|---|
| inclusive | `total > LIMIT` becomes `total >= LIMIT` |
| single | the running total becomes the single posting's cents, `e.4` |
| branch | only branch 0 (East) counts |

## How this differs from CTR.lean

- **Fixed-width cents.** Amounts are `u64`. Lean uses `Nat`. The control fails closed with `None` instead of wrapping on overflow, and the contract states when that can happen.
- **One key per call.** Lean's `run` returns a whole bank, a function from keys to buckets. `decide` answers for one key over a history. A stateful version that posts into a table is stage 2.
- **Direction is a number.** 0 is cash in and 1 is cash out. Lean has an enumeration, `Flow`. A value other than 0 or 1 makes a third bucket. This is safe for aggregation but should be rejected at input.
- **Separate specifications.** `specs/Lib.antt` restates `sumFor`. No proof shows that the AnTT and Lean definitions agree, as with Lean and TLA+ today.

## What a passing build would and would not mean

It would mean that, on x86-64 Linux, the `decide` machine code meets its contract for every input, assuming Rattle's trusted base. It would not cover:

- **The front end.** The compilation of Rattle source to MIR is trusted, not proved, because the source language has no formal semantics yet.
- **The machine model.** The proofs end at a model of x86 and Linux whose match with real machines is tested, not proved. The threat model lists further assumptions.
- **Known holes.** Rattle is a research preview with known soundness holes. It is unmaintained and not security-audited.
- **Interpretation.** It is evidence for this repository's reading of the regulation, not regulatory assurance. Linking deposits to one person and assigning business days remain inputs.
- **Lifecycle.** Filing deadlines and retries stay in TLA+. Rattle cannot prove liveness yet.

## Running it

You need Linux x86-64, or probably WSL2 (untested). Rattle's README asks for 12 cores, 32 GiB of memory, rustup, Bash 4.4+, GNU coreutils 8.31+, and Bazel 9.3.1 through Bazelisk. The bootstrap takes four to six hours.

```bash
git clone https://github.com/anthropics/rattle .tools/rattle
```

```bash
(cd .tools/rattle/antt && rustup target add x86_64-unknown-linux-musl) && (cd .tools/rattle/rattle && ./bootstrap.sh)
```

```bash
python3 verify_rattle.py
```

For faster iteration on proofs, run `bazel run //ctr:ctr.dev` inside `rattle-ctr/`. That prints open goals, but its result is not a verdict. The module's `local_path_override` and `.bazelrc` follow Rattle's own `tests/outside` example and may need adjusting on the first run.
