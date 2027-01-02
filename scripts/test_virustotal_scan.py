import hashlib
import io
import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import virustotal_scan as scan


class BadgeTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.addCleanup(os.chdir, os.getcwd())
        os.chdir(folder.name)
        Path('docs').mkdir()
        for name in ('README.md', 'README_EN.md'):
            Path(name).write_text('    <a href="https://www.virustotal.com/gui/file/old">old</a>\n')
        self.stats = dict(malicious=0, suspicious=0, undetected=62, harmless=1, timeout=5)
        self.digest = hashlib.sha256(b'apk').hexdigest()

    def test_pending_and_verdicts(self):
        scan.render('v1', self.digest)
        self.assertIn('Pending', Path('README.md').read_text(encoding='utf8'))
        self.stats.update(malicious=2, suspicious=1)
        scan.render('v1', self.digest, dict(last_analysis_stats=self.stats, last_analysis_date=1))
        for name in ('README.md', 'README_EN.md'):
            text = Path(name).read_text(encoding='utf8')
            self.assertIn('DETECTED', text)
            self.assertIn(self.digest, text)
            self.assertNotIn('SAFE', text)

    def test_suspicious_only(self):
        self.stats['suspicious'] = 1
        scan.render('v1', self.digest, dict(last_analysis_stats=self.stats, last_analysis_date=1))
        self.assertIn('SUSPICIOUS', Path('README.md').read_text(encoding='utf8'))

    def test_no_results(self):
        with self.assertRaises(ValueError):
            scan.counts(dict(malicious=0, suspicious=0, undetected=0, harmless=0))

    @patch.dict(os.environ, RESCAN='false')
    @patch.object(scan, 'upload')
    @patch.object(scan, 'vt')
    @patch.object(scan, 'urlopen')
    @patch.object(scan, 'latest')
    def test_existing_report_and_tampered_download(self, latest, get, vt, upload):
        latest.return_value = ('v1', dict(size=3, digest='sha256:' + self.digest,
                                           browser_download_url='test'))
        get.side_effect = [io.BytesIO(b'bad'), io.BytesIO(b'apk')]
        with self.assertRaises(ValueError):
            scan.main()
        vt.assert_not_called()
        vt.return_value = dict(id=self.digest, attributes=dict(
            last_analysis_stats=self.stats, last_analysis_date=1))
        scan.main()
        upload.assert_not_called()
        self.assertEqual(json.loads(scan.STATE.read_text())['status'], 'completed')
        self.assertIn('VirusTotal-SAFE-', Path('README.md').read_text(encoding='utf8'))
