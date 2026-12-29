"""Isolated GitHub production signer. Run with python3 -IS on a Linux runner.

Only the canonical, unsigned JSON crosses over from the validator. No imports
from the checkout, no shell, no decrypted key file and no caller-defined URLs.
"""
import base64
import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile

# Ed25519 SubjectPublicKeyInfo. Never take the trust anchor from an artifact.
TRUSTED_SPKI = base64.b64decode("MCowBQYDK2VwAyEAVR510orwBTEp5h2IeUefMGeXUqjqi0LssAnFqtnkbEQ=")
MAX_BYTES = 1024 * 1024
OPENSSL = "/usr/bin/openssl"


def checked_payload(path, expected_digest):
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode) or not 0 < info.st_size <= MAX_BYTES:
        raise ValueError("Invalid candidate file")
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected_digest:
        raise ValueError("Candidate digest mismatch")
    value = json.loads(raw)
    if (type(value) is not dict or set(value) != {"format", "revision", "mods"}
            or type(value["format"]) is not int or value["format"] != 1
            or type(value["revision"]) is not int or not 0 < value["revision"] < 2**31
            or not isinstance(value["mods"], list) or not 1 <= len(value["mods"]) <= 500):
        raise ValueError("Expected an unsigned catalog")
    payload = json.dumps(value, ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode()
    if raw != payload + b"\n" or len(raw) + len(b',"signature":""') + 88 > MAX_BYTES:
        raise ValueError("Expected canonical catalog within signed size limit")
    return payload


def sign(payload, pem, password):
    # GitHub's editor accepts a complete multi-line encrypted PKCS#8 PEM.
    pem = pem.strip().replace(b"\r", b"")
    if (not pem.startswith(b"-----BEGIN ENCRYPTED PRIVATE KEY-----\n")
            or not pem.endswith(b"\n-----END ENCRYPTED PRIVATE KEY-----")
            or pem.count(b"-----BEGIN ") != 1 or len(pem) > 4096
            or not 0 < len(password) < 1024 or any(c in password for c in b"\x00\r\n")):
        raise ValueError("Expected encrypted PKCS#8 PEM and a single-line password")
    with tempfile.TemporaryDirectory() as temporary:
        data = Path(temporary) / "payload"
        data.write_bytes(payload)
        # The two inputs travel over independent anonymous pipes. Neither is
        # put into the process arguments, inherited environment, or filesystem.
        reader, writer = os.pipe()
        try:
            with os.fdopen(writer, "wb") as pipe:
                pipe.write(password + b"\n")
            result = subprocess.run(
                [OPENSSL, "pkeyutl", "-sign", "-rawin", "-inkey", "/dev/stdin",
                 "-passin", f"fd:{reader}", "-in", data],
                pass_fds=(reader,), input=pem + b"\n", env={}, capture_output=True,
                check=True, timeout=15)
        finally:
            os.close(reader)
        if len(result.stdout) != 64:
            raise ValueError("Invalid signature size")
        signature = Path(temporary) / "signature"
        signature.write_bytes(result.stdout)
        subprocess.run(
            [OPENSSL, "pkeyutl", "-verify", "-rawin", "-pubin", "-keyform", "DER",
             "-inkey", "/dev/stdin", "-in", data, "-sigfile", signature],
            input=TRUSTED_SPKI, env={}, capture_output=True, check=True, timeout=15)
        return base64.b64encode(result.stdout).decode("ascii")


def main():
    os.umask(0o077)
    pem = os.environb.pop(b"MOD_SIGNING_KEY_PEM", b"")
    password = os.environb.pop(b"MOD_SIGNING_KEY_PASSWORD", b"")
    if not pem or not password:
        raise SystemExit("Missing MOD_SIGNING_KEY_PEM or MOD_SIGNING_KEY_PASSWORD in production.")
    try:
        payload = checked_payload(Path(sys.argv[1]), sys.argv[2])
    except (OSError, ValueError, IndexError, RecursionError):
        raise SystemExit("Rejected signing input. Check the validated catalog and digest.") from None
    try:
        signature = sign(payload, pem, password)
    except (OSError, ValueError, subprocess.SubprocessError):
        raise SystemExit("Signing failed. Check the encrypted PEM, password and pinned review key.") from None
    # Write only the verified public signature, never subprocess output.
    with open(os.environ["GITHUB_OUTPUT"], "a", encoding="ascii") as output:
        output.write(f"signature={signature}\n")
    print("Verified Ed25519 signature against the official client key.")


if __name__ == "__main__":
    main()
