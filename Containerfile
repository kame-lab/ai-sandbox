FROM docker.io/library/golang:1.27.4-bookworm AS golang
FROM docker.io/library/node:24-bookworm AS nodejs

FROM docker.io/library/ubuntu:24.04

ENV LANG=C.UTF-8
ENV GOTOOLCHAIN=local

# Basic development tools
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        git \
        neovim \
        zsh \
        tmux \
        build-essential \
        python3 \
        python3-pip \
        python3-venv \
        ripgrep \
        jq \
        less \
    && rm -rf /var/lib/apt/lists/*

# Go
COPY --from=golang /usr/local/go /usr/local/go

# Node.js / npm
COPY --from=nodejs /usr/local/bin/node /usr/local/bin/node
COPY --from=nodejs /usr/local/lib/node_modules /usr/local/lib/node_modules

RUN ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm && \
    ln -s /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx

# Codex CLI
RUN npm install -g @openai/codex && \
    npm cache clean --force

# Betterleaks
RUN GOTOOLCHAIN=local GOBIN=/usr/local/bin \
    /usr/local/go/bin/go install \
    github.com/betterleaks/betterleaks@v1.10.1

# Development user
RUN groupadd -g 10001 ai-sandbox && \
    useradd -m -d /var/lib/ai-sandbox -u 10001 -g 10001 -s /usr/bin/zsh ai-sandbox && \
    mkdir -p /workspace /exchange/inbox /exchange/outbox && \
    chown -R ai-sandbox:ai-sandbox /workspace /exchange

ENV HOME=/var/lib/ai-sandbox
ENV SHELL=/usr/bin/zsh
ENV GOPATH=${HOME}/go
ENV PATH=${HOME}/.local/bin:${GOPATH}/bin:/usr/local/go/bin:$PATH

COPY config/.zshrc config/.tmux.conf scripts/entrypoint.sh /usr/local/share/ai-sandbox/
COPY config/codex.toml /usr/local/share/ai-sandbox/.codex/config.toml

USER ai-sandbox
WORKDIR /workspace
ENTRYPOINT ["/bin/sh", "/usr/local/share/ai-sandbox/entrypoint.sh"]
CMD ["/usr/bin/zsh"]
