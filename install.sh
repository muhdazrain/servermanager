#!/usr/bin/env bash
# Installs servermanager and everything it needs.
# Usage: curl -fsSL https://raw.githubusercontent.com/muhdazrain/servermanager/main/install.sh | sudo bash
set -euo pipefail

REPO="muhdazrain/servermanager"

[[ $EUID -eq 0 ]] || { echo "Run as root: sudo bash install.sh"; exit 1; }

# "command packages..." pairs: install packages only when the command is missing.
deps=(
    "whiptail whiptail"
    "git git"
    "curl curl"
    "ssh-keygen openssh-client"
    "apache2ctl apache2"
    "certbot certbot python3-certbot-apache"
    "php php libapache2-mod-php php-cli php-mbstring php-xml php-curl php-zip php-bcmath php-intl php-gd unzip"
    "composer composer"
)

missing=()
for dep in "${deps[@]}"; do
    read -r cmd pkgs <<<"$dep"
    if command -v "$cmd" >/dev/null; then
        echo "  present:  $cmd"
    else
        echo "  missing:  $cmd -> $pkgs"
        read -ra list <<<"$pkgs"
        missing+=("${list[@]}")
    fi
done

if ((${#missing[@]})); then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update
    apt-get install -y "${missing[@]}"
    echo "Installed: ${missing[*]}"
fi

a2enmod -q rewrite

# Browsershot (spatie/laravel-pdf) needs Node, a global puppeteer and a Chrome it can find.
if ! command -v node >/dev/null; then
    echo "  missing:  node -> nodejs 22 (NodeSource; distro node is too old on some Ubuntu releases)"
    curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
    apt-get install -y nodejs
fi
if [[ ! -d "$(npm root -g)/puppeteer" ]]; then
    echo "  missing:  puppeteer -> npm install -g puppeteer"
    PUPPETEER_SKIP_DOWNLOAD=1 npm install -g puppeteer
fi
# Chrome goes in www-data's home cache, where puppeteer looks by default when PHP runs as www-data.
# shortcut: processes running as another user (root, your SSH user) won't find it; use ->setChromePath() there if needed.
www_cache="$(getent passwd www-data | cut -d: -f6)/.cache/puppeteer"
if [[ ! -d $www_cache/chrome ]]; then
    echo "  missing:  Chrome for puppeteer -> $www_cache"
    PUPPETEER_CACHE_DIR=$www_cache puppeteer browsers install chrome --install-deps
    chown -R www-data: "$(dirname "$www_cache")"
fi

# BASH_SOURCE is empty when piped through curl, so only then download.
src="$(dirname "${BASH_SOURCE[0]:-/nonexistent/x}")/servermanager"
if [[ -n ${BASH_SOURCE[0]:-} && -f $src ]]; then
    install -m 755 "$src" /usr/local/bin/servermanager
else
    # GitHub API serves the latest commit; raw.githubusercontent.com can be ~5 minutes stale.
    curl -fsSL -H "Accept: application/vnd.github.raw" \
        "https://api.github.com/repos/$REPO/contents/servermanager?ref=main" -o /tmp/servermanager.$$
    install -m 755 /tmp/servermanager.$$ /usr/local/bin/servermanager
    rm -f /tmp/servermanager.$$
fi

echo
echo "Done. Type: servermanager"
