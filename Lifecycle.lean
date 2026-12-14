import CTR
import Filing

namespace Lifecycle
open CTR

-- One resolved person/day. Either direction triggers the same obligation.
def required (h : List Event) (p d : Nat) : Bool :=
  (run h ⟨p,d,.cashIn⟩).flagged || (run h ⟨p,d,.cashOut⟩).flagged

def threshold (h : List Event) (p d : Nat) : Prop :=
  sumFor h ⟨p,d,.cashIn⟩ > 1000000 ∨ sumFor h ⟨p,d,.cashOut⟩ > 1000000

theorem routing (h : List Event) (p d : Nat) :
    required h p d = true ↔ threshold h p d := by
  simp [required, threshold, decision]

def submit (h : List Event) (p d failures : Nat) : Option Nat :=
  if required h p d then Filing.attempt true 1 1 failures else none

theorem deadline (h : List Event) (p d n : Nat) :
    Filing.timely (submit h p d n) ↔ threshold h p d ∧ n ≤ 14 := by
  unfold submit
  split
  · rename_i hr
    simp [Filing.daily_guarantee, (routing h p d).mp hr]
  · rename_i hr
    simp [Filing.timely, ← routing, hr]

inductive Status where
  | pending | matched | escalated
  deriving DecidableEq

structure Record where
  reportDate : Nat
  status : Status
  copyDate : Option Nat
  deriving DecidableEq

def save (date : Nat) : Record := ⟨date, .pending, some date⟩

-- P2: a missing or unmatched acknowledgement is escalated.
def reconcile (r : Record) (matched : Bool) : Record :=
  { r with status := if matched then .matched else .escalated }

-- R4: elapsed whole report anniversaries, never a fixed number of days.
-- Reaching eligibility does not automatically delete the copy.
def eligible (years : Nat) : Bool := decide (5 ≤ years)

def requestRemoval (r : Record) (years : Nat) : Record :=
  if eligible years then { r with copyDate := none } else r

def lifecycle (h : List Event) (p d n : Nat) (matched : Bool) (years : Nat) :=
  (submit h p d n).map fun date =>
    requestRemoval (reconcile (save date) matched) years

theorem no_report (h : List Event) (p d n : Nat) (m : Bool) (y : Nat)
    (below : ¬ threshold h p d) : lifecycle h p d n m y = none := by
  simp [lifecycle, submit, routing, below]

-- Includes late filings. Acknowledgement cannot shift either date.
theorem protected_copy (h : List Event) (p d n : Nat) (m : Bool) (y : Nat)
    (needed : threshold h p d) (early : y < 5) :
    lifecycle h p d n m y =
      some ⟨1 + n, if m then .matched else .escalated, some (1 + n)⟩ := by
  simp [lifecycle, submit, routing, needed, Filing.retry_date, requestRemoval,
        eligible, Nat.not_le.mpr early, reconcile, save]

theorem removal_boundary (r : Record) (y : Nat) (saved : r.copyDate ≠ none) :
    (requestRemoval r y).copyDate = none ↔ 5 ≤ y := by
  by_cases hy : 5 ≤ y <;> simp [requestRemoval, eligible, hy, saved]

open CTR.Witness
theorem last_day_missing_ack :
    lifecycle [penny, west] 1 1 14 false 4 = some ⟨15,.escalated,some 15⟩ := by decide
theorem late_matched :
    lifecycle [penny, west] 1 1 15 true 4 = some ⟨16,.matched,some 16⟩ := by decide

#print axioms routing
#print axioms deadline
#print axioms no_report
#print axioms protected_copy
#print axioms removal_boundary
#print axioms last_day_missing_ack
#print axioms late_matched
end Lifecycle
