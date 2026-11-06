# Copy one quota group's setup onto every other group whose name matches a
# regex.
#
# Each target quota is replaced by the template quota with the same Name,
# keeping its own ID and Name plus the payload fields listed in $keep
# (default: Occurrences, the target count, which usually differs per group).
# Each target group takes the template group's settings (MultipleMatch,
# Public, ...) and keeps its own ID, Name, Quotas list, and Selected (editor
# UI state).
#
# Usage:
#   jq --arg template 'Sex - Ajax' --arg pattern '^Sex - ' \
#     -f copy-quota-setup.jq in.qsf > out.qsf
#   # keep more per-quota fields:
#   jq --arg template ... --arg pattern ... \
#     --argjson keep '["Occurrences", "EndSurveyOptions"]' \
#     -f copy-quota-setup.jq in.qsf > out.qsf
#
# Names are compared after turning non-breaking spaces (U+00A0) into plain
# ones, since names typed in the Qualtrics editor sometimes contain them.
# Stops with an error if the template name doesn't match exactly one group, if
# no other group matches the pattern, or if a target quota's Name has no
# counterpart in the template.

def norm: gsub(" "; " ");

($ARGS.named.keep // ["Occurrences"]) as $keep
| (.SurveyElements | map(select(.Element == "QO")) | INDEX(.PrimaryAttribute)) as $qo
| [.SurveyElements[] | select(.Element == "QG" and (.Payload.Name | norm) == $template)] as $tgs
| if ($tgs | length) != 1 then
    error("expected 1 quota group named \($template), found \($tgs | length)")
  end
| $tgs[0] as $tg
| ($tg.Payload.Quotas | map($qo[.].Payload) | INDEX(.Name)) as $tq
| [.SurveyElements[]
    | select(.Element == "QG"
        and (.Payload.Name | norm | test($pattern))
        and .PrimaryAttribute != $tg.PrimaryAttribute)] as $groups
| if ($groups | length) == 0 then
    error("no quota group other than the template matches \($pattern)")
  end
| ($groups | map(.PrimaryAttribute)) as $gids
| ($groups | map(.Payload.Quotas[])) as $qids
| .SurveyElements |= map(
    if .Element == "QG" and (.PrimaryAttribute | IN($gids[])) then
      .Payload |= ($tg.Payload + {ID, Name, Quotas, Selected})
    elif .Element == "QO" and (.PrimaryAttribute | IN($qids[])) then
      .Payload |= (
        ($tq[.Name] // error("template has no quota named \(.Name)"))
        + {ID, Name}
        + with_entries(select(.key | IN($keep[])))
      )
    else . end
  )
