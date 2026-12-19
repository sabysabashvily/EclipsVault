# Coding standards and readability review: what Google, Microsoft and open-source projects publish

Researched 2026-10-20 against primary sources only. Every bullet links to the page that says it;
quotes were checked against the fetched page text. Anything I could not confirm is marked "not verified".

## Answer

All three camps say the same thing in layers. First, a machine formats the code, so nobody reads or
reviews whitespace (gofmt, clang-format, Prettier, `dotnet format`). Second, analyzers and linters
catch error-prone constructs and fail the build or the review, but only with rules that have few
false positives (Tricorder, Error Prone, Roslyn `CA`/`IDE` rules, ESLint). Third, a short written
guide covers what tools cannot check. Every rule in it gives its reason and is judged by whether it
helps the *reader* ("optimize for the reader", "rules must pull their weight"). Fourth, a human
reviews for readability, and Google makes that a formal approval ("readability"). Tests have their own
widely shared style: test behaviour through the public API, as a user would; no logic in tests; DAMP
rather than DRY; names that state the scenario and the outcome. In browser tests this means
role and label locators, not CSS or DOM structure. For a solo developer whose code is written by
agents, the transferable part is: put everything mechanical into CI first, then write a short,
checkable guide. Anthropic's Claude Code docs give the same advice for `CLAUDE.md`: be concise,
specific and verifiable, and use hooks for anything that must always happen.

## Summary table

| Layer | What Google does | What Microsoft/.NET does | Open-source norm | EclipsVault today |
|---|---|---|---|---|
| Formatter | Formatter required per language (clang-format, gofmt, yapf wrapper, dartfmt, buildifier), checked at presubmit ([SWE ch. 8](https://abseil.io/resources/swe-book/html/ch08.html)) | `dotnet format` reads `.editorconfig`; `--verify-no-changes` for CI ([docs](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-format)); dotnet/runtime ships a root `.editorconfig` and uses dotnet-format ([coding-style.md](https://github.com/dotnet/runtime/blob/main/docs/coding-guidelines/coding-style.md)) | Prettier (JS/TS/HTML/CSS/Markdown/YAML) with almost no options ([option philosophy](https://prettier.io/docs/option-philosophy)); Black/Ruff for Python | **C#: none.** No root `.editorconfig`, no format step in CI. **Angular:** `.editorconfig` and `.prettierrc` exist, `prettier` is a devDependency, but no script or CI step runs it |
| Analyzers / linters | Tricorder in code review, Error Prone and clang-tidy in the compiler, under 10% effective false positives ([SWE ch. 20](https://abseil.io/resources/swe-book/html/ch20.html)) | Roslyn `CA` quality rules on by default, `IDE` style rules **off on command-line builds** unless `EnforceCodeStyleInBuild` ([overview](https://learn.microsoft.com/en-us/dotnet/fundamentals/code-analysis/overview)) | ESLint + typescript-eslint `recommended` + `stylistic`; angular-eslint. Formatting is left to Prettier | `TreatWarningsAsErrors`, `AnalysisLevel` 10.0, `CodeAnalysisTreatWarningsAsErrors` in `Directory.Build.props`. No `EnforceCodeStyleInBuild`, so no `IDE` rule runs in CI. Angular: `npm run lint` in CI with `recommended`, `stylistic`, angular-eslint TS, template and accessibility configs |
| Written guide | Per-language guides with reasons for each rule; five principles ([SWE ch. 8](https://abseil.io/resources/swe-book/html/ch08.html)) | [C# coding conventions](https://learn.microsoft.com/en-us/dotnet/csharp/fundamentals/coding-style/coding-conventions), [Framework Design Guidelines naming](https://learn.microsoft.com/en-us/dotnet/standard/design-guidelines/general-naming-conventions), [runtime coding-style.md](https://github.com/dotnet/runtime/blob/main/docs/coding-guidelines/coding-style.md) (20 rules) | [Angular style guide](https://angular.dev/style-guide) (organize by feature, one concept per file) | `AGENTS.md`: architecture, security invariants, one enum per file, and a one-sentence commit-message rule. Nothing else on naming, comments, tests or readability |
| Readability review | Formal "readability" approval on every CL; review approves once the CL "definitely improves the overall code health" ([standard](https://google.github.io/eng-practices/review/reviewer/standard.html)) | Not a published formal process (not verified that one exists) | PR review with the style guide as the authority | Owner review plus the `code-review` skill (Standards and Spec axes); the "Standards" axis has no written standard to check against |
| Test style | Behaviours via public APIs, no logic, DAMP, descriptive names, unchanging tests ([SWE ch. 12](https://abseil.io/resources/swe-book/html/ch12.html)) | [Unit testing best practices](https://learn.microsoft.com/en-us/dotnet/core/testing/unit-testing-best-practices): three-part names, AAA, no logic, helper methods over setup | Playwright: user-visible behaviour, role locators, page objects; Testing Library: "resemble the way your software is used" | C# tests use sentence-style names (435 of 444 test methods in `EclipsVault.Tests` contain `_`). e2e: 105 `getByRole`, 32 `getByLabel`, 14 `getByText`, **214 `.locator(`** calls, mostly CSS classes. `sidebar.ts` reads computed styles and SVG attributes. `sign-in.spec.ts` is 1,215 lines. No page objects |

## 1. Automatic formatters

- **Go made formatting a non-question.** Effective Go: "Formatting issues are the most contentious but the
  least consequential"; with Go "we take an unusual approach and let the machine take care of most
  formatting issues". If gofmt's answer looks wrong, "rearrange your program (or file a bug about gofmt),
  don't work around it" ([Effective Go](https://go.dev/doc/effective_go)).
- The proverb "Gofmt's style is no one's favorite, yet gofmt is everyone's favorite" comes from Rob Pike's
  Gopherfest 2015 talk, listed at [go-proverbs.github.io](https://go-proverbs.github.io/). It is not on go.dev itself.
- **Google enforces formatters at presubmit.** "before code can be submitted, a service checks whether
  running the formatter on the code produces any diffs. If it does, the submit is rejected"; Google
  uses "clang-format for C++; an in-house wrapper around yapf for Python; gofmt for Go; dartfmt for Dart;
  and buildifier" ([SWE ch. 8](https://abseil.io/resources/swe-book/html/ch08.html)). The same chapter's gofmt
  case study: a standard format "wouldn't be everyone's favorite, it would be good enough to eliminate this
  wasted time" (ibid.).
- **Formatting is not a reviewer's job.** "pointing out formatting errors is not a good use of a human
  reviewer's time"; "Anything that can be fixed automatically should be fixed automatically"
  ([SWE ch. 20](https://abseil.io/resources/swe-book/html/ch20.html)). Automation "allows the reviewers to
  focus on more important concerns than formatting" ([SWE ch. 9](https://abseil.io/resources/swe-book/html/ch09.html)).
- **Prettier: few options, on purpose.** "By far the biggest reason for adopting Prettier is to stop all the
  on-going debates over styles" ([Why Prettier](https://prettier.io/docs/why-prettier)). "Prettier has a few
  options because of history. But we won't add more of them"; "the more options Prettier has, the further
  from the above goal it gets" ([Option philosophy](https://prettier.io/docs/option-philosophy)). Its first
  requirement is to "output valid code that has the exact same behavior as before formatting"
  ([Rationale](https://prettier.io/docs/rationale)).
- Prettier covers TypeScript, Angular templates, HTML, CSS/SCSS, JSON, Markdown and YAML
  ([What is Prettier](https://prettier.io/docs/)). `prettier . --check` lists unformatted files for CI
  ([CLI](https://prettier.io/docs/cli)).
- **Prettier and linters split the work.** "use Prettier for formatting and linters for catching bugs!"
  ([Prettier vs. Linters](https://prettier.io/docs/comparison)); use `eslint-config-prettier` to turn off
  lint rules that "conflict or are unnecessary with Prettier"
  ([Integrating with linters](https://prettier.io/docs/integrating-with-linters)).
- **.NET: `dotnet format` plus `.editorconfig`.** `dotnet format` "applies style preferences and static
  analysis recommendations"; preferences "will be read from an .editorconfig file, if present, otherwise a
  default set of preferences will be used"; `--verify-no-changes` "Terminates with a non zero exit code if
  any files would have been formatted" ([dotnet format](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-format)).
- dotnet/runtime's guide: "The general rule we follow is 'use Visual Studio defaults'", with a root
  `.editorconfig` "enabling C# auto-formatting" and dotnet-format to keep the style consistent over time
  ([coding-style.md](https://github.com/dotnet/runtime/blob/main/docs/coding-guidelines/coding-style.md);
  [.editorconfig](https://github.com/dotnet/runtime/blob/main/.editorconfig)). Microsoft's docs also suggest
  that "you can copy the dotnet/docs .editorconfig" as a starting point
  ([C# conventions](https://learn.microsoft.com/en-us/dotnet/csharp/fundamentals/coding-style/coding-conventions)).
- **Python (brief).** Black: "By using Black, you agree to cede control over minutiae of hand-formatting"
  ([Black](https://black.readthedocs.io/en/stable/)). Ruff's formatter is "designed as a drop-in replacement
  for Black" and has `ruff format --check` ([Ruff formatter](https://docs.astral.sh/ruff/formatter/)).

## 2. Linters and analyzers

- **Google: static analysis lives in the workflow.** Tricorder "came out of several failed attempts to
  integrate static analysis with the developer workflow"; "Make static analysis part of the core developer
  workflow"; checks should "Produce less than 10% effective false positives"
  ([SWE ch. 20](https://abseil.io/resources/swe-book/html/ch20.html)).
- **Error or nothing.** Google found "developers ignore compiler warnings", so "We either enable a compiler
  check as an error (and break the build) or don't show it in compiler output" (ibid.).
- **Error Prone** "hooks into your standard build, so all developers run it without thinking" and "produces
  suggested fixes" ([errorprone.info](https://errorprone.info/)). SWE ch. 8 names clang-tidy and Error Prone
  as how Google automates rule enforcement ([SWE ch. 8](https://abseil.io/resources/swe-book/html/ch08.html)).
- **Roslyn analyzers.** For .NET 5+ "code analysis is enabled by default". Rules are `CA` (quality) or `IDE`
  (style). Code-style analysis "is disabled, by default, for all .NET projects on command-line builds". To run
  it on build: "Set the MSBuild property EnforceCodeStyleInBuild to true" and set each `IDE` rule's
  severity in `.editorconfig` ([Code analysis overview](https://learn.microsoft.com/en-us/dotnet/fundamentals/code-analysis/overview)).
- **`AnalysisLevel`.** A version value such as `10.0` uses "The set of rules that was available for the .NET 10
  release ... even if newer rules are available"; compound values like `10.0-recommended` also pick a mode.
  With `EnforceCodeStyleInBuild`, it "affects code-style (IDEXXXX) rules" too
  ([MSBuild props](https://learn.microsoft.com/en-us/dotnet/core/project-sdk/msbuild-props)). Modes run from
  `None` and `Default` through `Minimum` and `Recommended` to `All`
  ([overview](https://learn.microsoft.com/en-us/dotnet/fundamentals/code-analysis/overview)).
- Note: `CodeAnalysisTreatWarningsAsErrors` covers "code quality analysis warnings (CAxxxx)"
  ([MSBuild props](https://learn.microsoft.com/en-us/dotnet/core/project-sdk/msbuild-props)). Whether `IDE`
  rules raised to warning then fail under the repo's `TreatWarningsAsErrors` is likely but **not verified** here.
- **ESLint** "helps you find and fix problems", "from potential runtime bugs, to not following best
  practices, to styling issues" ([ESLint core concepts](https://eslint.org/docs/latest/use/core-concepts/)).
  typescript-eslint suggests `recommended` and `stylistic` for projects without typed linting
  ([configs](https://typescript-eslint.io/users/configs)).
- **angular-eslint does not do formatting:** "We will not be maintaining code formatting rules in this
  project" ([angular-eslint README](https://github.com/angular-eslint/angular-eslint)).

## 3. Written style guides

- **SWE at Google ch. 8: five principles.** Rules must "Pull their weight", "Optimize for the reader", "Be
  consistent", "Avoid error-prone and surprising constructs", "Concede to practicalities when necessary".
  "We value 'simple to read' over 'simple to write.'" "Not everything should go into a style guide." "If
  just one or two engineers are getting something wrong, adding to everyone's mental load by creating
  new rules doesn't scale" ([SWE ch. 8](https://abseil.io/resources/swe-book/html/ch08.html)).
- **Every rule gives its reason.** "For each ruling in the guide, we aim to include the pros and cons that were
  weighed with an explanation of the decision"; "Documenting the reasoning behind a given decision gives us
  the advantage of being able to recognize when things need to change". Google "strongly prefer[s] to automate
  enforcement with tooling" (ibid.).
- **Google TypeScript guide's own test for a rule:** "the default answer should be leave it out". Rules exist
  to avoid known-bad patterns, keep code consistent across irrelevant variations, and keep it maintainable.
  "If it's possible to implement your rule as an automated check that is often a good sign"; for an
  unsettled question, "do what the other code in the same file is already doing"
  ([TS style guide](https://google.github.io/styleguide/tsguide.html)). Names "must be descriptive and clear
  to a new reader"; avoid JSDoc that "just restate[s] the parameter name and type" (ibid.).
- **Google Go style, readability attributes "in order of importance":** Clarity, Simplicity, Concision,
  Maintainability, Consistency. Clarity has two facets: "What is the code actually doing?" and "Why is the
  code doing what it does?" ([Go style guide](https://google.github.io/styleguide/go/guide)).
- **Google guides for non-code files**, which match the owner's "any file" bar:
  - Shell: a script "more than 100 lines long, or that uses non-straightforward control flow logic"
    should be rewritten in a structured language; ShellCheck "is recommended for all scripts"
    ([Shell guide](https://google.github.io/styleguide/shellguide.html)).
  - HTML/CSS: use class names "that reflect the purpose of the element"
    ([HTML/CSS guide](https://google.github.io/styleguide/htmlcssguide.html)).
  - Markdown: "A small set of fresh and accurate docs is better than a sprawling, loose assembly"
    ([Markdown guide](https://google.github.io/styleguide/docguide/style.html)).
  - The guide index points to "How to Write a Git Commit Message" for commits
    ([styleguide index](https://google.github.io/styleguide/)).
- **Microsoft C# conventions.** Its goals are correctness, teaching, consistency and adoption. It advises
  "Use var only when a reader can infer the type from the expression" and "Write code with clarity and
  simplicity in mind" ([C# coding conventions](https://learn.microsoft.com/en-us/dotnet/csharp/fundamentals/coding-style/coding-conventions)).
  Naming: "Prefer clarity over brevity"; PascalCase for types and methods; camelCase for parameters and locals;
  `_` prefix for private fields ([Identifier names](https://learn.microsoft.com/en-us/dotnet/csharp/fundamentals/coding-style/identifier-names)).
- **Framework Design Guidelines:** "DO favor readability over brevity"; "DO NOT use abbreviations or
  contractions as part of identifier names"; "DO NOT use Hungarian notation"
  ([General naming conventions](https://learn.microsoft.com/en-us/dotnet/standard/design-guidelines/general-naming-conventions)).
- **dotnet/runtime coding-style.md** gives 20 concrete rules: Allman braces, four spaces, `_camelCase`
  fields with `s_` for statics, `var` only when the type is named on the right, `nameof`, and seal private
  types. Rule 9: "the existing style in that file takes precedence"
  ([coding-style.md](https://github.com/dotnet/runtime/blob/main/docs/coding-guidelines/coding-style.md)).
- **Angular style guide** ([angular.dev/style-guide](https://angular.dev/style-guide)):
  - "Organize your project by feature areas"; "avoid creating directories like components, directives, and
    services".
  - "Avoid overly generic file names like helpers.ts, utils.ts, or common.ts".
  - "Prefer focusing source files on a single concept". "When in doubt, go with the approach that leads to
    smaller files".
  - Keep tests next to the code they test. Name event handlers "for what they do". Avoid "overly complex
    logic in templates". Mark Angular-initialised properties `readonly`; use `protected` for template-only
    members. "When in doubt, prefer consistency".

## 4. Readability review

- **Google's readability certification.** "Every changelist (CL) requires readability approval". People
  with readability "consistently write clear, idiomatic, and maintainable code". It covers "language idioms,
  code structure, API design, appropriate use of common libraries, documentation, and test coverage".
  Reviewers "provide relevant citations for their comments" so authors learn the rationale. CLs by
  authors with readability "take statistically significantly less time to review and submit"
  ([SWE ch. 3](https://abseil.io/resources/swe-book/html/ch03.html)).
- **Three approvals per change:** LGTM (correctness and comprehension), owners, and readability
  ([SWE ch. 9](https://abseil.io/resources/swe-book/html/ch09.html)). The same chapter says "code itself is a
  liability" and to "comment liberally" within the implementation. Small changes "should generally be limited
  to about 200 lines of code" (ibid.).
- **The approval bar.** "reviewers should favor approving a CL once it is in a state where it definitely
  improves the overall code health ... even if the CL isn't perfect"; "there is no such thing as 'perfect'
  code—there is only better code"; "On matters of style, the style guide is the absolute authority". Polish
  points get a "Nit:" prefix ([The Standard of Code Review](https://google.github.io/eng-practices/review/reviewer/standard.html)).
- **What to look for** ([What to look for](https://google.github.io/eng-practices/review/reviewer/looking-for.html)):
  - Complexity: "'Too complex' usually means 'can't be understood quickly by code readers'", and
    "Reviewers should be especially vigilant about over-engineering".
  - Naming: "A good name is long enough to fully communicate what the item is or does, without being so long
    that it becomes hard to read".
  - Comments: "comments are useful when they explain why some code exists, and should not be explaining what
    some code is doing. If the code isn't clear enough to explain itself, then the code should be made
    simpler".
  - Tests: "Don't accept complexity in tests just because they aren't part of the main binary".
  - Review every line.
- **Small CLs:** "the right size for a CL is one self-contained change"; "100 lines is usually a reasonable
  size ... and 1000 lines is usually too large" ([Small CLs](https://google.github.io/eng-practices/review/developer/small-cls.html)).
- **Change descriptions:** the first line is a "Short summary of what is being done. Complete sentence,
  written as though it was an order". The body says why: "Reading source code may reveal what the software is
  doing but it may not reveal why it exists" ([CL descriptions](https://google.github.io/eng-practices/review/developer/cl-descriptions.html)).

## 5. Test style

- **SWE at Google ch. 12** ([Unit Testing](https://abseil.io/resources/swe-book/html/ch12.html)):
  - Unchanging tests: once written, a test "never needs to change unless the requirements of the system
    under test change".
  - Test through the public API: call the system "in the same way its users would".
  - Test state, not interactions.
  - Complete and concise: "A test is complete when its body contains all of the information a reader needs".
  - "rather than writing a test for each method, write a test for each behavior".
  - Names: "A test's name should summarize the behavior it is testing", covering both the actions and the
    expected outcome.
  - "stick to straight-line code over clever logic".
  - "test code should often strive to be DAMP" ("Descriptive And Meaningful Phrases").
  - "The best validation helper methods assert a single conceptual fact about their inputs".
- **Google Testing Blog, same points:**
  - Implementation details "shouldn't need to be exposed to tests" ([Test Behavior, Not Implementation](https://testing.googleblog.com/2013/08/testing-on-toilet-test-behavior-not.html)).
  - "simplicity is more important than flexibility in tests" ([Don't Put Logic in Tests](https://testing.googleblog.com/2014/07/testing-on-toilet-dont-put-logic-in.html)).
  - Put "both the scenario and the expected outcome in the test name" ([Descriptive Test Names](https://testing.googleblog.com/2014/10/testing-on-toilet-writing-descriptive.html)).
  - A change-detector test "is a transformation of the same information in the code under test" and "breaks
    in response to any change" ([Change-Detector Tests](https://testing.googleblog.com/2015/01/testing-on-toilet-change-detector-tests.html)).
  - DAMP "emphasizes readability over uniqueness" ([Tests Too DRY?](https://testing.googleblog.com/2019/12/testing-on-toilet-tests-too-dry-make.html)).
- **Microsoft unit-test practices** ([Unit testing best practices](https://learn.microsoft.com/en-us/dotnet/core/testing/unit-testing-best-practices)):
  - Names have three parts: the method, the scenario and the expected behaviour.
  - Arrange, Act, Assert. "Readability is one of the most important aspects when writing a unit test".
  - Avoid magic strings.
  - "avoid manual string concatenation, logical conditions, such as if, while, for, and switch".
  - One Act per test. Use helper methods instead of Setup and Teardown. Test private methods through public
    ones.
- **Playwright** ([Best practices](https://playwright.dev/docs/best-practices)):
  - "Test user-visible behavior". Avoid "implementation details such as ... the CSS class of some element".
  - "Prefer user-facing attributes to XPath or CSS selectors"; "Your DOM can easily change".
  - Make each test isolated. Use web-first assertions.
- **Playwright locators:** "we recommend prioritizing user-facing attributes and explicit contracts such as
  page.getByRole()"; "CSS and XPath are not recommended as the DOM can often change"
  ([Locators](https://playwright.dev/docs/locators)).
- **Playwright page objects** "simplify authoring by creating a higher-level API which suits your
  application and simplify maintenance by capturing element selectors in one place"
  ([Page object models](https://playwright.dev/docs/pom)). The page describes them as an option, not a
  requirement.
- **Testing Library:** "The more your tests resemble the way your software is used, the more confidence they
  can give you" ([Guiding principles](https://testing-library.com/docs/guiding-principles)). Query priority:
  role first; `getByTestId` only "for cases where you can't match by role or text"
  ([Queries](https://testing-library.com/docs/queries/about)).
- **Angular** now defaults to Vitest for new CLI projects ([Testing](https://angular.dev/guide/testing)).
  Beyond keeping spec files next to their code ([style guide](https://angular.dev/style-guide)), I found no
  Angular-specific test *style* rules.

## What applies to a solo developer whose code is mostly written by AI agents

**From the sources:**

- **Automate everything mechanical first, and fail on it.** Google prefers "technical enforcement"
  ([SWE ch. 8](https://abseil.io/resources/swe-book/html/ch08.html)) and "error or nothing" for checks
  ([SWE ch. 20](https://abseil.io/resources/swe-book/html/ch20.html)). For an agent-written repo this means
  a formatter check in CI for C# (`dotnet format --verify-no-changes`
  ([docs](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-format))) and for TS/HTML/CSS/Markdown
  (`prettier . --check` ([CLI](https://prettier.io/docs/cli))). Agents then cannot drift, and review never
  spends time on layout.
- **Take a tool's defaults instead of inventing a style.** Prettier won't add options
  ([Option philosophy](https://prettier.io/docs/option-philosophy)). dotnet/runtime's rule is "use Visual
  Studio defaults" ([coding-style.md](https://github.com/dotnet/runtime/blob/main/docs/coding-guidelines/coding-style.md)).
  Microsoft suggests copying the dotnet/docs `.editorconfig` ([C# conventions](https://learn.microsoft.com/en-us/dotnet/csharp/fundamentals/coding-style/coding-conventions)).
- **Turn on the style analyzers deliberately.** `IDE` rules do not run on the CLI build without
  `EnforceCodeStyleInBuild` ([overview](https://learn.microsoft.com/en-us/dotnet/fundamentals/code-analysis/overview)).
  The repo already pins `AnalysisLevel`, as the docs suggest, so rule upgrades stay deliberate
  ([MSBuild props](https://learn.microsoft.com/en-us/dotnet/core/project-sdk/msbuild-props)).
- **Keep the written guide short, give each rule a reason, and make it checkable.** Not everything belongs in
  the guide, and each ruling explains its reasoning ([SWE ch. 8](https://abseil.io/resources/swe-book/html/ch08.html)).
  "the default answer should be leave it out" ([TS guide](https://google.github.io/styleguide/tsguide.html)).
- **Anthropic's Claude Code docs say the same about agent instructions:**
  - "The more specific and concise your instructions, the more consistently Claude follows them". Write
    instructions "concrete enough to verify": "'Use 2-space indentation' instead of 'Format code properly'"
    ([Memory](https://code.claude.com/docs/en/memory)).
  - Target "under 200 lines per CLAUDE.md file. Longer files consume more context and reduce adherence"; if
    two instructions contradict, "Claude may pick one arbitrarily"; move instructions for one part of the
    codebase into path-scoped rules (ibid.).
  - For each line, ask "Would removing this cause Claude to make mistakes?"; "Bloated CLAUDE.md files cause
    Claude to ignore your actual instructions!" ([Best practices](https://code.claude.com/docs/en/best-practices)).
  - Include "Code style rules that differ from defaults". Exclude "Standard language conventions Claude
    already knows" and "Self-evident practices like 'write clean code'" (ibid.).
  - "Unlike CLAUDE.md instructions which are advisory, hooks are deterministic". "Give Claude a way to verify
    its work", such as a test suite, build exit code or linter (ibid.).
- **Use the review bar as written.** Approve when a change "definitely improves the overall code health".
  Judge complexity by whether the code "can't be understood quickly by code readers". Watch for
  over-engineering ([standard](https://google.github.io/eng-practices/review/reviewer/standard.html);
  [looking-for](https://google.github.io/eng-practices/review/reviewer/looking-for.html)). Keep changes small
  ([small CLs](https://google.github.io/eng-practices/review/developer/small-cls.html)).
- **Copy the test rules almost verbatim.** They are concrete, checkable and come with reasons (sources in
  section 5).

**Inference (my reasoning, not sourced fact):**

- *Inference:* Agents tend to make an assertion as strong as possible: they pin exact markup, computed
  styles, SVG geometry or CSS classes. That makes change-detector tests, the pattern the Testing Blog calls
  harmful. `e2e/sidebar.ts`, which returns computed styles and SVG attributes, is an example of what to
  decide on. A rule like "assert what a person perceives (role, name, text, state), not how it is built"
  addresses it, and it can be partly checked by counting `.locator('.` calls.
- *Inference:* Agents add to whatever file is already open, so test files and helpers grow into
  multi-purpose units (`sign-in.spec.ts` is 1,215 lines). Angular's "one concept per file" and
  Google's "single conceptual fact" helpers give a ready-made limit.
- *Inference:* Agents write comments that restate the code or narrate the change ("now also handles X"). The
  "explain why, not what" rule ([looking-for](https://google.github.io/eng-practices/review/reviewer/looking-for.html))
  is enough. A second rule is worth adding: a comment must not mention the ticket, the session or the history.
- *Inference:* Two agents (Claude Code and Codex) reading different instruction files will drift unless the
  standard lives in one place that both read. `CLAUDE.md` already imports `AGENTS.md`, so the standard could
  live there or in a file that `AGENTS.md` points to.
- *Inference:* Long, clause-heavy commit subjects (see recent `git log`) satisfy "one sentence" but not
  "short summary" ([CL descriptions](https://google.github.io/eng-practices/review/developer/cl-descriptions.html)).
  A length cap would make the rule checkable.

## Where EclipsVault stands (verified by reading files on `area-1-self-service`, 2026-10-20)

| Item | State | Where |
|---|---|---|
| `TreatWarningsAsErrors`, `EnableNETAnalyzers`, `AnalysisLevel` 10.0, `CodeAnalysisTreatWarningsAsErrors` | Present | `Directory.Build.props` |
| `EnforceCodeStyleInBuild` | Absent, so `IDE` rules do not run in CI builds | `Directory.Build.props`, no `.csproj` sets it |
| Root `.editorconfig` | Absent. Only `EclipsVault.AngularUi/.editorconfig` exists (2-space, single quotes for `.ts`) | repo root |
| `dotnet format` in CI | Absent | `.github/workflows/ci.yml` |
| ESLint in CI | `npm run lint` (ng lint with typescript-eslint `recommended` + `stylistic`, angular-eslint TS/template/accessibility, the ADR-0013 bypass ban; e2e lint and `tsc`) | `ci.yml` line 149, `eslint.config.js`, `package.json` |
| Prettier | `prettier` ^3.8.1 in devDependencies, `.prettierrc` (printWidth 100, singleQuote, Angular HTML parser). No npm script and no CI step runs it | `EclipsVault.AngularUi/package.json`, `.prettierrc` |
| Angular folder layout | Already by feature: `access`, `account`, `activity`, `security`, `shell`, `shared`, `sign-ins`, `ui-api` | `EclipsVault.AngularUi/src/app/` |
| Written readability guidance | None. `AGENTS.md` covers build, architecture, security invariants, "One enum per file" and a one-sentence commit-message rule | `AGENTS.md` |
| e2e locators | 105 `getByRole`, 32 `getByLabel`, 14 `getByText`, 214 `.locator(` (most common: `.activity-feed > li`, `style, [style]`, `.palette-input`, `.sidenav a.active`) | `EclipsVault.AngularUi/e2e/` |
| e2e structure | One spec file (`sign-in.spec.ts`, 1,215 lines) plus per-page helper modules (`activity.ts`, `sidebar.ts`, `security.ts`, ...). No page-object classes | `EclipsVault.AngularUi/e2e/` |

## Not verified

- Whether `IDE` rules set to `warning` in `.editorconfig` fail this repo's build through `TreatWarningsAsErrors`
  once `EnforceCodeStyleInBuild` is on. The docs state `CodeAnalysisTreatWarningsAsErrors` covers `CA`
  rules only. Try it on a branch.
- Whether Microsoft runs a formal readability-certification process like Google's. I found no published one.
- The full text of angular-eslint's `docs/FORMATTING_RULES.md`. I read only the README's TL;DR.
- Angular-specific test-style guidance beyond the style guide's file-placement rules. I found none on the
  testing overview page.
- Nothing here describes Anthropic's, OpenAI's or xAI's internal style guides. They are not published.

## Open questions for the grilling session

1. **Prettier: defaults or the current `.prettierrc`?** Keep `printWidth 100` + `singleQuote`, or go to pure
   defaults as Prettier's philosophy suggests? Does it run on HTML, SCSS, Markdown and YAML too, and on
   `docs/`? Is CI `prettier . --check` or an autofix? Add `eslint-config-prettier`?
2. **C# formatting: copy dotnet/runtime's `.editorconfig`, dotnet/docs', or write a minimal one?** Turn on
   `EnforceCodeStyleInBuild` and `dotnet format --verify-no-changes` in CI? Which `IDE` rules become
   errors? Is there one big reformat commit, and is it listed in `.git-blame-ignore-revs`?
3. **Where does the standard live?** In `AGENTS.md` (read by both Claude Code and Codex), or a separate
   `CODING_STANDARDS.md` linked from it? Is there a line budget, such as Anthropic's under 200 lines?
4. **Comment rule.** Adopt "comments explain why, not what"? Ban comments that mention tickets, sessions or
   change history? Require XML doc comments on public Core types, or not?
5. **Test naming.** Keep the current sentence-style `Scenario_outcome` names, or adopt Microsoft's
   `Method_Scenario_Expected`? Should Vitest `it(...)` strings and Playwright `test(...)` titles follow the
   same "scenario + outcome" rule?
6. **E2E locator rule.** Require `getByRole`/`getByLabel`/`getByText` and allow CSS only with a stated
   reason? Is asserting computed styles and SVG geometry (as in `sidebar.ts`) allowed, and if so, only in
   named visual-parity tests? Should a lint rule count `.locator('.` calls?
7. **Page objects for e2e?** Turn the per-page helper modules into Playwright page objects, keep them as
   function modules, or set a rule that each helper "asserts a single conceptual fact"? Split the
   1,215-line `sign-in.spec.ts` by feature?
8. **Size limits.** Hard limits on function or file length, or Google's approach of no number and the "can be
   understood quickly" review test? Should there be a CL-size target (Google: about 100–200 lines)?
9. **Commit messages.** Keep "one sentence describing the change in behaviour" and add a length cap on the
   subject plus a body explaining why (Google CL-description style)? Should it be checkable by a hook?
10. **Existing Area 1 code and tests.** Bring them up to the new standard now, only when touched (Google's
    "continuous improvement"), or in one dedicated cleanup ticket? Does the standard gate merging #71?
