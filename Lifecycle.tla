------------------------- MODULE Lifecycle -------------------------
EXTENDS Naturals, Sequences
CONSTANT Fault
VARIABLES history, totals, flagged, day, failures, filed, nextDue,
          phase, evidence, copyDate, age
A == INSTANCE CTR WITH Mode <- "correct"
F == INSTANCE Filing WITH Start <- 1, Retry <- TRUE,
     MaxFailures <- IF Fault = "outage" THEN 15 ELSE 14
clockVars == <<day, failures, filed, nextDue>>
ledger == <<history, totals, flagged>>
archive == <<evidence, copyDate, age>>
all == <<ledger, clockVars, phase, archive>>

\* One resolved person, one business day, either direction, one report.
Inputs == {e \in A!Events : e.key.person = "A" /\ e.key.day = 1
                            /\ e.cents \in {1,1000000,1000001}}
Init == /\ A!Init /\ F!Init /\ phase = "collect"
        /\ evidence = "none" /\ copyDate = 0 /\ age = 0
Collect == /\ phase = "collect" /\ Len(history) < 2
           /\ \E e \in Inputs : A!Post(e)
           /\ UNCHANGED <<clockVars, phase, archive>>
Close == /\ phase = "collect" /\ Len(history) > 0
         /\ phase' = IF flagged = {} THEN "belowThreshold" ELSE "open"
         /\ UNCHANGED <<ledger, clockVars, archive>>
Submit == /\ phase = "open" /\ F!Tick
          /\ phase' = IF filed' = 0 THEN "open" ELSE "review"
          /\ copyDate' = filed'
          /\ evidence' = IF filed' = 0 THEN "none" ELSE "pending"
          /\ UNCHANGED <<ledger, age>>

\* P2: one abstract reconciliation checkpoint, no invented legal SLA.
Review == /\ phase = "review" /\ phase' = "archive"
          /\ evidence' \in {"matched", IF Fault = "lost" THEN "pending" ELSE "escalated"}
          /\ UNCHANGED <<ledger, clockVars, copyDate, age>>
\* R4: completed calendar anniversaries of the report date.
Anniversary == /\ phase = "archive" /\ age < 5 /\ age' = age + 1
               /\ copyDate' \in CASE age' = 5 -> {0,copyDate}
                                    [] Fault = "early" /\ age' = 4 -> {0}
                                    [] OTHER -> {copyDate}
               /\ UNCHANGED <<ledger, clockVars, phase, evidence>>
Finished == phase = "belowThreshold" \/ (phase = "archive" /\ age = 5)
Step == Collect \/ Close \/ Submit \/ Review \/ Anniversary
Spec == Init /\ [][Step \/ (Finished /\ UNCHANGED all)]_all /\ WF_all(Step)

Routing == /\ A!Aggregation /\ A!Decision /\ F!Schedule
           /\ (phase = "collect" \/ ((phase = "belowThreshold") = (flagged = {})))
           /\ (filed # 0) = (phase \in {"review","archive"})
Deadline == flagged = {} \/ F!Timely
Reconciled == /\ (filed = 0) = (evidence = "none")
              /\ (phase = "archive" => evidence \in {"matched","escalated"})
Retained == /\ (filed = 0 => copyDate = 0)
            /\ (filed # 0 /\ age < 5 => copyDate = filed)
Completion == <>Finished
====================================================================
