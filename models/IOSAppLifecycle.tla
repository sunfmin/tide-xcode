---------------------------- MODULE IOSAppLifecycle ----------------------------
(* A run of the iOS host on this Mac and the app it launches, which macOS runs
   apart from it (docs/adr/0022-ios-host-lifecycle.md): runtime/Sources/
   TideHost/IOSHost.swift (IOSHost.launch, Launched, IOSHost.close) and
   Claims.swift (take, launched, release, endAll, endOnExit).

   Each run is one tide-host process: its main thread takes an identifier
   (Claims.take, under the claims' lock), starts `open -n` (a child that
   carries on whatever becomes of the run), reads the launched app, records
   it beside its identifier (Claims.launched) and ends on a way out. A
   reply, an error or a timeout ends it through IOSHost.close or exit();
   SIGTERM, SIGINT and SIGHUP through endOnExit's handler (Signals.exit, in
   Scratch.swift), which calls exit() on another thread while the main
   thread goes on; exit() runs endAll, unlocked, then the process dies.
   SIGKILL ends it at any step with nothing run. A reload, a device and a
   leased simulator, which its lease makes this run's alone and which the
   host releases as it closes, are not modelled. *)
EXTENDS Naturals, FiniteSets

CONSTANTS NRuns, NIds

Runs == 1..NRuns
Ids == 1..NIds
None == 0

VARIABLES
    phase,   \* where the run's main thread is
    alive,   \* whether its process runs
    exiting, \* its exit has begun: exit() after a way out, or a signal's handler
    swept,   \* exit()'s endAll has run
    id,      \* the identifier it took, None before
    left,    \* the identifiers it may still take (left[r][i])
    open,    \* the `open -n` it started: none, pending, up, refused
    app,     \* its app: none, running, ended
    claim    \* each identifier's claim file: [owner, app recorded]

vars == <<phase, alive, exiting, swept, id, left, open, app, claim>>

Phases == {"start", "taken", "opening", "launched", "recorded", "closed", "refused", "failed"}

TypeOK ==
    /\ phase \in [Runs -> Phases]
    /\ alive \in [Runs -> BOOLEAN]
    /\ exiting \in [Runs -> BOOLEAN]
    /\ swept \in [Runs -> BOOLEAN]
    /\ id \in [Runs -> Ids \cup {None}]
    /\ left \in [Runs -> [Ids -> BOOLEAN]]
    /\ open \in [Runs -> {"none", "pending", "up", "refused"}]
    /\ app \in [Runs -> {"none", "running", "ended"}]
    /\ claim \in [Ids -> [owner : Runs \cup {None}, app : BOOLEAN]]

NoClaim == [owner |-> None, app |-> FALSE]

Init ==
    /\ phase = [r \in Runs |-> "start"]
    /\ alive = [r \in Runs |-> TRUE]
    /\ exiting = [r \in Runs |-> FALSE]
    /\ swept = [r \in Runs |-> FALSE]
    /\ id = [r \in Runs |-> None]
    /\ left = [r \in Runs |-> [i \in Ids |-> TRUE]]
    /\ open = [r \in Runs |-> "none"]
    /\ app = [r \in Runs |-> "none"]
    /\ claim = [i \in Ids |-> NoClaim]

Min(S) == CHOOSE i \in S : \A j \in S : i <= j

\* An app runs under identifier i (LaunchServices' answer, Claims.app).
Running(i) == \E a \in Runs : id[a] = i /\ app[a] = "running"
AppUnder(i) == CHOOSE a \in Runs : id[a] = i /\ app[a] = "running"

\* What Claims.take reads of i for run r.
Held(r, i) == claim[i].owner \notin {None, r} /\ alive[claim[i].owner]
Free(r, i) == ~Held(r, i) /\ ~Running(i)
Stale(r, i) == ~Held(r, i) /\ Running(i) /\ claim[i].owner # r

\* Gives up i when r owns it (Claims.release).
Released(r, i) == IF claim[i].owner = r THEN [claim EXCEPT ![i] = NoClaim] ELSE claim

\* Claims.take: the first free identifier left; else the first stale one,
\* its app ended; else every one is held and the run is refused.
Take(r) ==
    /\ alive[r] /\ phase[r] = "start"
    /\ LET cs == {i \in Ids : left[r][i]}
           frees == {i \in cs : Free(r, i)}
           stales == {i \in cs : Stale(r, i)}
       IN IF frees # {} THEN
             /\ claim' = [claim EXCEPT ![Min(frees)] = [owner |-> r, app |-> FALSE]]
             /\ id' = [id EXCEPT ![r] = Min(frees)]
             /\ phase' = [phase EXCEPT ![r] = "taken"]
             /\ UNCHANGED app
          ELSE IF stales # {} THEN
             /\ app' = [app EXCEPT ![AppUnder(Min(stales))] = "ended"]
             /\ claim' = [claim EXCEPT ![Min(stales)] = [owner |-> r, app |-> FALSE]]
             /\ id' = [id EXCEPT ![r] = Min(stales)]
             /\ phase' = [phase EXCEPT ![r] = "taken"]
          ELSE
             /\ phase' = [phase EXCEPT ![r] = "refused"]
             /\ UNCHANGED <<claim, id, app>>
    /\ UNCHANGED <<alive, exiting, swept, left, open>>

\* Launched.init starts `open -n` under the identifier taken.
OpenStart(r) ==
    /\ alive[r] /\ phase[r] = "taken"
    /\ phase' = [phase EXCEPT ![r] = "opening"]
    /\ open' = [open EXCEPT ![r] = "pending"]
    /\ UNCHANGED <<alive, exiting, swept, id, left, app, claim>>

\* `open -n` launches the app, or is refused while an app runs under the
\* identifier (-10670): the child's step, taken whether or not the run lives.
AppUp(r) ==
    /\ open[r] = "pending"
    /\ IF Running(id[r])
          THEN /\ open' = [open EXCEPT ![r] = "refused"]
               /\ UNCHANGED app
          ELSE /\ open' = [open EXCEPT ![r] = "up"]
               /\ app' = [app EXCEPT ![r] = "running"]
    /\ UNCHANGED <<phase, alive, exiting, swept, id, left, claim>>

\* The main thread reads the app's runtime.
Opened(r) ==
    /\ alive[r] /\ phase[r] = "opening" /\ open[r] = "up"
    /\ phase' = [phase EXCEPT ![r] = "launched"]
    /\ UNCHANGED <<alive, exiting, swept, id, left, open, app, claim>>

\* IOSHost.launch: refused as already running, it gives the identifier up
\* and takes another.
OpenRefused(r) ==
    /\ alive[r] /\ phase[r] = "opening" /\ open[r] = "refused"
    /\ claim' = Released(r, id[r])
    /\ left' = [left EXCEPT ![r][id[r]] = FALSE]
    /\ id' = [id EXCEPT ![r] = None]
    /\ open' = [open EXCEPT ![r] = "none"]
    /\ phase' = [phase EXCEPT ![r] = "start"]
    /\ UNCHANGED <<alive, exiting, swept, app>>

\* Launched.init fails after the launch (no runtime, no catalog, a fault):
\* it stops the app, and IOSHost.launch gives the identifier up.
LaunchFails(r) ==
    /\ alive[r] /\ phase[r] = "launched"
    /\ app' = [app EXCEPT ![r] = "ended"]
    /\ claim' = Released(r, id[r])
    /\ phase' = [phase EXCEPT ![r] = "failed"]
    /\ UNCHANGED <<alive, exiting, swept, id, left, open>>

\* Claims.launched: the app's pid beside its owner's, written only while
\* the run still owns the identifier: an endAll of its own, on a signal,
\* may have given it up, and another run taken it, since.
Record(r) ==
    /\ alive[r] /\ phase[r] = "launched"
    /\ claim' = IF claim[id[r]].owner = r
                THEN [claim EXCEPT ![id[r]] = [owner |-> r, app |-> TRUE]]
                ELSE claim
    /\ phase' = [phase EXCEPT ![r] = "recorded"]
    /\ UNCHANGED <<alive, exiting, swept, id, left, open, app>>

\* IOSHost.close after a reply, an error or a timeout: Launched.end, then
\* the identifier given up.
Close(r) ==
    /\ alive[r] /\ phase[r] = "recorded"
    /\ app' = [app EXCEPT ![r] = "ended"]
    /\ claim' = Released(r, id[r])
    /\ phase' = [phase EXCEPT ![r] = "closed"]
    /\ UNCHANGED <<alive, exiting, swept, id, left, open>>

\* The process exits: after its run ended, or an error thrown out of a
\* capture with the app recorded.
Exit(r) ==
    /\ alive[r] /\ ~exiting[r]
    /\ phase[r] \in {"recorded", "closed", "refused", "failed"}
    /\ exiting' = [exiting EXCEPT ![r] = TRUE]
    /\ UNCHANGED <<phase, alive, swept, id, left, open, app, claim>>

\* SIGTERM, SIGINT or SIGHUP, at any step: endOnExit's handler calls exit()
\* on its own thread; the main thread goes on until the process dies.
Signal(r) ==
    /\ alive[r] /\ ~exiting[r]
    /\ exiting' = [exiting EXCEPT ![r] = TRUE]
    /\ UNCHANGED <<phase, alive, swept, id, left, open, app, claim>>

\* exit()'s endAll: each identifier the run owns, its app ended (the pid
\* recorded, else the one running under it) and the claim removed.
EndAll(r) ==
    /\ alive[r] /\ exiting[r] /\ ~swept[r]
    /\ LET mine == {i \in Ids : claim[i].owner = r}
           ends(a) == \E i \in mine : IF claim[i].app THEN a = r ELSE id[a] = i
       IN /\ app' = [a \in Runs |-> IF app[a] = "running" /\ ends(a) THEN "ended" ELSE app[a]]
          /\ claim' = [i \in Ids |-> IF i \in mine THEN NoClaim ELSE claim[i]]
    /\ swept' = [swept EXCEPT ![r] = TRUE]
    /\ UNCHANGED <<phase, alive, exiting, id, left, open>>

Die(r) ==
    /\ alive[r] /\ swept[r]
    /\ alive' = [alive EXCEPT ![r] = FALSE]
    /\ UNCHANGED <<phase, exiting, swept, id, left, open, app, claim>>

\* SIGKILL, at any step: nothing of the run runs again.
Kill(r) ==
    /\ alive[r]
    /\ alive' = [alive EXCEPT ![r] = FALSE]
    /\ UNCHANGED <<phase, exiting, swept, id, left, open, app, claim>>

Next ==
    \E r \in Runs :
        \/ Take(r) \/ OpenStart(r) \/ AppUp(r) \/ Opened(r) \/ OpenRefused(r)
        \/ LaunchFails(r) \/ Record(r) \/ Close(r) \/ Exit(r) \/ Signal(r)
        \/ EndAll(r) \/ Die(r) \/ Kill(r)

Spec == Init /\ [][Next]_vars

Ended(r) == ~alive[r] \/ phase[r] \in {"closed", "refused", "failed"}

\* What the next run's Claims.take does with i: its claim is gone, its owner
\* is gone, or its owner has not launched under it yet (its launch meets the
\* app running there, is refused and gives i up).
FreeForTakeBack(i) ==
    \/ claim[i].owner = None
    \/ ~alive[claim[i].owner]
    \/ ~claim[i].app

\* ios-app-ends-with-its-run: once a run has ended, its app has ended or its
\* identifier is free for take-back by the next run.
IOSAppEndsWithItsRun ==
    \A r \in Runs : Ended(r) /\ app[r] = "running" => FreeForTakeBack(id[r])
=============================================================================
