import Std

namespace Filing

-- Calendar offsets from the reportable transaction, which is day zero.
-- F1: 31 CFR 1010.306(a)(1). F2: none means no successful filing.
def timely (result : Option Nat) : Prop :=
  ∃ d, result = some d ∧ d ≤ 15

-- P1: a finite failure count means that the next attempt succeeds.
-- With retries disabled a failed first attempt ends the schedule.
def attempt (retry : Bool) (start gap : Nat) : Nat → Option Nat
  | 0 => some start
  | n + 1 => if retry then attempt retry (start + gap) gap n else none

theorem retry_date (start gap failures : Nat) :
    attempt true start gap failures = some (start + failures * gap) := by
  induction failures generalizing start with
  | zero => simp [attempt]
  | succ n ih =>
    simp [attempt, ih, Nat.succ_mul]
    omega

-- Necessary and sufficient condition, including late starts and wider gaps.
theorem retry_deadline (start gap failures : Nat) :
    timely (attempt true start gap failures) ↔ start + failures * gap ≤ 15 := by
  simp [retry_date, timely]

theorem daily_guarantee (n : Nat) :
    timely (attempt true 1 1 n) ↔ n ≤ 14 := by
  rw [retry_deadline, Nat.mul_one]
  omega

-- Observe only the success visible by the close of a particular day.
def asOf (day : Nat) (result : Option Nat) : Option Nat :=
  result.bind fun d => if d ≤ day then some d else none

theorem deadline_snapshot (result : Option Nat) :
    (asOf 15 result).isSome = true ↔ timely result := by
  cases result with
  | none => simp [asOf, timely]
  | some d => by_cases h : d ≤ 15 <;> simp [asOf, timely, h]

theorem eventual_recovery (start gap failures : Nat) :
    ∃ day, (asOf day (attempt true start gap failures)).isSome = true := by
  exact ⟨start + failures * gap, by simp [retry_date, asOf]⟩

theorem last_day : attempt true 1 1 14 = some 15 ∧ timely (attempt true 1 1 14) := by
  simp [retry_date, timely]

theorem outage : attempt true 1 1 15 = some 16 ∧ ¬ timely (attempt true 1 1 15) := by
  simp [retry_date, timely]

theorem delayed : attempt true 2 1 14 = some 16 ∧ ¬ timely (attempt true 2 1 14) := by
  simp [retry_date, timely]

theorem abandoned (start gap n : Nat) :
    attempt false start gap (n + 1) = none ∧
    ¬ timely (attempt false start gap (n + 1)) := by
  simp [attempt, timely]

#print axioms retry_deadline
#print axioms daily_guarantee
#print axioms deadline_snapshot
#print axioms eventual_recovery
#print axioms last_day
#print axioms outage
#print axioms delayed
#print axioms abandoned
end Filing
