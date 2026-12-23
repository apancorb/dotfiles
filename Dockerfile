FROM --platform=linux/amd64 mcr.microsoft.com/devcontainers/universal:6.0.3-noble
LABEL maintainer="Antonio Pancorbo <me@tony.software>"

# Install additional packages
RUN apt-get update && apt-get upgrade -y \
  && apt-get install -y \
    dnsutils \
    iputils-ping \
    libasound2-plugins \
    postgresql-client \
    pulseaudio-utils \
    ripgrep \
    sox \
    libsox-fmt-all

# Fixed addresses on the host Mac, the same on every machine, so they live here
# and not in .env.
#
# PULSE_SERVER: the PulseAudio server run.sh starts on the Mac, which Claude
# Code's voice mode records through.
#
# TESTCONTAINERS_HOST_OVERRIDE: Docker Desktop on Mac can't reach Ryuk via the
# bridge gateway (172.17.0.1); published ports are only routable through
# host.docker.internal. Needed by any test run that spins up Testcontainers.
ENV PULSE_SERVER=host.docker.internal \
    TESTCONTAINERS_HOST_OVERRIDE=host.docker.internal

# Ports:
#  HTTP - 8001:8001
EXPOSE 8001

USER codespace
WORKDIR /home/codespace

# Install Claude Code with the native installer, as the user who runs it. It
# lands in ~/.local/bin (already on PATH in the base image) and keeps itself up
# to date there. A copy under /usr/local/bin would stay frozen at build time.
RUN curl -fsSL https://claude.ai/install.sh | bash \
  && ~/.local/bin/claude --version

# Configure ALSA to route through PulseAudio for audio forwarding
RUN echo 'pcm.!default { type pulse }\nctl.!default { type pulse }' > /home/codespace/.asoundrc

COPY --chown=codespace:codespace bash/.bash_first_login .bash_first_login
RUN echo '[ -f ~/.bash_first_login ] && . ~/.bash_first_login' >> ~/.profile
COPY --chown=codespace:codespace claude/CLAUDE.md .claude/CLAUDE.md
COPY --chown=codespace:codespace claude/settings.json .claude/settings.json
COPY --chown=codespace:codespace claude/tab_status.sh .claude/tab_status.sh
COPY --chown=codespace:codespace git/.gitconfig .gitconfig
