"""Install an isolated historical ONNX test overlay, never emit a wheel or release artifact."""
import hashlib
import json
import sys
import sysconfig
import tomllib
import zipfile
from pathlib import Path, PurePosixPath

root=Path(sys.argv[1])
site=Path(sysconfig.get_path("purelib"))
assert site.is_relative_to(Path(sys.prefix)) and sys.prefix != sys.base_prefix
wheel,=root.joinpath("official").glob("*.whl")
lock=tomllib.loads(Path("backend/uv.lock").read_text())
entry=next(p for p in lock["package"] if p["name"]=="onnxruntime" and p["version"]=="1.22.1")
assert any(w.get("hash")=="sha256:"+hashlib.sha256(wheel.read_bytes()).hexdigest() for w in entry["wheels"])
mapping={
 "libonnxruntime.so.1.22.1":("libonnxruntime.so.1.22.1","7c37abe9df86debe1fbc3a801aa30a316fbcc54b3a3653889147b3b13917f7b5"),
 "libonnxruntime_providers_shared.so":("libonnxruntime_providers_shared.so","7d1cdbb027cb076dbdd0c3d9369602010f28ed7e0fee1c7c6b1b2e8adf3977f6"),
 "onnxruntime_pybind11_state.cpython-311-aarch64-linux-gnu.so":("onnxruntime_pybind11_state.so","07aa6f1b6ace1416f973ba6fbc7e0725435424cb309d61f8e08282675f7d709d"),
}
with zipfile.ZipFile(wheel) as z:
    native=set()
    for item in z.infolist():
        p=PurePosixPath(item.filename)
        assert not p.is_absolute() and ".." not in p.parts
        if item.is_dir(): continue
        assert p.parts[0] in ("onnxruntime","onnxruntime-1.22.1.dist-info"),p
        target=site.joinpath(*p.parts)
        assert not target.exists(),target
        target.parent.mkdir(parents=True,exist_ok=True)
        if ".so" in p.name:
            assert str(p.parent)=="onnxruntime/capi" and p.name in mapping,p
            name,digest=mapping[p.name]
            data=(root/"native"/name).read_bytes()
            assert hashlib.sha256(data).hexdigest()==digest
            native.add(p.name)
        else:
            data=z.read(item)
        target.write_bytes(data)
    assert native==set(mapping),native
from onnxruntime.capi import _pybind_state
import onnxruntime as ort
assert ort.__version__==_pybind_state.get_version_string()=="1.22.1"
assert "89746dc" in _pybind_state.get_build_info()
print(json.dumps({"scope":"diagnostic-only historical binary overlay; original wheel RECORD does not describe substituted ELF bytes","release_ready":False,"build_info":_pybind_state.get_build_info(),"native_mapping":mapping},indent=2))
