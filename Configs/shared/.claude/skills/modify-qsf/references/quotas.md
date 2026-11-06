# Quotas in QSF files

## Contents

- Quota elements
- Copying one group's setup onto others
- Worked example: "Sex - <municipality>" in the ON 2026 election study
- Traps

## Quota elements

Three element types hold quotas:

- **`QG`, quota group.** `Payload`: `ID`, `Name`, `Selected` (which group is
  open in the editor; UI state, not setup), `MultipleMatch` (e.g.
  `PlaceInAll`), `Public`, and `Quotas` (ordered list of `QO_` IDs).
- **`QO`, quota.** `Payload`: `ID`, `Name`, `LogicType` (`Simple`),
  `Occurrences` (the target count), `Logic` (the condition that counts a
  respondent toward the quota), `QuotaAction` / `ActionInfo` (what happens when
  the quota fills, e.g. `ForBranching`), `OverQuotaAction`, `QuotaRealm`,
  `QuotaSchedule`, and `EndSurveyOptions` (including the panel provider's
  `EOSRedirectURL`).
- **`QGO`, quota group order.** `Payload` is the list of every `QG_` ID in
  display order. A group missing from it won't show in the editor.

A quota knows its group only through the group's `Quotas` list. The quota
itself doesn't reference the group.

Useful views:

```sh
# every group with its quotas' names, targets, and first condition
jq -r '
  (.SurveyElements | map(select(.Element=="QO")) | INDEX(.PrimaryAttribute)) as $qo
  | .SurveyElements[] | select(.Element=="QG")
  | [.Payload.Name,
     (.Payload.Quotas | map($qo[.].Payload
        | "\(.Name)=\(.Occurrences) [\(.Logic["0"]["0"] | "\(.LogicType) \(.LeftOperand) \(.Operator) \(.RightOperand // "")")]")
      | join("; "))]
  | @tsv' in.qsf

# one group and its quotas in full
jq --arg g 'Sex - Ajax' '
  (.SurveyElements | map(select(.Element=="QO")) | INDEX(.PrimaryAttribute)) as $qo
  | .SurveyElements[] | select(.Element=="QG" and .Payload.Name==$g)
  | ., (.Payload.Quotas[] | $qo[.])' in.qsf
```

## Copying one group's setup onto others

`scripts/copy-quota-setup.jq` takes a template group name and a regex for the
target groups:

```sh
S=~/.claude/skills/modify-qsf/scripts
jq --arg template 'Sex - Ajax' --arg pattern '^Sex - ' \
  -f $S/copy-quota-setup.jq in.qsf > "$TMPDIR/out.qsf" && mv "$TMPDIR/out.qsf" out.qsf
```

What it does:

- Pairs each target quota with the template quota of the same `Name`
  (Male ↔ Male) and replaces its payload with the template's, keeping the
  target's `ID`, `Name`, and the fields in `$keep` (default `["Occurrences"]`).
  Pass `--argjson keep '["Occurrences","EndSurveyOptions"]'` to keep more, e.g.
  when the groups redirect to different panel URLs.
- Gives each target group the template group's settings, keeping its own `ID`,
  `Name`, `Quotas`, and `Selected`.
- Matches names after normalizing non-breaking spaces, skips the template
  itself, and stops with an error if the template isn't exactly one group, if
  nothing else matches, or if a target quota's name has no template
  counterpart.
- Leaves element order, `QGO`, and everything that isn't a matched quota or
  group untouched.

If the target quotas are named differently from the template's (e.g. `Man`
vs `Male`), the name pairing will error. Either rename first or adapt the
script to pair by position in `Quotas`, after checking the orders line up.

Verify with `scripts/qsf-diff.jq` (see SKILL.md), then confirm the goal
directly:

```sh
jq --arg template 'Sex - Ajax' --arg pattern '^Sex - ' '
  def norm: gsub(" "; " ");
  (.SurveyElements | map(select(.Element=="QO")) | INDEX(.PrimaryAttribute)) as $qo
  | (.SurveyElements[] | select(.Element=="QG" and .Payload.Name==$template)
     | .Payload.Quotas | map($qo[.].Payload | del(.ID, .Occurrences))) as $t
  | [.SurveyElements[] | select(.Element=="QG" and (.Payload.Name | norm | test($pattern)))
     | .Payload.Quotas | map($qo[.].Payload | del(.ID, .Occurrences)) == $t]
  | {groups: length, all_match: all}' out.qsf
```

## Worked example: "Sex - <municipality>" in the ON 2026 election study

**Request:** in `ON_2026_Election_Study_-_Leger.qsf`, make every
"Sex - <municipality>" quota group match "Sex - Ajax".

**What inspection found:**

- 28 Sex groups, each with quotas `Male` and `Female`. Only 21 matched
  `startswith("Sex - ")`; the other 7 (Mississauga, Hamilton, Guelph, Vaughan,
  Greater Sudbury, Chatham-Kent, Clarington) had a U+00A0 after the hyphen.
- Ajax, Barrie, and Brampton had the correct logic: `Male` = QID6 (gender)
  choice 1 "Man" selected; `Female` = choice 2 "Woman" selected.
- The other 25 groups had logic left over from copying an age group:
  `Male` tested `__js_quota_age = 18-29` and `Female` tested
  `complete = 30-44`.
- Everything else matched: actions, Leger redirect URL, and group settings,
  apart from Brampton's `Selected: true`, which is editor state.
- `Occurrences` differed per municipality and matched the census targets in
  `main/code/quotas/output/leger-quotas.csv` (rows with `dimension == "sex"`),
  so they were kept.

**Command:** the one above, with output written to
`ON_2026_Election_Study_-_Leger_sex-quotas-fixed.qsf`.

**Verification:** `qsf-diff.jq` showed element order unchanged and 450 changed
leaves in exactly 50 `QO` elements (25 groups × 2), all under
`Payload.Logic.0.0`. The goal check returned `groups: 28, all_match: true`.

**Noticed but not changed** (report these rather than fixing them unasked):

- Kingston's sex targets were 146/154, the same as Thunder Bay's, while the
  CSV says 143/157. This looks like a copy-paste slip in the editor.
- The "Degree - <municipality>" groups have the same copy-paste damage: their
  quotas are named `Male`/`Female` and carry the age logic.
- No quota's logic tests municipality. With `MultipleMatch: PlaceInAll`, every
  man counts toward every "Sex - X / Male" quota, unless something outside the
  quota logic scopes them.

## Traps

- **Copy-paste in the quota editor copies logic too.** Duplicated groups keep
  the source's conditions and often its quota names, so a group can look right
  in the list and still count the wrong people. Check every group's logic,
  not only its name.
- **Name pairing doesn't prove correctness.** Running the copy script with
  `--arg pattern '^Degree - '` and the Sex template would "succeed", because
  the damaged Degree quotas are also named Male/Female. Look at the targets
  before choosing a template.
- **Targets usually differ per group.** Copying `Occurrences` from the template
  would silently set every municipality to Ajax's counts. Keep them, and
  cross-check them against their source.
- **Multi-condition logic.** A quota scoped to a subgroup has several
  expressions under `Logic["0"]` ("0", "1", ...), with `"Conjuction": "And"`
  on the second and later ones. Copying whole `Logic` objects keeps them
  intact. Editing single expressions means renumbering keys and updating each
  `Description`.
