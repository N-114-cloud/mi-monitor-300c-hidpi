"""Exercise the installed generator in an isolated directory. Never run the privileged install."""
import os, pathlib, plistlib, struct, subprocess, sys, tempfile, unittest

source=pathlib.Path(sys.argv.pop(1)).resolve()
original=pathlib.Path(sys.argv.pop(1)).resolve()
from legacy_delta import transform
if transform(original.read_bytes()) != source.read_bytes():
    raise SystemExit('Unexpected test input')
def render(src=source, text="7\n3840x2160\n", vid=0x61a9, pid=0x300c, silicon='true'):
    code,sep,end=src.read_text().rpartition('\nstart')
    if not sep or end.strip(): raise ValueError('unknown entry point')
    with tempfile.TemporaryDirectory() as p:
        cwd=pathlib.Path(p)
        (cwd/'tmp').mkdir()
        script=cwd/'test.sh'
        script.write_text(code+'''
currentDir="$PWD"
Vid=$1; Pid=$2; VendorID=$3; ProductID=$4; is_applesilicon=$5
choose_icon() { mkdir -p "$PWD/tmp/DisplayVendorID-$Vid"; }
sudo() {
  case "$*" in
    "mkdir -p $PWD/tmp/DisplayVendorID-$Vid") mkdir -p "$PWD/tmp/DisplayVendorID-$Vid" ;;
    "chmod -R 777 $PWD/tmp/") chmod -R u+rwX "$PWD/tmp" ;;
    *) echo "unexpected privileged call" >&2; exit 100 ;;
  esac
}
end() { /usr/bin/plutil -lint "$dpiFile" >/dev/null || exit 101; cp "$dpiFile" "$PWD/result"; }
enable_hidpi
''')
        r=subprocess.run(['/bin/bash',str(script),format(vid,'x'),format(pid,'x'),str(vid),str(pid),silicon],
                         input=text,text=True,env={'HOME':p,'PATH':'/usr/bin:/bin:/usr/sbin:/sbin','LANG':'C'},
                         capture_output=True,timeout=15,cwd=p)
        if r.returncode: raise ValueError(r.stderr or r.stdout[-180:])
        return (cwd/'result').read_bytes()

class TestManual(unittest.TestCase):
    def test_keep_native_default(self):
        self.assertNotIn('target-default-ppmm',plistlib.loads(render()).keys())
    def test_only_explicit_modes(self):
        for text,expected in [('3840x2160',[(7680,4320)]*2),('2560x1440 2304x1296',[(5120,2880)]*2+[(4608,2592)]*2)]:
            with self.subTest(text=text):
                d=plistlib.loads(render(text='7\n'+text+'\n'))
                self.assertEqual((d['DisplayVendorID'],d['DisplayProductID']),(25001,12300))
                self.assertNotIn('IODisplayEDID',d)
                self.assertEqual([struct.unpack('>II',x[:8]) for x in d['scale-resolutions']],expected)
    def test_reject_empty_or_bad_mi_manual_entry(self):
        for value in ('','invalid','2560x1440 0x0'):
            with self.subTest(value=value):
                with self.assertRaises(ValueError):render(text='7\n'+value+'\n')
    def test_unrelated_paths_unchanged(self):
        for args in [dict(vid=0x3092,pid=0xd014),dict(silicon='false'),dict(text='4\n')]:
            with self.subTest(args=args):self.assertEqual(render(**args),render(original,**args))
    def test_reject_unrecognized_input(self):
        with self.assertRaises(ValueError):
            transform(b"unrecognized")

if __name__=='__main__':unittest.main()
