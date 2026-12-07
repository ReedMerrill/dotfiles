# English that changed between two exports of a survey while its French stayed the same.
# Markup counts: a tag added to the English (or to both languages by hand in one of them) shows here.
#   jq -n --slurpfile a older.qsf --slurpfile b newer.qsf -f stale-french.jq
# Matches questions by export tag, so it works across imports (which change QIDs).
def units:
  (.SurveyElements | map(select(.Element == "SQ")) | INDEX(.PrimaryAttribute)) as $sq
  | [.SurveyElements[] | select(.Element == "BL") | .Payload[] | select(.Type != "Trash") | .BlockElements[]? | .QuestionID // empty] as $live
  | [$live[] | $sq[.].Payload | select(. != null) | . as $p
     | (if (.Language | type) == "object" then (.Language.FR // .Language["FR-CA"] // {}) else {} end) as $fr
     | ({w: "text", en: .QuestionText, fr: $fr.QuestionText},
        ((.Choices // {} | objects | to_entries[]) as $c | {w: "choice \($c.key)", en: $c.value.Display, fr: ($fr.Choices // {} | objects | .[$c.key].Display?)}),
        ((.Answers // {} | objects | to_entries[]) as $c | {w: "answer \($c.key)", en: $c.value.Display, fr: ($fr.Answers // {} | objects | .[$c.key].Display?)}),
        ((.Labels // {} | objects | to_entries[]) as $c | {w: "label \($c.key)", en: ($c.value | objects | .Display), fr: ($fr.Labels // {} | objects | .[$c.key].Display?)}))
     | select((.en | type) == "string") | .k = "\($p.DataExportTag) \(.w)"]
  | INDEX(.k);
def norm: gsub("&nbsp;|\\s+"; " ") | sub("^ "; "") | sub(" $"; "");
($a[0] | units) as $old
| ($b[0] | units) as $new
| [$new[] | . as $n | $old[.k] as $o
   | select($o != null and (($o.en | norm) != ($n.en | norm)) and (($n.fr // "") != "") and $o.fr == $n.fr)
   | {where: .k, english_was: $o.en, english_now: $n.en, french: $n.fr}]
| {count: length, stale: .}
