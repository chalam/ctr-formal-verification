----------------------------- MODULE CTR -----------------------------
EXTENDS Naturals, Sequences
CONSTANT Mode
VARIABLES history, totals, flagged

Limit == 1000000
\* R1/R2: 31 CFR 1010.313(a)-(b). Domestic branch is deliberately outside Keys.
Keys == [person : {"A","B"}, day : 1..2, flow : {"in","out"}]
Events == [key : Keys, branch : {"East","West"},
           cents : {1, 400000, 600000, 600001, 1000000, 1000001}]

Init == /\ history = <<>>
        /\ totals = [k \in Keys |-> 0]
        /\ flagged = {}

\* Implementation under test. Each transaction updates one bank-wide bucket.
Post(e) ==
    LET k == e.key
        amount == totals[k] + e.cents
        trigger == CASE Mode = "inclusive" -> amount >= Limit
                     [] Mode = "single" -> e.cents > Limit
                     [] Mode = "branch" ->
                          IF Len(history) = 0 THEN e.cents > Limit
                          ELSE IF Head(history).branch = e.branch
                               THEN amount > Limit ELSE e.cents > Limit
                     [] Mode = "correct" -> amount > Limit
    IN /\ history' = Append(history, e)
       /\ totals' = [totals EXCEPT ![k] = amount]
       /\ flagged' = IF trigger THEN flagged \cup {k} ELSE flagged

Next == /\ Len(history) < 2
        /\ \E e \in Events : Post(e)

\* Independent reference calculation from the original events.
RECURSIVE SumFor(_, _)
SumFor(h,k) ==
    IF Len(h) = 0 THEN 0
    ELSE LET e == Head(h)
             matches == /\ e.key.person = k.person
                        /\ e.key.day = k.day
                        /\ e.key.flow = k.flow
         IN (IF matches THEN e.cents ELSE 0) + SumFor(Tail(h), k)

Aggregation == \A k \in Keys : totals[k] = SumFor(history,k)
\* R3: 31 CFR 1010.311. Strict threshold in cents.
Decision == flagged = {k \in Keys : SumFor(history,k) > 1000000}
=====================================================================
