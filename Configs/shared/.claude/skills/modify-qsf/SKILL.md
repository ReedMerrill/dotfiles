---
name: modify-qsf
description: Edit or program Qualtrics .qsf survey files (the JSON export of a survey) with jq, for bulk changes to quotas, quota logic, display or skip logic, embedded data, survey flow, or question text that would take dozens of clicks in the Qualtrics editor, and for programming whole surveys or modules from a codebook (new questions, blocks, randomizers, custom question JavaScript kept in .js files and inlined). Use this skill whenever the user mentions a QSF or .qsf file, a Qualtrics survey export or import file, asks to program or code a survey or module in Qualtrics, asks for changes to a survey you programmed, or asks to make many Qualtrics quotas, questions, or conditions "match" another one, even if they don't say jq or JSON. Includes a ready-made script for copying one quota group's setup onto other quota groups, diff scripts that prove only the intended elements changed, and a build/inline-JS/check/test toolkit for programming.
---

# Modifying QSF files

A QSF file is a Qualtrics survey export: a single JSON object, usually minified
onto one line. For repetitive changes (the same fix across 28 quota groups, a
renamed embedded data field in every condition), editing the export with jq and
re-importing it is faster and less error-prone than clicking through the
editor. It also lets you prove exactly what changed, which matters because a
mistake in a quota or a branch silently ruins fieldwork.

## Ground rules

- **Write to a new file next to the original.** Name it after the change
  (`<survey>_sex-quotas-fixed.qsf`). Keeping the export untouched lets you diff
  the change and costs nothing if the edit is wrong. Never `jq ... f > f`: the
  shell truncates `f` before jq reads it. Write to a temp file, then move it.
- **Pretty-print the output with jq** (its default 2-space indent). Qualtrics
  parses the file as JSON, so whitespace doesn't matter to it, and people can
  read and diff the result.
- **Use jq 1.7 or later** (`jq --version`). Older versions turn every number
  into a double and can rewrite literals such as
  `37.16666666666666429819088079966604709625244140625`; 1.7+ keeps unmodified
  literals as written.
- **Expect cosmetic churn.** Qualtrics writes `\/` for `/` and `\u00e9` for
  `é`; jq writes them plainly. The JSON is the same. `scripts/qsf-diff.jq`
  compares parsed values, so it ignores this.
- **For a few changes, edit existing elements; don't invent new ones.** New
  elements need IDs in Qualtrics' formats that don't collide with IDs already
  issued (the flow's `Payload.Properties.Count` and the `QC` element track
  those), plus entries in whatever lists them (`QGO` for quota groups, `BL` for
  blocks, `FL` for the flow). For a handful, create empty shells in the editor,
  re-export, and fill them in with jq. For whole modules, follow
  `references/programming.md`, which covers ID conventions, constructors cloned
  from the export, and structural checks.
- **Keep mirrored fields in sync.** `PrimaryAttribute` repeats `Payload.ID`,
  and for quotas and quota groups `SecondaryAttribute` repeats `Payload.Name`.
  Every logic expression carries a `Description` (HTML the editor displays). If
  you change an expression's operands, rewrite its `Description` too, or better,
  copy the whole expression from an element that's already right.

## File structure

```text
{ "SurveyEntry": { SurveyID, SurveyName, ... },
  "SurveyElements": [
    { "SurveyID": "SV_...", "Element": "QO", "PrimaryAttribute": "QO_...",
      "SecondaryAttribute": "Male", "TertiaryAttribute": null, "Payload": {...} },
    ... ] }
```

| Element | What it is | PrimaryAttribute / SecondaryAttribute |
|---|---|---|
| `SQ` | one question; `Payload` has `QuestionText`, `Choices`, `DataExportTag`, `DisplayLogic`, ... | `QID6` / data export tag |
| `BL` | all blocks; `Payload` maps index → `{Type, Description, ID, BlockElements}` | |
| `FL` | the survey flow: a tree of `Branch`, `Block`, `EmbeddedData`, `EndSurvey` nodes, each with a `FlowID` | |
| `QG` | a quota group: `Name`, `MultipleMatch`, `Public`, `Quotas` (list of `QO_` IDs) | `QG_...` / group name |
| `QO` | a quota: `Name`, `Occurrences` (the target), `Logic`, actions | `QO_...` / quota name |
| `QGO` | order of quota groups: `Payload` is a list of `QG_` IDs | |
| `QC`, `RS`, `SO`, `SCO`, `PROJ`, `STAT`, `PL`, `NT` | question count, response set, survey options, scoring, project, statistics, preview link, notes | |

Other exports may contain more codes. Run the inventory command below rather
than trusting this table.

Logic (quota logic, display logic, branch logic) uses one shape everywhere:

```json
{ "0": { "0": { "LogicType": "Question", "QuestionID": "QID6",
                "LeftOperand": "q://QID6/SelectableChoice/1",
                "Operator": "Selected", "Type": "Expression",
                "Description": "<span ...>If</span> ..." },
         "1": { "LogicType": "EmbeddedField", "LeftOperand": "__js_quota_age",
                "Operator": "EqualTo", "RightOperand": "18-29",
                "Conjuction": "And", "Type": "Expression", "Description": "..." },
         "Type": "If" },
  "Type": "BooleanExpression" }
```

Note the misspelled `Conjuction` key on the second and later expressions;
Qualtrics spells it that way, so match it exactly.

## Workflow

1. **Inventory.** See what the file holds before touching it:

   ```sh
   jq '[.SurveyElements[].Element] | group_by(.) | map({(.[0]): length}) | add' in.qsf
   jq -r '.SurveyElements[] | select(.Element=="QG") | [.PrimaryAttribute, .Payload.Name] | @tsv' in.qsf
   ```

   Index elements by ID when you need to follow references:
   `(.SurveyElements | map(select(.Element=="QO")) | INDEX(.PrimaryAttribute)) as $qo`.

2. **Compare the template with the targets field by field.** Strip IDs, then
   diff or compare with `==`. Find out what actually differs instead of assuming
   the user's description covers it. In the worked example in
   `references/quotas.md`, "make them match Ajax" turned out to mean "replace
   logic copied from the age quotas"; three groups already matched; and one
   field (the targets) had to stay different.

3. **Check names byte by byte when a name filter misses.** Names typed in the
   editor sometimes contain non-breaking spaces (U+00A0): `"Sex - Hamilton"`
   looks right but fails `startswith("Sex - ")`. Normalize with
   `gsub("\u00a0"; " ")` before matching, and count the matches against the
   number you expect.

4. **Decide what is per-target and what is setup.** Targets, names, and IDs
   usually stay. Logic, actions, and redirect URLs usually get copied. Check
   per-target values against their source (e.g. a census quotas CSV) when one
   exists.

5. **Transform with a `.jq` file, not a long one-liner.** It's easier to review,
   rerun, and keep. Fail loudly (`error(...)`) when a lookup misses, rather than
   producing nulls.

6. **Verify.** Run the diff, then check the positive claim directly:

   ```sh
   jq -n --slurpfile a in.qsf --slurpfile b out.qsf -f ~/.claude/skills/modify-qsf/scripts/qsf-diff.jq
   ```

   It reports whether element order is unchanged, which elements changed, and
   how many times each field path changed. It matches elements by position, so
   when elements were added or removed use `scripts/qsf-element-diff.jq`
   instead (same arguments). That script matches elements by ID, blocks by
   block ID and flow nodes by FlowID. The counts should match the plan
   exactly (e.g. 25 groups × 2 quotas = 50 `QO` elements, only under
   `Payload.Logic`). Add `--arg detail yes` to list every changed value. Then
   assert the goal itself (every target now equals the template apart from the
   kept fields), since a diff shows what changed but not that it's right.

7. **Report.** Say what changed (counts), what was deliberately left alone and
   why, and anything suspicious noticed along the way that wasn't fixed. Remind
   the user to import the file and spot-check a few elements in the Qualtrics
   editor before fielding.

## Topics

- **Programming a survey**: new modules from a codebook, custom question JS kept
  in `.js` files and inlined by manifest, a reproducible build, structural
  checks, and JS tests in Node. It also covers how to handle later change
  requests (JS route vs jq route, pre- vs post-import) and question-type
  recipes (Number Scale, random-subset blocks, randomized arms). **Check
  the layout before writing or reusing any question JS**: in the Simple
  layout, classic `setEmbeddedData`/`getEmbeddedData` fail silently. Read
  `references/programming.md`. The scripts are `scripts/lib.jq`,
  `inline-js.sh`/`.jq`, `check.jq`, `qsf-element-diff.jq` and
  `qualtrics-stub.mjs`.

- **Quotas**: copying one quota group's setup onto many others, quota payload
  fields, and the "Sex - <municipality>" fix from the ON 2026 election study.
  Read `references/quotas.md`; the script is `scripts/copy-quota-setup.jq`.
