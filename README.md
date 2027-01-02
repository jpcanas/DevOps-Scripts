# DevOps Scripts

Scripts that set up MaesTrack on two Ubuntu servers in AWS: one for the database, one for the application.

```
Browser -> NGINX :80 -> MaesTrack :5000 -> PostgreSQL :5432 (database server)
                                        -> S3 (uploaded files)
```

**Never write a real password, key or `.pem` file in this repo.** The scripts ask for them.

## Rebuild everything

### 1. AWS console

These stay in AWS after the servers are terminated, so they are made only once:

| What | Settings |
|---|---|
| `maestrack-app-sg` | 22 from your IP, 80 from the visitors |
| `maestrack-db-sg` | 22 from your IP, 5432 from `maestrack-app-sg` |
| `maestrack-app-role` | IAM role for EC2 with the policy `maestrack-files-access` |

If your home IP changed, update the rules of port 22.

Launch two servers with Ubuntu 26.04 LTS, in the same VPC and subnet:

| Name | Type | Storage | Security group | IAM role |
|---|---|---|---|---|
| `maestrack-db` | t3.micro | 15 GB | `maestrack-db-sg` | none |
| `maestrack-app` | t3.small | 15 GB | `maestrack-app-sg` | `maestrack-app-role` |

Make two new passwords with `openssl rand -hex 24`, one for `dbprovisioner` and one for `maestrack_app`, and save them in a password manager.

### 2. Both servers: get the scripts

Wait for Ubuntu to finish its first start, then download the scripts:

```bash
cloud-init status --wait
git clone -b claude/fix-postgres-scripts https://github.com/jpcanas/DevOps-Scripts.git ~/devops-scripts
cd ~/devops-scripts
```

### 3. Database server

```bash
bash postgres/setup-db-server.sh APP_SERVER_PRIVATE_IP
```

### 4. Your computer (Git Bash, in this repo)

Publishes MaesTrack and copies it to the app server:

```bash
bash local/publish-maestrack.sh "C:/PATH/TO/maestrack" "$HOME/Downloads/YOUR_KEY.pem" APP_SERVER_PUBLIC_IP
```

### 5. App server

```bash
bash appserver/setup-app-server.sh DB_SERVER_PRIVATE_IP http://APP_SERVER_PUBLIC_IP
```

### 6. Change the password of the System Admin

A new database starts with a default password, so do this **before** the site is public.

1. On your computer: `ssh -i "$HOME/Downloads/YOUR_KEY.pem" -L 5000:127.0.0.1:5000 ubuntu@APP_SERVER_PUBLIC_IP`
2. Open http://localhost:5000/Auth/forgot-password and enter the email of the System Admin.
3. In the link of the email, replace `http://APP_SERVER_PUBLIC_IP` with `http://localhost:5000`, and set the new password.

### 7. App server: make the site public

```bash
bash appserver/setup-nginx.sh
```

## When something is wrong

Start on the app server. The script checks each stage in order and shows where to start. It changes nothing.

```bash
bash ~/devops-scripts/appserver/check-app-server.sh
```

If it cannot reach the database, run this on the database server:

```bash
bash ~/devops-scripts/postgres/check-db-server.sh APP_SERVER_PRIVATE_IP
```

## Other tasks

**New version of MaesTrack:** run step 4, then on the app server:

```bash
bash ~/devops-scripts/appserver/install-app.sh ~/maestrack.tar.gz
```

**The public IP changed** (after a stop and start): run `create-env-file.sh` again with the new `SITE_URL`, then `sudo systemctl restart maestrack`. The values it needs are at the top of the script.

**Logs of MaesTrack:** `sudo journalctl -u maestrack -n 50`, and `/var/www/maestrack/logs/`.

**Terminating the servers** deletes the database. Empty the `maestrack-qa` folder in the S3 bucket too, because a new database does not know its files.
