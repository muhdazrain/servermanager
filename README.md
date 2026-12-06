# servermanager

A terminal UI for Ubuntu/Debian Apache servers: clone a repo from GitHub or Bitbucket, create the Apache vhost, get SSL with certbot, and for Laravel apps run `composer install`, copy `.env`, generate the app key and link storage.

## Install or update

```bash
curl -fsSL https://raw.githubusercontent.com/muhdazrain/servermanager/main/install.sh | sudo bash
```

This installs whatever is missing (whiptail, git, Apache, certbot, PHP, composer, Node, Puppeteer and Chrome) and puts `servermanager` in `/usr/local/bin`.

PDF (spatie/laravel-pdf, Browsershot): Puppeteer is installed globally and Chrome is installed in www-data's home (`/var/www/.cache/puppeteer`), so PDFs work from web requests and from queue workers running as www-data, with no app config. Code running as another user (root, your SSH user) needs `->setChromePath()`.

servermanager updates itself: each time it starts, it reads `VERSION` from the latest script on GitHub and, if that version is newer than the installed one (shown in the title bar), replaces itself, restarts and shows "servermanager updated: vOLD -> vNEW". If it can't reach GitHub, it starts the installed version. New dependencies still need the install command above.

## Use

```bash
servermanager
```

1. First time: pick **SSH key for GitHub/Bitbucket** and add the key it shows to your GitHub/Bitbucket account (or as a deploy key).
2. Pick **Deploy new site** and answer the prompts.
3. **Find site**: type part of a domain to list matching vhosts. Pick one to see its domains, vhost and SSL vhost files, certificate expiry, folder, app type and git repo, branch and last commit.
4. **SSL certificates** lists every certificate with its days left. **Add certificate for a site** picks an enabled site without a certificate and runs certbot for its domains (asks for confirmation first). Pick a certificate to renew it now or delete it; both ask for confirmation first. Deleting also disables the site's SSL vhost and certbot's http->https redirect, so the site falls back to plain http.
5. **Cloudflare DNS**: for certificates validated through Cloudflare DNS instead of http. **Set API token** verifies the token with Cloudflare (account tokens starting `cfat_` also ask for the account ID), installs the certbot Cloudflare plugin and saves the token to `/root/.secrets/certbot/cloudflare.ini` (mode 600). **Test renewal** dry-runs every certificate that uses Cloudflare DNS. **Add certificate** issues a certificate for an enabled site through Cloudflare DNS and installs it in Apache.

Notes:
- `www.` is added automatically for base domains (`example.com`, `example.com.my`) and not for subdomains (`app.example.com`).
- Laravel `.env` gets `APP_URL` (https once certbot succeeds), `APP_TIMEZONE=Asia/Kuala_Lumpur` and, unless you leave the database name empty, `DB_CONNECTION=mysql` with the host, name, username and password you enter.
- If the repo has a `package.json`, it runs `npm install`, then `npm run build` when a build script exists.
- Migrations are not run. Run them yourself after checking `.env`.
- Point DNS at the server before saying yes to certbot.

## Troubleshooting

- **"Failed at step: ..."**: read the terminal output above the box. Delete the half-made folder before trying again: `sudo rm -rf /var/www/html/<folder>`
- **Clone fails with "Permission denied (publickey)"**: the server's SSH key isn't added to GitHub/Bitbucket yet.
- **"Vhost already exists"**: that domain is already set up in `/etc/apache2/sites-available/`.
- **certbot skipped or failed**: the site still works over http. Once DNS is ready, use **SSL certificates > Add certificate for a site**.
- **Renewal fails with "Missing properties in credentials configuration file .../cloudflare.ini"**: the certificate uses Cloudflare DNS validation and the token is missing. Use **Cloudflare DNS > Set API token**, then **Test renewal**. On Ubuntu 20.04 the apt Cloudflare plugin (0.39) can't use tokens; servermanager offers to switch certbot to the snap version, keeping all certificates.
- **PDF (Browsershot) can't find Chrome**: it only works when PHP runs as www-data (web requests, queue workers as www-data). For other users, use `->setChromePath()`.

## Releasing

Servers only update when `VERSION` goes up, so every change needs:

1. Bump `VERSION="X.Y.Z"` at the top of `servermanager`.
2. Commit, then tag the commit: `git tag -a vX.Y.Z -m vX.Y.Z && git push --follow-tags` (annotated: `--follow-tags` skips plain tags).

## Check

```bash
./servermanager --selftest
```
