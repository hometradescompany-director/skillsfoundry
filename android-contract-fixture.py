#!/usr/bin/env python3
"""Private contract fixture, not an Android app, library or upstream patch."""
import hashlib
import subprocess
import tempfile
import unittest
from dataclasses import dataclass, replace
from pathlib import Path

@dataclass(frozen=True)
class Entry:
    kind: str
    shell: str
    text: str
    digest: str

def capture(text, kind="Evidence", shell="none"):
    if not isinstance(text, str) or not text.strip() or len(text) > 65536:
        raise ValueError("invalid text")
    if any(ord(c) < 32 and c not in "\r\n\t" or 127 <= ord(c) <= 159 for c in text):
        raise ValueError("terminal control characters")
    if (kind, shell) not in (("Evidence", "none"), ("Command", "sh")):
        raise ValueError("explicit kind/shell mismatch")
    if kind == "Command" and any(c in text for c in "\r\n\t"):
        raise ValueError("command must be one line")
    # UTF-8 exact bytes; hashes are identity checks, not signatures.
    digest = hashlib.sha256(f"spellbook-entry/v1\n{kind}\n{shell}\n{text}".encode()).hexdigest()
    return Entry(kind, shell, text, digest)

def copy_only(entry, *, as_kind, writer, preview=False):
    if as_kind != entry.kind or capture(entry.text, entry.kind, entry.shell) != entry:
        raise ValueError("copy kind or integrity mismatch")
    if preview:
        return None
    writer(entry.text.encode("utf-8"))
    return {"sha256": entry.digest, "kind": entry.kind, "executed": False}

class Fixture(unittest.TestCase):
    def setUp(self):
        self.writes = []
        self.e = capture("copilot: command not found\n")
        self.c = capture("printf '%s' 'hello'", "Command", "sh")

    def test_default_evidence(self):
        self.assertEqual((self.e.kind, self.e.shell), ("Evidence", "none"))
    def test_explicit_shell(self):
        self.assertEqual((self.c.kind, self.c.shell), ("Command", "sh"))
    def test_shell_missing(self):
        with self.assertRaises(ValueError): capture("pwd", "Command")
    def test_type_mismatch(self):
        with self.assertRaises(ValueError): copy_only(self.e, as_kind="Command", writer=self.writes.append)
        self.assertEqual(self.writes, [])
    def test_multiline_command_refused(self):
        with self.assertRaises(ValueError): capture("pwd\nls", "Command", "sh")
    def test_control_refused(self):
        with self.assertRaises(ValueError): capture("x\x1by")
    def test_blank_refused(self):
        with self.assertRaises(ValueError): capture(" ")
    def test_preview_no_write(self):
        self.assertIsNone(copy_only(self.c, as_kind="Command", writer=self.writes.append, preview=True))
        self.assertEqual(self.writes, [])
    def test_tampered_refused(self):
        with self.assertRaises(ValueError): copy_only(replace(self.c, text="pwd"), as_kind="Command", writer=self.writes.append)
        self.assertEqual(self.writes, [])
    def test_distinct_kind_digest(self):
        self.assertNotEqual(capture(self.c.text).digest, self.c.digest)
    def test_literal_command(self):
        e = capture("$(printf 'not executed')", "Command", "sh")
        r = copy_only(e, as_kind="Command", writer=self.writes.append)
        self.assertEqual(self.writes, [e.text.encode()])
        self.assertFalse(r["executed"])
    def test_evidence_byte_exact(self):
        e = capture("line 1\ncaf\u00e9\n\n")
        r = copy_only(e, as_kind="Evidence", writer=self.writes.append)
        self.assertEqual(self.writes, [e.text.encode()])
        self.assertEqual(r["sha256"], e.digest)
    def test_fixed_argv_stdin_transport(self):
        # Substitute a mock receiver for termux-clipboard-set; no Android APIs.
        # The documented Termux clipboard-set CLI accepts raw stdin with no args.
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "received"
            def receiver(data):
                with p.open("wb") as sink:
                    subprocess.run(["cat"], input=data, stdout=sink, check=True)
            e = capture("$(printf 'literal')\n\n")
            copy_only(e, as_kind="Evidence", writer=receiver)
            self.assertEqual(p.read_bytes(), e.text.encode())
    def test_writer_failure_no_receipt(self):
        def fail(_): raise OSError("clipboard unavailable")
        with self.assertRaises(OSError): copy_only(self.c, as_kind="Command", writer=fail)

if __name__ == "__main__":
    unittest.main(verbosity=2)
