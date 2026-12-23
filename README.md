# dotfiles

![](https://miro.medium.com/v2/resize:fit:1400/0*tIIPbYu_jOyl9C1H.png)

## Host Setup

- **iTerm2** — install [Iterm2](https://iterm2.com/), import [profile.json](iterm2/profile.json), and apply [JetBrainsMono Nerd Font](iterm2/font.ttf) at size 14 ([font install guide](https://support.apple.com/guide/font-book/install-and-validate-fonts-fntbk1000/mac)).
- **Docker Desktop** and **Homebrew** — `run.sh` needs both.
- **This repo** — it is public, so cloning it and the pull `run.sh` does on every start need no sign-in: `git clone https://github.com/apancorb/dotfiles.git`.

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

Each container has its own folder on the Mac, `~/data/<id>`, mounted at `~/data` inside it. It is the only thing that survives `./run.sh down`, and no other container can see it.

GitHub inside the container goes over HTTPS with the GitHub CLI login, one account per container. The first shell in a freshly built container asks you to sign in (`gh auth login -h github.com -p https -w`: it prints a code to enter at https://github.com/login/device), then runs a one-time bootstrap script ([bash/.bash_first_login](bash/.bash_first_login)) that clones this repo into `~/dotfiles`. Git uses that login through the credential helper in [git/.gitconfig](git/.gitconfig), so clone with `https://github.com/...` addresses. To retry the bootstrap manually: `rm ~/.first-login-done` and open a new shell.
