# Structural checks on a QSF before import. Prints {ok, live_questions,
# problems, warnings}; stop when .ok is false (`jq -e` alone won't do: the
# report is always truthy). Warnings don't affect .ok.
#   jq -f check.jq survey.qsf
#
# undeclared_js_fields finds fields set by set(JS)EmbeddedData("name", ...),
# set(JS)EmbeddedData("name_" + k, ...) for k = 1..5, and the _dl marker's
# `const qId = "tag"`; setJSEmbeddedData names get the __js_ prefix Qualtrics
# adds. Add patterns for other ways your JS names fields.

(.SurveyElements | map(select(.Element == "SQ")) | INDEX(.PrimaryAttribute)) as $sq
| [.SurveyElements[] | select(.Element == "BL") | .Payload[]] as $blocks
| ($blocks | map(select(.Type == "Trash")) | [.[].BlockElements[]? | .QuestionID // empty]) as $trash
| [$blocks[] | select(.Type != "Trash") | .BlockElements[]? | .QuestionID // empty] as $live
| (.SurveyElements[] | select(.Element == "FL") | .Payload) as $flow
| [$flow | .. | objects | select(.FlowID?) | .FlowID] as $flowids
| [$flow | .. | objects | select(.Type? == "Standard" and .ID?) | .ID] as $flowblocks
| [$flow | .. | objects | select(.Field?) | .Field] as $declared
| [$live[] | $sq[.].Payload] as $livep
| [$livep[] | (.QuestionJS // "") | select(type == "string")] as $js
| ((.SurveyElements[] | select(.Element == "SO") | .Payload.Skin.templateId? // "") == "*simple") as $simple

| {
    blocks_missing_questions: [$blocks[].BlockElements[]? | .QuestionID // empty | select($sq[.] == null)],
    questions_not_in_one_block: [
      ($trash + $live) as $all
      | $sq | keys[] | . as $q | select(($all | map(select(. == $q)) | length) != 1)
    ],
    flow_blocks_missing: [$flowblocks[] | select(. as $b | $blocks | map(.ID) | index($b) | not)],
    live_blocks_not_in_flow_once: [
      $blocks[] | select(.Type != "Trash") | .ID as $b
      | select(($flowblocks | map(select(. == $b)) | length) != 1) | $b
    ],
    duplicate_flowids: ($flowids | group_by(.) | map(select(length > 1) | .[0])),
    duplicate_tags: (
      [$livep[] | .DataExportTag, ((.ChoiceDataExportTags // {}) | if type == "object" then .[] else empty end)]
      | group_by(.) | map(select(length > 1) | .[0])
    ),
    bad_logic_refs: [
      ($livep[], (.SurveyElements[] | select(.Element == "FL" or .Element == "QO") | .Payload))
      | .. | objects | select(.LogicType? == "Question")
      | . as $e
      | ($e.ChoiceLocator | capture("q://(?<q>QID\\d+)/SelectableChoice/(?<c>\\d+)")) as $m
      | select($sq[$m.q] == null or $sq[$m.q].Payload.Choices[$m.c] == null or $m.q != $e.QuestionID)
      | $e.LeftOperand
    ],
    # setJSEmbeddedData adds "__js_" to the name it's given; setEmbeddedData doesn't
    undeclared_js_fields: [
      $js[]
      | ([scan("set(JS)?EmbeddedData\\(\\s*\"([A-Za-z0-9_]+)\"\\s*,") | (.[0] // "" | if . == "JS" then "__js_" else "" end) + .[1]]
         + [scan("set(JS)?EmbeddedData\\(\\s*\"([A-Za-z0-9_]+)\"\\s*\\+\\s*k") | (.[0] // "" | if . == "JS" then "__js_" else "" end) + .[1] + (range(1; 6) | tostring)]
         + (if test("setJSEmbeddedData\\(qId") then [scan("const qId = \"([A-Za-z0-9_]+)\"") | "__js_" + .[0] + "_dl"]
            else [scan("const qId = \"([A-Za-z0-9_]+)\"") | .[0] + "_dl"] end))[]
      | select(. as $f | $declared | index($f) | not)
    ] | unique,
    # Writes __js___js_x, which nothing declares or reads
    js_prefixed_writes: [$js[] | scan("setJSEmbeddedData\\(\\s*\"(__js_[A-Za-z0-9_]*)\"") | .[0]] | unique,
    undeclared_piped_fields: [
      $livep[] | [.QuestionText, (.Choices // {} | .[].Display), (.QuestionJS // "")] | .[] | strings
      | scan("\\$\\{e://Field/([A-Za-z0-9_]+)\\}") | .[0]
      | select(. as $f | $declared | index($f) | not)
    ] | unique,
    # "Exclude from analysis" makes Qualtrics drop the choice from the export, so a
    # Don't know answer comes back blank. AnalyzeChoices is {choiceId: flag}
    # ("No" = excluded, "on" = analysed); a matrix keys it by answer id.
    excluded_from_analysis_choices: [
      $livep[] | select((.AnalyzeChoices // {}) | type == "object")
      | .DataExportTag as $t
      | (.AnalyzeChoices // {}) | to_entries[] | select(.value != "on")
      | "\($t) choice \(.key)"
    ],
    question_count: (
      (.SurveyElements[] | select(.Element == "QC") | .SecondaryAttribute | tonumber) as $qc
      | if $qc == ($sq | length) then [] else ["QC says \($qc), file has \($sq | length)"] end
    )
  }
| . as $report
| {
    ok: ([.[] | length] | add == 0),
    live_questions: ($live | length),
    problems: $report,
    # Reported, not failed on: questions still to be ported
    warnings: {
      # The Simple layout doesn't save fields written with the classic calls;
      # read by piping "${e://Field/x}" into the JS, write with setJSEmbeddedData
      classic_ed_api_in_simple_layout: (
        if $simple then
          [$livep[] | select((.QuestionJS // "") | type == "string" and test("SurveyEngine\\.(get|set)EmbeddedData\\(")) | .DataExportTag]
        else [] end
      )
    }
  }
