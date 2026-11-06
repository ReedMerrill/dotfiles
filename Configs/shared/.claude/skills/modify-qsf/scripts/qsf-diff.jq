# Summarize the semantic difference between two QSF files, ignoring
# formatting (whitespace, key order, "\/" vs "/", "é" vs "é").
#
# Usage:
#   jq -n --slurpfile a before.qsf --slurpfile b after.qsf -f qsf-diff.jq
#   # list every changed leaf too:
#   jq -n --slurpfile a before.qsf --slurpfile b after.qsf \
#     --arg detail yes -f qsf-diff.jq
#
# Elements are matched by position in SurveyElements, so the check that the
# element order is unchanged comes first; if it fails, the rest is noise.
# A key that is null on one side and absent on the other is not reported.
# When elements were added or removed, use qsf-element-diff.jq instead.

$a[0] as $x
| $b[0] as $y
| def leaves: [paths((type | IN("object", "array") | not) or length == 0)];
  # A field that changed type (e.g. Language {} -> []) has paths on one side
  # that can't be followed on the other
  def at($p): try getpath($p) catch null;
  (($x | leaves) + ($y | leaves) | unique) as $ps
| [$ps[] | . as $p | select(($x | at($p)) != ($y | at($p)))] as $changed
| {
    identical: ($x == $y),
    element_order_same: (
      ($x.SurveyElements | map(.PrimaryAttribute))
      == ($y.SurveyElements | map(.PrimaryAttribute))
    ),
    changed_leaves: ($changed | length),
    changed_elements: (
      $changed
      | map(select(.[0] == "SurveyElements") | .[1])
      | unique
      | map($x.SurveyElements[.] | "\(.Element) \(.PrimaryAttribute) \(.SecondaryAttribute)")
    ),
    changed_outside_elements: ($changed | map(select(.[0] != "SurveyElements"))),
    fields: (
      $changed
      | map(select(.[0] == "SurveyElements") | .[2:] | map(tostring) | join("."))
      | group_by(.)
      | map({(.[0]): length})
      | add // {}
    )
  }
| if ($ARGS.named.detail // "") == "yes" then
    .leaves = [$changed[] | . as $p | {path: ($p | map(tostring) | join(".")), before: ($x | at($p)), after: ($y | at($p))}]
  end
