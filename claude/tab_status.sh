#!/usr/bin/env bash
# Signal Claude Code's state through the iTerm2 tab colour, so a background tab
# shows whether it is busy, finished, or blocked on you.
#
# Tab colour is the only channel that works from inside the container, and that
# took finding:
#   - Titles (OSC 0/1/2) are ignored, because the iTerm2 profile composes its
#     title from fixed components rather than from what the app sends.
#   - The badge (OSC 1337) renders, but only in the focused pane — useless for
#     spotting which *background* tab wants attention, which is the whole point.
#   - Tab colour shows in the tab bar whichever tab you are looking at.
#
# The off-the-shelf plugin (JasperSui/claude-code-iterm2-tab-status) cannot work
# in this setup: it correlates signal to tab by TTY, falling back to host PID
# ancestry, and Claude Code runs in the devcontainer — so the TTY is a container
# pts and the PID is from another namespace. Its PID fallback could even match an
# unrelated host process and colour the wrong tab.
#
# Claude Code runs in the container, so this writes to $DEVCONTAINER_TTY, the
# terminal of the shell `./run.sh` opened (exported by bash/.bash_first_login).
# Hook processes have no controlling terminal, so /dev/tty is not an option.
#
# Note the escape sequence sets one colour *channel* per call; a colour needs all
# three.

set -u

# Never let a status cue affect Claude. A PreToolUse hook's exit code feeds the
# permission pipeline, where exit 2 *denies* the tool call — so exit 0 no matter
# what goes wrong below.
trap 'exit 0' EXIT

tty_out="${DEVCONTAINER_TTY:-}"
[ -n "$tty_out" ] && [ -w "$tty_out" ] || exit 0

set_colour() {
  printf '\033]6;1;bg;red;brightness;%s\007'   "$1" > "$tty_out"
  printf '\033]6;1;bg;green;brightness;%s\007' "$2" > "$tty_out"
  printf '\033]6;1;bg;blue;brightness;%s\007'  "$3" > "$tty_out"
}

clear_colour() { printf '\033]6;1;bg;*;default\007' > "$tty_out"; }

case "${1:-}" in
  running)   clear_colour ;;             # working — no colour, nothing to report
  idle)      set_colour 90 190 110 ;;    # green — finished, go look
  attention) set_colour 235 90 90 ;;     # red — blocked on you
  clear)     clear_colour ;;
  notification)
    # One event, two meanings: a permission prompt blocks Claude on you, an idle
    # prompt just means the turn ended. Decided from the payload rather than the
    # hook matcher, so this stays correct however the matcher is scoped.
    if grep -q 'permission_prompt'; then
      set_colour 235 90 90
    else
      set_colour 90 190 110
    fi
    ;;
esac
