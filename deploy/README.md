# Deploying the FocusFlow AI backend (srv1857116)

The API and its own Postgres run in Docker on the VPS, next to the other apps, and stay separate from them.
The only shared piece is the server's existing Traefik, which gives the API HTTPS on
`ff-api.<the suffix other apps use>` (for example `ff-api.srv1857116.hstgr.cloud`). `setup.sh` reads the
Traefik network, entry point and certificate resolver from an app Traefik already serves.

Containers: `db` (Postgres 16, volume `focusflow_dbdata`), `api` (FastAPI; runs database migrations on start),
`jobs` (once a day removes accounts deleted more than 7 days ago).

## First set-up

1. On the VPS, as root, make a read-only key for the private repo and show it:

   ```sh
   mkdir -p /opt/focusflow && cd /opt/focusflow
   ssh-keygen -t ed25519 -N '' -C focusflow -f deploy_key && cat deploy_key.pub
   ```

2. On GitHub, open the FocusFlow-AI repo > Settings > Deploy keys > Add deploy key, paste that line, and leave
   "Allow write access" unticked.
3. Back on the VPS:

   ```sh
   cd /opt/focusflow
   export GIT_SSH_COMMAND="ssh -i /opt/focusflow/deploy_key -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"
   git clone git@github.com:vishbill9/FocusFlow-AI.git app && git -C app config core.sshCommand "$GIT_SSH_COMMAND"
   sh app/deploy/setup.sh
   ```

   It writes `/opt/focusflow/.env` with random secrets, starts the containers and prints the address with its
   health answer.

4. Add the Ollama Cloud key (make one at ollama.com/settings/keys). Type it into the file yourself; never paste
   it in a chat:

   ```sh
   nano /opt/focusflow/.env        # set FF_OLLAMA_API_KEY=...
   sh /opt/focusflow/app/deploy/setup.sh
   ```

5. Check which model names your key can use, and that the defaults (`nemotron-3.5-super`, `gemma4:31b`) are
   among them:

   ```sh
   curl -s https://ollama.com/api/tags | grep -oE '"name":"[^"]+"' | grep -iE 'nemotron|gemma4'
   ```

## Live check

```sh
cd /opt/focusflow && sh app/deploy/smoke.sh
```

Signs up a throwaway test user inside the api container, asks for one AI summary and one coach reply with
made-up numbers, prints which model answered (`template: True` means the AI didn't answer), and deletes the
test user.

## Update

```sh
cd /opt/focusflow/app && git pull --ff-only && sh deploy/setup.sh
```

## If HTTPS gives 404 but the container is healthy

The script prints the health answer from inside the container. If that says ok and HTTPS doesn't, Traefik may
have lost its Docker connection, as happened once on this server. `docker restart <traefik container>` fixed it
then; it briefly pauses the other apps.

## Useful commands

```sh
cd /opt/focusflow
docker compose ps
docker compose logs --tail=50 api
docker compose exec db psql -U focusflow -d focusflow -c "select ai_enabled, primary_model, fallback_model from ff.app_config"
# AI kill switch without a redeploy:
docker compose exec db psql -U focusflow -d focusflow -c "update ff.app_config set ai_enabled = false"
```
