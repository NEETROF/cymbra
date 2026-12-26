# Cymbra backend — single-box production deploy (testers / early access)

A pragmatic, non-HA production for handing the apps to real users. One VPS (e.g. an
OVH VPS-2 — 4 vCore / 8 GB) runs Postgres + Valkey + `cymbra-server` + `cymbra-worker`
+ Caddy (auto-HTTPS) via
`docker-compose.prod.yml`. Images are built by GitHub Actions and pulled from GHCR.

> Not highly available: a hardware failure means a **manual restore** from backup
> (minutes). That is acceptable at this scale. The code is already HA-ready (stateless
> server, idempotent worker), so moving to managed HA later is an infra change, not a
> code change.

## 0. What you need first

- A domain you control (managed via Google — Google Domains/Squarespace or Cloud DNS).
- An OVHcloud account.
- A transactional email provider with SMTP creds (Brevo/Postmark/SES) for verification
  emails. (Mailpit is dev-only.)
- Your Google + Apple OIDC client IDs (for `CYMBRA_GOOGLE_AUDIENCE` / Apple vars).

## 1. Provision the box

> **Automated / disaster recovery:** [`bootstrap.sh`](bootstrap.sh) does everything in
> this section idempotently (ufw, key-only SSH on a custom port, fail2ban,
> unattended-upgrades, Docker, the `/opt/cymbra` dirs, the nightly backup cron). Rebuild
> a lost box with: provision → `git clone`/scp the repo → `SSH_PORT=… DEPLOY_PUBKEY="…"
> sudo -E bash backend/deploy/bootstrap.sh` → restore the vaulted `.env` →
> `docker login ghcr.io` → first launch (§5) → restore the latest DB dump. It is
> **secret-free**; every secret is restored separately, never committed.

- Order an **OVH VPS** in an EU datacenter (Gravelines/Roubaix/Strasbourg):
  - **VPS-2** (4 vCore / 8 GB / 75 GB NVMe) is the recommended size; VPS-1 (2 vCore
    / 4 GB) also works at this scale.
- OVH VPS has no Hetzner-style cloud firewall, so lock the box down with the host
  firewall (`ufw`). SSH runs on a **non-standard port** (`$SSH_PORT`, e.g. `49222`)
  with **key-only** auth + `fail2ban`; open it from anywhere rather than pinning to a
  single source IP (a home connection is usually dynamic — pinning risks locking
  yourself out). Allow ONLY:
  ```bash
  SSH_PORT=49222
  ufw default deny incoming
  ufw allow 443/tcp                 # gRPC + JWKS over TLS
  ufw allow 80/tcp                  # Let's Encrypt HTTP-01 + redirect
  ufw allow "$SSH_PORT"/tcp         # SSH (custom port)
  ufw enable
  ```
  Postgres/Valkey/gRPC are never published to the host anyway — the compose file uses
  `expose`, not `ports`, so they stay on the internal Docker network.
- **Move SSH off port 22 — carefully.** On Ubuntu 24.04/26.04 sshd is **socket-activated**
  (`ssh.socket`), so the `Port` directive in `sshd_config` is **ignored**; change the port
  in the socket instead. Two traps that WILL lock you out if ignored:
  1. A bare `ListenStream=<port>` binds **IPv6-only** on some boxes — always bind both
     families explicitly:
     ```ini
     # /etc/systemd/system/ssh.socket.d/override.conf
     [Socket]
     ListenStream=
     ListenStream=0.0.0.0:49222
     ListenStream=[::]:49222
     ```
  2. OVH VPS IPv6 inbound is frequently **not routed** (ping6 fails), so you cannot rely
     on IPv6 as a fallback. Keep the box reachable on IPv4.
  Do it lock-out-safe: open the new port in `ufw` and make sshd listen on **both** 22 and
  the new port first, verify a **fresh** connection on the new port, and only then drop 22.
  Arm a self-reverting timer while you work, so a mistake auto-restores access:
  ```bash
  # reverts to default (22) + re-opens ufw:22 in 5 min unless you cancel it
  printf '#!/bin/bash\nrm -f /etc/systemd/system/ssh.socket.d/override.conf\nsystemctl daemon-reload\nsystemctl restart ssh.socket\nufw allow 22/tcp\n' \
    | sudo tee /usr/local/sbin/ssh-revert.sh >/dev/null && sudo chmod +x /usr/local/sbin/ssh-revert.sh
  sudo systemd-run --unit=ssh-revert --on-active=300 /usr/local/sbin/ssh-revert.sh
  # ... apply change, verify new port from a NEW terminal, then:
  sudo systemctl stop ssh-revert.timer   # cancel the net once confirmed
  ```
  If you do get locked out: recover via the **OVH KVM console** (or rescue mode) and delete
  the override drop-in. Finally, point `fail2ban`'s `[sshd]` jail at the new port
  (`port = 49222` in `/etc/fail2ban/jail.local`).
- Install Docker Engine + the compose plugin. On a brand-new Ubuntu LTS the third-party
  Docker repo may not have a build for the release codename yet — the Ubuntu-archive
  packages work out of the box: `apt install docker.io docker-compose-v2`.

## 2. DNS (in Google domain management)

Create an **A record**:

```
api.<your-domain>   A   <the box's public IPv4>
```

(Optionally an `AAAA` for the IPv6.) Wait for it to resolve (`dig api.<your-domain>`).
This host is what `API_DOMAIN` and the apps will use.

## 3. Get the code + env onto the box

```bash
sudo mkdir -p /opt/cymbra && sudo chown "$USER" /opt/cymbra
git clone https://github.com/NEETROF/cymbra.git /opt/cymbra
cd /opt/cymbra/backend/deploy
cp .env.prod.example .env
chmod 600 .env
```

Only `backend/db/init`, `backend/deploy/*`, and the GHCR image are actually used at
runtime — the clone is just the convenient way to get the compose file + init scripts.

## 4. Generate secrets and fill `.env`

```bash
# DB passwords (one per role) — put each value in BOTH the CYMBRA_*_DB_PASSWORD
# var AND the matching *_DATABASE_URL.
openssl rand -base64 24     # repeat for superuser + auth/user/worker/admin

# Internal-token signing keypair (Ed25519):
openssl genpkey -algorithm ed25519 -out priv.pem
openssl pkey -in priv.pem -pubout -out pub.pem
```

Paste the PEM contents into `CYMBRA_TOKEN_SIGNING_KEY_PEM` / `CYMBRA_TOKEN_PUBLIC_KEY_PEM`.
Multi-line PEM in a dotenv file: wrap the whole value in double quotes and keep the
newlines, e.g.

```
CYMBRA_TOKEN_SIGNING_KEY_PEM="-----BEGIN PRIVATE KEY-----
MC4CAQ...
-----END PRIVATE KEY-----"
```

Set `API_DOMAIN`, the SMTP vars, and the Google/Apple OIDC vars. Delete `priv.pem`/
`pub.pem` from the box once pasted.

## 5. First launch

```bash
docker compose -f docker-compose.prod.yml pull
docker compose -f docker-compose.prod.yml up -d
docker compose -f docker-compose.prod.yml logs -f caddy server
```

On first boot: Postgres runs `db/init` (creates per-module roles with your passwords),
then `server` runs auth+user migrations and `worker` runs jobs migrations. Caddy fetches
the TLS cert for `api.<your-domain>` automatically.

Smoke test:

```bash
curl -s https://api.<your-domain>/healthz
curl -s https://api.<your-domain>/.well-known/jwks.json
```

## 6. Point the OIDC providers + the apps at prod

- **Google / Apple consoles:** add `https://api.<your-domain>` (and any required
  redirect URIs) as authorized origins/redirects. Set `CYMBRA_GOOGLE_AUDIENCE` and the
  Apple `AUDIENCE`/`TEAM_ID`/`KEY_ID`/`P8_KEY_PEM` in `.env`.
- **Music/Live apps:** build pointing at the prod endpoint, over TLS on 443:

  ```bash
  flutter build ... \
    --dart-define=CYMBRA_GRPC_HOST=api.<your-domain> \
    --dart-define=CYMBRA_GRPC_PORT=443
  ```

  Note: `cymbraEndpoint` currently only wires host/port from `--dart-define`; the channel
  is secure only when the provider's `secure` is true. For prod, override
  `cymbraEndpointProvider` to `CymbraEndpoint(host: …, port: 443, secure: true)` (or extend
  it to read a `CYMBRA_GRPC_SECURE` define). See
  [grpc_client.dart](../../apps/music/lib/services/grpc_client.dart).

### Back office console (`bo.cymbra.app`)

The moderation console is a static SPA on **Cloudflare Pages** (not this box) — see
[apps/back-office/README.md](../../apps/back-office/README.md) "Deploy". It reaches the
same `api.<your-domain>` over gRPC-web + the web-auth cookie endpoints, so the backend
needs two things (both already in `.env.prod.example`):

- `CYMBRA_BACK_OFFICE_ORIGINS=https://bo.<your-domain>` — CORS allow-list for the
  gRPC-web CorsLayer. Empty (default) = the console is blocked.
- `CYMBRA_WEB_ORIGINS=https://<your-domain>,https://bo.<your-domain>` — CORS
  allow-list for the web-auth cookie surface **and** the public site's plan routes
  (`/web/plans/*`, change: add-site-account-pages). Unset = same as the back-office
  list (site sign-in blocked). Add `web` to `CYMBRA_ALLOWED_AUDIENCES` as well.
- `CYMBRA_WEB_AUTH_COOKIE_DOMAIN=<your-domain>` — the registrable domain shared by
  `api.` and `bo.`, so the refresh cookie is first-party for the console. Host-only
  (unset) is never sent by `bo.*` → sign-in won't persist.

DNS for `bo.<your-domain>` is a **custom domain on the Pages project**, not an A record
to this box. The Caddyfile already routes `/web/auth/*` + gRPC-web (incl. the CORS
preflight) correctly; roll the server after setting the two vars:
`docker compose -f docker-compose.prod.yml up -d`.

### Cymbra Lingua (optional module — off by default)

The `lingua` sync backend (word statuses, cards, daily stats) is **inert until you set
its DB URL**; the server starts and serves everything else without it. To enable it on a
box provisioned before the module existed:

```bash
# 1. Provision the role + schema + the ops role's search_path (idempotent, targeted).
export CYMBRA_LINGUA_DB_PASSWORD=<chosen lingua password>
./provision-optional-modules.sh lingua      # or: provision-lingua-role.sql (see its header)
# 2. Set both env lines (URL password MUST equal CYMBRA_LINGUA_DB_PASSWORD):
#      CYMBRA_LINGUA_DATABASE_URL=postgres://lingua_svc:<pw>@postgres:5432/cymbra
#      CYMBRA_LINGUA_DB_PASSWORD=<pw>
# 3. Add `lingua` to CYMBRA_ALLOWED_AUDIENCES, and the published extension origin and the
#    Cymbra Lingua app's page origin `lingua-app://app` to CYMBRA_ALLOWED_WEB_ORIGINS
#    (bearer-only gRPC-web CORS; does NOT widen the back-office list). Without the app's
#    origin, « Traduction en ligne » in the app fails with a CORS refusal
#    (add-lingua-review-translation-fallback D8). No Caddy change — the cymbra.lingua.v1
#    paths fall through to gRPC.
# 4. Roll server AND worker (the worker reads the URL for GDPR purge):
docker compose -f docker-compose.prod.yml up -d
```

The server's MIGRATOR creates the `lingua` tables on first boot with the URL set; the
`cymbra.lingua.v1` services then mount. `DeleteAccount` erases the user's `lingua.*` rows
through the existing purge job.

### Jobs console (back office — off until its URL is set)

The back-office **Jobs** page (queue table, per-period figures and their per-kind
breakdown, the history of finished attempts, each kind's schedule, cancelling a queued
job) talks to `JobsAdminService`, which the server mounts only when
`CYMBRA_JOBS_ADMIN_DATABASE_URL` is set. It connects as `jobs_admin_svc`, a role with no
table privilege at all: it may only EXECUTE the `jobs.admin_*` functions (0018, plus the
history/schedule ones from 0019), so it can list queue metadata and cancel a job but never
read a job's payload, a schedule's payload or an error text. The worker records
the attempt history the page reads whether or not the console is enabled.

```bash
# 1. Provision the role (idempotent, targeted; the password goes through a psql variable).
docker exec -e JPW='<chosen jobs admin password>' -i cymbra-prod-postgres-1 \
  psql -U cymbra -d cymbra -v jobs_admin_pw="$JPW" -f - < provision-jobs-admin-role.sql
# 2. Set the URL in .env (SERVER only; the password is the one from step 1):
#      CYMBRA_JOBS_ADMIN_DATABASE_URL=postgres://jobs_admin_svc:<pw>@postgres:5432/cymbra
# 3. Roll the stack. No Caddy change — cymbra.jobs.v1 falls through to gRPC.
docker compose -f docker-compose.prod.yml up -d
```

Order with the worker deploy does not matter: the worker's migration grants the functions
to `jobs_admin_svc` if the role exists, and the script grants them if the functions exist.
A migration that adds console functions (0019) grants them the same way, so an existing
role needs nothing; re-running the script is harmless. **Deploy the backend before the back
office** when the console gains an RPC: the page otherwise calls a method the server does
not have yet (the History tab shows an error until the backend catches up).
`provision-optional-modules.sh` does not cover this role (it models one role + one schema
per module; this one owns no schema). Only `global` admins see the page.

### Sign-in and email limits

Password sign-in and the verification/reset emails are rate-limited in Valkey, keyed so
that nobody can lock someone else out (change: fix-auth-lockout-dos):

| What | Valkey key | Default |
|---|---|---|
| Lockout for one email **from one address** | `signin:<email>:<address>` | `CYMBRA_SIGNIN_MAX_ATTEMPTS=5` per `CYMBRA_SIGNIN_LOCKOUT=15m` |
| Failed sign-ins from one address, all emails | `signin-addr:<address>` | `CYMBRA_SIGNIN_ADDR_MAX_FAILURES=30` per lockout window |
| Failed sign-ins for one email, all addresses | `signin-acct:<email>` | `CYMBRA_SIGNIN_ACCOUNT_FAILURE_RATE=200/1h` |
| Verification/reset emails for one email from one address | `rl:verify_email:<email>:<address>`, `rl:reset_email:<email>:<address>` | `CYMBRA_EMAIL_SEND_RATE=3/1h` |
| Emails from one address, sign-up included | `rl:email_addr:<address>` | `CYMBRA_EMAIL_ADDR_SEND_RATE=20/1h` |
| Verification/reset emails for one email, all addresses | `rl:email_acct:<email>` | `CYMBRA_EMAIL_ACCOUNT_SEND_RATE=10/1h` |

`<email>` is trimmed and lower-cased. `<address>` is the first `X-Forwarded-For` hop — only
trustworthy because Caddy is the sole entry and rewrites that header: never publish the
server's ports directly. A refused attempt answers `RESOURCE_EXHAUSTED`.

To lift a lock by hand (the owner's account ceiling, then every per-address lockout):

```bash
docker compose -f docker-compose.prod.yml exec valkey valkey-cli DEL "signin-acct:user@example.com"
docker compose -f docker-compose.prod.yml exec valkey sh -c 'valkey-cli --scan --pattern "signin:user@example.com:*" | xargs -r valkey-cli DEL'
```

## 7. Backups (do this before you invite users)

```bash
chmod +x /opt/cymbra/backend/deploy/backup.sh
apt install -y awscli    # for the off-box S3 copy
# Off-box target = OVH Object Storage (S3). Create a bucket + an S3 user in the OVH
# console, then export the creds. OVH bills only stored GB — no egress/API fees.
#   export S3_ENDPOINT=https://s3.gra.io.cloud.ovh.net S3_BUCKET=cymbra-backups
#   export AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=...
crontab -e
# 0 3 * * *  S3_ENDPOINT=https://s3.gra.io.cloud.ovh.net S3_BUCKET=cymbra-backups AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=... /opt/cymbra/backend/deploy/backup.sh >> /var/log/cymbra-backup.log 2>&1
```

**Test a restore once** into a throwaway DB — an untested backup is not a backup.

## 8. Updating

release-please tags `backend-vX.Y.Z` on merge → the `backend-image` workflow builds
and pushes `ghcr.io/neetrof/cymbra-backend:X.Y.Z` (+ `:latest`). Deploy that version
one of two ways:

**One-click CI (recommended)** — Actions → **deploy** → *Run workflow* → enter the
version (`X.Y.Z`). The runner SSHes to the box with a dedicated deploy key locked to a
forced-command and runs [`deploy.sh`](deploy.sh) (pins `CYMBRA_IMAGE` in `.env` → pull
→ `up -d` → waits for `/healthz`). Rollback = run it again with the previous version.
Needs repo secrets `DEPLOY_SSH_KEY` / `DEPLOY_HOST` / `DEPLOY_USER` / `DEPLOY_SSH_PORT`
and `deploy.sh` + `deploy-forced.sh` present on the box.

**Manual on the box** — pin the tag yourself and roll:

```bash
cd /opt/cymbra/backend/deploy
./deploy.sh X.Y.Z        # or, by hand:
# sed -i 's|^CYMBRA_IMAGE=.*|CYMBRA_IMAGE=ghcr.io/neetrof/cymbra-backend:X.Y.Z|' .env
# docker compose -f docker-compose.prod.yml pull && docker compose -f docker-compose.prod.yml up -d
```

The pinned tag in `.env` is the record of what is running. Migrations run automatically
on the new container's boot. Single node, so there is no multi-replica migration race.

## 9. Email deliverability (SPF / DKIM / DMARC) — don't skip

Verification and password-reset emails will land in **spam** without domain auth.
After creating the sender domain in your provider (Brevo/Resend/Postmark), add the
DNS records it gives you (in Google domain management):

- **SPF** — a TXT record authorizing the provider to send for your domain.
- **DKIM** — the CNAME/TXT keys the provider generates (signs your mail).
- **DMARC** — a TXT at `_dmarc.<domain>` (start with `p=none` to monitor).

`CYMBRA_SMTP_FROM` must be on that authenticated domain. Send yourself a test
sign-up and confirm the mail arrives in the inbox (check the DKIM=pass header).

### Emails arrive minutes late → check the worker's concurrency

Verification and reset mail is sent by `cymbra-worker` as a queued job. sqlxmq only
picks up new jobs while fewer than `CYMBRA_WORKER_CONCURRENCY_MIN` are running, so
`MIN` is a re-poll threshold, not a floor of workers: with `MIN=1`, one long job (a
render, a purge, a stalled SMTP send) holds every other job back, emails included.
The code default is now `MIN = MAX`, but an `.env` copied from an older example still
pins `MIN=1` and overrides it. On the box:

```bash
cd /opt/cymbra/backend/deploy
# set MIN equal to CYMBRA_WORKER_CONCURRENCY_MAX (16 by default)
sed -i 's/^CYMBRA_WORKER_CONCURRENCY_MIN=.*/CYMBRA_WORKER_CONCURRENCY_MIN=16/' .env
docker compose -f docker-compose.prod.yml up -d worker
docker compose -f docker-compose.prod.yml logs worker | grep "job runner started"   # min=16 max=16
```

## 10. Observability (optional — off by default)

Docker logs (`docker compose logs -f server worker`) are enough at this scale, and
OTel ships **off**. When you want traces/metrics without self-hosting the heavy
Grafana/Tempo/Loki/Prometheus stack on this box:

1. Create a free **Grafana Cloud** stack; grab its OTLP endpoint + an API token.
2. In `.env`: set `GRAFANA_OTLP_ENDPOINT`, `GRAFANA_OTLP_AUTH` (base64 of
   `instanceID:token`), `CYMBRA_OTLP_ENABLED=true`,
   `CYMBRA_OTLP_ENDPOINT=http://otel-collector:4317`.
3. Start the collector profile:
   ```bash
   docker compose -f docker-compose.prod.yml --profile observability up -d
   ```
   Both binaries then export OTLP to the local collector, which forwards to Grafana
   Cloud. The self-hosted stack under `backend/observability/` stays for local dev.

## 11. Score corpus (crawler → local serve → S3 origin/fallback)

The score-crawler harvests redistributable scores and ingests their provenance
into `catalog_scores` (Postgres). The `.mxl` **bytes** are served **local-first**
from a **local folder** under `/srv/cymbra/scores`, with an **S3 fallback**: on a
local miss the server pulls the object from S3 and warms the local copy (the
`cymbra-storage` port, change `add-user-score-upload`). So S3 is the durable
**origin** (and it also receives user uploads), not merely an off-box backup —
a rebuilt/empty box still serves everything.

`object_key` in the catalog is `<prefix>/<shard>/<uuid>.mxl` — `prefix` is
`safe`/`low_confidence`, `shard` is the score UUID's last two hex chars, `uuid`
is the catalog PK (keyed by the immutable id since #82, matching the user-upload
store). The on-disk path is exactly `SCORES_DIR/ + object_key`, so the reader
resolves bytes from `object_key` with no per-source branching.

**No source is needed on the box.** The `crawler-image` CI workflow publishes two
images to GHCR — `cymbra-score-crawler` and `cymbra-musescore` (headless MuseScore
4, for OpenScore's `.mscx`) — and `docker-compose.crawler.prod.yml` (ships with
`backend/deploy/`) pulls and runs them. It joins the backend's private network so
`postgres` resolves, so **start the backend stack first**.

The crawler writes its `.mxl` bytes **directly into the served corpus dir**
(`SCORES_DIR`, the same path the server reads local-first) — it writes every file
before inserting the `catalog_scores` rows, so a row visible in the hub is already
servable, with no deferred merge. `SCORES_DIR` must therefore be writable by the
crawler container UID (the server owns it as 1000:1000 — see the `chown` in the
user-upload section below).

Only servable objects belong under `SCORES_DIR`. The crawler's own files — source
checkouts and the per-run artefacts (`manifest.json`, `manifest.csv`,
`rejected.log`) — go to a **separate work dir** (`CYMBRA_SCORE_WORK_DIR`, its own
mount in the compose). The crawler **refuses to start** if that dir resolves inside
`SCORES_DIR`. This is not cosmetic: while it was derived from the corpus root, a
single run put 4.4 GB of git checkouts inside the served corpus, one nightly cron
away from being mirrored to the bucket (change: fix-crawler-corpus-isolation).

> **Ownership: the crawler runs as root, everything else as `1000:1000`.** This
> asymmetry bites twice, so read both halves.
>
> `CRAWL_WORK` must stay owned by **root**: it holds git checkouts, and since git
> 2.35.2 git refuses a repository owned by another user even when running as root
> ("detected dubious ownership"). Chowning it to `1000:1000` makes every source
> fail with `prepare failed; skipping` while the run still exits 0, having ingested
> nothing.
>
> `SCORES_DIR` must be `1000:1000`, because the server image runs as
> `USER 1000:1000`. But the crawler writes into it **as root**, creating
> root-owned shard directories. The server can still read them (mode 644/755), so
> serving is unaffected — but `reconcile-corpus` and any other `1000` process
> cannot unlink inside them, and `LocalFirstStore::delete` swallows the local
> failure, so objects silently survive a quarantine that reports success.
> **Therefore: `sudo chown -R 1000:1000 $SCORES_DIR` after every crawl run.**
>
> The proper fix is to run the crawler containers as `1000:1000` too, so both
> mounts can be `1000`-owned and no post-run chown is needed; it needs care for the
> `openscore` service, which talks to the mounted docker socket and would need the
> right supplementary group. Until then the chown above is the operational rule.

> **The box is not a git checkout.** `/opt/cymbra/backend` holds copied files, so
> merging a change that touches `backend/deploy/` deploys **nothing** — the compose
> file and the scripts must be copied explicitly (`scp … cymbra-prod:/opt/cymbra/backend/deploy/`).
> A month-old `docker-compose.crawler.prod.yml` silently kept writing to the old
> per-source `CRAWL_OUT` layout for weeks because this step was implicit.

```bash
cd /opt/cymbra/backend/deploy
docker login ghcr.io                     # once (or reuse the deploy pull creds)
# ALWAYS pull before a run: the box does not refresh `latest` on its own, and an
# image older than the DB's migrations fails with the misleading
# "migration N was previously applied but is missing in the resolved migrations".
docker compose -f docker-compose.crawler.prod.yml pull

# smoke test: a few scores per source into the prod catalog (--env-file for the DB pw)
LIMIT=5 docker compose --env-file .env -f docker-compose.crawler.prod.yml up

# scores are served locally right after the run; mirror them off-box to S3:
. /etc/cymbra/backup.env; ./sync-scores.sh
```

Verify: `select count(*) from music.catalog_scores;` grows, and
`find $SCORES_DIR -name '*.mxl' | wc -l` matches. Then run unbounded (drop `LIMIT`),
or one source at a time (`... up mutopia`). `pdmx` downloads ~2 GB (the 222k-score
Zenodo dataset) — run it last. `openscore` converts via a sibling `cymbra-musescore`
container over the mounted docker socket (already wired in the compose).

The crawler connects as the DB superuser by default (it runs its own `score`
migrations then ingests); override `CYMBRA_SCORE_DATABASE_URL` for a dedicated role.

**Nightly** `bootstrap.sh` installs a cron (04:00) that runs `sync-scores.sh`:
it mirrors the **servable prefixes** (`safe/`, `low_confidence/`, `user-scores/`)
to `s3://$SCORES_S3_BUCKET` — same `/etc/cymbra/backup.env` creds as the DB backup.
Set `SCORES_DIR` there (default `/var/lib/cymbra/scores`). Since the crawler now
writes straight into `SCORES_DIR`, the script only mirrors off-box (no merge).
Each prefix maps onto the same prefix in the bucket, so the S3 key stays equal to
`object_key` and the server's S3 fallback and user uploads share one keyspace.

The prefix list is an **allow-list, not exclusions**: this job is billed, nightly
and unattended, so anything that is not a servable prefix is simply never shipped —
the script warns about it instead. That redundancy with the work-dir separation
above is deliberate; a deny-list would only have covered the cases someone
anticipated, and `aws s3 sync` does not skip dot-directories.

### Reconciling the corpus against the catalog

Object keys are derived from the score's content hash, so a re-crawl of unchanged
content rewrites the same object. Before that, keys embedded a per-run UUID, so
every re-crawl wrote a *second* object while ingest deduplicated the row away —
production accumulated ~145 430 objects no row references, about half the corpus,
mirrored to S3 too. `reconcile-corpus` cleans up that backlog:

```bash
cd /opt/cymbra/backend/deploy
# 1. Report only — writes nothing. Check the count looks like what you expect.
docker compose --env-file .env -f docker-compose.prod.yml run --rm server reconcile-corpus
# 2. Move the unreferenced objects to `quarantine/` (still restorable).
docker compose --env-file .env -f docker-compose.prod.yml run --rm server reconcile-corpus --apply
# 3. Only after a grace period, and irreversibly:
docker compose --env-file .env -f docker-compose.prod.yml run --rm server reconcile-corpus --purge
```

It aborts without writing if the catalog reports **zero** referenced keys (a DB
problem must never read as "the whole corpus is garbage") or if the share to
remove exceeds `--max-removal-ratio` (default 0.75). It reasons over the *set* of
referenced keys, so an object referenced by any row survives. `quarantine/` is
outside every servable prefix, so quarantined objects stop being mirrored and stop
looking servable the moment they move.

> **`SCORES_S3_BUCKET` is DISTINCT from the DB-backup `S3_BUCKET`.** The scores
> bucket must equal the server's `CYMBRA_SCORE_S3_BUCKET` (e.g. `cymbra-scores`),
> NOT the backups bucket (`cymbra-backups`). Add `SCORES_S3_BUCKET=cymbra-scores`
> to `/etc/cymbra/backup.env`; `sync-scores.sh` no longer falls back to
> `S3_BUCKET`, so an unset value means "local corpus only" rather than silently
> dumping the corpus into the backups bucket.

> The server-side reader is the `cymbra-storage` local-first port (change
> `add-user-score-upload`): `CYMBRA_SCORE_LOCAL_ROOT` roots the local cache
> (default `/srv/cymbra/scores`) and `CYMBRA_SCORE_S3_*` configures the S3
> origin/fallback. The corpus layout above is exactly what it expects.

### Maintenance: backfill catalog titles

If catalog titles show an opaque id (e.g. `lc28971056`) instead of the real name,
those rows were ingested before the crawler preferred the embedded `<work-title>`
over the source filename. **Re-running the crawler will NOT fix them** — ingestion
dedups on the content SHA-256, and a title-only fix leaves the `.mxl` bytes
unchanged, so every existing row is skipped. Repair them with the `backfill-titles`
maintenance bin, which re-reads each stored `.mxl`, re-derives the title, and
rewrites `title` + `title_norm` + `work_key` together (so the score stays findable
by its real title — catalog search matches `title_norm`).

It ships in the backend image, so run it as a **one-off container from the `server`
service** (same `.env`, same DB + S3 + score-volume access) — the running server is
untouched:

```bash
cd /opt/cymbra/backend/deploy
./backup.sh                                                   # snapshot the DB first

# dry run — writes nothing, prints what WOULD change
docker compose -f docker-compose.prod.yml run --rm server backfill-titles --source openscore

# apply once the counts look right
docker compose -f docker-compose.prod.yml run --rm server backfill-titles --apply --source openscore
```

Verify: re-run the dry run (idempotent — `would rewrite: 0` when done), or
`select title, title_norm from music.catalog_scores where source='openscore' limit 10;`,
then search a real title in the app. Drop `--source openscore` to sweep every
source (it only rewrites titles that actually differ). Idempotent and resumable —
per-row failures are logged and skipped, never fatal.

**Mutopia is the exception.** Its titles show as `bwv 1001 1` (the source
filename), and `backfill-titles` above will NOT fix them: the LilyPond→MusicXML
conversion drops the title, so the stored `.mxl` has no `<work-title>` to re-derive
from (those rows count as `no title`). The real title lives only in the source
`.ly` `\header`, so a dedicated bin re-reads it from a fresh MutopiaProject
checkout. It ships in the **crawler** image (which has git + the DB env), so run it
as a one-off from the crawler compose, overriding the entrypoint:

```bash
cd /opt/cymbra/backend/deploy
./backup.sh                                                   # snapshot the DB first

# dry run — clones MutopiaProject, prints what WOULD change, writes nothing
docker compose --env-file .env -f docker-compose.crawler.prod.yml \
  run --rm --entrypoint backfill-mutopia-titles mutopia

# apply once the counts look right
docker compose --env-file .env -f docker-compose.crawler.prod.yml \
  run --rm --entrypoint backfill-mutopia-titles mutopia --apply
```

It only rewrites the `title` (the composer already came from the MusicXML) and its
`title_norm`/`work_key`, never a curator-edited row. Idempotent — a second dry run
reports `updated: 0`.

### Maintenance: catalogue names and search text

The catalogue search reads one stored text per score, holding its titles and composers in every
language. The migration fills it for existing rows; one bin of the backend image aligns it
with the app. It is a dry run without `--apply`, and safe to repeat. Run it again after writing to
`music.catalog_score_names` by hand.

```bash
cd /opt/cymbra/backend/deploy
./backup.sh                                                   # snapshot the DB first

# align the search text with the names, and make every displayed title searchable
docker compose -f docker-compose.prod.yml run --rm server rebuild-catalog-search
docker compose -f docker-compose.prod.yml run --rm server rebuild-catalog-search --apply
```

Verify: a second dry run reports `would rebuild 0`, then search a French title in the app.

### Maintenance: re-derive each score's instrument (before any drum rollout)

`music.catalog_scores` and `music.user_scores` carry an `instrument` column
(`keyboard` | `percussion` | `unknown`) that the drum gate reads. It cannot be filled
in SQL — the tables hold an `object_key`, not the bytes — so a one-shot pass streams
every score back from the store, classifies it with the shared parser, and persists
the family. The migration that added the column defaults every existing row to
`unknown`.

> ⚠️ **Run this pass before the drum gate is relied upon.** The gate serves `unknown` to
> everyone: until the pass has completed, real percussion rows still read `unknown` and
> the gate is not a boundary — the corpus already holds percussion that was ingested
> despite the old keyboard-only gate (~29 pure drum parts on prod). Production ran it
> before the drum beta opened; `drums.enabled` now **defaults on**
> (`graduate-drums-from-beta`), so on a **new** environment run the pass before its
> first deploy, and turning the kill-switch off only hides rows already classified.

```bash
cd /opt/cymbra/backend/deploy
./backup.sh                                                   # snapshot the DB first

# dry run — writes nothing, prints what WOULD change, per table
docker compose -f docker-compose.prod.yml run --rm server backfill-instruments

# apply once the counts look right
docker compose -f docker-compose.prod.yml run --rm server backfill-instruments --apply
```

Covers both tables in one run. Idempotent and resumable: a row whose bytes cannot be
read or parsed is left `unknown` and logged, never fatal, and a second run reports
everything `unchanged`. `--page-size <n>` (default 500) tunes the streaming batch.

Verify:

```sql
select instrument, count(*) from music.catalog_scores group by 1 order by 2 desc;
```

All-`unknown` means the pass has not run. Spot-check that the known drum parts
(`Drumset`, `Snare Drum`, `Schlagzeug`) read `percussion` and that two-staff keyboard
rows read `keyboard` before turning the flag on.

### Maintenance: refresh the announced tempos

The `tempo_bpm` of `music.catalog_scores` and `music.user_scores` is computed when a
score is ingested, so a change to how the parser reads tempos leaves the stored values
behind. This pass re-parses every score with the current parser and updates the column.
Run it after deploying the server version that follows tempo changes
(`follow-score-tempo-changes`).

```bash
cd /opt/cymbra/backend/deploy
./backup.sh                                                   # snapshot the DB first

# dry run — writes nothing, prints what WOULD change, per table
docker compose -f docker-compose.prod.yml run --rm server backfill-tempos

# apply once the counts look right
docker compose -f docker-compose.prod.yml run --rm server backfill-tempos --apply
```

Idempotent and resumable: a row whose bytes cannot be read or parsed keeps its value and
is logged, and a second run reports everything `unchanged`. `--page-size <n>` (default
500) tunes the streaming batch.

### Maintenance: give stored scores their opening notes and their kit

The cards of the lists draw the first notes of a piece from `opening_notes`, a short
text computed when a score is ingested. Scores stored before it existed have none until
this pass has read their files. Run it after deploying the server version that adds the
column (`add-music-opening-notes`), and before releasing an app that draws the notes.

The same pass fills `kit_pieces` and `has_open_hi_hat`, which the drum filters of the
catalogue read (`extend-music-catalogue-filters`): each file is read once for all three.
Run it with the server version that has both changes, or run it again after the second.

```bash
cd /opt/cymbra/backend/deploy
./backup.sh                                                   # snapshot the DB first

# dry run — writes nothing, prints what WOULD change, per table
docker compose -f docker-compose.prod.yml run --rm server backfill-opening-notes

# apply once the counts look right
docker compose -f docker-compose.prod.yml run --rm server backfill-opening-notes --apply
```

`without a value` counts the scores whose first bars cannot be told exactly: their cards
stay plain. About 1 % of the piano catalogue is expected. Idempotent and resumable, like
the tempo pass above, with the same `--page-size`.

Then check the kits. The drum scores under `null` have a sound that cannot be read, and
match no kit filter:

```sql
select kit_pieces, has_open_hi_hat, count(*) from music.catalog_scores
 where instrument = 'percussion' group by 1, 2 order by 1, 2;
```

### Maintenance: give the closed seasons their piano and drum archives

The season rankings exist per instrument (`split-music-season-leaderboards`). From then on
the end-of-season job archives the three boards of a season — common, piano, drums. The
seasons closed before have only the common one; this pass rebuilds the two others from the
season results, which are kept. Run it once, after deploying the server version that adds
the column and before releasing an app that shows the boards per instrument.

```bash
cd /opt/cymbra/backend/deploy
./backup.sh                                                   # snapshot the DB first

# dry run — writes nothing, prints what WOULD be written, per season, mode and instrument
docker compose -f docker-compose.prod.yml run --rm server backfill-season-archives

# apply once the counts look right
docker compose -f docker-compose.prod.yml run --rm server backfill-season-archives --apply
```

Whether a player is listed is copied from the common archive, never read from today's
profile; a player absent from it is archived unlisted and counted in `without a recorded
consent`. The common archives are not touched. Idempotent: a second run reports everything
`already archived`. The end-of-season job completes the last closed season by itself, so
that one may already be there.

> ⚠️ Once instrument archives exist, do not roll the server back to a version older than
> this one: it reads the archive without an instrument and would list a player up to three
> times. Delete the rows whose `instrument` is not `all` first; the pass can write them again.

### Enabling user score upload (the ScoreService)

Off by default — the server logs `score-upload disabled` until `CYMBRA_SCORE_S3_BUCKET`
is set. To turn it on:

1. **Provision the `music` role** (only if the box was initialised before the module
   existed — check with `\du`): run `provision-music-role.sql` (idempotent, targeted;
   it does NOT reset other roles' passwords):
   ```bash
   docker exec -e MPW='<music pw>' -i <postgres-container> \
     psql -U <superuser> -d cymbra -v music_pw="$MPW" -f - < provision-music-role.sql
   ```
2. **Make the score root writable by the container UID (1000)** — the store
   `create_dir_all()`s it at boot and warms the cache into it (so `:ro` is not enough):
   ```bash
   sudo chown -R 1000:1000 "${SCORES_DIR:-/var/lib/cymbra/scores}"
   ```
   The compose already bind-mounts it (writable) into **both** `server` and `worker`.
3. **Fill the `.env` block** (see `.env.prod.example` → "User score upload"):
   `CYMBRA_MUSIC_DB_PASSWORD` + `CYMBRA_MUSIC_DATABASE_URL` (must match the role
   password from step 1) and the `CYMBRA_SCORE_S3_*` keys. Leave `CYMBRA_SCORE_LOCAL_ROOT`
   unset (defaults to the container path `/srv/cymbra/scores`).
4. Roll: `./deploy.sh <version>` — the server's MIGRATOR then creates
   `music.catalog_scores` + `music.user_scores`, and the log shows the ScoreService
   mounted instead of `score-upload disabled`.

### Adding an HTTP (Axum) route: update the Caddyfile

Caddy splits one host by **path**: an allow-list of prefixes goes to Axum
(`server:8081`), everything else to tonic (`server:50051`). A new Axum route
prefix that is not in that list is silently swallowed by tonic — the client gets
`200` with `grpc-status: 12` and an empty body (a webhook provider believes it was
delivered). When you mount a new prefix in `cymbra-server`, add it to the `@http`
matcher in `Caddyfile`, copy the file to the box and hot-reload:
```bash
scp backend/deploy/Caddyfile cymbra-prod:/opt/cymbra/backend/deploy/Caddyfile
ssh cymbra-prod docker exec cymbra-prod-caddy-1 caddy reload --config /etc/caddy/Caddyfile
```

### Enabling the desktop update feed (`/updates/*`)

Off by default — the server logs `CYMBRA_UPDATES_DATABASE_URL unset — desktop
update feed inert (204)` and no client is ever offered an update. Bring it up
**before** the first release is ingested (change: add-desktop-auto-update):

1. **Provision the role + schema** (idempotent, touches nothing else):
   ```bash
   ssh cymbra-prod /opt/cymbra/backend/deploy/provision-optional-modules.sh updates
   ```
   It generates the password, writes `CYMBRA_UPDATES_DB_PASSWORD` and
   `CYMBRA_UPDATES_DATABASE_URL` into `.env`, and verifies `updates_svc` can log in.

2. **Add the verification key and the ingest secret** to `.env`:
   ```
   CYMBRA_UPDATE_TRUSTED_KEYS=<key_id>=<base64 public key>
   CYMBRA_UPDATE_INGEST_SECRET=<openssl rand -hex 32>
   ```
   The public key must be the one compiled into the app
   (`apps/music/lib/services/update/update_signing_keys.dart`). The private key
   exists **only** as the `DESKTOP_UPDATE_SIGNING_KEY` GitHub Actions secret — the
   backend never signs, it only verifies. Put the same ingest secret in the
   `DESKTOP_UPDATE_INGEST_SECRET` repository secret.

3. **Update Caddy** — this step is not optional and is the one that fails
   silently. `/updates/*` must be in the `@http` matcher (see the section above);
   without it the path falls through to tonic and answers `200` with an empty
   `grpc-status: 12`, which the client reads as a malformed manifest and swallows.
   ```bash
   scp backend/deploy/Caddyfile cymbra-prod:/opt/cymbra/backend/deploy/Caddyfile
   ssh cymbra-prod docker exec cymbra-prod-caddy-1 caddy reload --config /etc/caddy/Caddyfile
   ```

4. **Roll the stack** (`./deploy.sh <version>`) — the server's MIGRATOR creates
   `app_updates.releases`.

5. **Verify against production, before anything is ingested:**
   ```bash
   curl -i 'https://api.cymbra.app/updates/desktop?product=music&channel=stable'
   ```
   Expect a bare **`204 No Content`** with `Cache-Control: public, max-age=300`.
   A `200` with a `grpc-status: 12` header and an empty body means step 3 did not
   take effect — Caddy is still routing the path to tonic.

   The download page's view (change: add-music-download-page) sits under the same
   `/updates/*` matcher entry:
   ```bash
   curl -i 'https://api.cymbra.app/updates/desktop/latest?product=music&channel=stable' \
        -H 'Origin: https://cymbra.app'
   ```
   Expect `204` (nothing ingested yet) or `200` JSON (`version`, `released_at`,
   `targets`), with `Access-Control-Allow-Origin: https://cymbra.app` — never a `200`
   carrying `grpc-status: 12`. No grant means `cymbra.app` is missing from
   `CYMBRA_WEB_ORIGINS`.

**Staging and rollback.** The release workflow ingests at `rollout_percent = 0`
(nothing is offered). Raise it in steps:
```sql
UPDATE app_updates.releases SET rollout_percent = 25, updated_at = now()
 WHERE product = 'music' AND channel = 'stable' AND version = '1.25.0+34';
```
The kill-switch is `rollout_percent = 0` (or `paused = true`); it takes effect
within the 5-minute cache lifetime.

**The download page ignores rollout, not pause.** `cymbra.app/music` shows the
highest **non-paused** release even at `rollout_percent = 0` — a person choosing
to download needs no staging. So `rollout_percent = 0` stops automatic updates
but leaves the build on the page; to take a bad build off the page, **pause it**.
Pausing the newest makes the page show the next one down: pause every release
you want hidden. There is **no downgrade path** by design —
a client refuses any version that is not strictly newer, so rolling back means
pausing the bad release and shipping a higher fixed version, never re-publishing
an older one.

### Enabling the premium plan / beta module (`cymbra-plans`)

Off by default — the server logs `plans disabled (CYMBRA_PLANS_DATABASE_URL unset)`
and behaves exactly as before. The dark deploy (change: add-premium-subscription):

0. **Provision the roles and wire the `.env` — one command.** This module and its
   prerequisite together: the plan module is driven by runtime flags, so without a
   flag store (`feature flags in defaults-only mode` in the log) `plans.enabled` can
   never be turned on and the module stays dark forever.
   ```bash
   cd /opt/cymbra/backend/deploy && ./provision-optional-modules.sh flags plans
   ```
   Per module it mints a password on the box, applies `provision-<module>-role.sql`
   (idempotent and targeted — it never resets another role's password), writes BOTH
   `CYMBRA_*_DB_PASSWORD` and `CYMBRA_*_DATABASE_URL`, and proves the role can log in
   over the compose network before it touches `.env`. A module already wired is
   skipped; the password is never printed. Check what exists first with `\du` if you
   like — you don't have to, re-running is safe.

   By hand instead, per module (the one thing to get right is that the SAME value
   lands in both vars — a divergence fails at the next boot, not here):
   ```bash
   docker exec -e PPW='<plans pw>' -i <postgres-container> \
     psql -U <superuser> -d cymbra -v plans_pw="$PPW" -f - < provision-plans-role.sql
   ```
1. **Finish the `.env` block** (see `.env.prod.example` → "Premium plan / beta module"):
   add `web` to `CYMBRA_ALLOWED_AUDIENCES` and set `CYMBRA_WEB_ORIGINS` (site + back
   office) — code redemption is web-audience only, and the site's sign-in fails with a
   flat "an error occurred" when either is missing. Leave every purchase-channel block
   unset for now.
2. Roll: `./deploy.sh <version>` — the server's MIGRATOR creates the `plans` tables,
   the log shows `PlanService` mounted; the worker picks up `plans_reconcile` /
   `plans_withdraw` (inert while `plans.enabled` is off).
3. Check: the app is unchanged, `GetMyPlan` answers `free`, the back office shows the
   **Plans** screen. Then follow the rollout order in
   `apps/music/store/SUBSCRIPTIONS.md` (flags on, channels one by one).

### Taking a beta feature to general availability — the order matters

A feature in beta is two things at once: a flag scoped `beta:<campaign-key>`, and an
open campaign whose members that scope resolves against. Going GA means widening the
flag to everyone and retiring the campaign, and **the order is not interchangeable**:

> **Widen the scope to `global` FIRST. Close the campaign SECOND.**

The reason is that `beta:<key>` matches **staff *or* member**. Close the campaign while
the scope is still `beta:` and every membership becomes inactive at the same instant —
the feature does not go GA, it goes *staff-only*, and it does so silently: no error, no
log line, just testers who lose the feature while it still works perfectly for whoever
is checking. The action looks like the last step of a successful rollout. Done in the
right order, closing the campaign changes nothing for anyone, because by then the flag
no longer consults it.

Keep the flag afterwards. Once `global`, it is the feature's kill-switch, and turning it
off is the one-move rollback that needs no client release.

If you do get the order wrong, it is recoverable: reopen the campaign from the Plans
screen (`ReopenCampaign`) and every non-revoked member is active again — closing writes
`closed_at` and touches no membership. Revoked members stay revoked, which is the point.

The worked example is the drum beta: flag `drums.enabled` (app `music`), campaign
`midi-drums`, opened in production on 2026-08-25 and taken to general availability in
September 2026 (`graduate-drums-from-beta`). There the code default itself moved to
**on**, which goes one step further than a `global` override: a leftover `beta:` scope
then no longer restricts anyone (outside its scope the default applies), so the
override can simply be deleted and closing the campaign is a no-op whatever the order.
The flag stays as the kill-switch — a `global` **off** override hides the drums from
every caller, staff included.

## Enabling SoundFont delivery (`/soundfonts/*`)

Turned on by the `CYMBRA_SOUNDFONT_S3_BUCKET` block in `.env` (see `.env.prod.example`
→ "SoundFont delivery"). Like the score store, the server builds a **LocalFirstStore**
over S3 and warms a **writable local cache** — a store SEPARATE from scores, rooted at
`CYMBRA_SOUNDFONT_LOCAL_ROOT` (default container path `/srv/cymbra/soundfonts`).

> ⚠️ The store `create_dir_all()`s + writes this root at boot. `/srv/cymbra` is
> root-owned in the image, so the container UID (1000) cannot create the dir there —
> the server would crash-loop with `local root /srv/cymbra/soundfonts: Permission
> denied (os error 13)` and the deploy rolls back. The compose bind-mounts the host
> `SOUNDFONTS_DIR` there; make it writable by 1000 (a fresh `bootstrap.sh` does this
> for you — step 10):
> ```bash
> sudo mkdir -p "${SOUNDFONTS_DIR:-/var/lib/cymbra/soundfonts}"
> sudo chown -R 1000:1000 "${SOUNDFONTS_DIR:-/var/lib/cymbra/soundfonts}"
> ```

Only `server` mounts it (the worker builds no soundfont store). Leave the bucket unset
to disable the route (it then responds 503). Seed the default font once — see the
`aws s3 cp` snippet in `.env.prod.example`.

## Course catalogue (interactive solfège lessons)

The 42 first-party lessons are **data, not schema**: the `0021` migration (unit
columns) applies itself at server startup, but the course rows are injected with
the generated seed — once per environment, then again only when the corpus
changes. Idempotent (upsert on id; also retires the pre-curriculum rows), so
re-running is always safe:

```bash
# From the repo checkout on the box (or anywhere with the prod DB URL):
set -a; . ./backend/.env; set +a
psql "$CYMBRA_MUSIC_DATABASE_URL" -f backend/scripts/seed_courses.sql
```

`seed_courses.sql` is **generated — never edit it**. The source of truth is one
JSON file per course under `backend/content/courses/` (authoring guide in its
README): edit/add there, validate with the app's corpus test
(`apps/music/test/courses/content_corpus_test.dart` — it runs the real client
parser over every file), regenerate with `python3 backend/scripts/gen_seed_courses.py`,
re-run the psql above. New or fixed lessons ship without an app release.

## Before you invite testers — checklist (the easy-to-forget bits)

- [ ] **Uptime monitor** — there's no HA/alerting. Point a free UptimeRobot/BetterStack
      check at `https://api.<domain>/healthz` so you learn about downtime before users do.
- [ ] **Backups tested** — run `backup.sh` once and actually restore the dump into a
      throwaway DB. Confirm the off-box copy lands in OVH Object Storage.
- [ ] **Email deliverability** — SPF+DKIM+DMARC set, test mail hits the inbox (§9).
- [ ] **Course catalogue seeded** — `psql … -f backend/scripts/seed_courses.sql` ran
      against the prod DB, and the app's home shows the "Courses" continue card.
- [ ] **Apple Sign in** — the current implementation is the **native flow**: the app sends
      Apple's `id_token`, the backend verifies it against Apple's JWKS (`aud` = bundle ID).
      **No `.p8` client-secret JWT is used** — `CYMBRA_APPLE_P8_KEY_PEM`/`_TEAM_ID`/`_KEY_ID`
      are unused placeholders today, and there is nothing to rotate every 6 months. Just set
      `CYMBRA_APPLE_AUDIENCE` (= the bundle ID) + `CYMBRA_APPLE_ISSUER`. The `.p8` only becomes
      needed IF you later add the web authorization-code exchange OR Apple's server-to-server
      **token revocation** (which the account-deletion requirement below may pull in — that
      flow does need a `.p8`-signed client secret, valid ≤6 months).
- [ ] **OIDC audiences** — `CYMBRA_GOOGLE_AUDIENCE` / `CYMBRA_APPLE_AUDIENCE` match the
      app bundle IDs; `CYMBRA_ALLOWED_AUDIENCES=music,live` matches what the apps send.
- [ ] **Account deletion path** — Apple & Google **require** apps with account creation to
      offer in-app account deletion. The orphan reaper only cleans abandoned onboarding,
      not user-requested deletion — you need a real delete flow + a privacy policy / ToS
      URL before store review (even for TestFlight/closed testing at scale).
- [ ] **App distribution** — the backend is half of "giving the apps to users": set up
      **TestFlight** (iOS) and **Play Console internal/closed testing** (Android). Build the
      apps pointing at prod (§6).
- [ ] **Desktop update feed** — if the Windows/Linux updater is shipping:
      `CYMBRA_UPDATES_DATABASE_URL`, `CYMBRA_UPDATE_TRUSTED_KEYS` and
      `CYMBRA_UPDATE_INGEST_SECRET` set, `/updates/*` in the Caddy `@http` matcher,
      and `curl -i '.../updates/desktop?product=music&channel=stable'` answering a
      bare `204` (NOT a `200` carrying `grpc-status: 12`). Verify this **before**
      the first release is ingested — a missing Caddy entry fails invisibly.
- [ ] **Box hardening** — enable `unattended-upgrades` (auto security patches), confirm
      `systemctl enable docker` (services come back after reboot via `restart:
      unless-stopped`), SSH **key-only (no password) on a non-standard port**, `fail2ban`
      enabled and pointed at that port.
- [ ] **Disk headroom** — Postgres data + WAL + backups grow; container logs are capped
      (10 MB × 3). Keep an eye on `df -h` for the first weeks.
- [ ] **Secrets hygiene** — `.env` is `chmod 600`; you deleted `priv.pem`/`pub.pem` after
      pasting; the `.p8` and signing key exist **only** in `.env` (and a password manager
      backup), not in git.
- [ ] **GDPR basics** — you store EU user accounts: a privacy policy, a data-deletion
      route, and a contact. Minimal but expected for a French-facing app.

## Rotating DB passwords later

`db/init` only runs on the FIRST Postgres init. To change a role password afterwards,
re-run the bootstrap against the live DB (see `backend/README.md` §Database roles) and
update the matching `*_DATABASE_URL`, then `up -d` to roll the services.

Careful with that bootstrap: `00-roles.sh` rewrites **all nine** role passwords, and
the optional modules fall back to the dev defaults committed in
`docker-compose.prod.yml` (`flags_dev_pw` and friends) for any var you have not set.
Running it wholesale on a live box to fix one role resets the other eight.

For the four optional modules there is a rotation that moves the role and the URL
together, one module at a time:

```bash
cd /opt/cymbra/backend/deploy && ./provision-optional-modules.sh --rotate plans
./deploy.sh <version>   # the services reconnect with the new password
```
