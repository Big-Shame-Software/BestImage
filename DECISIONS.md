# Decisions

## D-0001 — Ship the copy-by-default, macOS 27 release as 2.0.0, not 1.3.0

Date: 2026-11-28
Status: Implemented
Approval: User-approved
Made by: user, on the lead's recommendation

**Decision:** The release planned as 1.3.0 ships as 2.0.0 (build 5).

**Why:** Under the Big Shame versioning rules, raising the minimum macOS and changing documented behaviour are breaking changes. This release raises the minimum from macOS 15 to macOS 27, and scoring now saves a score-named copy by default, where 1.2.0's README said files are renamed in place.

**Alternatives:** Keep 1.3.0 as planned, as a logged exception to the rules.

**Consequences:** The changelog entry opens with a Breaking line telling users how to get the old rename behaviour back (Settings, turn off "Copy with score instead of renaming"). The plan document and backlog that say 1.3.0 are left as history.

**Verified:** Debug tests pass (69 of 69). The Release build from a neutral path reports CFBundleShortVersionString 2.0.0, CFBundleVersion 5 and LSMinimumSystemVersion 27.0. bss-check on the repo and the built app is clean.

## D-0002 — Labels say "copy" when copying is on

Date: 2026-11-28
Status: Implemented
Approval: User-approved
Made by: user, on the lead's recommendation after the screenshot try run

**Decision:** The header subtitle, the drag-hover heading, the open panel's confirm button, and the row statuses before and after a failure now follow the "Copy with score instead of renaming" setting: "save a scored copy", "Release to score and copy", **Score and Copy**, "Ready to copy", "Copy failed". With copying off they read as before. In the Crop section the panel's button is **Add**.

**Why:** 2.0.0 makes copying the default, and the old labels said "rename" while nothing was renamed.

**Alternatives:** Ship 2.0.0 with the old labels and fix them in 2.0.1, listing them as known issues.

**Consequences:** The fix is part of 2.0.0, which had not been pushed, so there's no separate changelog line. `PanelCoordinator.chooseImages` now takes the button title as a parameter.

**Verified:** 69 of 69 tests pass. The try run screenshots show the new subtitle.

## D-0003 — Publish user docs under docs/

Date: 2026-11-28
Status: Implemented
Approval: Agent-selected, not user-approved (the owner asked for docs; the location and the doc set are the lead's)
Made by: lead; pages drafted by the technical-writer subagent (Sonnet)

**Decision:** The full bss-docs set (Quick Start, two task guides, Reference, Troubleshooting, Limitations, Build, index) and the screenshots go in `docs/` and are tracked. The repo-local exclude rule changed from all of `docs/` to `docs/*-plan.md`, `docs/screenshots.md` and `docs/samples/`, so plans and the shot manifest stay local.

**Why:** The crop window takes the app past the 15-control limit for a single user guide. The README links to `docs/`.

**Alternatives:** A single USER-GUIDE.md, or keeping all docs local.

**Consequences:** The pages are stamped 2.0.0 as `draft`. A new version must re-run the stale check.

**Verified:** barker-check lint shows 0 findings on every page. The stale check finds no missing images.
