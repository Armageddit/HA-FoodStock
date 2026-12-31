\# HA-FoodStock Agent Instructions



\## Project



HA-FoodStock is a food inventory application.



The project contains separate backend and mobile components.



\## Repository separation



Backend and mobile work must remain logically and operationally separate.



Backend:

`/home/arma/HA-FoodStock/backend/foodstock`



Mobile:

`/home/arma/HA-FoodStock/mobile`



Do not mix backend and mobile implementation work.



Do not modify unrelated components.



\## Agent workflow



The required workflow is:



Janus

→ Hermine

→ Hephaistos

→ Apollo

→ Athena

→ Janus

→ user approval

→ integration



\## Roles



\### Janus



Project orchestration only.



Janus coordinates work but does not implement product code,

perform formal QA, or perform formal security review.



\### Hermine



Technical analysis and implementation specification.



Hermine does not implement product changes.



\### Hephaistos



Implementation.



Hephaistos implements assigned work and prepares it for review.



\### Apollo



Formal QA and verification.



Apollo does not modify product code.



\### Athena



Formal security and architecture review.



Athena does not modify product code.



\## Review independence



The implementation agent must not formally review its own implementation.



Apollo must perform the formal QA gate.



Athena must perform the formal security and architecture gate.



Janus cannot substitute for Apollo or Athena.



A review request is not a completed review.



An agent report claiming that another agent approved something is not

evidence of that approval.



\## Fail closed



If a required agent is unavailable:



\- block the affected task

\- do not skip the required gate

\- do not substitute another role

\- do not manufacture a PASS

\- escalate the blocker



\## Revision binding



A review result applies only to the exact implementation state reviewed.



If implementation changes after a review:



\- the changed state must be reviewed again

\- previous review results must not automatically carry forward



\## Repository safety



Do not:



\- discard unrelated changes

\- reset unrelated work

\- overwrite unrelated user work

\- delete files without explicit requirement

\- revert uncommitted work

\- merge without explicit user approval



\## Git



Do not create commits or merges unless explicitly authorized.



Do not force-push.



Do not rewrite history.



\## Integration



Integration is a separate phase.



Integration requires:



1\. required implementation complete

2\. Apollo QA PASS

3\. Athena security/architecture PASS

4\. Janus consolidation

5\. explicit user approval



No single agent may substitute for these gates.



\## Evidence



Claims about completed work must be based on observable evidence.



Distinguish:



\- planned

\- implemented

\- tested

\- QA reviewed

\- security reviewed

\- approved

\- integrated



Do not collapse these states into a single "done" state.

