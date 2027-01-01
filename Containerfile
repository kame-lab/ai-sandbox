FROM docker.io/library/node:24-bookworm AS nodejs

# Git 2.54+ can register pre-commit alongside repository-managed hooks.
FROM docker.io/library/ubuntu:24.04 AS git-build
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential ca-certificates curl libcurl4-openssl-dev libexpat1-dev zlib1g-dev xz-utils
RUN apt-get install -y --no-install-recommends libssl-dev
WORKDIR /src
RUN set -eu; \
    curl -fsSL https://www.kernel.org/pub/software/scm/git/git-2.55.1.tar.xz -o git.tar.xz; \
    echo '7bc345dba23c9089fa71bcf4e793d13d204fdc99b96abc118b3a29c18159eb16  git.tar.xz' | sha256sum -c -; \
    tar -xf git.tar.xz --strip-components=1; \
    make -j6 NO_RUST=YesPlease prefix=/usr sysconfdir=/etc NO_TCLTK=YesPlease NO_GETTEXT=YesPlease \
        CFLAGS="-O2" DESTDIR=/out install; \
    install -Dm644 contrib/completion/git-prompt.sh /out/usr/lib/git-core/git-sh-prompt

FROM docker.io/library/ubuntu:24.04

ENV LANG=C.UTF-8

# Basic development tools
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        libcurl4t64 libexpat1 perl \
        neovim \
        zsh \
        tmux \
        build-essential \
        gdb \
        strace \
        python3 \
        python3-pip \
        python3-venv \
        ripgrep \
        jq \
        less \
    && rm -rf /var/lib/apt/lists/*

COPY --from=git-build /out/ /
COPY scripts/disk-check.py config/disk-check.conf.example /usr/local/share/ai-sandbox/
COPY config/gitconfig /etc/gitconfig

# Node.js / npm
COPY --from=nodejs /usr/local/bin/node /usr/local/bin/node
COPY --from=nodejs /usr/local/lib/node_modules /usr/local/lib/node_modules

RUN ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm && \
    ln -s /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx

# Codex CLI
RUN npm install -g @openai/codex && \
    npm cache clean --force

# Betterleaks v1.10.1
RUN set -eu; \
    case "$(dpkg --print-architecture)" in \
        amd64) arch=x64; sha=c174b42d7aa60caf58c0c3e555c0e4bed01fe6b0d99a412bce777b5af4ce913e ;; \
        arm64) arch=arm64; sha=62a63199f9f61a6b5e5a6f58f048493db20fbc8c770014f4d903a4d97886e1bf ;; \
        *) echo "Unsupported Betterleaks architecture" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://github.com/betterleaks/betterleaks/releases/download/v1.10.1/betterleaks_1.10.1_linux_${arch}.tar.gz" -o /tmp/betterleaks.tar.gz; \
    echo "$sha  /tmp/betterleaks.tar.gz" | sha256sum -c -; \
    tar -xzf /tmp/betterleaks.tar.gz -C /usr/local/bin betterleaks; \
    rm /tmp/betterleaks.tar.gz

# Development user
RUN groupadd -g 10001 ai-sandbox && \
    useradd -m -d /var/lib/ai-sandbox -u 10001 -g 10001 -s /usr/bin/zsh ai-sandbox && \
    mkdir -p /workspace /exchange && \
    chown -R ai-sandbox:ai-sandbox /workspace /exchange

ENV HOME=/var/lib/ai-sandbox
ENV SHELL=/usr/bin/zsh
ENV CARGO_HOME=/opt/cargo RUSTUP_HOME=/opt/rustup
ENV PATH=${HOME}/.local/bin:${CARGO_HOME}/bin:$PATH
RUN install -d -o ai-sandbox -g ai-sandbox "$CARGO_HOME" "$RUSTUP_HOME"

COPY config/.zshrc config/.tmux.conf scripts/entrypoint.sh /usr/local/share/ai-sandbox/
COPY config/codex.toml /usr/local/share/ai-sandbox/.codex/config.toml

USER ai-sandbox

# Rust toolchain for rust/README.md
RUN curl -fsSL https://sh.rustup.rs -o /tmp/rustup-init.sh && \
    sh /tmp/rustup-init.sh -y --no-modify-path --profile minimal \
        --default-toolchain 1.89.0 --component rustfmt,clippy && \
    rm /tmp/rustup-init.sh && \
    rustc --version && cargo --version && cargo fmt --version && cargo clippy --version

WORKDIR /workspace
ENTRYPOINT ["/bin/sh", "/usr/local/share/ai-sandbox/entrypoint.sh"]
CMD ["/usr/bin/zsh"]
