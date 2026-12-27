import http.client
import os
from pathlib import Path
import socket
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "package/app/server"))
import config
import dufs


class DirectTests(unittest.TestCase):
    def test_defaults_and_validation(self):
        cfg = config.default_config()
        self.assertFalse(cfg["direct_enabled"])
        self.assertEqual(cfg["direct_port"], 5050)
        for port in (0, 1023, 65536, 5050.1, "5050", True):
            with self.assertRaises(config.ConfigError):
                config.normalize(dict(cfg, direct_port=port))
        with self.assertRaises(config.ConfigError):
            config.normalize(dict(cfg, direct_enabled=True))
        write_cfg = config.normalize(dict(cfg, mode="write", allow_symlink=True))
        argv = config.dufs_argv(write_cfg, "/tmp", "/tmp/files.sock", "/app/dufsplus/files", "/tmp/dufs.log")
        self.assertIn("--external-symlinks", argv)
        self.assertNotIn("--allow-symlink", argv)

    @unittest.skipUnless(os.getenv("DUFS_BIN"), "set DUFS_BIN to a local dufs binary")
    def test_lifecycle(self):
        with tempfile.TemporaryDirectory(dir="/tmp") as tmp:
            root = Path(tmp) / "public"
            root.mkdir()
            (root / "index.html").write_text("hello")
            path = tmp + "/files.sock"
            prefix = "/app/dufsplus/files"
            log = tmp + "/dufs.log"
            service = dufs.FileServices(os.path.abspath(os.environ["DUFS_BIN"]),
                                        path, prefix, log, tmp + "/err.log")
            self.addCleanup(service.stop)
            with socket.socket() as sock:
                sock.bind(("127.0.0.1", 0))
                port = sock.getsockname()[1]
            cfg = dict(config.default_config(str(root)), direct_port=port, mode="write")

            def apply():
                config.normalize(cfg)
                args = config.dufs_argv(cfg, str(root), path, prefix, log)
                service.restart(cfg, str(root), args)

            def request(method="GET", url="/"):
                conn = http.client.HTTPConnection("127.0.0.1", port, timeout=3)
                try:
                    conn.request(method, url, body=b"")
                    res = conn.getresponse()
                    return res.status, res.read()
                finally:
                    conn.close()

            apply()
            self.assertFalse(service.direct.running())
            cfg.update(direct_enabled=True, direct_anonymous=True)
            apply()
            self.assertEqual(dufs.unix_request(path, "GET", prefix + "/")[2], b"hello")
            self.assertEqual(request(), (200, b"hello"))
            self.assertEqual(request(url="/app/dufsplus/api/state")[0], 404)
            self.assertGreaterEqual(request("PUT", "/file")[0], 400)
            cfg.update(direct_anonymous=False, auth_enabled=True,
                       auth_user="reader", auth_password="example")
            apply()
            self.assertEqual(request()[0], 401)
            cfg.update(direct_enabled=False)
            apply()
            with self.assertRaises(ConnectionRefusedError):
                request()
            with socket.socket() as busy:
                busy.bind(("127.0.0.1", 0))
                busy.listen()
                cfg.update(direct_enabled=True, direct_port=busy.getsockname()[1])
                with self.assertRaisesRegex(RuntimeError, "独立端口"):
                    apply()
                self.assertTrue(service.running())
            service.stop_by_user()
            self.assertFalse(service.direct.running())
            self.assertFalse(service.running())
