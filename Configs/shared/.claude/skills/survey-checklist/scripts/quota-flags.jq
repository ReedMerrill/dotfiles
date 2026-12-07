# Does each quota flag its over-quota responses, and will the flag be exported?
#
#   jq -f quota-flags.jq survey.qsf
#
# ok is true when every quota that ends the survey, or keeps people from starting it,
# sets ResponseFlag to QuotaMet, and the flow declares Q_TerminateFlag (Qualtrics leaves
# the field out of exports when it isn't declared).
# Counting-only quotas (ForBranching) are listed separately and don't affect ok.
[.SurveyElements[] | select(.Element == "QO") | .Payload] as $q
| [.SurveyElements[] | select(.Element == "FL") | .Payload | .. | objects
   | select(.Type? == "EmbeddedData") | .EmbeddedData[]?.Field] as $fields
| ["EndCurrentSurvey", "DontDisplaySurvey"] as $ends
| [$q[] | select(.QuotaAction | IN($ends[]))] as $enforced
| [$enforced[] | select(.EndSurveyOptions.ResponseFlag? != "QuotaMet")
   | {Name, QuotaAction, flag: .EndSurveyOptions.ResponseFlag?}] as $unflagged
| ($fields | index("Q_TerminateFlag") != null) as $declared
| {
    ok: (($unflagged | length) == 0 and $declared and ($enforced | length) > 0),
    flag_declared_in_flow: $declared,
    enforced_quotas: ($enforced | length),
    enforced_by_action: ($enforced | group_by(.QuotaAction) | map({(.[0].QuotaAction): length}) | add),
    enforced_without_flag: $unflagged,
    counting_only: [$q[] | select(.QuotaAction | IN($ends[]) | not) | .Name]
  }
