#!/bin/bash
set -eu
cd "$(dirname "$0")"
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
/usr/bin/python3 - <<'PY'
import ctypes as c, pathlib
p=pathlib.Path("/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-61a9/DisplayProductID-300c")
print('小米型号覆盖文件存在',p.is_file())
cg=c.CDLL('/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics')
cf=c.CDLL('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation')
P=c.c_void_p
U=c.c_uint32
L=c.c_long
def fn(lib,name,ret,*args):
    f=getattr(lib,name);f.argtypes=list(args);f.restype=ret;return f
key=P.in_dll(cg,'kCGDisplayShowDuplicateLowResolutionModes')
true=P.in_dll(cf,'kCFBooleanTrue')
options=fn(cf,'CFDictionaryCreate',P,P,c.POINTER(P),c.POINTER(P),L,P,P)(None,c.byref(key),c.byref(true),1,None,None)
count=U()
ids=(U*16)()
assert fn(cg,'CGGetActiveDisplayList',c.c_int,U,c.POINTER(U),c.POINTER(U))(16,ids,c.byref(count))==0
screens=[d for d in ids[:count.value] if (fn(cg,'CGDisplayVendorNumber',U,U)(d),fn(cg,'CGDisplayModelNumber',U,U)(d))==(0x61a9,0x300c)]
if len(screens)!=1: raise SystemExit('没有唯一匹配的小米显示器，请先检查连接。')
screen=screens[0]
def info(m):
    if not m: raise SystemExit('未取得显示模式')
    return tuple(fn(cg,'CGDisplayModeGet'+name,c.c_size_t,P)(m) for name in ('Width','Height','PixelWidth','PixelHeight'))+(round(fn(cg,'CGDisplayModeGetRefreshRate',c.c_double,P)(m),2),bool(fn(cg,'CGDisplayModeIsUsableForDesktopGUI',c.c_bool,P)(m)))
cur=info(fn(cg,'CGDisplayCopyDisplayMode',P,U)(screen))
arr=fn(cg,'CGDisplayCopyAllDisplayModes',P,U,P)(screen,options)
assert arr
modes=[info(fn(cf,'CFArrayGetValueAtIndex',P,P,L)(arr,i)) for i in range(fn(cf,'CFArrayGetCount',L,P)(arr))]
print('小米当前桌面 %d × %d，渲染 %d × %d，刷新率 %g Hz。'%cur[:5])
print('当前 3840 × 2160 HiDPI 已启用。' if cur[:4]==(3840,2160,7680,4320) else '当前没有使用 3840 × 2160 HiDPI。')
available=sorted({m[4] for m in modes if m[:4]==(3840,2160,7680,4320) and m[5]})
print('系统提供 3840 × 2160 HiDPI 的刷新率（Hz）',available if available else '当前没有可用档位')
normal=sorted({m[4] for m in modes if m[:4]==(3840,2160,3840,2160) and m[5]})
print('系统提供 3840 × 2160 普通模式的刷新率（Hz）',normal)
print('本工具只查询，不会切换分辨率。')
PY
