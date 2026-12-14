import Std

namespace CTR

inductive Flow where
  | cashIn | cashOut
  deriving DecidableEq

-- R2: known person and assigned business day are inputs, not inferred here.
structure Key where
  person : Nat
  day : Nat
  flow : Flow
  deriving DecidableEq

structure Event where
  key : Key
  branch : Nat
  cents : Nat
  deriving DecidableEq

-- R1/R2: 31 CFR 1010.313(a)-(b). Independent retrospective specification.
def sumFor (h : List Event) (k : Key) : Nat :=
  (h.filter (fun e => e.key.person == k.person && e.key.day == k.day &&
    e.key.flow == k.flow) |>.map Event.cents).sum

structure Bucket where
  total : Nat
  flagged : Bool
  deriving DecidableEq

abbrev Bank := Key → Bucket
def empty : Bank := fun _ => ⟨0, false⟩
def limit : Nat := 1000000

-- Like Post in CTR.tla, a new posting can set a flag but never clears it.
def post (s : Bank) (e : Event) : Bank := fun k =>
  if e.key = k then
    let n := (s k).total + e.cents
    ⟨n, (s k).flagged || decide (n > limit)⟩
  else s k

def run (h : List Event) := h.foldl post empty

-- R1: a change of domestic branch cannot change any bucket.
theorem branch_independent (s : Bank) (e : Event) (b : Nat) :
    post s { e with branch := b } = post s e := rfl

-- R2: a different person, day or direction leaves this bucket untouched.
theorem unrelated (s : Bank) (e : Event) (k : Key) (hne : e.key ≠ k) :
    post s e k = s k := by simp [post, hne]

private theorem sum_cons (e : Event) (h : List Event) (k : Key) :
    sumFor (e :: h) k = (if e.key = k then e.cents else 0) + sumFor h k := by
  obtain ⟨⟨p,d,f⟩,b,c⟩ := e
  obtain ⟨q,t,g⟩ := k
  simp [sumFor, List.filter_cons, and_assoc]
  split <;> simp

-- Induct over all future postings, starting from any consistent bucket.
private theorem invariant (h : List Event) (k : Key) (s : Bank)
    (ok : (s k).flagged = true ↔ (s k).total > 1000000) :
    let final := h.foldl post s k
    final.total = (s k).total + sumFor h k ∧
    (final.flagged = true ↔ final.total > 1000000) := by
  induction h generalizing s with
  | nil => simp [sumFor, ok]
  | cons e h ih =>
    have step : (post s e k).flagged = true ↔ (post s e k).total > 1000000 := by
      by_cases he : e.key = k
      · simp [post, he, limit, ok]
        omega
      · simpa [post, he] using ok
    obtain ⟨total, flag⟩ := ih (post s e) step
    refine ⟨?_, flag⟩
    rw [List.foldl_cons, total, sum_cons]
    by_cases he : e.key = k <;> simp [post, he, Nat.add_assoc]

theorem aggregation (h : List Event) (k : Key) :
    (run h k).total = sumFor h k := by
  simpa [run, empty] using (invariant h k empty (by simp [empty])).1

-- R3: 31 CFR 1010.311. Both directions exclude missed and extra flags.
theorem decision (h : List Event) (k : Key) :
    (run h k).flagged = true ↔ sumFor h k > 1000000 := by
  rw [← aggregation]
  exact (invariant h k empty (by simp [empty])).2

#print axioms aggregation
#print axioms decision


-- Concrete TLC witnesses. Person A = 1, East = 0, West = 1.
namespace Witness
def a : Key := ⟨1, 1, .cashIn⟩
def penny : Event := ⟨a, 0, 1⟩
def tenK : Event := ⟨a, 0, 1000000⟩
def west : Event := { tenK with branch := 1 }

-- Faulty predicates for one key, as in the TLC counterexample histories.
def inclusive (h : List Event) := decide (sumFor h a ≥ limit)
def single (h : List Event) := h.any fun e => e.key == a && decide (e.cents > limit)
def byBranch (h : List Event) := h.any fun e =>
  decide (sumFor (h.filter fun t => t.branch == e.branch) a > limit)

theorem equality_false_positive :
    inclusive [tenK] = true ∧ run [tenK] a = ⟨1000000, false⟩ := by decide

theorem combined_equality :
    run [penny, { west with cents := 999999 }] a = ⟨1000000, false⟩ := by decide

theorem single_miss :
    single [penny, tenK] = false ∧ run [penny, tenK] a = ⟨1000001, true⟩ := by decide

theorem branch_miss :
    byBranch [penny, west] = false ∧ run [penny, west] a = ⟨1000001, true⟩ := by decide

-- Three postings beyond the TLC depth, with an intervening withdrawal.
theorem mixed_history :
    run [penny, ⟨⟨1, 1, .cashOut⟩, 0, 250⟩, west] a = ⟨1000001, true⟩ := by decide

#print axioms equality_false_positive
#print axioms combined_equality
#print axioms single_miss
#print axioms branch_miss
#print axioms mixed_history
end Witness
end CTR
