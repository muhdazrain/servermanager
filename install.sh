#!/usr/bin/env bash
# Installs servermanager and everything it needs, on Debian/Ubuntu (apt) or RHEL family like AlmaLinux (dnf).
# Usage: curl -fsSL https://raw.githubusercontent.com/muhdazrain/servermanager/main/install.sh | sudo bash
set -euo pipefail

REPO="muhdazrain/servermanager"

[[ $EUID -eq 0 ]] || { echo "Run as root: sudo bash install.sh"; exit 1; }

if command -v apt-get >/dev/null; then
    OS=debian
elif command -v dnf >/dev/null; then
    OS=rhel
else
    echo "Unsupported system: needs apt-get (Debian/Ubuntu) or dnf (AlmaLinux/Rocky/RHEL)."; exit 1
fi

# "command packages..." pairs: install packages only when the command is missing.
# PHP and composer on RHEL are handled separately below.
if [[ $OS == debian ]]; then
    deps=(
        "whiptail whiptail"
        "git git"
        "curl curl"
        "nano nano"
        "rsync rsync"
        "ssh-keygen openssh-client"
        "apache2ctl apache2"
        "certbot certbot python3-certbot-apache"
        "php php libapache2-mod-php php-cli php-mbstring php-xml php-curl php-zip php-bcmath php-intl php-gd unzip"
        "composer composer"
    )
else
    deps=(
        "whiptail newt"
        "git git"
        "curl curl"
        "nano nano"
        "rsync rsync"
        "ssh-keygen openssh-clients"
        "apachectl httpd mod_ssl"
        "certbot certbot python3-certbot-apache"
    )
    if command -v selinuxenabled >/dev/null && selinuxenabled; then
        deps+=("semanage policycoreutils-python-utils")
    fi
fi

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
# certbot may already exist without its Apache plugin.
if command -v certbot >/dev/null && [[ $(certbot plugins 2>/dev/null) != *"* apache"* ]]; then
    echo "  missing:  certbot Apache plugin -> python3-certbot-apache"
    missing+=(python3-certbot-apache)
fi

if ((${#missing[@]})); then
    if [[ $OS == debian ]]; then
        export DEBIAN_FRONTEND=noninteractive
        apt-get update --allow-releaseinfo-change
        apt-get install -y "${missing[@]}"
    else
        # certbot and its Apache plugin come from EPEL.
        rpm -q epel-release >/dev/null || dnf install -y epel-release
        dnf install -y "${missing[@]}"
    fi
    echo "Installed: ${missing[*]}"
fi

if [[ $OS == debian ]]; then
    a2enmod -q rewrite
else
    if ! command -v php >/dev/null; then
        echo "  missing:  php -> php 8.2 (dnf module) with php-fpm"
        dnf module reset -y php
        dnf module enable -y php:8.2
        dnf install -y php php-cli php-fpm php-mbstring php-xml php-bcmath php-intl php-gd php-pecl-zip php-process php-opcache unzip
        systemctl enable --now php-fpm
    else
        echo "  present:  php"
    fi
    if ! command -v composer >/dev/null; then
        echo "  missing:  composer -> getcomposer.org installer (checksum verified)"
        expected=$(curl -fsSL https://composer.github.io/installer.sig)
        curl -fsSL https://getcomposer.org/installer -o /tmp/composer-setup.php
        [[ $(php -r "echo hash_file('sha384', '/tmp/composer-setup.php');") == "$expected" ]] \
            || { rm -f /tmp/composer-setup.php; echo "Composer installer checksum mismatch, aborting."; exit 1; }
        php /tmp/composer-setup.php --quiet --install-dir=/usr/local/bin --filename=composer
        rm -f /tmp/composer-setup.php
    else
        echo "  present:  composer"
    fi
    systemctl enable --now httpd
    if systemctl is-active --quiet firewalld; then
        firewall-cmd --permanent --add-service=http --add-service=https
        firewall-cmd --reload
    fi
    # Laravel apps call databases, mail and APIs; SELinux blocks httpd network connections by default.
    if command -v selinuxenabled >/dev/null && selinuxenabled; then
        setsebool -P httpd_can_network_connect 1
        setsebool -P httpd_can_network_connect_db 1
    fi
fi

# Composer packages (brick/math) are slow without GMP. Checked apart from the list above, so servers
# that already had PHP get it too. A failure here doesn't stop the install.
if ! php -r 'exit(extension_loaded("gmp") ? 0 : 1);'; then
    if [[ $OS == debian ]]; then
        gmp="php$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')-gmp"
    else
        gmp=php-gmp
    fi
    echo "  missing:  PHP gmp extension -> $gmp"
    if { [[ $OS == debian ]] && apt-get install -y "$gmp"; } || { [[ $OS != debian ]] && dnf install -y "$gmp"; }; then
        if [[ $OS == debian ]]; then
            systemctl try-restart 'php*-fpm.service' || true
            systemctl reload apache2 || true
        else
            systemctl try-restart php-fpm || true
            systemctl reload httpd || true
        fi
    else
        echo "Could not install $gmp, continuing without it."
    fi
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
