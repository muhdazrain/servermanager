# servermanager

A terminal UI for Apache servers on Ubuntu/Debian and AlmaLinux/Rocky/RHEL 8+: clone a repo from GitHub or Bitbucket, create the Apache vhost, get SSL with certbot, and for Laravel apps run `composer install`, copy `.env`, generate the app key and link storage.

## Install or update

```bash
curl -fsSL https://raw.githubusercontent.com/muhdazrain/servermanager/main/install.sh | sudo bash
```

This installs whatever is missing (whiptail, git, Apache, certbot, PHP, the PHP GMP extension, composer) and puts `servermanager` in `/usr/local/bin`.

On AlmaLinux/RHEL it uses dnf: certbot comes from EPEL, PHP 8.2 from the dnf module with php-fpm, composer from getcomposer.org (checksum verified). It also starts httpd, opens http/https in firewalld if it runs, and turns on the SELinux booleans `httpd_can_network_connect` and `httpd_can_network_connect_db`.

PDF (spatie/laravel-pdf, Browsershot), set up from **Plugins / libraries**: Puppeteer is installed globally and Chrome is installed in www-data's home (`/var/www/.cache/puppeteer`), so PDFs work from web requests and from queue workers running as www-data, with no app config. Code running as another user (root, your SSH user) needs `->setChromePath()`.

servermanager updates itself: each time it starts, it reads `VERSION` from the latest script on GitHub and, if that version is newer than the installed one (shown in the title bar), replaces itself, restarts and shows "servermanager updated: vOLD -> vNEW". If it can't reach GitHub, it starts the installed version. New dependencies still need the install command above.

## Use

```bash
servermanager
```

The main menu is in three sections: **Sites** (deploy, find, sites, SSL, server name), **Server** (applications, database manager, swap, backup timezone) and **Tools** (plugins, migrate, SSH key, crontab, cloud storage, backups). It shows the OS, CPU cores, total RAM, free disk space, and the PHP, MySQL/MariaDB, PostgreSQL, Python, Node.js and npm versions ("not installed" when missing; PostgreSQL is the `psql` version).

1. First time: pick **SSH key for GitHub/Bitbucket** and add the key it shows to your GitHub/Bitbucket account (or as a deploy key).
2. Pick **Deploy new site**, then:
   - **Fresh install**: clone the repo and set everything up (composer, `.env`, npm, vhost, SSL).
   - **Existing folder** (for example one copied with Migrate folder): enter the domain and the folder; it detects Laravel (`artisan` + `public/`), makes `storage` and `bootstrap/cache` writable for the web user, then sets up only the vhost and SSL. Nothing else in the folder is installed or changed.
3. **Find site**: type part of a domain to list matching vhosts. Pick one to see its domains, vhost and SSL vhost files, certificate expiry, folder, app type and git repo, branch and last commit.
4. **Sites**: lists every vhost file in `/etc/apache2/sites-available` marked `[enabled]` or `[disabled]` (a certbot SSL vhost shows as "+ SSL" and goes along with its site). Enabled sites can be disabled, or disabled and deleted in one step: that also deletes the site's certbot certificate, after a warning, unless another enabled vhost uses the same certificate (then it's kept). Disabled sites can be enabled (undone automatically if the Apache config test fails) or have their vhost file deleted. Each change asks for confirmation; the site folder and certificate are never touched.
5. **SSL certificates** lists every certificate with its days left. **Add certificate for a site** picks an enabled site without a certificate and runs certbot for its domains (asks for confirmation first). Pick a certificate to force-renew it now or delete it; both ask for confirmation first. A certificate issued another way (for example Cloudflare DNS) is re-issued with Apache HTTP validation, which its future renewals then use too. Deleting also disables the site's SSL vhost and certbot's http->https redirect, so the site falls back to plain http.
6. **PHP settings** (in **Applications > PHP**): shows and edits `upload_max_filesize`, `post_max_size`, `memory_limit` and `max_execution_time` in Apache's php.ini (Debian: `/etc/php/<version>/apache2/php.ini` for mod_php or `/etc/php/<version>/fpm/php.ini` for PHP-FPM, never the CLI one; RHEL: `/etc/php.ini`), restarts PHP-FPM when that's in use, then reloads Apache. The first edit keeps a copy of the original as `php.ini.servermanager.bak`. The last menu entry, **PHP version**, switches between PHP versions: on Ubuntu/Debian it installs the chosen version with the same extensions as the current one (adding the ondrej/php PPA on Ubuntu if needed), copies the four settings, then points Apache (mod_php or PHP-FPM) and the CLI at it; if any step fails it undoes the switch. The old version stays installed, so switching back is the same menu. On AlmaLinux/Rocky it uses `dnf module switch-to php:<stream>`. Vhosts that name `php<version>-fpm` explicitly need editing by hand.
**Database Manager > MySQL** (MySQL or MariaDB, installed from Applications):

- The first time, it asks for an admin username and password (leave the password empty for root on Ubuntu/Debian) and saves them in `/root/.servermanager-mysql.cnf`, readable by root only. It asks again if they stop working.
- Lists users (with their host) and databases, adds a user (optionally with a database) and changes a password. Nothing is deleted.
- **Remote access** shows the bind address, firewall and allowed IPs. You can whitelist an IP or range, open to any IP, remove a rule, or close remote access. It sets `bind-address` in `zz-servermanager.cnf`, restarts MySQL (restoring the old setting if it fails) and adds port 3306 rules to ufw or firewalld. A whitelist needs a running firewall; it never turns one on. The MySQL user also needs that IP or `%` as its host.

**Database Manager > PostgreSQL** (installed from Applications):

- Lists users and databases, adds a user (optionally with a database it owns or has all rights on) and changes a password. Nothing is deleted. It runs as the `postgres` user, so no password is asked.
- **Remote access** has the same choices as MySQL. It sets `listen_addresses` with `ALTER SYSTEM`, restarts PostgreSQL (restoring the old setting if it doesn't come back), adds `host all all <ip>` lines marked `# servermanager` to `pg_hba.conf`, and adds rules for its port (normally 5432) to ufw or firewalld when one runs. Only those marked lines are listed or removed. A whitelist works without a firewall too, since `pg_hba.conf` enforces it. On Ubuntu with several clusters, it manages the one `psql` connects to by default.
- On AlmaLinux/RHEL the stock `pg_hba.conf` may refuse password logins from `127.0.0.1` (`ident`); that file line isn't changed here.

7. **Applications**: Apache, Nginx, PHP, MySQL/MariaDB, PostgreSQL, Redis, Memcached, Node.js (with npm) and Python 3 (with pip and venv), each shown as installed (with its version) or not. Pick one to install it (asks first; the service is started on boot). Once installed, its page shows the version and status and can restart, stop or start its service. Extras per app:
   - **PHP**: PHP settings, PHP version, and an extensions list that shows which are installed (the ones Laravel requires first, then common Laravel extras, then the rest), as seen by the command-line PHP. After the list, a checklist of the missing Laravel and common ones installs those you check and restarts PHP; press Enter with nothing checked to go back.
   - **Redis** / **Memcached**: install the server (localhost only) and the PHP `redis` / `memcached` extension, then restart PHP. If the Redis extension can't be installed, use `predis/predis` with `REDIS_CLIENT=predis`.
   - **Python**: installs `python3`, pip and venv from the distro packages. It shows as not installed until pip and venv are there too. Use a venv for app packages (`python3 -m venv .venv`). **Switch Python version** offers 3.6 to 3.15: a version that is not there is built from source with pyenv into `/opt/pyenv` (several minutes), then the `python` and `pip` commands point at it. The system `python3` is never changed, because apt, dnf and certbot use it. Nothing is uninstalled; **system** removes the two links.
   - **Nginx**: shares ports 80/443 with Apache. If port 80 is busy it is installed but not started; there is no Nginx vhost or SSL management, the Sites and SSL menus are Apache only.
   - Nothing is ever uninstalled or deleted from here.
8. **Plugins / libraries**:
   - **Essential tools**: a checklist of the missing ones among zip, unzip, curl, wget, rsync, scp, git, htop, ncdu, tree, jq, nano, cron, PHP DOMDocument (`php-xml`), the PHP `redis` extension (phpredis, without a Redis server) and the npm package `pdf-lib` (installed globally, with Node.js 22 first if there's no npm; a script finds it with `NODE_PATH=$(npm root -g)`, for `require` only); installs the checked ones (EPEL on RHEL).
   - **FFmpeg** (with ffprobe): installs it if missing. On AlmaLinux/Rocky it is EPEL's `ffmpeg-free`, which has no H.264/H.265 encoder; for those, install ffmpeg from RPM Fusion yourself.
   - **Paths**: lists where each plugin and tool is installed (binary, PHP extension file, global npm folder, browsers), or "not installed".
   - **GD** / **Imagick**: installs the PHP `gd` / `imagick` extension (with the libraries it needs) and restarts PHP. ImageMagick's default policy may still block PDF files.
   - **Browsershot** (PDF for spatie/laravel-pdf) shows whether it's installed. If not, it lists what it would do and asks first: install Node.js 22 (or upgrade Node older than 20, which Puppeteer needs), `npm install -g puppeteer`, and Chrome with its system libraries. **PM2** installs the Node process manager (Node.js 22 first if there's no Node) and sets it to start on boot for the user who ran servermanager; after starting your apps, run `pm2 save`.
9. **Migrate folder**: send a folder from this server to another, or fetch one from another server. Enter `user@host`, SSH port, source and destination folders; the source folder's contents go into the destination. It uses rsync over SSH (one progress line for the whole transfer: percent, speed, time left; re-running resumes) and offers scp if rsync fails, for example when the other server has no rsync. Files with the same name are overwritten, nothing is deleted. Password prompts appear in the terminal.
10. **Crontab Manager**: lists the enabled Laravel sites with `[installed]` or `[not installed]` for the scheduler cron. Pick one to install (`* * * * * cd '<folder>' && php artisan schedule:run >> /dev/null 2>&1`) or remove it; both ask first. **Add a custom cron job** takes a full cron line (5 time fields or `@daily` etc., then the command). **View** shows the crontab, and **Open ... in an editor** edits it with `crontab -e` (nano unless `VISUAL` or `EDITOR` is set; in nano, Ctrl+O then Enter saves and Ctrl+X exits). Everything goes in the web user's crontab (www-data / apache), and cron is enabled on boot.
11. **Swap memory**: shows RAM and swap use. **Add** creates `/swapfile` (1-32 GB), turns it on and adds it to `/etc/fstab`; **Remove** turns it off and deletes it. Both ask first, and the original fstab is kept as `/etc/fstab.servermanager.bak`. Other swap is never touched.
12. **Backup timezone**: sets the timezone servermanager uses for backup times, filenames and logs (suggests `Asia/Kuala_Lumpur`; empty means server time). The server's clock and other cron jobs are not changed.

**Cloud storage** (Dropbox only for now):

- **Connect**: on your own computer run `rclone authorize "dropbox"`, log in, and paste the printed `{...}` token into the server. rclone (official build, checksum verified) is installed on the server if needed.
- The access token lasts about 4 hours; rclone renews it with the refresh token and saves it in `/root/.servermanager-rclone.conf` (root only). The refresh token stops working only if the app is disconnected or revoked in Dropbox: then use **Reconnect with a new token**.
- **Disconnect** removes the token and turns scheduled backups off.

**Backups** (needs a working connection):

- **Databases** and **Files and folders** are separate, each with its own schedule, **Back up now**, status, log and history.
- **Databases**: all MySQL/MariaDB and PostgreSQL databases (the default, new ones included), only the ones you tick, or none. Each database is its own file.
- **Files and folders**: the paths you add. Laravel `.env` and `storage/app` are offered as picks. `vendor` and `node_modules` are skipped.
- **Frequency** (in the backup timezone, or server time if unset) turns a schedule on: daily at 00:00 or at 00:00 and 12:00 (kept 14 days), Sundays (kept 8 weeks), or the 1st of the month (kept 12 months). The schedules are `/etc/cron.d/servermanager-backup-databases` and `-files`, running `servermanager --backup databases|files --scheduled` as root every 15 minutes; it backs up only when a run is due. A single schedule from before 1.38 is split into these two.
- **Server name** (main menu, defaults to the hostname) is shown at the top of the main menu and names the Dropbox folder and the database files. Each server needs its own name.
- All servers share two folders: database dumps go to `servermanager/databases/<database>-<server>-<YYYY-MM-DD-HH-MM-SS>.sql.gz`, file archives to `servermanager/sites/<path>-<server>-<YYYY-MM-DD-HH-MM-SS>.tar.gz`. Each server removes only the old files it uploaded itself, listed in `/root/.servermanager-backup-uploaded`. Old copies are removed only after a run with no failures. There's no alert when a run fails: see **Status and log** (`/var/log/servermanager-backup-databases.log` and `-files.log`).
- **Webhook** (under Databases, optional): after database dumps are uploaded, POSTs `{"server", "backed_up_at", "backups": [{"database", "file", "size"}]}` to your https address with `Authorization: Bearer <token>`. A failed call is logged and doesn't fail the backup.
- **Dropbox folder** (in the Backups menu, default `servermanager`) holds `databases/` and `sites/`. An app limited to its own folder can only read backups stored under it, for example `Apps/<app name>/servermanager`. After changing it, move the existing folders there.
- Backups are not encrypted. Anyone with access to your Dropbox can read them, including `.env` passwords. MySQL users are not included.

Restore (download the folder first). These overwrite the data they restore:

```bash
gunzip -c shop-production-2026-10-11-00-15-06.sql.gz | sudo mysql
gunzip -c postgres-globals-production-2026-10-11-00-15-06.sql.gz | sudo -u postgres psql
sudo -u postgres createdb app && gunzip -c app-production-2026-10-11-00-15-06.sql.gz | sudo -u postgres psql -d app
sudo tar -xzf var_www_html_shop_.env-production-2026-10-11-00-15-06.tar.gz -C /
```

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
