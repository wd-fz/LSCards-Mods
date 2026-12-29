"""Production signer regression tests. Use only ephemeral Ed25519 fixtures."""
import base64
from contextlib import redirect_stdout
import hashlib
import io
import os
from pathlib import Path
import secrets
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from tools import catalog
from tools import sign_catalog as signer


def sha(data):
    return hashlib.sha256(data).hexdigest()


class CandidateTests(unittest.TestCase):
    def test_public_key_is_shared_with_offline_reviewer(self):
        actual = subprocess.check_output([
            "openssl", "pkey", "-pubin", "-in", catalog.check_public_key(), "-outform", "DER"])
        self.assertEqual(actual, signer.TRUSTED_SPKI)

    def test_sign_only_canonical_unsigned_bounded_payload(self):
        clean = {"format": 1, "revision": 3, "mods": [{"title": "群岛"}]}
        payload = catalog.canonical(clean)
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "catalog.json"
            raw = payload + b"\n"
            path.write_bytes(raw)
            self.assertEqual(signer.checked_payload(path, sha(raw)), payload)
            with self.assertRaisesRegex(ValueError, "digest"):
                signer.checked_payload(path, sha(payload))
            symlink = Path(temp) / "alias"
            symlink.symlink_to(path)
            with self.assertRaisesRegex(ValueError, "file"):
                signer.checked_payload(symlink, sha(raw))
            for wrong in (raw + b"\n", payload, raw.replace(b'{', b'{ ', 1),
                          raw.replace(b'"format":1', b'"format":1,"format":1'),
                          b'not a catalog', b'{}\n', b'x' * (signer.MAX_BYTES + 1),
                          *(catalog.canonical({**clean, **change}) + b'\n' for change in
                            ({"signature": ""}, {"mods": []}, {"revision": 0},
                             {"revision": True}, {"format": 2}, {"extra": 1}))):
                path.write_bytes(wrong)
                with self.assertRaises(ValueError):
                    signer.checked_payload(path, sha(wrong))

    def test_archived_public_signature_cannot_sign_new_revisions(self):
        old = (catalog.ROOT / "tests/fixtures/revision-2.sig").read_bytes()
        with self.assertRaises(subprocess.CalledProcessError):
            catalog.review(b'{"format":1,"mods":[],"revision":3}', signature=old)


@unittest.skipUnless(sys.platform == "linux", "Production runner uses Linux file descriptors")
class IsolatedSignerTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.tmp = Path(directory.name)
        self.payload = catalog.canonical({"format": 1, "revision": 3, "mods": [{"title": "信号群岛"}]})
        self.source = self.tmp / "catalog.json"
        self.source.write_bytes(self.payload + b"\n")
        self.password = ("密 码$%'" + secrets.token_hex(16)).encode()
        self.pem = subprocess.check_output(
            ["openssl", "genpkey", "-algorithm", "ED25519", "-aes-256-cbc", "-pass", "stdin"],
            input=self.password + b"\n")
        key = self.tmp / "encrypted.pem"
        key.write_bytes(self.pem)
        self.public = subprocess.check_output(
            ["openssl", "pkey", "-in", key, "-passin", "stdin", "-pubout", "-outform", "DER"],
            input=self.password + b"\n")
        key.unlink()
        self.output = self.tmp / "github-output"

    def test_noninteractive_sign_and_public_verify(self):
        with patch.object(signer, "TRUSTED_SPKI", self.public):
            signature = signer.sign(self.payload, self.pem.replace(b"\n", b"\r\n"), self.password)
            self.assertEqual(signature, signer.sign(self.payload, self.pem, self.password))
        self.assertEqual(len(base64.b64decode(signature, validate=True)), 64)
        (self.tmp / "review.pem").write_bytes(subprocess.check_output(
            ["openssl", "pkey", "-pubin", "-inform", "DER"], input=self.public))
        with patch.object(catalog, "ROOT", self.tmp), patch.object(
                catalog, "PUBLIC_KEY", base64.b64encode(self.public[-32:]).decode()):
            self.assertEqual(catalog.review(self.payload, signature=signature.encode()), signature)
            with self.assertRaises(subprocess.CalledProcessError):
                catalog.review(self.payload + b" ", signature=signature.encode())

    def test_only_verified_public_signature_in_output(self):
        environ = {"GITHUB_OUTPUT": str(self.output), "MOD_SIGNING_KEY_PEM": self.pem.decode(),
                   "MOD_SIGNING_KEY_PASSWORD": self.password.decode()}
        args = ["sign_catalog.py", str(self.source), sha(self.source.read_bytes())]
        log = io.StringIO()
        oldmask = os.umask(0o077)
        try:
            with patch.dict(os.environ, environ, clear=True), patch.object(sys, "argv", args), \
                    patch.object(signer, "TRUSTED_SPKI", self.public), redirect_stdout(log):
                signer.main()
                self.assertNotIn("MOD_SIGNING_KEY_PEM", os.environ)
                self.assertNotIn("MOD_SIGNING_KEY_PASSWORD", os.environ)
        finally:
            os.umask(oldmask)
        self.assertRegex(self.output.read_text(), r"^signature=[A-Za-z0-9+/]{86}==\n\Z")
        self.assertNotIn(self.password.decode(), log.getvalue())
        self.assertNotIn("PRIVATE KEY", log.getvalue())
        self.assertEqual(set(self.tmp.iterdir()), {self.source, self.output})

    def test_bad_credentials_digest_or_key_never_publish_or_print_secrets(self):
        digest = sha(self.source.read_bytes())
        for pem, password, expected in (
                (b"", self.password, digest), (self.pem, b"", digest),
                (self.pem, b"invalid-password", digest), (self.pem, self.password, digest),
                (self.pem, self.password, "0" * 64), (b"not a PEM", self.password, digest),
                (self.pem.replace(b"ENCRYPTED ", b""), self.password, digest)):
            # Even the correct password unlocks only an untrusted test key.
            result = subprocess.run(
                [sys.executable, "-IS", signer.__file__, self.source, expected],
                env={"MOD_SIGNING_KEY_PEM": pem, "MOD_SIGNING_KEY_PASSWORD": password,
                     "GITHUB_OUTPUT": str(self.output)}, cwd=self.tmp, capture_output=True, timeout=10)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(result.stderr.split(b".")[0], [
                b"Missing MOD_SIGNING_KEY_PEM or MOD_SIGNING_KEY_PASSWORD in production",
                b"Rejected signing input", b"Signing failed"])
            self.assertFalse(self.output.exists())
            self.assertFalse(result.stdout)
            self.assertNotIn(self.password, result.stderr)
            self.assertNotIn(self.pem.splitlines()[1], result.stderr)


if __name__ == "__main__":
    unittest.main()
