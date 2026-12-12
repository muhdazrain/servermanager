# servermanager

A terminal UI for Apache servers on Ubuntu/Debian and AlmaLinux/Rocky/RHEL 8+: clone a repo from GitHub or Bitbucket, create the Apache vhost, get SSL with certbot, and for Laravel apps run `composer install`, copy `.env`, generate the app key and link storage.

## Install or update

```bash
curl -fsSL https://raw.githubusercontent.com/muhdazrain/servermanager/main/install.sh | sudo bash
```

This installs whatever is missing (whiptail, git, Apache, certbot, PHP, composer) and puts `servermanager` in `/usr/local/bin`.

On AlmaLinux/RHEL it uses dnf: certbot comes from EPEL, PHP 8.2 from the dnf module with php-fpm, composer from getcomposer.org (checksum verified). It also starts httpd, opens http/https in firewalld if it runs, and turns on the SELinux booleans `httpd_can_network_connect` and `httpd_can_network_connect_db`.

PDF (spatie/laravel-pdf, Browsershot), set up from **Plugins / libraries**: Puppeteer is installed globally and Chrome is installed in www-data's home (`/var/www/.cache/puppeteer`), so PDFs work from web requests and from queue workers running as www-data, with no app config. Code running as another user (root, your SSH user) needs `->setChromePath()`.

servermanager updates itself: each time it starts, it reads `VERSION` from the latest script on GitHub and, if that version is newer than the installed one (shown in the title bar), replaces itself, restarts and shows "servermanager updated: vOLD -> vNEW". If it can't reach GitHub, it starts the installed version. New dependencies still need the install command above.

## Use

```bash
servermanager
```

The main menu shows the OS, CPU cores, total RAM and free disk space.

1. First time: pick **SSH key for GitHub/Bitbucket** and add the key it shows to your GitHub/Bitbucket account (or as a deploy key).
2. Pick **Deploy new site**, then:
   - **Fresh install**: clone the repo and set everything up (composer, `.env`, npm, vhost, SSL).
   - **Existing folder** (for example one copied with Migrate folder): enter the domain and the folder; it detects Laravel (`artisan` + `public/`), makes `storage` and `bootstrap/cache` writable for the web user, then sets up only the vhost and SSL. Nothing else in the folder is installed or changed.
3. **Find site**: type part of a domain to list matching vhosts. Pick one to see its domains, vhost and SSL vhost files, certificate expiry, folder, app type and git repo, branch and last commit.
4. **Sites**: lists every vhost file in `/etc/apache2/sites-available` marked `[enabled]` or `[disabled]` (a certbot SSL vhost shows as "+ SSL" and goes along with its site). Enabled sites can be disabled. Disabled sites can be enabled (undone automatically if the Apache config test fails) or have their vhost file deleted. Each change asks for confirmation; the site folder and certificate are never touched.
5. **SSL certificates** lists every certificate with its days left. **Add certificate for a site** picks an enabled site without a certificate and runs certbot for its domains (asks for confirmation first). Pick a certificate to force-renew it now or delete it; both ask for confirmation first. A certificate issued another way (for example Cloudflare DNS) is re-issued with Apache HTTP validation, which its future renewals then use too. Deleting also disables the site's SSL vhost and certbot's http->https redirect, so the site falls back to plain http.
6. **PHP settings**: shows and edits `upload_max_filesize`, `post_max_size`, `memory_limit` and `max_execution_time` in Apache's php.ini (Debian: `/etc/php/<version>/apache2/php.ini` for mod_php or `/etc/php/<version>/fpm/php.ini` for PHP-FPM, never the CLI one; RHEL: `/etc/php.ini`), restarts PHP-FPM when that's in use, then reloads Apache. The first edit keeps a copy of the original as `php.ini.servermanager.bak`.
7. **Plugins / libraries**:
   - **Essential tools**: a checklist of the missing ones among zip, unzip, curl, wget, rsync, scp, git, htop, ncdu, tree, jq, nano, cron, PHP DOMDocument (`php-xml`), the PHP `redis` extension (phpredis, without a Redis server) and the npm package `pdf-lib` (installed globally, with Node.js 22 first if there's no npm; a script finds it with `NODE_PATH=$(npm root -g)`, for `require` only); installs the checked ones (EPEL on RHEL).
   - **Redis** / **Memcached**: installs the server (localhost only, started on boot) and the PHP `redis` / `memcached` extension, then restarts PHP. If the Redis extension can't be installed, use `predis/predis` with `REDIS_CLIENT=predis`.
   - **Paths**: lists where each plugin and tool is installed (binary, PHP extension file, global npm folder, browsers), or "not installed".
   - **GD** / **Imagick**: installs the PHP `gd` / `imagick` extension (with the libraries it needs) and restarts PHP. ImageMagick's default policy may still block PDF files.
   - **Browsershot** (PDF for spatie/laravel-pdf) shows whether it's installed. If not, it lists what it would do and asks first: install Node.js 22 (or upgrade Node older than 20, which Puppeteer needs), `npm install -g puppeteer`, and Chrome with its system libraries. **Playwright** (Chromium only) lists what it would do and asks first: Node.js 22 if needed, `npm install -g playwright`, and Chromium with its system libraries in `/opt/ms-playwright`, readable by every user. Run scripts with `NODE_PATH=$(npm root -g) PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright node script.js`. On AlmaLinux/RHEL Playwright doesn't officially support the OS, so it's best effort. **PM2** installs the Node process manager (Node.js 22 first if there's no Node) and sets it to start on boot for the user who ran servermanager; after starting your apps, run `pm2 save`.
8. **Migrate folder**: send a folder from this server to another, or fetch one from another server. Enter `user@host`, SSH port, source and destination folders; the source folder's contents go into the destination. It uses rsync over SSH (one progress line for the whole transfer: percent, speed, time left; re-running resumes) and offers scp if rsync fails, for example when the other server has no rsync. Files with the same name are overwritten, nothing is deleted. Password prompts appear in the terminal.
9. **Crontab Manager**: lists the enabled Laravel sites with `[installed]` or `[not installed]` for the scheduler cron. Pick one to install (`* * * * * cd '<folder>' && php artisan schedule:run >> /dev/null 2>&1`) or remove it; both ask first. **Add a custom cron job** takes a full cron line (5 time fields or `@daily` etc., then the command). **View** shows the crontab. Everything goes in the web user's crontab (www-data / apache), and cron is enabled on boot.
10. **Ask AI**: chat with a model through OpenRouter (default `deepseek/deepseek-v4.1-flash-1017`, changeable in the menu). Needs `jq` (Essential tools). The API key is stored in `/root/.servermanager.env` (mode 600, `OPENROUTER_API_KEY`, `OPENROUTER_MODEL`; you can also edit it by hand). It only answers; it never runs commands. Start a question with `/server-context` (for example `/server-context why is the site slow?`) to also send OS, uptime, memory, disk, PHP/Apache status, enabled sites with docroots and the last 30 lines of the Apache error log to OpenRouter for that question; without it nothing about the server is sent.
11. **Swap memory**: shows RAM and swap use. **Add** creates `/swapfile` (1-32 GB), turns it on and adds it to `/etc/fstab`; **Remove** turns it off and deletes it. Both ask first, and the original fstab is kept as `/etc/fstab.servermanager.bak`. Other swap is never touched.

AlmaLinux/RHEL differences:
- Vhosts live in `/etc/httpd/conf.d/`. A disabled site is renamed to `<site>.conf.disabled`.
- The web user is `apache`. With SELinux on, Laravel's `storage` and `bootstrap/cache` get the `httpd_sys_rw_content_t` label.
- PHP settings edit `/etc/php.ini` and restart php-fpm.
- Only vhost files with a `ServerName` are listed, on both systems (system files like `ssl.conf` are hidden).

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
- **PDF (Browsershot) can't find Chrome**: it only works when PHP runs as www-data (web requests, queue workers as www-data). For other users, use `->setChromePath()`.

## Releasing

Servers only update when `VERSION` goes up, so every change needs:

1. Bump `VERSION="X.Y.Z"` at the top of `servermanager`.
2. Commit, then tag the commit: `git tag -a vX.Y.Z -m vX.Y.Z && git push --follow-tags` (annotated: `--follow-tags` skips plain tags).

## Check

```bash
./servermanager --selftest
```
