"""Upload the raw JSON files to the landing volume in Databricks, as the loader service principal.

Run it with:  uv run --env-file .env python -m ingestion.upload --env dev
"""

import argparse
import os
from pathlib import Path

from databricks.sdk import WorkspaceClient
from databricks.sdk.errors import DatabricksError
from databricks.sdk.service.files import FilesAPI


def volume_path(env: str) -> str:
    return f"/Volumes/nuclear_{env}/bronze/landing"


def upload_folder(files_api: FilesAPI, local_root: Path, remote_root: str) -> int:
    """Copy every JSON file under local_root to the same relative path in the volume."""
    paths = sorted(local_root.rglob("*.json"))
    if not paths:
        raise FileNotFoundError(f"No JSON files under {local_root}")

    for folder in sorted({p.parent for p in paths}):
        files_api.create_directory(f"{remote_root}/{folder.relative_to(local_root).as_posix()}")

    for i, path in enumerate(paths, start=1):
        # Same relative path every time, so a rerun overwrites instead of duplicating.
        remote = f"{remote_root}/{path.relative_to(local_root).as_posix()}"
        with path.open("rb") as contents:
            files_api.upload(remote, contents, overwrite=True)
        if i % 100 == 0:
            print(f"{i}/{len(paths)} files uploaded")

    print(f"Uploaded {len(paths)} files to {remote_root}")
    return len(paths)


def make_files_api() -> FilesAPI:
    """A Files API client that logs in as the loader service principal."""
    missing = [
        name
        for name in ("DATABRICKS_HOST", "LOADER_CLIENT_ID", "LOADER_CLIENT_SECRET")
        if not os.environ.get(name)
    ]
    if missing:
        raise SystemExit(f"Missing in .env: {', '.join(missing)}")

    client = WorkspaceClient(
        host=os.environ["DATABRICKS_HOST"],
        client_id=os.environ["LOADER_CLIENT_ID"],
        client_secret=os.environ["LOADER_CLIENT_SECRET"],
        auth_type="oauth-m2m",
    )
    # The plain Files API sends one request per file. WorkspaceClient.files adds
    # multipart uploads for large files, which these small JSON files don't need.
    return FilesAPI(client.api_client)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--env", required=True, choices=["dev", "prod"])
    parser.add_argument("--src", default="data/landing", type=Path, help="local folder")
    args = parser.parse_args()

    try:
        upload_folder(make_files_api(), args.src, volume_path(args.env))
    except (DatabricksError, FileNotFoundError) as error:
        raise SystemExit(f"Upload failed: {error}") from None


if __name__ == "__main__":
    main()