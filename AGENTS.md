# Working on Clipboard Manager

Use [the implementation spec](docs/spec.md), [task tracker](docs/tasks.md), and [acceptance cases](docs/acceptance.md). Assign two distinct agents to each task. An agent that implements a task is ineligible to own or adjudicate its tests.

## Before implementation

1. The test agent maps the assigned acceptance IDs to executable tests or manual scripts, including fixtures, expected outcomes and an inventory of expected test identifiers. It owns all tests, test doubles, snapshots, test plans, scheme test actions, target membership, runner configuration and acceptance criteria. For T01 it also prepares the shared Xcode project and test harness with a minimal buildable app target.
2. The test agent publishes a versioned baseline for the task and all previously accepted cases. Record its immutable revision or artifact digest in the tracker. Future tasks can add tests when they become ready. The test agent owns the canonical tracker and verification log.
3. Provision the implementation agent a separate sandbox with write access only to designated production paths. Supply the baseline and requirements read-only, allow a disposable build-output directory, and withhold credentials that can write the canonical suite, tracker or verifier. Record a scope check showing that a production edit is allowed and a test or runner edit is denied. Separate chats or worktrees under the same writable permissions do not enforce this boundary. Implementation starts only after the baseline and permission check are recorded.

## Implement and verify

1. The implementation agent takes a ready task, reports its start to the test agent, runs the scoped tests, and implements production behavior through the normal app entry points. For a product defect, fix the production code and repeat the scoped run until it passes. Use temporary build output for diagnostics. Changes to the acceptance contract or verification inputs belong to the test agent.
2. For a suspected scope or harness defect, send the test agent the task and case IDs, baseline, candidate revision or patch digest, reproduction command, observed failure, and conflicting requirement. The test agent records the task as Blocked and reproduces the issue independently. If the test is correct, return the task to implementation with the explanation. If it is defective, the test agent corrects it in a separate test-only revision, records the rationale and old/new baselines, and reopens affected checks. Ask the user when resolution would change product behavior.
3. The test agent verifies the exact production candidate in a clean workspace assembled from the pinned baseline and only approved production-path changes. Reject out-of-scope changes, including symlinks that escape the allowed paths. Keep the authoritative verification inputs and result channel outside the candidate's write permissions. Run the full released suite on macOS:
   ```sh
   xcodebuild test -project ClipboardManager.xcodeproj -scheme ClipboardManager -destination 'platform=macOS'
   ```
4. On a logged-in Mac, the test agent performs the task’s [UI checkpoints](docs/acceptance.md#ui-verification-on-macos) and attaches the required evidence to the verification run. A visual or interaction failure returns the candidate to the production fix loop. Record Blocked if the required desktop session is unavailable. Rerun the affected walkthrough against the fixed candidate.
5. The test agent checks that every expected automated case actually ran and passed, executes assigned manual cases, and records the evidence against the exact candidate and baseline. Failed, missing or skipped required cases prevent closeout. Return product failures to step 1. Only the test agent marks Done. A changed candidate or baseline requires fresh verification.
