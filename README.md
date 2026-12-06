# servermanager

A terminal UI for Ubuntu/Debian Apache servers: clone a repo from GitHub or Bitbucket, create the Apache vhost, get SSL with certbot, and for Laravel apps run `composer install`, copy `.env`, generate the app key and link storage.

## Install or update

```bash
curl -fsSL https://raw.githubusercontent.com/muhdazrain/servermanager/main/install.sh | sudo bash
```

This installs whatever is missing (whiptail, git, Apache, certbot, PHP, composer, Node, Puppeteer and Chrome) and puts `servermanager` in `/usr/local/bin`.

PDF (spatie/laravel-pdf, Browsershot): Puppeteer is installed globally and Chrome is installed in www-data's home (`/var/www/.cache/puppeteer`), so PDFs work from web requests and from queue workers running as www-data, with no app config. Code running as another user (root, your SSH user) needs `->setChromePath()`.

## Use

```bash
servermanager
```

1. First time: pick **SSH key for GitHub/Bitbucket** and add the key it shows to your GitHub/Bitbucket account (or as a deploy key).
2. Pick **Deploy new site** and answer the prompts.

Notes:
- `www.` is added automatically for base domains (`example.com`, `example.com.my`) and not for subdomains (`app.example.com`).
- Migrations are not run. Run them yourself after checking `.env`.
- Point DNS at the server before saying yes to certbot.

## Check

```bash
./servermanager --selftest
```
