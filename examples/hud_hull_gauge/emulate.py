"""Run HullGauge on x3kc's VM emulator: no game needed.

    python emulate.py <x3kc folder> <built x3story.obj>

Checks that the gauge creates its scene once, draws "Hull N%" for a fake player ship, redraws only when the value
changes or REDRAW_MS has passed, and forgets its handles on Reset.
"""
import sys

sys.path.insert(0, sys.argv[1])
from x3kc import kcobj, kcvm  # noqa: E402

vm = kcvm.VM(kcobj.load(sys.argv[2]))
vm.load_names("auto:x3story")  # global and field names (gPlayerShip)
calls = []


def native(name, answer=0):
    def fn(vm_, task, args):
        calls.append(name)
        return answer
    vm.natives[name] = fn


for name, answer in (("B3D_SceneAlloc", 11), ("B3D_CameraAlloc", 12), ("B3D_InstAlloc", 13),
                     ("B3D_ScreenGetWidth", 1920), ("B3D_TexTextWidth", 60), ("SE_ObjectExists", 1)):
    native(name, answer)
for name in ("B3D_TexRectFill", "B3D_TexTextBlock", "B3D_InstSetPos"):
    native(name)

hull = [800]
vm.overrides["GetHull"] = lambda vm_, task, obj, args: hull[0]
vm.overrides["GetMaxHull"] = lambda vm_, task, obj, args: 1000
ship = vm.new(2004)  # any Ship object stands for the player ship
vm.set(0, "gPlayerShip", ship)

GAUGE = 9500
vm.call(GAUGE, "Vbi")  # first frame: creates the scene, draws nothing
assert calls.count("B3D_SceneAlloc") == 1 and "B3D_TexTextBlock" not in calls, calls
vm.call(GAUGE, "Vbi")  # second frame: draws "Hull 80%"
assert calls.count("B3D_TexTextBlock") == 1, calls
vm.call(GAUGE, "Vbi")  # same value, same real time: no redraw
assert calls.count("B3D_TexTextBlock") == 1, calls
hull[0] = 400
vm.call(GAUGE, "Vbi")  # the value changed: redraw
assert calls.count("B3D_TexTextBlock") == 2, calls
texts = [args[1] for name, args in vm.calls if name == "B3D_TexTextBlock"]
assert texts == ["Hull 80%", "Hull 40%"], texts
vm.call(GAUGE, "Reset")
vm.call(GAUGE, "Vbi")  # after a load: a new scene
assert calls.count("B3D_SceneAlloc") == 2, calls
print("HullGauge: ok")
