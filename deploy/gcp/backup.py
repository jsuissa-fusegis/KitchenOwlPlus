#!/usr/bin/env python3
"""Back up KitchenOwlPlus (/data: SQLite + uploads) to a private Cloud Storage bucket.

  backup.py run             make a backup and upload it (the nightly timer does this)
  backup.py list            list backups
  backup.py fetch NAME DIR  download one and unpack it into the new folder DIR

Standard library only, so nothing extra is installed on the VM. Settings (environment, see
kitchenowl-backup.service): BACKUP_BUCKET, DATA_DIR.

Access: the VM's service account may create and read objects in this one bucket, not delete
or overwrite them, so someone who takes over the VM can't wipe the backups. The bucket's own
lifecycle rule deletes backups after 14 days.

Cost: Cloud Storage is free up to 5 GB-months. A run that would take the bucket past
MAX_TOTAL_BYTES fails instead of uploading.
"""

import base64
import contextlib
import datetime
import hashlib
import json
import os
import re
import sqlite3
import sys
import tarfile
import tempfile
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

API = "https://storage.googleapis.com"
TOKEN_URL = "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token"
MAX_TOTAL_BYTES = 4_500_000_000  # stay clear of the 5 GB free allowance
TIMEOUT = 60
NAME = re.compile(r"kitchenowl-\d{8}T\d{6}Z\.tar\.gz")


def token() -> str:
    # GCS_TOKEN: for running it away from the VM, e.g. GCS_TOKEN=$(gcloud auth print-access-token)
    if os.environ.get("GCS_TOKEN"):
        return os.environ["GCS_TOKEN"]
    request = urllib.request.Request(TOKEN_URL, headers={"Metadata-Flavor": "Google"})
    with urllib.request.urlopen(request, timeout=10) as response:
        return json.load(response)["access_token"]


def call(path: str, *, params: dict[str, str], data=None, headers=None):
    request = urllib.request.Request(
        f"{API}{path}?{urllib.parse.urlencode(params)}",
        data=data,
        headers={"Authorization": f"Bearer {token()}", **(headers or {})},
        method="POST" if data is not None else "GET",
    )
    return urllib.request.urlopen(request, timeout=TIMEOUT)


def objects(bucket: str) -> list[dict]:
    found, params = [], {"fields": "nextPageToken,items(name,size,md5Hash)"}
    while True:
        with call(f"/storage/v1/b/{bucket}/o", params=params) as response:
            page = json.load(response)
        found += page.get("items", [])
        if not page.get("nextPageToken"):
            return sorted(found, key=lambda o: o["name"])
        params["pageToken"] = page["nextPageToken"]


def md5(path: Path) -> str:
    digest = hashlib.md5(usedforsecurity=False)  # what Cloud Storage reports
    with path.open("rb") as file:
        while chunk := file.read(1 << 20):
            digest.update(chunk)
    return base64.b64encode(digest.digest()).decode()


def make_archive(data_dir: Path, target: Path) -> None:
    """Archive a consistent copy of the database plus the uploads."""
    snapshot = target.with_suffix(".db")
    # SQLite's backup API copies a live database safely, including changes that are still
    # in the -wal file. A plain file copy could be torn. mode=ro also refuses to create an
    # empty database when the path is wrong.
    source_uri = f"{(data_dir / 'database.db').as_uri()}?mode=ro"
    with (
        contextlib.closing(sqlite3.connect(source_uri, uri=True)) as source,
        contextlib.closing(sqlite3.connect(snapshot)) as copy,
    ):
        source.backup(copy)
        if not copy.execute("SELECT count(*) FROM user").fetchone()[0]:
            raise SystemExit("database has no users: wrong DATA_DIR?")
    with tarfile.open(target, "w:gz", compresslevel=6) as tar:
        tar.add(snapshot, "database.db")
        if (data_dir / "upload").is_dir():
            tar.add(data_dir / "upload", "upload")
    snapshot.unlink()


def run(bucket: str, data_dir: Path) -> None:
    stamp = datetime.datetime.now(datetime.UTC).strftime("%Y%m%dT%H%M%SZ")
    name = f"kitchenowl-{stamp}.tar.gz"
    with tempfile.TemporaryDirectory(prefix="kitchenowl-backup-") as tmp:
        archive = Path(tmp) / name
        make_archive(data_dir, archive)
        size = archive.stat().st_size
        used = sum(int(o["size"]) for o in objects(bucket))
        if used + size > MAX_TOTAL_BYTES:
            raise SystemExit(
                f"NOT uploaded: {(used + size) / 1e9:.2f} GB in the bucket would get too "
                "close to the 5 GB free limit. Shorten the bucket's lifecycle rule."
            )
        with archive.open("rb") as body:
            params = {"uploadType": "media", "name": name, "ifGenerationMatch": "0"}
            headers = {"Content-Type": "application/gzip", "Content-Length": str(size)}
            path = f"/upload/storage/v1/b/{bucket}/o"
            with call(path, params=params, data=body, headers=headers) as response:
                stored = json.load(response)
        if stored["md5Hash"] != md5(archive):
            raise SystemExit(f"{name}: checksum mismatch after upload")
    print(f"uploaded {name} ({size / 1e6:.1f} MB; bucket {(used + size) / 1e6:.1f} MB)")


def fetch(bucket: str, name: str, target: Path) -> None:
    if not NAME.fullmatch(name):
        raise SystemExit("not a backup name; see: backup.py list")
    target.mkdir(mode=0o700)  # fails if it exists, so live data is never overwritten
    with (
        call(f"/storage/v1/b/{bucket}/o/{name}", params={"alt": "media"}) as response,
        tarfile.open(fileobj=response, mode="r|gz") as tar,
    ):
        tar.extractall(target, filter="data")
    with contextlib.closing(sqlite3.connect(target / "database.db")) as db:
        users, recipes = (
            db.execute(f"SELECT count(*) FROM {table}").fetchone()[0]
            for table in ("user", "recipe")
        )
    print(f"unpacked {name} into {target}: {users} users, {recipes} recipes")


def main() -> None:
    args = sys.argv[1:]
    bucket = os.environ["BACKUP_BUCKET"]
    os.umask(0o077)  # the archive holds password hashes
    try:
        if args == ["run"]:
            run(bucket, Path(os.environ["DATA_DIR"]))
        elif args == ["list"]:
            for o in objects(bucket):
                print(f"{o['name']}  {int(o['size']) / 1e6:.1f} MB")
        elif len(args) == 3 and args[0] == "fetch":
            fetch(bucket, args[1], Path(args[2]))
        else:
            raise SystemExit(__doc__)
    except urllib.error.HTTPError as e:
        raise SystemExit(f"Cloud Storage said {e.code}: {e.read(500).decode()}") from e


if __name__ == "__main__":
    main()
