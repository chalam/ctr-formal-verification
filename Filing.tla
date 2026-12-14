------------------------- MODULE Filing -------------------------
EXTENDS Naturals
CONSTANTS Start, MaxFailures, Retry
VARIABLES day, failures, filed, nextDue
vars == <<day, failures, filed, nextDue>>

\* F1: day is the number of calendar days completed since transaction day 0.
\* F2: filed = 0 means no successful filing in this day-1-or-later policy.
Init == /\ day = 0 /\ failures = 0 /\ filed = 0 /\ nextDue = Start

Success == /\ day + 1 = nextDue
           /\ filed' = day + 1 /\ nextDue' = 0
           /\ UNCHANGED failures

Failure == /\ day + 1 = nextDue /\ failures < MaxFailures
           /\ failures' = failures + 1
           /\ nextDue' = IF Retry THEN day + 2 ELSE 0
           /\ UNCHANGED filed

WaitDay == /\ day + 1 # nextDue
           /\ UNCHANGED <<failures, filed, nextDue>>

Tick == /\ day < 16 /\ day' = day + 1
        /\ (Success \/ Failure \/ WaitDay)
Next == Tick \/ (day = 16 /\ UNCHANGED vars)
Spec == Init /\ [][Next]_vars /\ WF_vars(Tick)

\* F1: 31 CFR 1010.306(a)(1). Check at close of day 15 and thereafter.
Timely == day < 15 \/ filed \in 1..15
\* P1: monitor the schedule independently of the legal deadline.
Schedule == /\ failures <= MaxFailures
            /\ IF filed # 0
                  THEN filed = Start + failures /\ filed <= day /\ nextDue = 0
                  ELSE IF failures > 0 /\ ~Retry
                       THEN nextDue = 0
                       ELSE nextDue = Start + failures /\ nextDue > day
\* With clock progress, do we eventually file even if late?
EventuallyFiled == <>(filed # 0)
NoLateSuccess == filed <= 15
=================================================================
