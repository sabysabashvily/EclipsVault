# Coding standards: decisions from the grilling session (2026-10-20)

Working notes for drafting `CODING_STANDARDS.md`. Not committed. ADR-0020 records the framing decisions.

| # | Topic | Decision |
|---|---|---|
| 1 | Where it lives | Root `CODING_STANDARDS.md`, pointed to from `AGENTS.md`. Split per language later if the codebase grows (ADR-0020). |
| 2 | Enforcement | Anything a tool can check fails CI (ADR-0020). |
| 3 | Style source | Tool defaults (ADR-0020). See 15–17. |
| 4 | Readability bar | Google's "understood quickly" review test plus named smells with concrete triggers; no hard line limits (ADR-0020). |
| 5 | Existing code | One mechanical reformat (in `.git-blame-ignore-revs`), then touched files meet the standard (ADR-0020). |
| 6 | Comments | Explain why, never what. No tickets, sessions or history in code. Doc comments only where the name and signature don't say it. |
| 7 | Test names | Sentences everywhere: a scenario plus an outcome. Keep the C# underscore-sentence style. |
| 8 | E2E locators | Role, label and text locators only; CSS only with a reason comment. Enforced by `eslint-plugin-playwright` `no-raw-locators`. Computed-style and SVG checks only in tests named as visual-parity tests, which the redesign deletes. |
| 9 | E2E structure | One spec file per page or flow; page objects with named parts and actions, assertions stay in tests. Applied area by area as files are touched. |
| 10 | Commit messages | Subject of 72 characters or fewer, one behaviour sentence; a body explaining why when not obvious. CI fails a PR whose commit subjects are too long. |
| 11 | Order of work | A standards foundation PR before Area 2: guide + `AGENTS.md` pointer, formatter checks, Playwright lint rule, mechanical reformat commits, commit-subject check. Starts after #70 merges. |
| 12 | Shape of the guide | Each rule: one line, a one-line why, a ❌/✅ example from this repo. About 150 lines or fewer. Tool-enforced rules get only "enforced by X". |
| 13 | Readability reviewer | A different model from the author (Codex writes → Claude reviews, and vice versa). Fallback: same model, fresh session, stated in the report. |
| 14 | Owner's check | Every ticket report carries 2–3 short excerpts of new code (most complex function, one test, one page object or template) for the owner's "read without hesitation" check. |
| 15 | Prettier | Keep the current `.prettierrc` (Angular's generated default: printWidth 100, single quotes, Angular HTML parser). Angular UI folder only (never legal docs). `schema.generated.ts` is in `.prettierignore`. |
| 16 | C# `.editorconfig` | dotnet/docs file with two changes, each commented: `charset = utf-8` (no BOM), and no Security-category override (TOTP needs HMAC-SHA1, RFC 6238). |
| 17 | C# style rules as errors | Formatting (IDE0055) and `using` order only. Promote another rule only when the same review finding repeats, one rule per small commit. |

Measured 2026-10-20 (scratch worktree): IDE rules at `warning` fail the build once `EnforceCodeStyleInBuild` is on. Real C# reformat = 71 whitespace fixes in 8 files, 6 using orderings, 1 final newline; unit tests 619 pass. Prettier with the current `.prettierrc` changes 49 files; no ESLint/Prettier conflicts.
