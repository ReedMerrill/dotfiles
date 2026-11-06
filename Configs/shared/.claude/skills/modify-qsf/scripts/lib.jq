# Constructors for new QSF elements. Field shapes were copied from questions in
# a real export (CMB Y3 Genpop, 2026); the template named in each comment is
# the question they came from. Before relying on one, compare it with the same
# question type in your own export and copy any fields that differ.
#
# Use: put this file in the build directory and `include "lib";` at the top of
# the build script, then run jq -L <build dir> --arg sid <SurveyID> ...
# $ARGS.named.sid is the SurveyID.

# Plain-text version of question text, as Qualtrics shows it in the editor
def plain:
  gsub("<[^>]*>"; " ") | gsub("&nbsp;"; " ") | gsub("\\$\\{[^}]*\\}"; "...")
  | gsub("\\s+"; " ") | sub("^ "; "") | sub(" $"; "");

def describe:
  plain | if length > 100 then .[0:99] + "..." else . end;

# Wrap a payload as a survey element
def sq:
  {
    SurveyID: $ARGS.named.sid,
    Element: "SQ",
    PrimaryAttribute: .QuestionID,
    SecondaryAttribute: (.QuestionText | describe),
    TertiaryAttribute: null,
    Payload: .
  };

def force($level):
  if $level == "OFF" then {Settings: {ForceResponse: "OFF", Type: "None"}}
  else {Settings: {ForceResponse: $level, ForceResponseType: $level, Type: "None"}}
  end;

# Fields every question payload has
def base($qid; $tag; $text):
  {
    QuestionText: $text,
    DefaultChoices: false,
    DataExportTag: $tag,
    DataVisibility: {Private: false, Hidden: false},
    Configuration: {QuestionDescriptionOption: "UseText"},
    QuestionDescription: ($text | describe),
    Validation: force("ON"),
    GradingData: [],
    Language: [],
    NextAnswerId: 1,
    QuestionID: $qid,
    QuestionText_Unsafe: $text
  };

# ---- logic ------------------------------------------------------------------

# One expression on a multiple-choice answer (template: pid_str display logic)
def choice_expr($qid; $choice; $op; $qtext; $ctext):
  "q://\($qid)/SelectableChoice/\($choice)" as $loc
  | {
      ChoiceLocator: $loc,
      Description: "<span class=\"ConjDesc\">If</span> <span class=\"QuestionDesc\">\($qtext | describe)</span> <span class=\"LeftOpDesc\">\($ctext)</span> <span class=\"OpDesc\">\(if $op == "Selected" then "Is Selected" else "Is Not Selected" end)</span> ",
      LeftOperand: $loc,
      LogicType: "Question",
      Operator: $op,
      QuestionID: $qid,
      QuestionIDFromLocator: $qid,
      QuestionIsInLoop: "no",
      Type: "Expression"
    };

# One expression on an embedded data field (template: sample_split branches)
def ed_expr($field; $value):
  {
    LogicType: "EmbeddedField",
    LeftOperand: $field,
    Operator: "EqualTo",
    RightOperand: $value,
    _HiddenExpression: false,
    Type: "Expression",
    Description: "<span class=\"ConjDesc\">If</span> <span class=\"LeftOpDesc\">\($field)</span> <span class=\"OpDesc\">Is Equal to</span> <span class=\"RightOpDesc\"> \($value) </span>"
  };

# Combine expressions into a BooleanExpression; later ones carry Qualtrics'
# misspelled "Conjuction" key, and their Description starts with the conjunction
def logic($conj):
  to_entries
  | map(
      (.key | tostring) as $k
      | if .key == 0 then {key: $k, value: .value}
        else {
          key: $k,
          value: (.value + {Conjuction: $conj}
            | .Description |= sub(">If<"; ">\($conj)<"))
        }
        end
    )
  | from_entries + {Type: "If"}
  | {"0": ., Type: "BooleanExpression"};

def display_logic($conj): logic($conj) + {inPage: false};

# ---- choices ----------------------------------------------------------------

# [{d, r, te?, dl?}] -> Choices / ChoiceOrder / RecodeValues
def choice_fields:
  . as $c
  | {
      Choices: (
        $c | to_entries
        | map({
            key: (.key + 1 | tostring),
            value: (
              {Display: .value.d}
              + (if .value.te then {TextEntry: "true"} else {} end)
              + (if .value.dl then {DisplayLogic: .value.dl} else {} end)
            )
          })
        | from_entries
      ),
      ChoiceOrder: [range(1; ($c | length) + 1) | tostring],
      NextChoiceId: (($c | length) + 1)
    }
    + (if any($c[]; has("r"))
       then {RecodeValues: ($c | to_entries | map({key: (.key + 1 | tostring), value: .value.r}) | from_entries)}
       else {} end);

# ---- questions --------------------------------------------------------------

# Multiple choice (template: issue_livingwage, dur_mun). $sel is SAVR or SAHR.
def mc($qid; $tag; $text; $sel; $choices):
  base($qid; $tag; $text)
  + {QuestionType: "MC", Selector: $sel, SubSelector: "TX"}
  + (if $sel == "SAHR" then {Configuration: {QuestionDescriptionOption: "UseText", LabelPosition: "BELOW"}} else {} end)
  + ($choices | choice_fields);

# Dropdown (template: age)
def dropdown($qid; $tag; $text; $choices):
  base($qid; $tag; $text)
  + {QuestionType: "MC", Selector: "DL"}
  + {Configuration: {QuestionDescriptionOption: "UseText", LabelPosition: "BELOW", NumColumns: 2}}
  + ($choices | choice_fields);

# Single-answer matrix (template: interest). Rows: [{d, tag, te?, dl?}],
# answers: [{d, r}].
def matrix($qid; $tag; $text; $rows; $answers):
  base($qid; $tag; $text)
  + {
      QuestionType: "Matrix",
      Selector: "Likert",
      SubSelector: "SingleAnswer",
      Configuration: {
        QuestionDescriptionOption: "UseText",
        TextPosition: "inline",
        ChoiceColumnWidth: 25,
        RepeatHeaders: "none",
        WhiteSpace: "OFF",
        MobileFirst: true
      }
    }
  + ($rows | choice_fields | del(.RecodeValues))
  + {
      ChoiceDataExportTags: ($rows | to_entries | map({key: (.key + 1 | tostring), value: .value.tag}) | from_entries),
      Answers: ($answers | to_entries | map({key: (.key + 1 | tostring), value: {Display: .value.d}}) | from_entries),
      AnswerOrder: [range(1; ($answers | length) + 1) | tostring],
      RecodeValues: ($answers | to_entries | map({key: (.key + 1 | tostring), value: .value.r}) | from_entries),
      NextAnswerId: (($answers | length) + 1)
    };

def randomize_rows: . + {Randomization: {Advanced: null, TotalRandSubset: "", Type: "All"}};

# 0-10 Number Scale (template: ideol for one item, dem_id for several rows).
# Rows: [{d, tag}], or null for a single unlabelled item. $dk adds "Don't know".
def numscale($qid; $tag; $text; $rows; $lo; $hi; $dk):
  base($qid; $tag; $text)
  + {
      QuestionType: "Slider",
      Selector: "NumberScale",
      Configuration: (
        {
          QuestionDescriptionOption: "UseText",
          TextPosition: "above",
          ShowValue: true,
          ShowStatements: true,
          StartingValue: 0,
          NumScalePoints: 11
        }
        + (if $dk then {NotApplicable: true} else {} end)
      ),
      Labels: (
        {"1": {Display: $lo}, "2": {Display: $hi}}
        + (if $dk then {NA: {Display: "Don't know"}} else {} end)
      ),
      NextAnswerId: 3
    }
  + if $rows == null then
      {Choices: {"1": {Display: "<br>"}}, ChoiceOrder: [1], NextChoiceId: 2, ChoiceDataExportTags: false}
    else
      ($rows | choice_fields)
      + {ChoiceDataExportTags: ($rows | to_entries | map({key: (.key + 1 | tostring), value: .value.tag}) | from_entries)}
    end;

# 0-100 horizontal slider (template: percep2_pct, without its "Don't know")
def slider100($qid; $tag; $text; $label):
  base($qid; $tag; $text)
  + {
      QuestionType: "Slider",
      Selector: "HSLIDER",
      Configuration: {
        QuestionDescriptionOption: "UseText",
        CSSliderMin: 0,
        CSSliderMax: 100,
        GridLines: 10,
        SnapToGrid: false,
        NumDecimals: "0",
        ShowValue: true,
        CustomStart: false,
        NotApplicable: false,
        MobileFirst: true
      },
      Choices: {"1": {Display: $label}},
      ChoiceOrder: [1],
      NextChoiceId: 2
    };

# Numeric text entry (template: commute_time)
def te_number($qid; $tag; $text; $min; $max):
  base($qid; $tag; $text)
  + {
      QuestionType: "TE",
      Selector: "SL",
      Validation: {
        Settings: {
          ForceResponse: "RequestResponse",
          ForceResponseType: "RequestResponse",
          Type: "ContentType",
          MinChars: "1",
          ContentType: "ValidNumber",
          ValidDateType: "DateWithFormat",
          ValidPhoneType: "ValidUSPhone",
          ValidZipType: "ValidUSZip",
          ValidNumber: {Min: ($min | tostring), Max: ($max | tostring), NumDecimals: "0"}
        }
      },
      NextChoiceId: 4,
      SearchSource: {AllowFreeResponse: "false"}
    };

# Essay text entry (template: hmls_open)
def te_essay($qid; $tag; $text):
  base($qid; $tag; $text)
  + {
      QuestionType: "TE",
      Selector: "ML",
      Validation: force("RequestResponse"),
      NextChoiceId: 4,
      SearchSource: {AllowFreeResponse: "false"}
    };

# Text / graphic (template: core preamble)
def db($qid; $tag; $text):
  base($qid; $tag; $text)
  + {QuestionType: "DB", Selector: "TB", ChoiceOrder: [], Validation: {Settings: {Type: "None"}}, NextChoiceId: 4};

# ---- blocks and flow --------------------------------------------------------

# ["QID1", "|", "QID2"] -> BlockElements; "|" is a page break
def block_elements:
  map(if . == "|" then {Type: "Page Break"} else {Type: "Question", QuestionID: .} end);

def block($id; $desc; $qids):
  {
    Type: "Standard",
    SubType: "",
    Description: $desc,
    ID: $id,
    BlockElements: ($qids | block_elements),
    Options: {BlockLocking: "false", RandomizeQuestions: "false", BlockVisibility: "Expanded"}
  };

# Block that shows $n of $pool, evenly (template: Perceptual Accuracy - Attitudes)
def block_subset($id; $desc; $pool; $n):
  block($id; $desc; $pool)
  | .Options += {
      RandomizeQuestions: "Advanced",
      Randomization: {
        Advanced: {
          FixedOrder: [range(0; $n) | "{~SubSet~}"],
          RandomizeAll: [],
          RandomSubSet: $pool,
          Undisplayed: [],
          TotalRandSubset: $n,
          QuestionsPerPage: 0
        },
        EvenPresentation: true
      }
    };

def flow_block($fl; $id): {Type: "Standard", ID: $id, FlowID: $fl, Autofill: []};

def ed_field($field): {Description: $field, Type: "Recipient", Field: $field, VariableType: "String", DataVisibility: [], AnalyzeText: false};

def ed_set($field; $value): ed_field($field) + {Type: "Custom", Value: $value};

def flow_ed($fl; $fields): {Type: "EmbeddedData", FlowID: $fl, EmbeddedData: $fields};

def flow_randomizer($fl; $n; $flow): {Type: "BlockRandomizer", FlowID: $fl, SubSet: $n, EvenPresentation: true, Flow: $flow};

def flow_branch($fl; $logic; $flow): {Type: "Branch", FlowID: $fl, Description: "New Branch", BranchLogic: $logic, Flow: $flow};
