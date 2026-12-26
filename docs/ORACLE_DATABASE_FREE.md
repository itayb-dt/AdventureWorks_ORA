# Optional local Oracle Database Free

This optional setup provides a local Oracle Database Free instance for development and testing. It runs as a Docker container, not a full virtual machine.

You do not need to install Oracle locally if you already have access to a cloud-hosted or other Oracle Database. Use that database's connection details instead. This guide is mainly useful for first-time setup, local development, or recovery of a local test environment.

The steps use Oracle's official Oracle AI Database 26ai Free container image. Review the [Oracle AI Database Free overview](https://www.oracle.com/database/free/) and [quick start](https://www.oracle.com/database/free/get-started/) for current edition terms and supported platforms.

The official image is also documented in Oracle's [Database container images guide](https://github.com/oracle/docker-images/blob/main/OracleDatabase/SingleInstance/README.md#running-oracle-database-26ai-free-in-a-container).

## Prerequisites

- Rancher Desktop or Docker Desktop running with Docker Compose available
- An Oracle Container Registry account if Oracle requires sign-in or license acceptance for the image
- A local password for the database administrator accounts

On Apple Silicon, Oracle Database Free 26ai supports ARM64. If using a cloud Oracle Database instead, skip the local container steps and obtain its hostname, port, service name, username, and password from your provider.

If a local Oracle database is already listening on port `1521`, use it instead of starting a second one, or set `ORACLE_HOST_PORT=1522` in `.env` for this container. Containers started without a mounted `/opt/oracle/oradata` volume lose their database files if the container is removed; the Compose setup below uses a named volume.

## 1. Configure a local password

From the repository root, change to the Oracle Free container directory and create a local environment file:

```bash
cd scripts/oracle/free
cp .env.example .env
```

Edit `.env` and replace the placeholder value of `ORACLE_PWD` with a strong local password. The `.env` file is ignored by Git and must not be committed. `ORACLE_HOST_PORT` defaults to `1521`; change it to `1522` if another local database already uses port `1521`.

## 2. Start the database container

If required, sign in to Oracle Container Registry and accept the image terms using your Oracle account. Then pull and start the container:

```bash
docker compose pull
docker compose up -d
docker compose ps
```

The image is `container-registry.oracle.com/database/free:latest`. Database creation can take several minutes on first start. Follow the logs until Oracle reports that the database is ready:

```bash
docker compose logs -f oracle-free
```

Press `Ctrl+C` to stop following the logs; this does not stop the database container.

The Compose file stores Oracle data in a named Docker volume so that the database survives container restarts and recreation.

## 3. Verify the local database

Run SQL*Plus inside the container using local SYSDBA authentication:

```bash
docker compose exec -T oracle-free bash -lc "sqlplus -s '/ as sysdba'" <<'SQL'
SELECT name, open_mode FROM v$database;
SELECT name, open_mode FROM v$pdbs;
EXIT;
SQL
```

The expected results include database `FREE` in `READ WRITE` mode and pluggable database `FREEPDB1` in `READ WRITE` mode.

## 4. Connect from an application or SQL client

With the default port, connect to the pluggable database service:

| Setting | Value |
| --- | --- |
| Host | `localhost` |
| Port | `1521` |
| Service name | `FREEPDB1` |
| Example administrator | `SYSTEM` |
| Password | The local `ORACLE_PWD` value in `.env` |

If you changed `ORACLE_HOST_PORT`, use that host port instead. In a SQL client, use:

```text
localhost:1521/FREEPDB1
```

SQLcl or SQL*Plus prompts for the password when it is omitted from the connect command:

```bash
sql system@localhost:1521/FREEPDB1
sqlplus system@//localhost:1521/FREEPDB1
```

For application development, create a dedicated application schema/user rather than connecting as `SYSTEM` or `SYS`. Use the database-specific migration and import instructions for creating that schema and loading the AdventureWorks sample.

## 5. Stop, restart, or remove the local database

Stop and restart the container without deleting database files:

```bash
docker compose stop
docker compose start
```

Remove the container while retaining the named database volume:

```bash
docker compose down
```

Delete the container and all database files only when you intend to discard the local database:

```bash
docker compose down -v
```

The final command is destructive. It does not affect a cloud Oracle Database.
