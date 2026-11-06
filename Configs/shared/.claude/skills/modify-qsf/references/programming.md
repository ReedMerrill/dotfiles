# Programming a survey: new questions, custom JS, and later changes

Use this when the job is bigger than fixing existing elements: programming new
modules from a codebook (questions, blocks, randomizers, branches), adding
custom question JS, or taking change requests on a survey you programmed.
The worked example is the CMB Y3 Genpop survey
(`cmb_main/Surveys/Genpop/Y3`: `code/survey/build/` and its `CLAUDE.md`).

## Check the layout first

Before writing or reusing any question JS, check which survey-taking engine
the survey uses:

```sh
jq -r '.SurveyElements[] | select(.Element=="SO") | .Payload.Skin.templateId' survey.qsf
```

`*simple` means the **Simple layout**, Qualtrics' new survey-taking experience.
Newer question types such as Number Scale need it. Anything else (e.g. `*2014`)
is a classic layout. **Classic JS fails silently in the Simple layout**, and
most Qualtrics forum advice and prior-year code is classic. CMB Y3 Genpop
switched to Simple for Number Scale while copying Y2's classic JS. Its
vignettes and PA statement never appeared, and its age quotas would never have
counted.

| | Classic | Simple |
|---|---|---|
| Write a field | `setEmbeddedData("x", v)` → `x` | `setJSEmbeddedData("x", v)` → **`__js_x`** (prefix added for you) |
| Read a field | `getEmbeddedData("x")` | pipe it into the code as text: `"${e://Field/x}"` |
| Declare, pipe, test in logic | `x` | `__js_x` |
| Question markup | `.QuestionText`, `#NextButton`, `LabelWrapper` … | different. Use `this.getQuestionContainer()`, and see the ON 2026 notes |
| Top-level code | runs | put code inside `addOnload` / `addOnPageSubmit` |

Notes on the Simple column:
- **Never put the prefix in the call.** `setJSEmbeddedData("__js_x", …)`
  writes `__js___js_x`, which nothing reads. `check.jq`'s `js_prefixed_writes`
  catches it.
- **Pipe only codes into JS** (`EN`, `1A`, `pa_iss_60`). A piped value lands
  inside a string literal, so free text containing a quote breaks the script.
  For free text, use `sessionStorage` or read it from the question.
- **The Back button.** The server re-pipes the page with the saved values, so
  guard a draw with `if ("${e://Field/__js_x}") return;`.
- **Your own code.** `check.jq` warns about classic calls in a Simple-layout
  survey. `qualtrics-stub.mjs` runs Simple by default and throws on classic
  calls, so tests catch them.
- **Reference.** The worked reference is the ON 2026 election study:
  `cmb_main/Surveys/Election-Study/on26-election-study/main/code/survey/README.md`
  ("What `__js_` marks", "Which Qualtrics engine this is") and
  `README_embedded-data.md`.

## Set the project up once

```text
code/survey/<module>/*.js     one file per custom JS block
code/survey/build/
  build-qsf.sh                untouched export -> build.jq -> inline-js -> check.jq -> output
  build.jq                    every survey edit, as jq steps
  lib.jq                      constructors (copy scripts/lib.jq)
  js-manifest.json            which JS file goes into which questions
  inline-js.sh / .jq          copy scripts/inline-js.*
  check.jq                    copy scripts/check.jq
  test-js.mjs                 Node tests (import scripts/qualtrics-stub.mjs)
qsf-exports/<survey>.qsf              the export; never edited
qsf-exports/<survey>_programmed.qsf   the build output, to import
CLAUDE.md                     the decision rule, the current phase, and conventions
```

Keep the scripts as copies in the project, not references into this skill, so
the project builds on its own. Write the project `CLAUDE.md` early. It is how a
later session knows which phase the survey is in and which route a change takes.

## Pick the route for each change

One request can need both.

- **JS route**: randomization and draws, embedded data set by code, and text that
  lives in JS (stimulus lists, vignette sentence templates, lookup
  dictionaries).
  - Edit the `.js` file. If there is a new block of code or a new target
    question, add a manifest entry.
  - JS reaches a QSF only through `inline-js.sh`, never by pasting it into jq
    strings, so the `.js` files stay the source of truth.
- **jq route**: everything else. That covers question text, choices, recodes,
  export tags, display and skip logic, blocks, flow, randomizers and
  embedded-data declarations.

## Know which phase you're in

- **Pre-import.** The build is the source of truth.
  - Add or change a step in `build.jq` and rerun `build-qsf.sh`.
  - Don't patch the output: the next build overwrites it.
- **Post-import.** Once the user imports the survey and edits it in Qualtrics
  (translations, wording tweaks), their fresh export is the source of truth.
  - `build.jq` hard-codes the original export's QIDs and FlowIDs, so it can't
    be replayed on the new export.
  - Edit the export with a `.jq` file per the main workflow, writing a new file
    named after the change.
  - Then run `inline-js.sh` on the result so the JS matches the repo.
  - Update the phase line in the project `CLAUDE.md` when this switch happens.

## Manifest format

```json
[
  {"file": "dem/draw.js", "tags": ["dem_intro"]},
  {"file": "pa/mark-displayed.js", "tag_regex": "^pa_iss_(5[3-9]|6[0-9]|7[0-8])$", "count": 26},
  {"file": "viol/record-order.js", "tags": ["viol_freq"], "replace": {"__ORDER__": "freq_first"}}
]
```

- **Matching.** Entries match live (non-trash) questions by `DataExportTag`.
  Tags survive re-export, whereas QIDs differ between the build and anything
  created in the editor.
- **Placeholders.** `__TAG__` in a file becomes the matched question's tag, and
  `replace` fills any other placeholders.
- **Failures.** `inline-js.jq` fails when an entry matches a different number of
  questions than `tags` lists (or than `count`), or when one question matches
  two entries. A renamed tag can't silently drop a script.
- **JS outside the manifest.** Inlining sets `QuestionJS` only on matched
  questions. Questions not in the manifest keep whatever JS they had.

## Creating new elements

The main skill's advice still holds for a handful of changes: create shells in
the editor, re-export, then fill them in. For whole modules, create elements in
jq, but follow these rules.

- **QIDs**: take the next number after the highest `QID` in the file, and set
  the `QC` element's `SecondaryAttribute` to the number of `SQ` elements. Each
  question needs `PrimaryAttribute` = `Payload.QuestionID`, and
  `SecondaryAttribute` = the question text with HTML stripped and cut to 100
  characters (`sq` in `lib.jq`).
- **Blocks**: IDs are `BL_` plus 15 alphanumeric characters. The `BL` payload
  is an object keyed `"0"`, `"1"`, …, not an array. A question belongs to
  exactly one block, which can be the `Trash` block.
- **Flow**: new FlowIDs continue from `Payload.Properties.Count`, which you then
  set to the highest FlowID used. Each live block appears in the flow exactly
  once.
- **Field shapes**: clone them from a question of the same type in the same
  export, not from memory or docs. `lib.jq` names the template behind each
  constructor. Diff your constructor's output against a real question of that
  type before you use it widely.
- **Trash**: retire questions by moving them into the trash block; don't delete
  them. Old display logic can point at trashed questions, so check logic only
  on live questions.
- **Choice IDs**: these needn't start at 1. In CMB Y3 the age dropdown starts at
  `111`, and a branch inherited from Y2 pointed at choice 1, which doesn't exist.
  `check.jq`'s `bad_logic_refs` catches this.
- **Import**: until the file has been imported once, structurally valid JSON is
  not proof that Qualtrics accepts it. Ask before importing, because it creates
  a survey in the user's account. Then preview every randomized arm.

### Question-type notes

- **Never set "Exclude from analysis" on a choice** (the Don't know / prefer not
  to say choice is the usual victim). Qualtrics drops that choice from the data
  export entirely: the answer comes back blank, indistinguishable from a skip,
  and no export route recovers it afterwards (numeric CSV, label CSV, ndjson and
  the single-response GET were all tried).
  - In the QSF the setting is `Payload.AnalyzeChoices`, a map of choice ID to a
    flag. For a matrix the key is the *answer* (column) ID, not the row.
  - `{"4": "No"}` means excluded. Don't write it. Leave `AnalyzeChoices` out of
    the payload, which is what a new question has. A flag of `"on"` is the
    explicit analysed state and also exports `-99` normally.
  - Existing questions are only fixed by deleting the `"No"` entries
    (`del(.Payload.AnalyzeChoices)` when every entry is `"No"`), and only
    responses collected afterwards benefit; earlier ones stay blank.
  - `check.jq` fails on any `AnalyzeChoices` entry that isn't `"on"`
    (`excluded_from_analysis_choices`), so a build or a post-import check catches
    it.
- **0–10 scales (Number Scale)**: `QuestionType: "Slider"` and `Selector:
  "NumberScale"`.
  - Configuration: `NumScalePoints: 11`, `StartingValue: 0`, and
    `ShowStatements` for multiple rows.
  - End labels go in `Labels` `"1"`/`"2"`. Don't know is
    `Configuration.NotApplicable: true` plus `Labels.NA`.
  - A single item has one choice with `Display: "<br>"` and
    `ChoiceDataExportTags: false`.
  - Old custom-label JS isn't needed.
  - Confirm how Don't know is coded on a test response export before analysis
    code relies on it.
- **Matrix row randomization**: `Randomization: {Advanced: null,
  TotalRandSubset: "", Type: "All"}`. Rows can carry their own `DisplayLogic`.
- **Show n of a block's questions**: set the block `Options` to
  `RandomizeQuestions: "Advanced"` and
  `Randomization.Advanced.{RandomSubSet, TotalRandSubset, FixedOrder: n × "{~SubSet~}"}`,
  plus `EvenPresentation` (`block_subset`).
- **Randomize blocks or arms**: use a flow `BlockRandomizer` with `SubSet` and
  `EvenPresentation`. To assign one arm, put `EmbeddedData` nodes inside the
  randomizer that set an arm field, then add `Branch` nodes on that field
  (`ed_expr`).
- **Logic**: each expression carries a `Description`. Second and later
  expressions take `Conjuction` (sic), and their `Description` starts with that
  conjunction (`logic($conj)`).
- **Embedded data**: declare every field that JS sets or that text or JS pipes
  in, in a flow `EmbeddedData` node before first use. Undeclared fields can
  still be set but are left out of the export. In the Simple layout, JS-set
  fields are declared as `__js_<name>`. `check.jq` enforces this.

## Writing question JS

- **Reuse first.** Copy generic code from prior QSFs, such as shuffles,
  language branches and displayed-markers.
- **Draws**: use a Fisher–Yates `shuffle()`; avoid `sort(() => Math.random() -
  .5)`. When a respondent goes back and returns, keep the first draw: check a
  field it set and stop if it's set.
- **Layout**: follow the layout rules above. They decide every call that
  reads or writes a field.
- **Piping**: piped text `${e://Field/x}` resolves on the server when the page
  loads, in question text and in JS alike. A field set by JS shows up only on
  a **later** page, so draw on an intro or preamble page.
- **Language**: branch on `Q_Language` (EN/FR-CA…), with untranslated languages
  falling back to EN. Text that lives in JS has to be translated in the JS
  file, because the Qualtrics translation editor never sees it. Tell the user.
- **Errors**: log them with `console.error`, and on bad input set nothing,
  rather than writing partial data.

## Testing JS

`scripts/qualtrics-stub.mjs` runs inlined JS in Node with `Qualtrics.SurveyEngine`
stubbed. `liveJs(qsf)` returns question JS by tag, and `run(code, store)` runs
it, using `store` as the embedded data.
- **Piping**: like the server, it first pipes `${e://Field/x}` in the code from
  `store`.
- **Layouts**: the default `layout: "simple"` stores `setJSEmbeddedData` writes
  under `__js_` and throws on the classic calls. Pass `layout: "classic"` for
  classic surveys.
- **Answers**: `answer` is what `getChoiceRecodeValue` returns, for
  `addOnPageSubmit` handlers. Test the JS **as inlined in the built
QSF**, so the inlining is tested too. Typical tests:

- Stimulus arrays equal their source CSV.
- Simulate 10–20k respondents per arm. Check that draws without replacement
  never repeat, that cells come out about uniform, and that the generated text
  is exact.
- A second `run` on the same store (the Back button) changes nothing.
- An untranslated language falls back to EN.
- Bad input logs an error and sets nothing.

## After every change

1. **Build and check.**
   - Pre-import: `build-qsf.sh`. It refuses to write output that fails
     `check.jq`.
   - Post-import: run `inline-js.sh` and then `check.jq`.
2. **Test.** Run the JS tests, and add one when a JS behaviour changes.
3. **Diff the before and after with `scripts/qsf-element-diff.jq`.** It matches
   elements by ID, blocks by block ID and flow nodes by FlowID. Confirm that
   only the intended things changed. A refactor of the pipeline should give
   `$a[0] == $b[0]`.
4. **Report.** Say what changed and whether the codebook needs updating (tags,
   codes, wording, programming notes). When the codebook is the spec, it wins
   over proposal docs and prior years; flag disagreements rather than settling
   them silently.

## Gotchas met so far

- **Exclude from analysis.** The ON26 surveys shipped with it set on 19
  Don't-know choices (`retro_ego`, `retro_soc`, `part`, `vote_timing`,
  `pid_fed_str`, `pid_prov_str`, ...), so those answers were never recorded and
  were blank in the data. See the question-type note above; never set it.
- **Layout.** A survey moved to the Simple layout for a new question type
  silently broke all of its inherited classic JS. Check the layout before
  reusing any JS.
- **jq keywords.** `label`, `if`, `then`, `reduce` and similar can't be function
  names; `def label:` is a syntax error.
- **jq parameters.** In `def f($x)`, `$x` is evaluated once, against the
  caller's input. Use a filter parameter (`def f(x)`) to run it against
  something else.
- **jq `.` inside a def's argument.** In `select(($u | at(.)) != …)`, the `.` is
  `$u`, not the path. Bind it first: `. as $p | … at($p)`. The same goes for
  `matches($t)` helpers called inside `select`: bind `. as $e` in the def.
- **`jq -e` on a report object.** It always exits 0, so test `.ok` explicitly.
- **`mktemp` permissions.** Files are created 600, so `chmod 644` before the
  `mv`.
- **Shell.** On this machine `sed` is GNU sed (no `-i ''`). In zsh, `echo =====`
  tries `=cmd` expansion, so quote it.
