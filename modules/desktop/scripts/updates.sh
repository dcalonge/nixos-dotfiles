# Pending updates, one per line: flake inputs updated on GitHub (by the weekly
# workflow) but not pulled yet, and Flatpak updates. Fails without output when
# GitHub can't be reached, so the bar widget keeps its last list and retries.
dir="@flakeDir@"

export GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes"
timeout 30 git -C "$dir" fetch --quiet 2>/dev/null || exit 1

if remote_lock=$(git -C "$dir" show '@{upstream}:flake.lock' 2>/dev/null); then
  jq -rn --slurpfile here "$dir/flake.lock" --argjson there "$remote_lock" '
    def hash($lock; $name):
      ($lock.nodes[($lock.nodes.root.inputs[$name] // "")] // {}).locked.narHash;
    $here[0] as $h
    | $there.nodes.root.inputs | keys[]
    | select(hash($h; .) != hash($there; .))
    | "flake input: \(.)"
  ' 2>/dev/null
fi

if command -v flatpak >/dev/null 2>&1; then
  flatpak remote-ls --updates --columns=application 2>/dev/null | sed 's/^/flatpak: /'
fi
