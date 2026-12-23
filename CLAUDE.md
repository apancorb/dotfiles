# Repo context

This repo builds a development container: `run.sh` on the Mac, `Dockerfile` for the image,
and the config files the image copies into the home folder. It is **public**. Never put a
client's name, a secret, an internal hostname or an account id in it.

## How a change reaches a container

The Dockerfile copies each config file into the home folder when the image is built. A
running container does not read this repo, so a change here applies to containers built
afterwards. To apply it to a running one, copy the file to the place the Dockerfile puts it:

| File here | In the container |
| --- | --- |
| `bash/.bash_first_login` | `~/.bash_first_login` |
| `claude/CLAUDE.md` | `~/.claude/CLAUDE.md` |
| `claude/settings.json` | `~/.claude/settings.json` (merge the `hooks` key; Claude Code writes other keys there) |
| `claude/tab_status.sh` | `~/.claude/tab_status.sh` |
| `git/.gitconfig` | `~/.gitconfig` |

`run.sh` runs on the Mac, so a change to it only needs a `git pull` there.

## One container, one GitHub account

Each container signs in to exactly one GitHub account with the GitHub CLI, over HTTPS.
No token for any account goes in `.env`: `gh` uses a `GH_TOKEN` ahead of its own login, and
once that token expires every call fails. `bash/.bash_first_login` drops such a variable
and starts the sign-in on the first shell.

## Shell and terminal

`run.sh` opens the shell with `docker exec` and marks it with `DEVCONTAINER_LOGIN`.
`bash/.bash_first_login` acts only in that shell and exports `DEVCONTAINER_TTY`, the
terminal `claude/tab_status.sh` writes its colour changes to.
