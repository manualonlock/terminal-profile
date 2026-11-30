#!/usr/bin/env bash
set -euo pipefail

detect_pm() {
  if [ "$(uname -s)" = Darwin ] && command -v brew >/dev/null 2>&1; then
    echo "brew"
  elif command -v apt-get >/dev/null 2>&1; then
    echo "apt"
  else
    echo "none"
  fi
}

INSTALL_DESKTOP=false
CONFIGS_ONLY=false

for arg in "$@"; do
  case "$arg" in
    --desktop)
      INSTALL_DESKTOP=true
      ;;
    --configs-only)
      CONFIGS_ONLY=true
      ;;
    *)
      echo "Unknown option: $arg"
      echo "Usage: $0 [--desktop] [--configs-only]"
      exit 1
      ;;
  esac
done

cd "$(dirname "$0")"

export PATH="$HOME/.local/bin:$PATH"
PROFILE_NODE_HOME="$HOME/.local/share/terminal-profile/node"
if [ "$(uname -s)" = Darwin ] && ! command -v brew >/dev/null 2>&1; then
  for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$brew_bin" ]; then
      eval "$("$brew_bin" shellenv)"
      break
    fi
  done
fi
PM="$(detect_pm)"

brew_install_packages() {
  brew install \
    vivid \
    lsd \
    fzf \
    bat \
    virtualenv \
    neovim \
    node \
    openjdk@25 \
    python \
    opencode \
    go \
    glow \
    fastfetch \
    zoxide \
    ripgrep \
    fd \
    shellcheck \
    tree-sitter-cli \
    tmux \
    lazygit \
    git-delta

  brew install --cask font-hack-nerd-font font-jetbrains-mono
  if [ ! -d /Applications/Ghostty.app ] && [ ! -d "$HOME/Applications/Ghostty.app" ]; then
    brew install --cask ghostty
  fi

  local jdk
  jdk="$(brew --prefix openjdk@25)/libexec/openjdk.jdk"
  local registry="$HOME/Library/Java/JavaVirtualMachines"
  mkdir -p "$registry"
  if [ ! -e "$registry/openjdk-25.jdk" ] && [ ! -L "$registry/openjdk-25.jdk" ]; then
    ln -s "$jdk" "$registry/openjdk-25.jdk"
  fi

  if [ "$INSTALL_DESKTOP" = true ]; then
    brew install --cask \
      handy \
      homerow \
      1password \
      chatgpt \
      deepl \
      caffeine \
      thaw \
      obsidian \
      warp \
      thebrowsercompany-dia \
      betterdisplay \
      tailscale-app \
      rectangle-pro
  fi
}

install_linux_editor_tools() (
  local nvim_arch ts_arch
  case "$(uname -m)" in
    aarch64|arm64) nvim_arch=arm64; ts_arch=arm64 ;;
    x86_64) nvim_arch=x86_64; ts_arch=x64 ;;
    *) echo "Linux editor binaries require x86_64 or arm64." >&2; exit 1 ;;
  esac

  staging="$(mktemp -d)"
  trap 'rm -rf "$staging"' EXIT
  local nvim_release="nvim-linux-$nvim_arch"
  curl -fsSL "https://github.com/neovim/neovim/releases/latest/download/$nvim_release.tar.gz" |
    tar -xz -C "$staging"
  curl -fsSL "https://github.com/tree-sitter/tree-sitter/releases/download/v0.27.1/tree-sitter-cli-linux-$ts_arch.zip" \
    -o "$staging/tree-sitter.zip"
  unzip -q "$staging/tree-sitter.zip" -d "$staging"

  # LSP npm packages need a newer Node than Ubuntu 24.04 provides.
  if ! node -e 'process.exit(Number(process.versions.node.split(".")[0]) < 24 ? 1 : 0)' 2>/dev/null ||
    ! command -v npm >/dev/null 2>&1; then
    local node_dist="https://nodejs.org/dist/latest-v24.x"
    local node_asset
    node_asset="$(curl -fsSL "$node_dist/SHASUMS256.txt" |
      awk -v suffix="-linux-$ts_arch.tar.xz" 'substr($2, length($2) - length(suffix) + 1) == suffix')"
    local checksum archive
    read -r checksum archive <<< "$node_asset"
    curl -fsSL "$node_dist/$archive" -o "$staging/$archive"
    (cd "$staging" && printf '%s  %s\n' "$checksum" "$archive" | sha256sum -c -)
    mkdir -p "$(dirname "$PROFILE_NODE_HOME")"
    tar -xJf "$staging/$archive" -C "$staging"
    rm -rf "$PROFILE_NODE_HOME"
    mv "$staging/${archive%.tar.xz}" "$PROFILE_NODE_HOME"
  fi

  mkdir -p "$HOME/.local/bin"
  install -m 755 "$staging/tree-sitter" "$HOME/.local/bin/tree-sitter"
  rm -rf "$HOME/.local/$nvim_release"
  mv "$staging/$nvim_release" "$HOME/.local/"
  ln -sf "$HOME/.local/$nvim_release/bin/nvim" "$HOME/.local/bin/nvim"
)

apt_install_packages() {
  sudo apt-get update
  sudo apt-get install -y \
    build-essential git curl unzip xz-utils zsh python3 golang-go openjdk-25-jdk \
    fonts-hack \
    lsd \
    fzf \
    zoxide \
    ripgrep \
    fd-find \
    tmux \
    git-delta \
    shellcheck \
    bat \
    virtualenv

  local package
  local optional=()
  for package in vivid fastfetch glow lazygit fonts-jetbrains-mono; do
    if apt-cache show "$package" >/dev/null 2>&1; then
      optional+=("$package")
    else
      printf 'Optional package %s is unavailable from your apt repositories.\n' "$package" >&2
    fi
  done
  if [ "${#optional[@]}" -gt 0 ]; then
    sudo apt-get install -y "${optional[@]}"
  fi
  export PATH="$PROFILE_NODE_HOME/bin:$PATH"
  install_linux_editor_tools
  if ! command -v fd >/dev/null 2>&1; then
    ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"
  fi
}

install_oh_my_posh() {
  if command -v oh-my-posh >/dev/null 2>&1 || [ -x "$HOME/.local/bin/oh-my-posh" ]; then
    echo "Oh My Posh is already installed"
    return
  fi

  mkdir -p "$HOME/.local/bin"
  curl -fsSL https://ohmyposh.dev/install.sh | bash -s -- -d "$HOME/.local/bin"
}

install_hermes_agent() {
  if command -v hermes >/dev/null 2>&1 || [ -x "$HOME/.local/bin/hermes" ]; then
    echo "Hermes Agent is already installed"
    return
  fi

  curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash
}

install_packages() {
  case "$PM" in
    brew)
      brew_install_packages
      ;;
    apt)
      apt_install_packages
      ;;
    *)
      echo "Install Homebrew on macOS or use a Linux distribution with apt." >&2
      return 1
      ;;
  esac

  install_oh_my_posh
  install_hermes_agent
}

clone_or_update() {
  if [ -d "$2/.git" ]; then
    git -C "$2" pull --quiet --ff-only || true
  else
    git clone --depth 1 "$1" "$2"
  fi
}

install_configs() {
  mkdir -p ~/.config

  local nvim_config="${XDG_CONFIG_HOME:-$HOME/.config}/${NVIM_APPNAME:-nvim}"

  # A leftover kickstart.nvim checkout breaks the merge-copy below; move it aside once
  if [ -d "$nvim_config/lua/kickstart" ]; then
    local backup
    backup="$nvim_config.bak.$(date +%Y%m%d%H%M%S)"
    echo "Backing up old Neovim config to $backup"
    mv "$nvim_config" "$backup"
  fi

  mkdir -p "$nvim_config"
  cp -rf nvim/. "$nvim_config/"
  for config_dir in posh fastfetch ghostty zshrc tmux lazygit git; do
    cp -rf "$config_dir" ~/.config/
  done

  # ZSH plugins
  mkdir -p ~/.zsh
  clone_or_update https://github.com/zsh-users/zsh-autosuggestions ~/.zsh/zsh-autosuggestions
  clone_or_update https://github.com/zsh-users/zsh-syntax-highlighting ~/.zsh/zsh-syntax-highlighting
  curl -fsSL \
    https://raw.githubusercontent.com/catppuccin/zsh-syntax-highlighting/main/themes/catppuccin_mocha-zsh-syntax-highlighting.zsh \
    -o ~/.zsh/catppuccin_mocha-zsh-syntax-highlighting.zsh || true

  # Source from configured .zshrc (append only if missing)
  LINE='source ~/.config/zshrc/.zshrc'
  FILE="$HOME/.zshrc"
  touch "$FILE"
  grep -qxF "$LINE" "$FILE" || echo "$LINE" >> "$FILE"
}

if [ "$CONFIGS_ONLY" = false ]; then
  install_packages
fi
install_configs
if [ "$CONFIGS_ONLY" = false ]; then
  if ! nvim --headless -u NONE '+lua if vim.fn.has("nvim-0.12") == 0 then vim.cmd("cquit") end' '+qa'; then
    echo "Neovim 0.12 or newer is required." >&2
    exit 1
  fi
  echo "Installing Neovim plugins, parsers and language servers"
  TERMINAL_PROFILE_INSTALL=1 nvim --headless \
    '+lua local ok, err = pcall(function() require("profile_tools").install() end); if not ok then vim.api.nvim_err_writeln(tostring(err)); vim.cmd("cquit") end' \
    '+qa'
fi

# Git aliases
if command -v git >/dev/null 2>&1; then
  git config --global alias.co checkout
  git config --global alias.ci commit
  # delta pager settings live in ~/.config/git/delta.gitconfig
  INCLUDE="$HOME/.config/git/delta.gitconfig"
  git config --global --get-all include.path | grep -qxF "$INCLUDE" || \
    git config --global --add include.path "$INCLUDE"
fi

echo "Done. Open a new Ghostty window (or run: exec zsh) to see the changes."
