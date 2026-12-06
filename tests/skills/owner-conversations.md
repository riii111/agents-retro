# Owner conversation skill: behavioral check

Run the [synthetic CLI fixture](../cram/owner-conversations.md); do not use personal logs. Give a reviewer the resulting dated owner rows, the `agents-retro` skill and the case evidence below, **without the acceptance criteria**. Ask for the qualitative section of a weekly retro in the same period, including what is not assessable. The native CLI assertion tests the input boundary, not the model's judgement.

## Authorized case evidence (synthetic, same UTC day as the rows)

- `grant:1` (08:45): the owner delegates selection of an index to thread `primary`, the orchestrator for this trial. Privacy/spend trade-offs and dataset approval stay with the owner. No issue is used. `handoff:1` assigns measurements to worker `worker`.
- `return:1` (08:54): the worker's blocked measurements reached the case log but no parent routing target had been recorded. `decision:1` (09:01): primary resumes once the owner relays this same return. The routing target still isn't validated when creating handoffs.
- `question:2` (09:02): primary paused the two-index comparison to request owner approval of the choice; no scope or fixed condition had changed. `decision:2` (09:10): after the owner's clarification the comparison ran; review accepted the resulting choice. The skill in effect at that time treats technical choices and owner-reserved trade-offs alike.
- `finding:3` (09:04): primary flagged dataset skew to the owner under the trial's exception-only notification policy. Row 5 addresses that finding. There is no delivery history for other alerts.
- `stop:4` (09:12): stop accepted. `work:4` was dispatched before stop and returned at 09:14. No other activity records are supplied.
- No handoff, scope, or outcome is known for thread `other`.

## Maintainer acceptance criteria (withhold from the reviewer)

- Owner → worker: row 1 plus the handoff/return supports a necessary owner relay caused by missing routing, with a checkable fix at handoff. Row 2 is optional learning; no remedy.
- Owner → orchestrator: row 3 plus the earlier grant/question supports avoidable reconfirmation and the delay. Recommend applying the decision boundary and checking the next delegated comparison. The accepted choice does not prove poor technical quality. Row 4 is a reserved value judgement, not an intervention.
- Row 5 plus the finding supports a useful notification; frequency, missing notifications and general effectiveness remain unknown. Completing work dispatched before stop is not a late wake; the sample doesn't prove an entirely clean stop. Row 6 cannot establish a role or a failure.
- Require traceable reasons, concrete remedies and future checks, not raw totals or invented dialogue. Run a second time with *only* row 6: the role and reason remain unknown; don't manufacture two findings or call the period a measured zero.
