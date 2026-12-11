"""Run only in a disposable container: tests create private /etc/docker fixtures."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SANDBOX = os.environ.get('CATIXBOT_SETUP_TEST_SANDBOX') == '1' and Path('/.dockerenv').exists()


@unittest.skipUnless(SANDBOX and os.geteuid() == 0, 'requires an isolated root test container')
class SetupTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.bin = Path(self.temp.name)
        self.log = self.bin/'calls'
        self.daemon = Path('/etc/docker/daemon.json')
        self.daemon.parent.mkdir(exist_ok=True)
        self.daemon.unlink(missing_ok=True)
        Path('/run/systemd/system').mkdir(parents=True, exist_ok=True)
        scripts = {
            'docker': 'echo docker',
            'dockerd': 'exit 0',
            'systemctl': '''echo "systemctl $*" >> "$TEST_LOG"
case "$1" in
 cat) printf '[Service]\\nExecStart=/usr/bin/dockerd -H fd://\\n';;
 is-active) [ "${TEST_ACTIVE:-1}" = 1 ];;
 enable) exit 0;;
 *) echo 'Unexpected service change' >&2; exit 99;;
esac''',
            'ss': 'exit 0',
            'id': '''if [ "$1" = -nG ]; then echo "${TEST_GROUPS:-catix docker}"; else exec /usr/bin/id "$@"; fi''',
            'getent': '''if [ "$1" = group ] && [ "$2" = docker ]; then echo 'docker:x:999:'; else exec /usr/bin/getent "$@"; fi''',
        }
        for name in ('apt-get', 'usermod', 'groupadd'):
            scripts[name] = 'echo "Unexpected host change: $0" >&2; exit 99'
        for name, script in scripts.items():
            path = self.bin/name
            path.write_text('#!/bin/sh\n'+script+'\n')
            path.chmod(0o755)

    def run_setup(self, check=True, **extra):
        args = ['bash', str(ROOT/'setup.sh'), '--user', 'catix']
        if check:
            args.append('--check')
        env = dict(os.environ, PATH=str(self.bin)+':'+os.environ['PATH'], TEST_LOG=str(self.log), **extra)
        return subprocess.run(args, env=env, capture_output=True, text=True)

    def test_check_does_not_create_settings_or_enable_services(self):
        result = self.run_setup()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse(self.daemon.exists())
        self.assertNotIn('enable', self.log.read_text())

    def test_custom_daemon_settings_are_preserved(self):
        contents = '{"data-root":"/custom/data","log-driver":"local"}\n'
        self.daemon.write_text(contents)
        result = self.run_setup(check=False)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.daemon.read_text(), contents)
        self.assertNotIn('restart', self.log.read_text())

    def test_tcp_configuration_is_reported_without_migration(self):
        contents = '{"hosts":["unix:///var/run/docker.sock","tcp://0.0.0.0:2375"]}'
        self.daemon.write_text(contents)
        result = self.run_setup(check=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('2375', result.stderr)
        self.assertEqual(self.daemon.read_text(), contents)
        self.assertFalse(Path(str(self.daemon)+'.before-catixbot').exists())
        self.assertNotIn('enable', self.log.read_text())

    def test_invalid_json_does_not_get_overwritten(self):
        self.daemon.write_text('{broken')
        result = self.run_setup()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.daemon.read_text(), '{broken')

    def test_inactive_service_reports_failure(self):
        result = self.run_setup(TEST_ACTIVE='0')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Docker is not running', result.stderr)

    def test_check_does_not_add_missing_group_membership(self):
        result = self.run_setup(TEST_GROUPS='catix')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('not a member', result.stderr)


if __name__ == '__main__':
    unittest.main()
