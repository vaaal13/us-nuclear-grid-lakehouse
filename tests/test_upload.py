import os
from datetime import UTC, datetime

import pytest

from ingestion.upload import upload_folder, volume_path


class FakeFilesApi:
    def __init__(self):
        self.folders = []
        self.uploads = {}

    def create_directory(self, path):
        self.folders.append(path)

    def upload(self, path, contents, overwrite):
        assert overwrite is True
        self.uploads[path] = contents.read()


def test_files_keep_their_folder_and_name_in_the_volume(tmp_path):
    (tmp_path / "region_hourly").mkdir()
    (tmp_path / "region_hourly" / "2026-12-01.json").write_text('{"rows": []}')
    (tmp_path / "nuclear_outages_daily").mkdir()
    (tmp_path / "nuclear_outages_daily" / "2026-12-01.json").write_text("{}")
    api = FakeFilesApi()

    count = upload_folder(api, tmp_path, volume_path("dev"))

    assert count == 2
    assert api.folders == [
        "/Volumes/nuclear_dev/bronze/landing/nuclear_outages_daily",
        "/Volumes/nuclear_dev/bronze/landing/region_hourly",
    ]
    assert api.uploads["/Volumes/nuclear_dev/bronze/landing/region_hourly/2026-12-01.json"] == (
        b'{"rows": []}'
    )


def test_an_empty_folder_is_an_error_not_a_silent_success(tmp_path):
    with pytest.raises(FileNotFoundError):
        upload_folder(FakeFilesApi(), tmp_path, volume_path("dev"))


def test_modified_since_skips_files_that_did_not_change(tmp_path):
    (tmp_path / "region_hourly").mkdir()
    old = tmp_path / "region_hourly" / "2026-11-01.json"
    new = tmp_path / "region_hourly" / "2026-12-01.json"
    old.write_text("{}")
    new.write_text("{}")
    cutoff = datetime(2026, 12, 27, 12, tzinfo=UTC)
    os.utime(old, (cutoff.timestamp() - 60, cutoff.timestamp() - 60))
    os.utime(new, (cutoff.timestamp() + 60, cutoff.timestamp() + 60))
    api = FakeFilesApi()

    count = upload_folder(api, tmp_path, volume_path("dev"), modified_since=cutoff)

    assert count == 1
    assert list(api.uploads) == ["/Volumes/nuclear_dev/bronze/landing/region_hourly/2026-12-01.json"]


def test_nothing_new_since_the_cutoff_is_an_error(tmp_path):
    (tmp_path / "old.json").write_text("{}")
    os.utime(tmp_path / "old.json", (0, 0))

    with pytest.raises(FileNotFoundError):
        upload_folder(FakeFilesApi(), tmp_path, volume_path("dev"), datetime.now(UTC))