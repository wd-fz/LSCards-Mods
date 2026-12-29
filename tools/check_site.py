"""Verify both public Pages hosts against a locally reviewed Pages artifact."""
import argparse
import hashlib
import http.client
import json
from pathlib import Path
import time
from urllib.error import HTTPError, URLError
from urllib.request import build_opener, HTTPRedirectHandler, Request

ORIGIN = "https://cards-mods.wd-fz.org"
HOSTS = ("https://lscards-mods.pages.dev", ORIGIN)
MAX_FILE = 25 * 1024 * 1024


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def get(url, immutable):
    request = Request(url, headers={"Origin": "https://cards.wd-fz.org",
                                    "User-Agent": "LSCards-Pages-Release/1.1"})
    with build_opener(NoRedirect).open(request, timeout=35) as response:
        if (response.status != 200 or response.geturl() != url
                or response.headers.get("Access-Control-Allow-Origin") != "*"):
            raise ValueError("Check the custom domain and CORS")
        cache = {x.strip().lower() for x in response.headers.get("Cache-Control", "").split(",")}
        if ("immutable" if immutable else "no-cache") not in cache:
            raise ValueError("Check Pages caching")
        data = response.read(MAX_FILE + 1)
        if len(data) > MAX_FILE:
            raise ValueError("Page file exceeds limit")
        return data


def deployed(url, expected_catalog=None):
    # Some edges can expose a catalog before all new immutable URLs have
    # propagated. Bound retries to initial availability, never bad content.
    immutable = expected_catalog is None
    delays = (1, 2, 4, 8, 16, 0) if immutable else (5,) * 17 + (0,)
    for delay in delays:
        try:
            data = get(url, immutable)
        except HTTPError as error:
            if not delay or error.code not in (404, 408, 429, 500, 502, 503, 504):
                raise
        except (TimeoutError, ConnectionError, URLError, http.client.IncompleteRead):
            if not delay:
                raise
        else:
            if immutable or data == expected_catalog:
                return data
            if not delay:
                raise ValueError("Stale catalog at " + url)
        print("Waiting for Pages availability", url, flush=True)
        time.sleep(delay)


# These are the ten URLs from the last five-package release. Unlike the
# catalog, a browser or an edge may have cached an archive for a full year.
def retired_paths():
    for slug, count in (("china", 2), ("japan", 2), ("relay", 3), ("buoy", 3)):
        for patch in range(count):
            yield f"/packs/{slug}/1.0.{patch}/{slug}.kpack"


def absent(url):
    req = Request(url, headers={"User-Agent": "LSCards-Pages-Release/1.1",
                                "Origin": "https://cards.wd-fz.org"})
    try:
        with build_opener(NoRedirect).open(req, timeout=20) as response:
            if response.status != 200 or response.geturl() != url:
                raise ValueError("Unexpected retired file response at " + url)
            return False
    except HTTPError as error:
        if error.code not in (404, 410):
            raise
        return True


def verify_retirement(host):
    cached = []
    for path in retired_paths():
        if not absent(host + path + "?catalog=4"):
            raise ValueError("Withdrawn file still present on the current site: " + path)
        if not absent(host + path):
            cached.append(path)
    print(host, "10 retired files absent on the current site,", len(cached),
          "unchanged URLs still cached", flush=True)
    if cached:
        print("::warning::Earlier immutable copies still cached on", host, ", ".join(cached),
              flush=True)


def verify(site):
    raw = (site / "catalog.json").read_bytes()
    catalog = json.loads(raw)
    if not catalog.get("signature") or not catalog.get("mods"):
        raise ValueError("Missing reviewed inputs")
    for host in HOSTS:
        deployed(host + "/catalog.json", raw)
        checked = set()
        for mod in catalog["mods"]:
            for entry in mod["versions"] + mod["screenshots"]:
                if not entry["url"].startswith(ORIGIN + "/"):
                    raise ValueError("Unexpected origin")
                url = host + entry["url"][len(ORIGIN):]
                identity = (url, entry["size"], entry["sha256"])
                data = deployed(url)
                if len(data) != entry["size"] or hashlib.sha256(data).hexdigest() != entry["sha256"]:
                    raise ValueError("Downloaded checksum mismatch at " + url)
                checked.add(identity)
            print(host, mod["slug"], "OK", flush=True)
        print(host, len(checked) + 1, "files verified", flush=True)
        if catalog.get("revision") == 4:
            verify_retirement(host)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("site", type=Path, nargs="?", default=Path("dist"))
    verify(parser.parse_args().site)
