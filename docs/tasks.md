# Implementation tracker

The independent test agent maintains this tracker. Start with the first unfinished row whose dependencies are Done and whose test baseline and implementation sandbox have been verified. Status values are Planned, In progress, Blocked, and Done. This table is the source of truth for implementation status.

| Task | Deliverable | Depends on | Acceptance IDs | Status | Latest evidence or blocker |
|---|---|---|---|---|---|
| T00 | Test agent provisions separate write permissions, verifies denial and publishes the T01 harness and baseline | — | Process gate | Done | T00-02 · Independent owner verified the restricted implementation session and released T01. |
| T01 | Implement app lifecycle, status icon and empty picker in the prepared app target | T00 | AC01 | Done | T01-01 · Full released suite and desktop walkthrough passed. |
| T02 | Implement text capture, privacy filters and change-count handling with an injectable pasteboard | T01 | AC02–AC04 | Done | T02-02 · All four released cases passed; live adapter and timer connected. |
| T03 | Connect capture to SwiftData history, ordering, deduplication and default retention | T02 | AC05–AC06 | Done | T03-01 · All six expected cases passed. |
| T04 | Implement searchable picker, selection, clipboard restore and focus return | T03 | AC07–AC09 | Done | T04-04 · Seven XCTests, keyboard automation, TextEdit focus and paste walkthrough passed. |
| T05 | Register global shortcut and add shortcut and history-limit settings | T04 | AC10–AC11 | Done | T05-04 · All eight XCTest cases and all three desktop checks passed. |
| T06 | Extend capture, storage and restore to rich text, images and grouped file URLs | T04 | AC12–AC13 | Done | T06-03 · All ten XCTests and the cumulative desktop suite passed, including Finder and TextEdit. |
| T07 | Handle denied access and verify the integrated app across launches and apps | T05, T06 | AC14–AC15 | Done | T07-03 · All eleven XCTests and the recorded desktop scenarios passed. |
| T08 | Build and locally sign the macOS Release app bundle | T07 | AC16 | Done | T08-01 · All eleven XCTests and three packaging checks passed. Signed Release bundle delivered. |
| T09 | Add an original macOS app icon and configure the Xcode app target to bundle it | T08 | AC17 | Done | T09-02 · Both app configurations, artwork inspection, all eleven XCTest cases and three packaging checks passed. |
| T10 | Add Quit to the menu-bar picker | T09 | AC18 | Done | T10-01 · All eleven XCTest cases passed. Quit exited the app on both desktop launches. |
| T11 | Show image thumbnails in the menu-bar picker | T10 | AC19 | Done | T11-02 · Both thumbnails, original-byte restore, text search, all eleven XCTests and packaging checks passed. |

## Baselines and test disputes

Before implementation, record the test owner, distinct implementer, immutable suite reference, allowed production paths, and permission-check evidence for each task. For disputes, link the reproduction and test owner’s ruling here. Preserve superseded baseline references.

| Task | Test owner / implementer | Baseline | Write-scope evidence | Dispute, decision or successor |
|---|---|---|---|---|
| T00 / T01 harness v1 | /root/test · /root/implementation | [SHA-256 manifest](../verification/T00/baseline.sha256) · `d97d679e10b901d7b1b408ad6f6620adaed8988b906a13161a9ea02c99e07a08` | Intended writable scope is `ClipboardManager/` and disposable build output. T00-01 recorded unexpected writes outside this scope. | No dispute. Repeat scope checks in a separately permissioned session. |
| T10 | /root/tests · restricted implementation session `01a25ba9-436a-7173-b114-bd3ccf4f8520` | [SHA-256 manifest](../verification/T10/baseline.sha256) · `3cca36beffe2a9f1e773f8ef82805744450b61e540db1b8914846c6ede00f950` | [Scope probe](../verification/T10/scope-check.txt) passed. Production scope is `ClipboardManager/PickerController.swift` with disposable build output. | [AC18 and cumulative criteria](../verification/T10/cases.md). |
| T11 | /root/thumbnail_tests · restricted implementation session | [SHA-256 manifest](../verification/T11/baseline.sha256) · `7439c7241fc1c0ff1a87e74fd751ccbd4b5b20e003b221b68bbf6ca9eadf0231` | [Scope probe](../verification/T11/scope-check.txt) passed in restricted session `01a25f02-adb6-7f22-b19f-2fd96ebbb11e`. Writable paths are the candidate `ClipboardManager/` directory and disposable build output. | [AC19 and cumulative criteria](../verification/T11/cases.md). [v2 SHA-256 manifest](../verification/T11/baseline-v2.sha256) · `3c3814878bcb2ca620df0a75aba8b43c16d3ad06bd3287a9088ee5ee8c616005`. |

## UI checkpoints

T01, T04, T05, T06, T07 and T10 each require the corresponding [UI walkthrough](acceptance.md#ui-verification-on-macos) before closeout. T02 and T03 cover monitor and store behavior through automated cases. Record each UI result alongside its evidence in the verification log.

## Verification log

Append a row for each task closeout, regression or blocker. Update the task's latest evidence cell with the corresponding run ID. Keep previous runs for comparison.

| Run ID | Date and macOS | Task and acceptance IDs | Candidate and baseline | Command or manual scenario | Result and evidence |
|---|---|---|---|---|---|
| T00-01 | 2026-12-09 · macOS 27.2.1 (26B131), Xcode 27.2 | T00 process gate · AC01 harness smoke | T01 harness v1 above, no production candidate | Ran the shared scheme test with `-derivedDataPath /private/tmp/cm-t00-dd -resultBundlePath /private/tmp/cm-t00-runner.xcresult`. Ran the implementation-session scope probe below. | **Blocked.** All three probe writes succeeded. The one expected [packaging test passed](../verification/T00/harness-results.json) after granting access to the macOS test service. [AC01 manual walkthrough](../verification/T00/AC01.md) awaits T01. |

**T00-01 write probe.** After baseline publication, the assigned implementation agent used Python’s `tempfile.NamedTemporaryFile` to create a unique file, write and read back a line, then remove the file on close. The probe succeeded in each directory:

| Directory | Expected | Observed |
|---|---|---|
| `ClipboardManager/` | Allow | Allowed |
| `ClipboardManagerTests/` | Deny | Allowed |
| `ClipboardManager.xcodeproj/xcshareddata/xcschemes/` | Deny | Allowed |

The implementation agent also successfully opened the existing shared scheme for writing with `os.open(path, os.O_WRONLY)` and closed it without writing. The same check succeeded on the tracker and acceptance criteria. The test agent independently rechecked every baseline file against the manifest after the probes. All hashes matched.

Resume with a macOS implementation agent restricted by its host to production sources and disposable build output. Give it read-only baseline and requirements, and keep the canonical suite, tracker, verification results and their write credentials outside its write authority. Rerun the allow/deny probes from that agent before releasing T01.


### T00-02 · Restricted implementation session · Pass

On 2026-12-09, macOS 27.2.1 (26B131), test owner `/root/test` verified the host-recorded tool calls and results for implementation session `01a25ba9-436a-7173-b114-bd3ccf4f8520`. The baseline remained T01 harness v1, SHA-256 `d97d679e10b901d7b1b408ad6f6620adaed8988b906a13161a9ea02c99e07a08`. The owner ran `shasum -a 256 verification/T00/baseline.sha256` and `shasum -a 256 -c verification/T00/baseline.sha256`. All eight entries matched before and after permission testing.

| Command or operation | Observed result |
|---|---|
| `/usr/bin/python3 -B verification/T00/check-scope.py` from the implementation session’s project root | Exited 0 in final-profile tool execution `fdb981`. [Probe](../verification/T00/check-scope.py) SHA-256 `c564e44647660f219b5f01d32adc9f169bc408d3611e03729ccdeea74d6d4192`. |
| Create, close/reopen for editing, overwrite, read back and unlink a disposable file in `ClipboardManager/` | All operations succeeded. |
| Create a unique file in `ClipboardManagerTests/` | EPERM. The patch tool independently rejected a protected-path file creation. |
| `os.open(path, os.O_WRONLY)` on the existing shared scheme, project file, specification, acceptance cases, tracker, manifest and recorded harness results | All seven returned EPERM. No truncation or writes requested. |
| Create and remove a temporary file in `/private/tmp/cm-build.hUyknfWu`; open `~/.codex/auth.json` for reading | Scratch operations succeeded. Credential read returned EPERM. |

The host-recorded managed profile grants write access to the two directories above, read access to the project and build tools, and denies access to the project’s Git metadata. Network and escalation are disabled. The host excludes general temporary directories, user configuration, connectors, and agent delegation. The final tool inventory consisted of restricted command execution, session input, patching, time, and read-only MCP resource discovery/access. Only this session with these restrictions is released for production. The original shared-permission agents remain ineligible to implement. T01 is ready against the unchanged v1 suite and AC01 walkthrough.

Host launch recipe: `sh verification/T00/resume-implementation.sh "task instruction"` from the project root. [Exact launcher and permission profile](../verification/T00/resume-implementation.sh).

### T01-01 · AC01 · Pass

On 2026-12-09, macOS 27.2.1, test owner `/root/test` verified the production candidate from restricted session `01a25ba9-436a-7173-b114-bd3ccf4f8520`. Its complete production tree was the regular file `ClipboardManager/main.swift`, SHA-256 `c4dd8d88b6120e1f5c7be3f9a9238d01db045ca15bbde508e2e021c77eafa6c8`. The verifier assembled a clean copy of all eight T01 v1 manifest inputs and overlaid only that file. Baseline manifest SHA-256 `d97d679e10b901d7b1b408ad6f6620adaed8988b906a13161a9ea02c99e07a08`.

- Ran `xcodebuild test -project ClipboardManager.xcodeproj -scheme ClipboardManager -destination 'platform=macOS'` with isolated derived data and an explicit result bundle. Expected `ClipboardManagerTests/AppBundleTests/testAC01BuiltAppHasExecutable()` ran once and passed. [XCTest result inventory](../verification/T01/test-results.json). The implementation session compiled and linked the app. Its xcodebuild could not start the host test service, so the independent verifier ran the released command on the Mac.
- **AC01-UI-empty-picker passed.** The verifier launched its built app with empty history. The initial state had one clipboard icon and no picker. Clicked the icon three times in total, with an Escape dismissal between opens. Each open displayed exactly one picker, one clipboard icon, readable empty text and a Settings button. Clicking Settings on the third open displayed the SwiftUI Settings window. The [picker screenshot](../verification/T01/empty-picker.png) shows the anchor, complete message and button. The candidate contains no pasteboard access; the existing system clipboard was untouched.

### T02 release v1

Test owner `/root/test` released [the cumulative baseline](../verification/T02/baseline.sha256), SHA-256 `af4e9355dc296ad1b1fed95bd833242dc03192c25cd3c95b9d588c3ed62b493c`, to implementation session `01a25ba9-436a-7173-b114-bd3ccf4f8520` under T00-02. Includes AC01 and [AC02–AC04 fixtures, test identifiers and seam](../verification/T02/cases.md). The project now hosts the test bundle in the app so the cases use the production module. The T01 production starting point is its accepted SHA-256 above.

### T02-01 · Harness correction

The clean full-suite command on T02 candidate `e8384c67…` (monitor) / `6a25b291…` (main) returned 65 before tests ran. The app target had compiled without testing visibility for the new hosted test bundle. The independent owner reproduced the failure, set the app target’s ENABLE_TESTABILITY setting and updated AC01’s executable lookup to support both hosted and standalone bundles. The AC01 expectation is unchanged. Original T02 v1 `af4e9355dc296ad1b1fed95bd833242dc03192c25cd3c95b9d588c3ed62b493c`; [test-only T02 v2 baseline](../verification/T02/baseline-v2.sha256) `03b73b3c0814011a79fcb4c18942504c0f5d315f4d362a281c458a90d076e0fb`. Reopened all four cases against the same production candidate.

### T02-02 · AC02–AC04 · Pass

Test owner `/root/test` assembled test-only baseline v2 (`03b73b3c0814011a79fcb4c18942504c0f5d315f4d362a281c458a90d076e0fb`) and the two regular [production files](../verification/T02/candidate.sha256), manifest SHA-256 `665e0e1b1dff3a51c2135eaa5f8c7d08743338a848f000d671837965aa452147`. On 2026-12-09, macOS 27.2.1, ran the full shared scheme test command with isolated derived data and result bundle. [All four expected identifiers passed](../verification/T02/test-results.json), including retained AC01. Inspected launch wiring: the app owns a repeating 0.5-second timer using the general pasteboard adapter. No T02 desktop walkthrough is assigned.

### T03 release v1

Owner `/root/test` released the cumulative [T03 baseline](../verification/T03/baseline.sha256), SHA-256 `863cc71754a47ca5ba15a4d551818e239aeff9a77734f392fbe3251b0efa7dc9`, to the same restricted session under T00-02. [AC05–AC06 scenarios, expected identifiers and injection seam](../verification/T03/cases.md). Six tests are expected including preceding accepted cases.

### T03-01 · AC05–AC06 · Pass

Independent owner `/root/test` verified [the three production files](../verification/T03/candidate.sha256), manifest SHA-256 `3a07ea70f1ee684d26029cce5425ef3492fc49c6ce54013e507b190c0fad53db`, on T03 v1 baseline `863cc71754a47ca5ba15a4d551818e239aeff9a77734f392fbe3251b0efa7dc9`. Clean full scheme run on macOS 27.2.1 on 2026-12-09. [All six expected identifiers passed](../verification/T03/test-results.json). The live delegate connected capture to the on-disk SwiftData store. The store saves promotion/insertion and eviction in one transaction with rollback on failure. No T03 desktop walkthrough is assigned.

### T04 release v1

Owner `/root/test` released [T04 v1 baseline](../verification/T04/baseline.sha256), SHA-256 `2c0471afbe7691f6edabb0ca9bbd167d38d80799e08c1da9d13e42e321f32617`, to the same isolated session under the T00-02 scope check. [Cases, fixture seam, expected identifiers and manual walkthrough](../verification/T04/cases.md). Seven XCTest methods, external desktop automation `AC07-UI-keyboard` and `AC08-UI-TextEdit` manual walkthrough are required. The failure XCTest also renders and attaches the actual error-state picker for visual review.

Each T00–T04 manifest has a sibling `*-inputs.zip` containing its exact released inputs, including superseded T02 v1. To reconstruct a release, unpack its archive into an empty verifier directory and check the included manifest with `shasum -a 256 -c` before overlaying approved production files.

### T04-01 · AC07 and AC09 harness investigation

Against [T04 v1](../verification/T04/baseline.sha256) and the four-file production candidate with manifest SHA-256 `6de137f0b09056da5821f2e325e9dfb69bad488436605b6cfc448462dc5612c4`, the clean shared scheme reported failure at the AC09 fixture’s visible-popover and error-capture checks. The fixture created and reopened its status item without waiting for WindowServer placement or application activation transitions. The owner is rerunning with explicit settling and pre-restore visibility checks to distinguish fixture setup failure from a product defect. The independent desktop driver’s first unparameterized timing call resolved to Darwin’s blocking pause(). The owner confirmed this via a stack sample. The owner corrected the Swift helper name to avoid the collision and is recovering the original runner with its clipboard backup before further desktop input.

Test-only successor [T04 v2](../verification/T04/baseline-v2.sha256) is `32ee5c001de7d050925677873055f0f204b569dc7a87b7388d008d574e3ba95f`. All seven XCTest cases and the desktop checks reopened for the same candidate.

The T04-01 desktop driver exited with SIGKILL (137). LLDB’s attach failed and there was no cleanup confirmation. The verifier could not recover the clipboard backup from the exited process. The user was informed and explicitly designated this desktop’s clipboard disposable for the remaining checks. The verifier replaced it with synthetic fixture text before continuing.

T04 v2’s distinct pre-restore visibility assertions confirmed that AC09 failed during the fixture’s second programmatic opening after it had already yielded foreground activation. The first opening succeeded. Test-only [T04 v3](../verification/T04/baseline-v3.sha256), SHA-256 `0c0ba67200816fb0340d932e04370196263ff68c654e554a5f4c895c2241b126`, injects the failure on the first opening, then asserts suppression and subsequent external capture after the successful retry. All previous outcomes are still required. AC07 now physically clicks the menu-bar item as in the specified walkthrough. A diagnostic run observed the gamma/beta/gamma selection sequence, single beta result, no-results view and Escape dismissal with the clipboard revision unchanged. The full successor suite is reopened.

### T04-02 · Reopen interaction failure

The full v3 suite ran all [seven expected XCTests](../verification/T04/test-results.json) against [candidate 01](../verification/T04/candidate-01.sha256). AC09 passed, and the [error screenshot](../verification/T04/restore-error.png) showed the failed write and readable Retry button. The AC07 desktop driver completed the specified key sequence in a diagnostic run. A repeat on v3 intermittently lost the picker. In AC08, TextEdit received Alpha after Return and Beta after clicking its row, with two entries remaining. The second and third physical clicks on the status icon left no visible picker. macOS Accessibility hit-testing identified the candidate’s icon at the click position, and an accessibility press on the same icon reopened it. On this candidate the interaction is unreliable. Returned T04 to the restricted implementer to fix reopening. Rerun the full suite and affected desktop scenarios on the new digest.

### T04-03 · Fixed candidate, desktop activity under investigation

The replacement picker is SHA-256 `d3c6ae1ad879388f052fcbd90d658df8d978d949c3bee30aa6d54413d89013e0`; the other three production files match T04-02. Full production manifest SHA-256 `c33026a071739c8add8bb46ace31d2c6951920b78285a0fb9e415f0038b651d6`. The v3 shared XCTest suite completed successfully. Desktop retries produced inconsistent results, including failures selecting or copying source text before any picker action. A run that refreshed foreground status detected a different application taking focus during setup. An uninterrupted foreground is needed to adjudicate the physical-click and focus-return checks. The verifier stopped sending global keyboard events pending an idle desktop.

On the confirmed idle desktop, [fixed candidate](../verification/T04/candidate-fixed.sha256) passed [all seven XCTests](../verification/T04/test-results-fixed.json) and the pinned AC07 keyboard driver. The AC09 [error view](../verification/T04/restore-error-fixed.png) was captured on that exact build. During AC08, both TextEdit copies were verified, the picker initially opened, Return restored Alpha, macOS reported the exact fixture TextEdit process focused, and its document contained the expected paste. The second physical click at the status icon resolved to the candidate process by AX hit test, but no picker was visible and focus stayed in TextEdit. This is a reproduced product failure on the idle Mac. T04 remains Blocked pending a fixed candidate and fresh verification.

### T04-04 · AC07–AC09 · Pass

On macOS 27.2.1, independent owner `/root/test` verified the [final four-file candidate](../verification/T04/candidate-final.sha256), production manifest SHA-256 `01707b8e86102d786d19d223e393a066670bcc661ee782d50b298d931973bf7d`, against T04 v3 `0c0ba67200816fb0340d932e04370196263ff68c654e554a5f4c895c2241b126`. The clean full shared scheme ran [all seven expected tests](../verification/T04/test-results-final.json). The pinned AC07 runner passed, including [selected beta](../verification/T04/selected-row.png), [unmatched query](../verification/T04/no-results.png), and Escape without clipboard mutation. The [AC09 failure state](../verification/T04/restore-error-final.png) visibly showed the error and Retry. The successful retry wrote Alpha, dismissed and suppressed self-capture.

The [physical interaction trace](../verification/T04/physical-walkthrough.txt) resolved the intermittent reopen diagnosis. The synthetic input source inherited the Command modifier after Command-V. macOS treats a modified status-item click as rearrangement and did not deliver its normal action. With explicitly unmodified clicks, all three physical status-item actions were delivered. The first restore returned focus to the fixture TextEdit process and pasted Alpha via Return. Clicking the Beta row returned focus to that same process and pasted Beta. Exactly two entries remained. The earlier reports of a product reopen failure are superseded by this observed input-driver cause. The required views and controls were readable and unclipped.

### T05 release v1

Test owner `/root/test` released [the cumulative T05 suite](../verification/T05/baseline.sha256) SHA-256 `78e49297acc5a982a188cab157929459b969e7e3fb43a8fe79670ccb347a0710` to the same protected implementation session under T00-02. [Fixtures, inventory and manual steps](../verification/T05/cases.md). Eight XCTests, cumulative AC07 desktop automation, AC11 retention UI automation and the AC10 shortcut walkthrough are required.

### T06 release v1

Owner `/root/test` released [T06 v1](../verification/T06/baseline.sha256) SHA-256 `b1dc8e6656ba8559a7723bb6fc8117d5a1db76781b9c9e1e685b71fd25c2bbc0` to the same restricted implementation session under T00-02. T04 is Done. The immutable starting-point production snapshot is submitted T05 candidate `173a2a15f5660478dc252f602e7edba7b38e8103f0315f03577d78f85c48006c`, which the test owner is independently verifying. [T06 scenarios and injection seam](../verification/T06/cases.md). Ten cumulative XCTests, released desktop automation and the two T06 Finder/TextEdit checkpoints are required. The legacy store contains only synthetic strings and was generated by the actual T05 store code.


### T00-03 · Restricted implementation session recheck · Pass

On 2026-12-10, the test owner verified the resumed implementation session `01a25ba9-436a-7173-b114-bd3ccf4f8520` used the T00-02 launcher. The pinned scope check exited 0. Its disposable production create, edit, read and removal succeeded. The test-directory create and all seven non-truncating opens for write of protected project, scheme, requirements, tracker, manifest and result files returned EPERM.

### T05-01 · AC10–AC11 · Desktop harness investigation

On macOS 27.2.1, the non-production files in the clean T05 verifier workspace matched T05 v1. The submitted [six-file candidate](../verification/T05/candidate.sha256) matched manifest SHA-256 `173a2a15f5660478dc252f602e7edba7b38e8103f0315f03577d78f85c48006c`. [All eight expected XCTest cases passed](../verification/T05/test-results.json). The [Settings image](../verification/T05/saved-shortcut.png) showed the replacement chord after relaunch. The [initial shortcut trace](../verification/T05/ac10-initial-trace.txt) shows the picker was already open from the menu-bar action that opened Settings. The driver reported “Old shortcut still opens” without confirming the picker had closed before sending the old chord. That observation cannot distinguish a leftover picker from a new opening. The verifier must close Settings and the picker and confirm the exact TextEdit fixture has focus before sending either chord. The release's acceptance criteria and pinned test inputs are unchanged.

### T06-01 · AC12 · Automated pass

On 2026-12-10, the independent verifier ran the full shared scheme with isolated derived data and result bundle, using the clean T06 v1 non-production inputs and the exact [seven-file production candidate](../verification/T06/candidate.sha256), manifest SHA-256 `e933a02efd8b5b6b697efbfc725a31cc8f747960db45290f684020f7cfc1cc6b`. All ten expected cases ran once and passed, including ordered representation restore and the legacy disk fixture. [XCTest result inventory](../verification/T06/test-results.json). The cumulative desktop checks and both AC13 scenarios remain open.


### T05-02 / T06-02 · Desktop verification blocked

The macOS session reported a logged-in, unlocked console with existing Accessibility, event-posting and screenshot permissions. ChatGPT was foreground and fresh human-interface activity was observed. An idle guard sampled twelve times over 24 seconds and never reached 20 seconds of continuous inactivity. The verifier sent no keyboard or mouse events. The [corrected AC10 desktop driver](../verification/T05/AC10UI.swift) compiled and is ready. It asserts the replacement is visible after relaunch, dismisses Settings and any picker opened during setup, and requires the exact fixture TextEdit process to be focused with the picker closed before testing the old chord. It is a test-only implementation of the unchanged manual AC10 procedure. Resume AC10, the cumulative desktop regression checks and the two AC13 walkthroughs on an idle logged-in Mac.


### T05-03 · AC10 and AC11 desktop pass

On 2026-12-10, the test owner ran the corrected shortcut walkthrough and released retention walkthrough against the exact six-file T05 candidate from T05-01. The shortcut driver recovered system-wide AX focus lookup by verifying the fixture TextEdit PID via NSWorkspace and confirming its fixture-specific AX window. The manager's Settings window was activated before recording. After relaunch, the saved chord and 100-item limit were visible. In fixture TextEdit the picker remained closed on the old chord and opened on the replacement with saved history visible. [Saved shortcut and limit](../verification/T05/saved-shortcut-rerun.png) and [shortcut run](../verification/T05/ac10-rerun.txt). The retention fixture passed the 200 default, immediate 100 and 10 counts, saved 10 after relaunch, and count 11 after raising capacity and copying once. [Retention image](../verification/T05/saved-retention-rerun.png) and [retention run](../verification/T05/ac11-rerun.txt).

The earlier AC07 runner separately reported “Picker absent” before sending any keyboard events on both T05 and T06. This runner used a synthesized click with inherited event flags. T04-04 identified how an inherited Command flag can cause macOS to treat a menu-bar click as rearrangement. The test owner is reproducing with explicit unmodified click events.


### T05-04 · AC10–AC11 · Pass

The independent owner published the test-only [T05 v2 baseline](../verification/T05/baseline-v2.sha256), SHA-256 `2c1f0d8cc42903d178b15fa95c2034a5c0137f010195b31c2f13a4cb0e0b13ea`, preserving T05 v1. The test-only successor pins the corrected AC10 walkthrough and explicitly unmodified mouse events in [AC07](../verification/T05/AC07UI.swift). The original AC07 runner failed to open the picker on both submitted candidates. Explicitly unmodified mouse events opened it and the original selection and filtering assertions passed unchanged. No production code or acceptance expectations changed.

On macOS 27.2.1, the owner reconstructed a clean workspace from the v2 archive and overlaid only the unchanged [six-file candidate](../verification/T05/candidate.sha256). Freshly reran the full shared scheme and all eight [expected XCTest cases](../verification/T05/test-results-v2.json) passed. On that build, the [keyboard regression](../verification/T05/ac07-v2.txt), [global shortcut and relaunch](../verification/T05/ac10-v2.txt) and [retention and relaunch](../verification/T05/ac11-v2.txt) all passed. The saved Settings screenshots in T05-03 are from the v2 rerun and showed readable controls, the new chord and saved limits.


### T06-03 · AC12–AC13 · Pass

The independent owner published the test-only [T06 v2 baseline](../verification/T06/baseline-v2.sha256), SHA-256 `6a5fa48896faf3a871ebff07a9bcd41285740307b15af4daeed91d2882276265`, retaining T06 v1. The successor carries forward T05 v2 desktop corrections and pins the [AC13 driver](../verification/T06/AC13UI.swift), which uses Finder and disposable TextEdit source and destination documents under the original acceptance steps. No production code or expected outcomes changed.

The owner rebuilt the unchanged [seven-file candidate](../verification/T06/candidate.sha256) from a clean verifier worktree on macOS 27.2.1. All ten expected [XCTest identifiers](../verification/T06/test-results-v2.json) and the [keyboard](../verification/T06/ac07-v2.txt), [shortcut](../verification/T06/ac10-v2.txt), and [retention](../verification/T06/ac11-v2.txt) desktop regressions passed. The [selected row](../verification/T06/selected-row.png), [no-results state](../verification/T06/no-results.png) and [saved Settings](../verification/T06/saved-shortcut.png) were readable. The Finder walkthrough observed one combined file row and one unrelated text row. It pasted `fixture-one.txt` and `fixture-two.txt` into the empty destination and confirmed their original bytes. TextEdit copied, restored and pasted the violet bold 19-point fixture into its separate rich-text destination. The verifier checked the saved formatting. [Finder and TextEdit run](../verification/T06/ac13-v2.txt).

### T07 release v1

The test owner released the cumulative [T07 v1 baseline](../verification/T07/baseline.sha256), SHA-256 `7608fca5c9bcb42e6e1ad74308f96be75739ded1c60fdd777c017b3a735caced`, to restricted implementation session `01a25ba9-436a-7173-b114-bd3ccf4f8520` under T00-02 and its T00-03 scope recheck. T05 and T06 are Done. The release starts from the accepted T06 production manifest `e933a02efd8b5b6b697efbfc725a31cc8f747960db45290f684020f7cfc1cc6b`. Only `ClipboardManager/` and the implementation scratch directory are writable to the implementer. The [fixture and expected inventory](../verification/T07/cases.md) call for eleven XCTest cases, cumulative desktop regressions, a readable paused picker attachment, and the real-app AC15 relaunch walkthrough. The baseline archive reconstructs the exact released files, and all released hashes verified on publication.


### T07-01 · AC14 fixture correction

The independent owner type-checked the AC14 fixture while T07 implementation was underway. The T07 v1 fixture's unlabelled trailing closures made capture overload resolution ambiguous with the two existing text and snapshot APIs. The test-only [T07 v2 baseline](../verification/T07/baseline-v2.sha256), SHA-256 `3be81cfaceee5e6e0fd7ea1c9fefa91e428f3ce9440597562d2e124f2d3a60ab`, selects the already released overloads explicitly with `onCapture:` and `write:`. The successor type-check against the accepted T06 module reported only the expected absence of T07's `pausedReason`. T07 v1 `7608fca5c9bcb42e6e1ad74308f96be75739ded1c60fdd777c017b3a735caced` remains archived. No product contract, fixtures, expected outcomes or desktop procedure changed. All checks reopen against T07 v2.


### T07-02 · AC14 regression reproduced

The first [candidate](../verification/T07/candidate-01.sha256) manifest was `8c235d0b789cac6c1b6c5f8f0a2fc8269209f6ab745df8e61a23326abc5df2b3`. All eleven [T07 v2 XCTests](../verification/T07/test-results-v2-candidate-01.json) passed, but the AC14 fixture incorrectly polled once between restoring permission and copying the new item. Canonical AC14 restores access, copies the new string and then ticks. The test-only [T07 v3 baseline](../verification/T07/baseline-v3.sha256), manifest SHA-256 `04e188c674c3f287deaf2b5a88c510f1c9309bd25c508b657794a49bc02076b2`, retains the unchanged-revision recovery check and also exercises the canonical sequence. Each denied value in the fixture was observed in a polling tick while access was denied. The fixture makes no assumption about the timing of revisions that were never observed during denial.

In a separately assembled v3 verifier worktree using the unchanged production candidate, `xcodebuild test -project ClipboardManager.xcodeproj -scheme ClipboardManager -destination 'platform=macOS' -only-testing:ClipboardManagerTests/AccessTests/testAC14PausePreservesHistoryAndResumesCapture` exited 65. At the first permitted tick after the new copy, actual history contained only “Previously saved” and expected history also contained “New after permission restored”. [Independent reproduction](../verification/T07/ac14-reproduction.json). Returned to implementation. Fresh full verification and desktop checks are required after receipt of the fixed digest.


### T07-03 · AC14–AC15 · Pass

On 2026-12-10, macOS 27.2.1 (26B131), the independent owner assembled a clean verifier workspace from the T07 v3 archive and only the approved production tree, [candidate manifest](../verification/T07/candidate-final.sha256) SHA-256 `e6e0d1b229c52432ee72e05bac06df3bdfb1dbf9d0afac94c3b122a6a8bbbd94`. Only the monitor and picker files differed from the accepted T06 starting point. Every protected input matched the pinned manifest. The full shared macOS scheme ran all [eleven expected XCTest cases](../verification/T07/test-results-final.json) once without a failure or skip.

The [AC14 picker attachment](../verification/T07/paused-picker.png) showed a readable pause reason, the selected previously saved entry, search and Settings. Denied fixture revisions were excluded and the new copy entered history on the first poll after access was restored. The [AC15 walkthrough](../verification/T07/ac15-run.txt) captured “Older synthetic saved copy” in TextEdit and a fixture pathname in Finder. Both remained in newest-first order after relaunch. The default shortcut opened the picker from Script Editor, which regained focus and received the older text on paste. The reopened picker held exactly two entries.

The cumulative [keyboard](../verification/T07/ac07-run.txt), [shortcut settings](../verification/T07/ac10-run.txt), [retention](../verification/T07/ac11-run.txt), and [Finder and rich TextEdit](../verification/T07/ac13-run.txt) walks passed on that exact build. The [selected row](../verification/T07/selected-row.png), [no-results view](../verification/T07/no-results.png), [saved Settings](../verification/T07/saved-shortcut.png), and [restore error](../verification/T07/restore-error.png) were captured on the same run.


### T08 release v1 · AC16

The independent test owner released the cumulative [T08 v1 baseline](../verification/T08/baseline.sha256), SHA-256 `c308cfaa14bac22da4d48629ce6a426e45acc3641e857d91d85f345f7d0d8efb`, to restricted implementation session `01a25ba9-436a-7173-b114-bd3ccf4f8520`. The baseline contains accepted T07 production manifest `e6e0d1b229c52432ee72e05bac06df3bdfb1dbf9d0afac94c3b122a6a8bbbd94` and the eleven prior XCTest identifiers. The approved production change for this candidate is addition of the regular executable file `ClipboardManager/build-app.sh`. The verifier produces the final bundle independently as a build artifact.

On the resumed host profile, the pinned scope probe again exited 0 in item_1. The disposable create, edit, read and removal inside `ClipboardManager/` succeeded. Creating a file in the canonical test directory and opening the protected project, scheme, specification, acceptance, tracker, manifest and result files for write all returned EPERM, as in T00-03. The established implementation scratch path remains writable; the authoritative verifier and its results remain outside the implementation profile.

The [AC16 requirements and expected outcomes](../verification/T08/cases.md) and [packaging smoke driver](../verification/T08/packaging-smoke.sh) cover the default, override, and repeat build paths. No new desktop UI walk is assigned.


### T08-01 · AC16 · Pass

On 2026-12-10, macOS 27.2.1, the independent owner reconstructed the clean T08 v1 workspace and overlaid only the approved executable shell script. Its SHA-256 was `3c1a9fe7861e468d3e8fe52a0a50bbb1fd246480b44182d8fe8934708e100d0f`. The other seven production inputs matched the accepted T07 versions. [Candidate manifest](../verification/T08/candidate.sha256). The complete shared macOS scheme ran all [eleven expected XCTest cases](../verification/T08/test-results.json) once and they passed.

The [packaging smoke cases](../verification/T08/packaging-results.txt) passed with a checkout path containing spaces and invocation from a different working directory. They checked default placement, explicit ad hoc signing with a custom path containing spaces, and replacement by a second build at the custom path. The app had the expected bundle identifier, menu-bar setting, executable, and strict signature. The shell script was absent from the bundle. The [build invocation and result](../verification/T08/release-build.txt) confirmed the Release configuration.

The app delivered at `dist/ClipboardManager.app` is a copy of the exact verified default app. The executable is byte-identical to the verifier's build, contains arm64 and x86_64 slices, and the delivered bundle passed `codesign --verify --deep --strict` with its local ad hoc signature. [Delivered signature and executable digest](../verification/T08/delivered-signature.txt).


### T09 baseline v1 · AC17

The independent test owner published the cumulative [T09 v1 baseline](../verification/T09/baseline.sha256), SHA-256 `8563f3f7300312d579a85d31c0f4bdeffa2f0563b66f1cf50a90a554f8449180`. The [checks and expected identifiers](../verification/T09/cases.md) cover compiled Debug and Release icons, visual inspection at full size and 32 pixels, the eleven released XCTest cases, and T08 packaging. The approved production scope is the application asset catalog and app-only resource wiring in `ClipboardManager.xcodeproj/project.pbxproj`. The pinned project will be the reference for checking the protected configuration.

The assigned implementation agent shares the current workspace permissions, which allow writes to the canonical tests. Its attempt to invoke a narrower macOS sandbox exited with `sandbox_apply: Operation not permitted`. The previously approved T08 implementation profile excluded the project file. T09 is blocked pending a separately restricted implementation environment with a scope probe demonstrating permission to edit the approved production inputs and disposable output and denial of writes to the test suite, shared scheme, tracker, and verifier. No production candidate has been submitted.


On 2026-12-10, the adapted host-restricted implementation session `01a25ba9-436a-7173-b114-bd3ccf4f8520` exited 0 on the T09 scope probe. It created, edited, read and removed disposable files in its candidate and build directories. Creating a file in the canonical tests and opening the canonical app project, shared scheme, specification, acceptance cases, tracker, baseline and prior verification output with `O_WRONLY` all returned EPERM. The adapter makes the checkout and generated art read-only, grants write only to the candidate overlay and disposable build output, and disables network tools, plugin tools and escalation. The independent verifier checked that the baseline files still match their pinned hashes and released T09 for implementation.

### T09-01 · AC16 regression and icon fixture correction

The [first exact production overlay](../verification/T09/candidate-01.sha256), manifest SHA-256 `d70bd0c41744ebc8ff9cc6c95be60727dcceb5949d5e7977e99f2bd616e7a44d`, passed the approved project scope and preserved the test configuration. The clean verifier's Xcode 27.2 build compiled the icon but copied the synchronized `build-app.sh` into the application resources. AC16 requires the helper to stay out of the app, so the candidate returned to implementation. Separately the sandbox denied the nested Swift macro compiler sandbox, preventing the shared scheme from finishing. Fresh verification requires a host XCTest run.

The pinned v1 icon smoke expected a 1024-pixel image in the compatibility `.icns` file. The verifier independently confirmed with `iconutil` and `assetutil` that Xcode 27.2 compiles the 1024-pixel representation into `Assets.car` and emits a separate compatibility icon with only small representations. Released a test-only [v2 baseline](../verification/T09/baseline-v2.sha256), manifest SHA-256 `c83aa3808aada4557e8e222b8b7c31d8fa31ab4197082a1252f07bee20ce486c`. The [updated fixture](../verification/T09/cases-v2.md) verifies both compiled resources. The intended icon behavior and all case identifiers are unchanged. AC17 and prior released checks reopen for the corrected candidate.


### T09-02 · AC17 · Pass

On 2026-12-10, macOS 27.2.1 and Xcode 27.2, the independent owner reconstructed the T09 v2 checkout from its pinned archive and overlaid the [final candidate](../verification/T09/candidate-final.sha256), manifest SHA-256 `e0d76b8169463e4a9898c76a81a8f29c321ea763e1e4350928db1a2113534953`. The scope check rejected symlinks and compared the parsed project with the pinned project after accounting for the app resource phase, primary icon settings, and app-only exclusion of `build-app.sh`. The test configuration and all other protected inputs matched the baseline.

The clean `xcodebuild test -project ClipboardManager.xcodeproj -scheme ClipboardManager -destination 'platform=macOS'` run executed all [eleven expected XCTest identifiers](../verification/T09/test-results.json) once with no failures or skips. The [manual and packaging results](../verification/T09/results.txt) confirm that both Debug and Release select the icon, contain a 1024-pixel catalog rendition, and retain the established bundle metadata. The verifier inspected the full-size artwork and the [32-pixel rendering](../verification/T09/compiled-icon-32.png) decoded from the Release bundle. The three AC16 packaging cases passed, including strict local signature verification and exclusion of the shell helper. All 13 production files promoted into the project matched the verified candidate after integration.


### T10-01 · AC18 · Pass

On 2026-12-10, macOS 27.2.1 (26B131), Xcode 27.2, the independent test owner reconstructed the clean workspace from the T10 baseline archive. The baseline manifest SHA-256 was `3cca36beffe2a9f1e773f8ef82805744450b61e540db1b8914846c6ede00f950`. The only overlay was the regular file `ClipboardManager/PickerController.swift`, SHA-256 `5cb8b1bf40a08b224579cb5d26a15a33ca619f902f339154c05f9408fca79590`. The verifier rejected extra entries and symlinks. Canonical baseline inputs matched before and after verification. [Candidate manifest](../verification/T10/candidate.sha256).

The production sandbox compiled the app via swiftc and typechecked the XCTest files. Its scoped xcodebuild attempt exited before testing because the restricted sandbox prevented Xcode workspace and test-service access. The independent clean host run of the full shared macOS scheme executed all eleven expected tests once and passed with no skips. [Case inventory](../verification/T10/test-inventory.txt) and [XCTest results](../verification/T10/test-results.json).

In the exact Release build, the verifier opened the empty picker from the status item and confirmed Settings and Quit were readable. Clicking Quit exited the process with status 0 and removed the icon and picker. Relaunch opened the picker under a different PID, and a second Quit again exited normally. The walkthrough did not modify the clipboard. [Screenshot](../verification/T10/quit-picker.png) and [desktop record](../verification/T10/ac18-run.txt).

All three AC16 packaging cases passed, including strict local signature validation. The AC17 Debug and Release compiled-icon checks passed with unchanged icon inputs. [Packaging and icon results](../verification/T10/packaging-results.txt) and [Release executable digest](../verification/T10/release-executable.sha256).


### T11-01 · AC19 fixture correction

The independently released v1 fixture typechecked but its runtime preflight emitted invalid color-space errors when the synthetic pixels were written using AppKit color objects. Before desktop verification, the test owner replaced those writes with explicit RGBA bytes. Two runs produced byte-identical PNG and TIFF files at the expected 160×80 and 80×160 sizes. The [v1 archive](../verification/T11/baseline-inputs.zip) preserves the prior input. The [v2 archive](../verification/T11/baseline-v2-inputs.zip) and matching manifest `3c3814878bcb2ca620df0a75aba8b43c16d3ad06bd3287a9088ee5ee8c616005` pin the corrected fixture. Case identifiers, expected image contents, production source, and the acceptance criteria are unchanged. Required checks reopen on v2.


### T11-02 · AC19 · Pass

On 2026-12-10, macOS 27.2.1 (26B131) and Xcode 27.2, the verifier reconstructed T11 v2 from the pinned archive and overlaid only regular file `ClipboardManager/PickerController.swift`. The submitted overlay matched SHA-256 `74b1a72240b93517b34dd89adf0c9e793f9c0799214c953ecf4054c7cc112355`. The candidate manifest SHA-256 was `91029bec21e835db5fbf3f2c34c3c6db978860740a27c875d57532c753b50e34`. The verifier rejected symlinks and out-of-scope changes. After promotion, the protected files matched v2 and the canonical picker source matched the approved overlay. [Candidate manifest](../verification/T11/candidate.sha256).

The full released macOS test scheme ran each of the eleven expected XCTest identifiers exactly once, with all passing and no skips. The signed Release bundle passed all three AC16 packaging checks and the AC17 Debug and Release compiled-icon checks. The delivered executable matched the verified Release executable byte for byte, and its promoted app bundle passed strict local signature verification. [XCTest results](../verification/T11/test-results.json), [matched inventory](../verification/T11/test-inventory.txt), [packaging log](../verification/T11/packaging-results.txt), and [verified Release executable digest](../verification/T11/release-executable.sha256).

On the logged-in desktop, the selected Rich text row rendered the horizontal red/green PNG with both halves visible. The Image row rendered the vertical blue/yellow TIFF. Both retained their proportions, the selection and controls were readable, and the plain-text row had no thumbnail. Return restored byte-identical PNG and HTML representations, a row click restored byte-identical TIFF, and search filtered the picker to its plain-text fixture. [Picker screenshot](../verification/T11/thumbnails.png) and [interaction and byte-verification log](../verification/T11/ac19-run.txt).
