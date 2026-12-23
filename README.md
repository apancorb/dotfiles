# dotfiles

![](https://miro.medium.com/v2/resize:fit:1400/0*tIIPbYu_jOyl9C1H.png)

One development container per project, driven through Claude Code.

## Setup

- Install Docker Desktop, Homebrew and [iTerm2](https://iterm2.com/).
- Import [profile.json](iterm2/profile.json) into iTerm2 and apply the [font](iterm2/font.ttf) at size 14.
- Clone this repo. It is public, so no sign-in is needed.

## Usage

| Command | What it does |
| --- | --- |
| `./run.sh up work` | Build and start a container called `work` |
| `./run.sh work` | Open a shell in it |
| `./run.sh down work` | Delete it, with everything inside |
| `./run.sh ls` | List every container |

- The first shell asks you to sign in to GitHub, then clones this repo into `~/dotfiles`.
- `~/data` on the Mac is shared with every container and is the only thing that survives `down`.
- Secrets go in an optional `.env` (see [.env.example](.env.example)).
