import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from urllib.error import HTTPError, URLError

from tools import check_site as site


class Response:
    def __init__(self, url):
        self.url = url
        self.status = 200
        self.headers = {"Access-Control-Allow-Origin": "*", "Cache-Control": "public, immutable"}

    def __enter__(self):
        return self

    def __exit__(self, *args):
        pass

    def read(self, limit):
        return b"payload"

    def geturl(self):
        return self.url


class SiteTests(unittest.TestCase):
    url = site.ORIGIN + "/packs/relay/1.0.2/relay.kpack"

    def absent(self, code=404):
        return HTTPError(self.url, code, "Unavailable", {}, None)

    @patch("tools.check_site.time.sleep")
    def test_new_edge_eventually_serves_asset_and_current_catalog(self, pause):
        with patch.object(site, "get", side_effect=[self.absent(), URLError("reset"), b"sound"]) as get:
            self.assertEqual(site.deployed(self.url), b"sound")
            self.assertEqual(get.call_count, 3)
        with patch.object(site, "get", side_effect=[b"old", b"new"]):
            self.assertEqual(site.deployed(site.ORIGIN + "/catalog.json", b"new"), b"new")
        self.assertEqual(pause.call_count, 3)

    @patch("tools.check_site.time.sleep")
    def test_missing_asset_or_stale_catalog_cannot_pass(self, pause):
        with patch.object(site, "get", side_effect=self.absent()) as get:
            with self.assertRaises(HTTPError):
                site.deployed(self.url)
            self.assertEqual(get.call_count, 6)
        with patch.object(site, "get", return_value=b"old"):
            with self.assertRaisesRegex(ValueError, "Stale catalog"):
                site.deployed(site.ORIGIN + "/catalog.json", b"new")

    @patch("tools.check_site.time.sleep")
    def test_never_retry_redirects_or_incorrect_headers(self, pause):
        with patch.object(site, "get", side_effect=self.absent(302)):
            with self.assertRaises(HTTPError):
                site.deployed(self.url)
        with patch.object(site, "build_opener") as op:
            for header in ("Cache-Control", "Access-Control-Allow-Origin"):
                res = Response(self.url)
                res.headers[header] = "invalid"
                op.return_value.open.return_value = res
                with self.assertRaises(ValueError):
                    site.deployed(self.url)
        pause.assert_not_called()

    @patch("tools.check_site.time.sleep")
    def test_different_bytes_fail_immediately_even_at_the_same_size(self, pause):
        good = b"real"
        version = {"url": self.url, "size": len(good), "sha256": hashlib.sha256(good).hexdigest()}
        raw = json.dumps({"signature": "sample",
                          "mods": [{"slug": "relay", "versions": [version], "screenshots": []}]}).encode()
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "catalog.json").write_bytes(raw)
            for wrong in (b"fake", b"real "):
                with patch.object(site, "get", side_effect=[raw, wrong, good]) as get:
                    with self.assertRaisesRegex(ValueError, "checksum"):
                        site.verify(Path(folder))
                    self.assertEqual(get.call_count, 2)
        pause.assert_not_called()
