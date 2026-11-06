# Compare two QSF files element by element, matching elements by Element +
# PrimaryAttribute rather than by position. Use this instead of qsf-diff.jq
# when elements were added or removed (new questions, blocks moved to trash).
#
# Usage:
#   jq -n --slurpfile a before.qsf --slurpfile b after.qsf -f qsf-element-diff.jq
#   # list every changed leaf path instead of counts per field:
#   jq -n --slurpfile a before.qsf --slurpfile b after.qsf \
#     --arg detail yes -f qsf-element-diff.jq
#
# Blocks (BL) are matched by block ID and flow nodes (FL) by FlowID, under
# "blocks" and "flow"; "flow.order_changed" says whether the FlowIDs appear in a
# different order. For each other changed element, "fields" counts changed leaves under the first
# three path segments, minus trailing numeric keys ("Payload.Answers.3" counts
# under "Payload.Answers", "Payload.Language.FR" stays as it is).

def key: "\(.Element) \(.PrimaryAttribute)";
def elabel: "\(key) \(.SecondaryAttribute // "")" | sub(" $"; "");
def leaves: [paths((type | IN("object", "array") | not) or length == 0)];
def at($p): try getpath($p) catch null;
def blocks: [.SurveyElements[] | select(.Element == "BL") | .Payload | if type == "object" then .[] else .[] end] | INDEX(.ID);
# Flow nodes by FlowID, each without its children
def flow_nodes: [.SurveyElements[] | select(.Element == "FL") | .Payload | .. | objects | select(.FlowID?) | del(.Flow)] | INDEX(.FlowID);
def flow_order: [.SurveyElements[] | select(.Element == "FL") | .Payload | .. | objects | .FlowID? // empty];
def by_id($u; $v; name):
  {
    added: [$v | keys[] | select($u[.] == null)],
    removed: [$u | keys[] | select($v[.] == null)],
    changed: [$u | keys[] | select($v[.] != null and $u[.] != $v[.]) | "\(.) \($v[.] | name)"]
  };

($a[0].SurveyElements | INDEX(key)) as $x
| ($b[0].SurveyElements | INDEX(key)) as $y
| {
    survey_entry_changed: ($a[0].SurveyEntry != $b[0].SurveyEntry),
    added: [$y | to_entries[] | select($x[.key] == null) | .value | elabel],
    removed: [$x | to_entries[] | select($y[.key] == null) | .value | elabel],
    blocks: by_id($a[0] | blocks; $b[0] | blocks; .Description),
    flow: (
      by_id($a[0] | flow_nodes; $b[0] | flow_nodes; .Type + (if .ID then " " + .ID else "" end))
      + {order_changed: (($a[0] | flow_order) as $p | ($b[0] | flow_order) as $q | ($p - ($p - $q)) != ($q - ($q - $p)))}
    ),
    changed: [
      $x | keys[] | select($y[.] != null and $x[.] != $y[.] and (startswith("BL ") or startswith("FL ") | not))
      | $x[.] as $u | $y[.] as $v
      | [($u | leaves) + ($v | leaves) | unique[] | . as $p | select(($u | at($p)) != ($v | at($p))) | map(tostring)] as $ps
      | {
          element: ($v | elabel),
          fields: (
            if ($ARGS.named.detail // "") == "yes" then $ps | map(join("."))
            else $ps | map(.[0:3] | until(length <= 1 or (.[-1] | test("^[0-9]+$") | not); .[:-1]) | join(".")) | group_by(.) | map({(.[0]): length}) | add
            end
          )
        }
    ]
  }
| .counts = {added: (.added | length), removed: (.removed | length), changed: (.changed | length)}
