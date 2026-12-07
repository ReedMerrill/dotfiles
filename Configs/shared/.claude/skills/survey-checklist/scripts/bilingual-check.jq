# Compare each live question's French with its English: what has to match whatever the wording.
# Prints {ok, questions, problems, warnings}. Check .ok yourself (jq -e always sees a truthy report).
#   jq -f bilingual-check.jq survey.qsf
#
# problems
#   missing_french      English text with no French (question text, choice, answer, label)
#   class_differs       an HTML class (e.g. my-custom-label) in one language and not the other. JS and
#                       CSS look for these, so a lost one fails silently in that language only
#   tag_differs         different number of bold, italic, underline, link or image tags
#   token_differs       piped text differs (a __js_x / x field may be its _fr twin in the French)
#   untwinned_token     the French pipes a field the flow also declares a French twin of (x when x_fr, or
#                       x_fr_1 for x_1, exists), so French pages would show the English text
#   curly_quotes        ’ ‘ “ ” in the French
# warnings
#   wrapping_space      an ordinary space before ? ! : ; » or after «, so the mark can wrap alone
#   no_space            no space before ? ! ; : » in the French

def text: gsub("<[^>]*>|\\$\\{[^}]*\\}"; "");
def classes: [scan("class=\"([^\"]*)\"")[0] | split(" ")[] | select(. != "" and (startswith("darkreader") | not))] | sort;
def count(re): [match(re; "g")] | length;
def tags: {
  bold: count("(?i)<(b|strong)(\\s[^>]*)?>|font-weight: ?(bold|[67]00)"),
  italic: count("(?i)<(i|em)(\\s[^>]*)?>"),
  underline: count("(?i)<u(\\s[^>]*)?>"),
  link: count("(?i)<a\\s"),
  image: count("(?i)<img\\s")
};
def tokens: [scan("\\$\\{[^}]*\\}")] | map(gsub("_fr(?=[}_])|_fr(?=_[0-9])"; "")) | sort;

(.SurveyElements | map(select(.Element == "SQ")) | INDEX(.PrimaryAttribute)) as $sq
| [.SurveyElements[] | select(.Element == "BL") | .Payload[] | select(.Type != "Trash") | .BlockElements[]? | .QuestionID // empty] as $live
| [$live[] | $sq[.].Payload | select(. != null)] as $qs
| [.SurveyElements[] | select(.Element == "FL") | .Payload | .. | objects | .Field? // empty] as $declared
| [ $qs[] | . as $p
    | (if (.Language | type) == "object" then (.Language.FR // .Language["FR-CA"] // {}) else {} end) as $fr
    | ( {w: "text", en: .QuestionText, fr: $fr.QuestionText},
        ((.Choices // {} | objects | to_entries[]) as $c | {w: "choice \($c.key)", en: $c.value.Display, fr: ($fr.Choices // {} | objects | .[$c.key].Display?)}),
        ((.Answers // {} | objects | to_entries[]) as $c | {w: "answer \($c.key)", en: $c.value.Display, fr: ($fr.Answers // {} | objects | .[$c.key].Display?)}),
        ((.Labels // {} | objects | to_entries[]) as $c | {w: "label \($c.key)", en: ($c.value | objects | .Display), fr: ($fr.Labels // {} | objects | .[$c.key].Display?)}),
        ((.ColumnLabels // [] | arrays | to_entries[]) as $c | {w: "column label \($c.key)", en: ($c.value | objects | .Display), fr: null, skip: true}) )
    | select(.skip | not)
    | select((.en | type) == "string") | .t = $p.DataExportTag ] as $units
| [$units[] | select((.fr | type) == "string" and .fr != "")] as $both
| {
    missing_french: [$units[] | select(((.fr // "") | type) == "string" and (.fr // "") == "" and (.en | text | gsub("&nbsp;|\\s"; "") | test("[A-Za-z]"))) | "\(.t) \(.w): \(.en | text | .[0:60])"],
    class_differs: [$both[] | select((.en | classes) != (.fr | classes)) | "\(.t) \(.w): English \(.en | classes | tojson), French \(.fr | classes | tojson)"],
    tag_differs: [$both[] | (.en | tags) as $a | (.fr | tags) as $b | select($a != $b) | "\(.t) \(.w): " + ([$a | keys[] | select($a[.] != $b[.]) | "\(.) English \($a[.]), French \($b[.])"] | join("; "))],
    token_differs: [$both[] | select((.en | tokens) != (.fr | tokens)) | "\(.t) \(.w): English \(.en | tokens | tojson), French \(.fr | tokens | tojson)"],
    untwinned_token: [$both[] | . as $u | .fr | scan("[$][{]e://Field/([A-Za-z0-9_]+)[}]")[0] as $f
      | [$f + "_fr", ($f | sub("_(?<n>[0-9]+)$"; "_fr_\(.n)"))]
      | map(select(. != $f))
      | select(any(. as $t | $declared | index($t))) | "\($u.t) \($u.w): \($f)"],
    curly_quotes: [$both[] | select(.fr | test("[’‘“”]")) | "\(.t) \(.w): \(.fr | match(".{0,20}[’‘“”].{0,10}").string)"]
  } as $problems
| {
    ok: ([$problems[] | length] | add == 0),
    questions: ($qs | length),
    problems: $problems,
    warnings: {
      wrapping_space: [$both[] | select(.fr | gsub("<[^>]*>|\\$\\{[^}]*\\}"; "x") | test("(?<! ) [?!:;»]|« ")) | "\(.t) \(.w)"],
      no_space: [$both[] | select(.fr | gsub("&[a-z#0-9]+;"; " ") | gsub("<[^>]*>|\\$\\{[^}]*\\}"; "x") | gsub("https?:|mailto:"; "") | test("[^\\s\\x{00a0}\\x{202f}.?!:][?!:;](\\s|$)|[^\\s]»")) | "\(.t) \(.w): \(.fr | text | .[-50:])"]
    }
  }
