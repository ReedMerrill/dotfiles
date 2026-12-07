# Compare the quotas of two surveys (e.g. last year's as fielded and this year's).
#   jq -n --slurpfile a old.qsf --slurpfile b new.qsf -f quota-compare.jq
# Matches quotas by group and quota name; a renamed quota shows as only_old and only_new.
def quotas:
  (.SurveyElements | map(select(.Element == "QO")) | INDEX(.PrimaryAttribute)) as $qo
  | [.SurveyElements[] | select(.Element == "QG") | .Payload as $g
     | $g.Quotas[] | $qo[.].Payload as $q
     | {k: "\($g.Name) / \($q.Name)" | gsub(" "; " "),
        target: $q.Occurrences,
        action: $q.QuotaAction,
        multiple: $g.MultipleMatch,
        logic: ([$q.Logic | .. | objects | select(.Type? == "Expression") | "\(.Conjuction // "") \(.LeftOperand) \(.Operator) \(.RightOperand // "")" | sub("^ "; "")] | join(" | ")),
        ending: ($q.EndSurveyOptions | "\(.SurveyTermination // "")\(if .EOSRedirectURL then " " + (.EOSRedirectURL | sub("^https?://"; "") | split("?")[0]) else "" end)")}]
  | INDEX(.k);
($a[0] | quotas) as $old | ($b[0] | quotas) as $new
| {
    only_old: (($old | keys) - ($new | keys)),
    only_new: (($new | keys) - ($old | keys)),
    differs: [$new[] | . as $n | $old[.k] as $o | select($o != null and $o != $n)
      | {quota: .k} + ([("target", "action", "multiple", "logic", "ending") as $f | select($o[$f] != $n[$f]) | {($f): [$o[$f], $n[$f]]}] | add)],
    same: [$new[] | . as $n | select($old[.k] == $n) | .k] | length
  }
