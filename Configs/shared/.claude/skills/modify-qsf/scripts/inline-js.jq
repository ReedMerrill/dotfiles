# Put the custom JS files into the questions listed in js-manifest.json.
# Only live questions (not in the trash) are matched, by DataExportTag.
# Each file's __TAG__ becomes the question's tag; an entry's "replace" map
# fills its other placeholders. Fails if an entry matches the wrong number of
# questions, or a question matches two entries.
#
# Inputs: --slurpfile manifest js-manifest.json --slurpfile files {path: text}

$manifest[0] as $m
| $files[0] as $text
| [.SurveyElements[] | select(.Element == "BL") | .Payload[] | select(.Type != "Trash") | .BlockElements[]? | .QuestionID // empty] as $live
| def matches($t): . as $e | ($e.tags // [] | index($t)) != null or ($e.tag_regex != null and ($t | test($e.tag_regex)));
  def render($t):
    . as $e
    | reduce (($e.replace // {}) | to_entries[]) as $r ($text[$e.file]; gsub($r.key; $r.value))
    | gsub("__TAG__"; $t);
  ([.SurveyElements[] | select(.Element == "SQ" and (.PrimaryAttribute as $q | $live | index($q))) | .Payload.DataExportTag]) as $tags
| (
    $m[]
    | . as $e
    | [$tags[] | select(. as $t | $e | matches($t))] as $hit
    | ($e.count // ($e.tags | length)) as $want
    | if ($hit | length) != $want then error("\($e.file): expected \($want) questions, matched \($hit | length) \($hit)") else empty end
  ),
  (
    $tags[] | . as $t | [$m[] | select(matches($t))] | select(length > 1)
    | error("\($t) matches more than one manifest entry")
  ),
  (
    .SurveyElements |= map(
      if .Element == "SQ" and (.PrimaryAttribute as $q | $live | index($q)) then
        .Payload.DataExportTag as $t
        | (first($m[] | select(matches($t))) // null) as $e
        | if $e then .Payload.QuestionJS = ($e | render($t)) else . end
      else .
      end
    )
  )
