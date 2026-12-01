"""Regression checks for upgrades of the original flat install and a ROS-only robot."""
import importlib.machinery
import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
loader = importlib.machinery.SourceFileLoader("robot_dev", str(ROOT / "dev"))
spec = importlib.util.spec_from_loader(loader.name, loader)
dev = importlib.util.module_from_spec(spec)
loader.exec_module(dev)


class DeploymentTest(unittest.TestCase):
    def test_update_preserves_workspace_and_legacy_entry(self):
        with tempfile.TemporaryDirectory() as tmp:
            prefix = Path(tmp) / "tools with spaces"
            home = prefix / "work/.home"
            home.mkdir(parents=True)
            (prefix / "dev").write_text("old launcher")
            (home / ".bashrc").write_text("my settings")
            (home / ".bash_history").write_text("ros2 topic list")
            install = [str(ROOT / "install.sh"), "--prefix", str(prefix)]
            for _ in range(2):
                subprocess.run(install, check=True, capture_output=True)
                subprocess.run([str(prefix / "dev"), "--help"], check=True, capture_output=True)
            self.assertEqual((home / ".bashrc").read_text(), "my settings")
            self.assertEqual((home / ".bash_history").read_text(), "ros2 topic list")
            backups = list((prefix / ".devtools/backups").glob("*/dev"))
            self.assertEqual([b.read_text() for b in backups], ["old launcher"])
            self.assertEqual(len(list((prefix / ".devtools/releases").iterdir())), 1)

    def test_ros_needs_only_sdk_and_preserves_script_arguments(self):
        with tempfile.TemporaryDirectory() as tmp:
            config = Path(tmp) / "config"
            config.mkdir()
            (config / "sdk").mkdir()
            for name in ("cyclonedds.xml", "config-paths.json"):
                (config / name).touch()
            (config / "robot.env").write_text("ROS_DOMAIN_ID=5\nROBOT_ID=7\nUNRELATED_SECRET=unrelated-value\n")
            workspace = Path(tmp) / "work with spaces"
            env = {"ROBOT_DEV_CONFIG_DIR": str(config), "ROBOT_DEV_SDK_IMAGE": "test-sdk",
                   "ROBOT_DEV_WORKSPACE": str(workspace)}
            args = dev.argparse.Namespace(mode="ros", base_python=False, command=["python", "my script.py", "x y"])
            with patch.dict(os.environ, env), patch.object(dev, "inspect", return_value={"Id": "sha256:abc"}) as inspect:
                cmd = dev.command(args)
            inspect.assert_called_once_with("image", "test-sdk")
            self.assertEqual(cmd[-3:], args.command)
            self.assertIn("ROS_DOMAIN_ID=5", cmd)
            self.assertNotIn("unrelated-value", " ".join(cmd))
            self.assertNotIn("--device", cmd)
            self.assertIn(f"type=bind,src={workspace},dst=/work", cmd)
            writable = [s for s in cmd if s.startswith("type=bind") and not s.endswith(",readonly")]
            self.assertEqual(writable, [f"type=bind,src={workspace},dst=/work"])


if __name__ == "__main__":
    unittest.main()
