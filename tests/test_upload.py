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