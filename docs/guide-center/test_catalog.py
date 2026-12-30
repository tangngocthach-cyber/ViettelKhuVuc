import json, re, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parent
class CatalogTest(unittest.TestCase):
    def test_catalog(self):
        c=json.loads((ROOT/'catalog.json').read_text())
        self.assertRegex(c['version'],r'^\d+\.\d+\.\d+$')
        self.assertEqual(len(c['entries']),len({e['id'] for e in c['entries']}))
        for e in c['entries']:
            self.assertTrue(e['url'].startswith('https://viettelkhuvuc.com/'))
            self.assertGreaterEqual(len(e['steps']),2)
    def test_installers(self):
        m=json.loads((ROOT/'installers.json').read_text())
        for f in m['android_thach']:
            self.assertRegex(f['sha256'],r'^[a-f0-9]{64}$')
            self.assertTrue(f['url'].startswith('https://'))
        self.assertEqual(len(m['pro']),3)
        self.assertEqual(len(m['missing']),2)
if __name__=='__main__': unittest.main()
