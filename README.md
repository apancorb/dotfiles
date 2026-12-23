# dotfiles

![](https://miro.medium.com/v2/resize:fit:1400/0*tIIPbYu_jOyl9C1H.png)

A development container driven almost entirely through Claude Code: one script on the Mac, one container per client or project.

## Host Setup

- **iTerm2** — install [Iterm2](https://iterm2.com/), import [profile.json](iterm2/profile.json), and apply [JetBrainsMono Nerd Font](iterm2/font.ttf) at size 14 ([font install guide](https://support.apple.com/guide/font-book/install-and-validate-fonts-fntbk1000/mac)).
- **Docker Desktop** and **Homebrew** — `run.sh` needs both.
- **This repo** — it is public, so cloning and pulling need no sign-in: `git clone https://github.com/apancorb/dotfiles.git`.

## Devcontainer

Every container has an id, such as `work` or a client's name:

| Command | What it does |
| --- | --- |
| `./run.sh up work` | Build and start the container |
| `./run.sh work` | Open a shell in it, starting it if it was stopped |
| `./run.sh down work` | Delete it, with everything inside |
| `./run.sh ls` | List every container, running or stopped |
| `./run.sh` | Show the usage and the list |

The first container gets host port `8001` for HTTP. While it holds that port, later ones get a random port, printed on start and shown by `ls`. `up`, `down` and `ls` are commands, so they can't be used as ids.

`./run.sh <id>` opens the shell with `docker exec`; there is no SSH server and no key to set up. Secrets go in `.env` (copy [.env.example](.env.example)); the file is optional and is read on every connect, so a changed variable only needs a new shell.

`~/data` on the Mac is mounted at `~/data` in every container. It is the only thing that survives `./run.sh down`.

## GitHub

Each container signs in to exactly one GitHub account, over HTTPS with the GitHub CLI. The first shell in a freshly built container asks you to sign in (`gh auth login -h github.com -p https -w`: it prints a code to enter at https://github.com/login/device). Use a browser that is signed in to the account the container is for. Git uses that login through the credential helper in [git/.gitconfig](git/.gitconfig), so clone with `https://github.com/...` addresses.

The first shell also clones this repo into `~/dotfiles` inside the container ([bash/.bash_first_login](bash/.bash_first_login)), so changes to it can be made and pushed from there. To run that step again: `rm ~/.first-login-done` and open a new shell.

## Claude Code

The image installs Claude Code and ships three files into `~/.claude`:

- [claude/CLAUDE.md](claude/CLAUDE.md) — how Claude should work, in every project.
- [claude/settings.json](claude/settings.json) — the hooks that run the script below.
- [claude/tab_status.sh](claude/tab_status.sh) — colours the iTerm2 tab: green when Claude has finished, red when it is waiting for you.

---

*For more information about devcontainers, visit [this](https://www.tony.software/posts/developing_inside_container/) post from my site.*
