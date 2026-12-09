#!/usr/bin/env bash
# Build and install yabai from the fork + upstream commits pinned in yabai-pins.txt.
#
#   post_yabai.sh           build ~/src/yabai if it isn't installed at the pinned commits
#   post_yabai.sh --freeze  print a pin file for the current ~/src/yabai merge
#
# Installing runs `make install-local`, which needs sudo (sudoers entry and
# --load-sa) and the self-signed `yabai-cert` code-signing cert in the keychain.
set -euo pipefail

spec="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/yabai-pins.txt"
src="${YABAI_SRC:-$HOME/src/yabai}"
branch=dotfiles-pinned

for cmd in git make xcrun; do
  if ! command -v "$cmd" >/dev/null; then
    echo "yabai: $cmd not found, skipping" >&2
    exit 0
  fi
done

if [[ ${1:-} == --freeze ]]; then
  if ! git -C "$src" rev-parse -q --verify HEAD^2 >/dev/null; then
    echo "yabai: HEAD in $src isn't a merge of fork and upstream" >&2
    exit 1
  fi
  sed '/^[^#]/,$d' "$spec"
  echo "fork $(git -C "$src" remote get-url origin) $(git -C "$src" rev-parse HEAD^1)"
  echo "upstream $(git -C "$src" remote get-url upstream) $(git -C "$src" rev-parse HEAD^2)"
  exit 0
fi

declare -A url commit
while read -r name u c _; do
  [[ -z $name || $name == \#* ]] && continue
  url[$name]=$u
  commit[$name]=$c
done <"$spec"

# Marker written after a successful install, so re-runs are no-ops.
want="${commit[fork]} ${commit[upstream]}"
marker="$src/.git/dotfiles-installed-pins"
if [[ -f $marker && $(<"$marker") == "$want" ]]; then
  echo "yabai: ok (fork ${commit[fork]:0:7}, upstream ${commit[upstream]:0:7})"
  exit 0
fi

if [[ ! -d $src/.git ]]; then
  echo "yabai: cloning fork into $src"
  git clone -q "${url[fork]}" "$src"
fi
if [[ -n $(git -C "$src" status --porcelain --untracked-files=no) ]]; then
  echo "yabai: $src has uncommitted changes, skipping" >&2
  exit 0
fi
git -C "$src" remote get-url upstream >/dev/null 2>&1 ||
  git -C "$src" remote add upstream "${url[upstream]}"
git -C "$src" fetch -q origin
git -C "$src" fetch -q upstream

echo "yabai: building fork ${commit[fork]:0:7} + upstream ${commit[upstream]:0:7}"
git -C "$src" checkout -q -B "$branch" "${commit[fork]}"
git -C "$src" merge -q --no-edit -X theirs \
  -m "Merge upstream ${commit[upstream]:0:7} (pinned by dotfiles)" "${commit[upstream]}"
make -C "$src" install-local
echo "$want" >"$marker"
