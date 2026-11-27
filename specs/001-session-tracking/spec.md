# Feature Specification: Editor Session Tracking

**Feature Branch**: `001-session-tracking`

**Created**: 2026-11-25

**Status**: Draft

**Input**: User description: "A Neovim plugin that opens a session when Neovim opens and tracks the time spent coding, the lines written and the commits made. The data is kept locally and can be viewed with a command, per project and over time."

## Clarifications

### Session 2026-11-25

- Q: Should lines added and removed count only tracked files, or also new files? → A: Tracked files only; new files count once they are added to the repository (staged or committed).
- Q: How should commits be counted, given branch switches? → A: By time window, not by branch: commits authored by the configured git user since the session started, on any branch.
- Q: If the branch is switched mid-session, how are lines counted? → A: The line baseline restarts at the switch; lines counted before the switch are kept and only later changes are added.
- Q: How is active time defined? → A: Whenever the Neovim window is in focus (including inside tmux), stopped by a long idle limit (default 5 minutes) and resumed by any interaction.
- Q: Where is the data stored? → A: In Neovim's standard data folder by default, with a setting to change the location.
- Q: With several Neovim windows in the same project, should project time add each window's active time or count each moment once? → A: Count each moment once; overlapping active time is merged in project and history totals, while each session keeps its own time.

### Session 2026-11-27

- Q: When two windows are open in the same project at once, should a commit or changed line count once or once per window in project totals? → A: Once. Sessions store the hashes of their counted commits (no names or contents), and project totals de-duplicate commits. For lines, sessions of the same project whose active periods overlap form a group, and the group contributes the largest line counts of its members instead of the sum. Each session still shows its own numbers.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Track active coding time automatically (Priority: P1)

The user starts Neovim in a project as usual. A session begins on its own, with nothing to configure or start. Time is counted whenever the Neovim window is in focus, including when it runs inside tmux (switching to another tmux pane, window or session counts as losing focus). A long period without any interaction also stops the count, so a forgotten window does not inflate the total, and the next interaction resumes it.

**Why this priority**: Time is the core number of the product, and the automatic start is what makes it usable.

**Independent Test**: Open Neovim in a project, type for a short while, leave it idle past the idle limit, return and type again, then check that the counted time includes the active periods and excludes the idle one.

**Acceptance Scenarios**:

1. **Given** Neovim is opened in a project, **When** the user starts editing, **Then** a session for that project exists and its active time increases while the user is active.
2. **Given** a running, focused session, **When** the user does nothing for longer than the idle limit, **Then** counting stops, and the idle period (apart from the idle limit itself, see Assumptions) is not counted.
3. **Given** a running session, **When** the Neovim window loses focus (another application, or another tmux pane, window or session), **Then** counting pauses until focus returns.
4. **Given** counting is paused by the idle limit, **When** the user types, moves the cursor or otherwise interacts again, **Then** counting resumes.
5. **Given** Neovim is focused and the user is only reading or thinking for less than the idle limit, **When** time passes, **Then** that time is counted.
6. **Given** the plugin is installed with no configuration, **When** Neovim opens, **Then** tracking works with the documented defaults.

---

### User Story 2 - See the current session at a glance (Priority: P1)

At any time the user runs a command and sees a short summary of the current session: the project, when it started, active time, lines added and removed, and commits made. Anything that cannot be known is shown as unavailable.

**Why this priority**: Tracking nobody can read is worthless; this is the main way to see the result.

**Independent Test**: Work for a few minutes, run the command, and confirm each shown number matches what actually happened.

**Acceptance Scenarios**:

1. **Given** a running session, **When** the user runs the summary command, **Then** the project, start time, active time, lines added, lines removed and commit count are shown.
2. **Given** the project is not under version control, **When** the user runs the summary, **Then** lines and commits are shown as "unavailable", not as zero, and time is still shown.
3. **Given** `git` is not installed, **When** the user runs the summary, **Then** the same unavailable display is used and nothing errors.

---

### User Story 3 - Never lose a session (Priority: P1)

The data survives how people really use an editor: closing the terminal, a crash, a killed process, a power loss, and several Neovim windows open at the same time. At most the last minute of activity can be missing after an abrupt end.

**Why this priority**: History is the product; losing a session on a crash makes the numbers untrustworthy.

**Independent Test**: Work for several minutes, kill Neovim abruptly, restart it, and confirm the earlier session is stored with its time up to the last checkpoint.

**Acceptance Scenarios**:

1. **Given** a running session, **When** Neovim exits normally, **Then** the final session is stored with its end time and totals.
2. **Given** a running session, **When** Neovim is killed abruptly, **Then** the stored data keeps the session with its time up to the last checkpoint (at most one checkpoint interval lost).
3. **Given** two Neovim instances open in the same or different projects, **When** both run for a while, **Then** each has its own session and neither overwrites or corrupts the other.
4. **Given** the stored data file is damaged or from an unknown newer version, **When** Neovim starts, **Then** the file is set aside untouched, a fresh store is started, and the user is told once.
5. **Given** the editor is slow or busy, **When** a checkpoint is due, **Then** typing is not blocked.

---

### User Story 4 - Count lines changed and commits (Priority: P2)

For the project's repository, the summary shows how many lines were added and removed since the session started, and how many commits the user made during the session. Lines come from the actual repository changes, so formatters, pastes and auto-save do not inflate the count beyond what really changed.

**Why this priority**: These make the summary meaningful beyond time, but the time-only product already works without them.

**Independent Test**: In a repository, add three lines and remove one, commit, make one more change, and confirm the summary shows lines and commits that match `git`'s own numbers.

**Acceptance Scenarios**:

1. **Given** a session in a repository, **When** the user adds and removes lines in tracked files, **Then** the summary shows the net result in added and removed lines compared with the state when the session began.
2. **Given** a session in a repository, **When** the user makes commits (from Neovim or another terminal), **Then** the commit count increases by the number of commits made after the session began.
3. **Given** a repository with uncommitted changes at session start, **When** the session begins, **Then** those earlier changes are not counted as this session's lines.
4. **Given** a commit is made by someone else or pulled in, **When** the summary is shown, **Then** only commits authored by the configured git user are counted.
5. **Given** the user switches branch during the session, **When** the summary is shown, **Then** the commit count is unchanged by the switch, the switch itself adds no lines, lines counted before the switch are kept, and no number is negative.

---

### User Story 5 - Review past sessions (Priority: P3)

The user can ask for a history: totals for today and this week, broken down per project, plus a list of recent sessions.

**Why this priority**: It turns one-off numbers into a record, but only after the earlier stories exist.

**Independent Test**: With sessions stored over several days and two projects, run the history command and confirm the totals per project and per period match the stored sessions.

**Acceptance Scenarios**:

1. **Given** stored sessions, **When** the user asks for history, **Then** active time, lines and commits are totalled for today and for this week, per project.
2. **Given** a session still running in another Neovim instance, **When** the history is shown, **Then** it is included up to its last checkpoint and marked as running.
3. **Given** no stored sessions, **When** the user asks for history, **Then** a clear "no sessions yet" message is shown.

---

### Edge Cases

- Neovim opened with no file or outside any project: the session is attributed to the working directory.
- Opening a file from a different project than the working directory: the session stays with the project where Neovim started.
- Very short sessions (opened and closed within seconds): stored, but not listed as separate entries in history below a documented minimum.
- The system clock changes (daylight saving, manual change, sleep and wake): time must never go negative and must not count the sleep period as active.
- The laptop sleeps with Neovim open: time during sleep is not counted.
- The data directory is not writable or the disk is full: the editor continues undisturbed, and the user is told once.
- Repository is very large: gathering lines and commits never blocks typing.
- Detached HEAD, a repository with no commits, a git worktree, or a submodule: counts follow the defined rules or show unavailable.
- Neovim is running a long-lived session across midnight: time is attributed to the days it was actually spent.
- Several sessions for the same project at once: each session keeps its own active time, but project and history totals count each moment of wall-clock time once, so a project's time never exceeds the real time elapsed.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The system MUST start a session automatically when Neovim opens, with no user action.
- **FR-002**: The system MUST end the session when Neovim exits and store its totals.
- **FR-003**: The system MUST count active time whenever the Neovim window has focus, including inside tmux, except while the idle limit has been exceeded.
- **FR-004**: The system MUST stop counting after the idle limit passes without interaction and resume on the next interaction. Any editing, cursor movement, mode change or command counts as interaction.
- **FR-005**: The system MUST attribute each session to one project, the project in which Neovim was started (the version-control root if there is one, otherwise the working directory).
- **FR-006**: The system MUST provide a command that shows the current session: project, start time, active time, lines added, lines removed and commits.
- **FR-007**: The system MUST show any value it cannot determine as unavailable, never as zero.
- **FR-008**: The system MUST count lines added and removed as the difference between the repository state when the session began and its current state, excluding changes that existed before the session began. When the checked-out branch changes mid-session, the system MUST keep the lines already counted and restart the comparison point at the switch, so the switch itself adds no lines.
- **FR-009**: The system MUST count commits as those authored by the configured git user in the project's repository with a commit time between the session start and now, on any branch. Branch switches, rebases and pulls MUST NOT change how commits are counted.
- **FR-010**: The system MUST save progress periodically (a checkpoint) so that an abrupt end loses at most one checkpoint interval.
- **FR-011**: The system MUST write data in a way that a crash during writing cannot corrupt earlier stored sessions.
- **FR-012**: The system MUST support several Neovim instances at once without losing or mixing sessions.
- **FR-013**: The system MUST set aside a damaged or unknown-version data file without overwriting it, start a fresh store, and tell the user once.
- **FR-014**: The system MUST provide a command that shows history: totals for today and this week, per project, and a list of recent sessions. Project totals MUST count overlapping active time from simultaneous sessions only once, MUST count each commit once even if several sessions saw it, and MUST NOT add the lines of sessions in the same project whose active periods overlap (the largest member counts).
- **FR-015**: The system MUST NOT block typing, startup or exit, and MUST report its own errors at most once instead of interrupting the user.
- **FR-016**: The system MUST NOT send data over the network, and MUST NOT store file contents or typed text. File names are not stored either. The only repository-derived identifiers stored are commit hashes of the user's own counted commits.
- **FR-017**: The system MUST work with no configuration, and MUST let the user change at least the idle limit, the checkpoint interval and the data location. By default data MUST be stored in Neovim's standard data folder, never inside a project.
- **FR-018**: The system MUST work on macOS and Linux with the current stable Neovim release.
- **FR-019**: The system MUST document its commands, defaults, the metric definitions and the data location.

### Key Entities

- **Session**: One run of Neovim. Attributes: project, start time, end time (or "running"), active time, lines added, lines removed, commits (each possibly unavailable), and the time of its last checkpoint.
- **Project**: The place a session is attributed to: a repository root or a working directory.
- **Checkpoint**: A periodic save of a running session's totals.
- **Settings**: The user's idle limit, checkpoint interval, history minimum and data location, with defaults.
- **Store**: The local record of all sessions, with a schema version.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: After installing the plugin with no configuration, the user sees a correct session summary within 1 minute of first opening Neovim, without any setup steps.
- **SC-002**: Active time shown is within 5% of a stopwatch that runs only while the window is focused and the user has interacted within the idle limit, over a 30-minute test containing idle periods and focus changes (the test uses a short idle limit).
- **SC-003**: After an abrupt kill, at most one checkpoint interval (default 1 minute) of activity is missing, and 100% of earlier sessions remain intact.
- **SC-004**: Neovim's startup time increases by less than 5 ms with the plugin enabled, and users cannot perceive any typing delay.
- **SC-005**: Lines added, lines removed and commits shown match the repository's own counts for the same period in all test cases.
- **SC-006**: With two Neovim instances running for an hour, both sessions are stored completely and no data is lost or mixed.
- **SC-007**: No network connections are made and no file contents are stored in any normal use.
- **SC-008**: A user finds today's and this week's totals for a project with one command and no more than 10 seconds of reading.

## Assumptions

- The user is a single developer tracking their own work on their own machine. Teams, sharing and syncing are out of scope.
- A live on-screen timer, a statusline component, charts and exports are out of scope for the first version. A statusline value may be added later.
- Definitions used in totals: "this week" is the calendar week starting Monday in local time; lines and commits of a session are attributed to the day it started, while time is split across days; durations are shown rounded down to the minute and are never rounded up.
- Lines are the net difference against the session baseline. Changes made by formatters, auto-save or paste count when they change the file's content, and are not excluded; changes that are undone before the next measurement do not count.
- Defaults: idle limit 5 minutes, checkpoint every 1 minute, and history ignores sessions shorter than 1 minute. These and the data location can be changed.
- Focus tracking inside tmux depends on the user's tmux forwarding focus events (`focus-events on`). This is documented as a requirement, and the user is told once if focus events appear unavailable.
- When the idle limit passes, the idle limit itself is counted as active (the user was probably still reading), and everything after it is not.
- A project is the version-control root of the directory Neovim was started in; outside a repository it is that directory.
- Lines are measured from changes to files the repository already tracks. Brand-new files are not counted until they are added to the repository (staged or committed), and ignored files are never counted. This is documented as a known limitation.
- Commits are counted by time window (authored by the configured git user, committed since the session started, on any branch), not by branch.
- Windows is out of scope; macOS and Linux are the targets.
- The plugin is delivered as its own installable Neovim plugin and the user's own configuration loads it.
- Project principles (local-only, no slowdown, honest metrics, crash safety, test-first, simplicity) from the constitution apply.
