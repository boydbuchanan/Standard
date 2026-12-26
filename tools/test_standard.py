"""Runs Standard/Core.lua in a real Lua 5.1 with a small stand-in for the game, and checks it behaves.

Run from the project folder:  python tools/test_standard.py
The only game interface in the stand-in is UIParent's scale. There are no action bars or other game
frames, so touching one fails here. The stand-in cannot detect taint; only the game can.
"""
import sys
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parent.parent
source = (root / "Standard" / "Core.lua").read_text(encoding="utf-8")

STUBS = r"""
printed = {}
function print(...) printed[#printed + 1] = table.concat({...}, " ") end
function geterrorhandler() return function(err) printed[#printed + 1] = "ERRORHANDLER: " .. tostring(err) end end

inCombat = false
function InCombatLockdown() return inCombat end

scale, sets, combatSets = 0.64, 0, 0
UIParent = {}
function UIParent:GetScale() return scale end
function UIParent:SetScale(s)
    sets = sets + 1
    if inCombat then combatSets = combatSets + 1 end
    scale = s
end

C_Timer = { After = function(_, fn) fn() end }

frames = {}
function CreateFrame()
    local f = { events = {}, scripts = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    frames[#frames + 1] = f
    return f
end

SlashCmdList = {}
"""

failures = []


def check(label, condition):
    print(("pass  " if condition else "FAIL  ") + label)
    if not condition:
        failures.append(label)


def near(a, b):
    return abs(a - b) < 1e-6


def said(g, text):
    return any(text in str(p) for p in g.printed.values())


def load_addon(saved=None):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUBS)
    g = lua.globals()
    if saved is not None:
        g.StandardDB = lua.table_from(saved)
    g.loadstring(source, "Core.lua")("Standard")

    def fire(event, name=None):
        frame = g.frames[1]
        if frame.events[event]:
            frame.scripts.OnEvent(frame, event, name)

    fire("ADDON_LOADED", "Standard")
    fire("PLAYER_ENTERING_WORLD")
    return lua, g, fire


lua, g, fire = load_addon()
std = g.Standard
slash = g.SlashCmdList["STANDARD"]
check("starts at 100% and changes nothing", std.GetSize() == 1 and g.sets == 0)

slash("size 120")
check("/std size enlarges the interface", near(g.scale, 0.64 * 1.2) and g.StandardDB.size == 1.2)
slash("size 120")
fire("UI_SCALE_CHANGED")
fire("PLAYER_ENTERING_WORLD")
check("repeating does not stack the size", near(g.scale, 0.64 * 1.2) and g.sets == 1)
check("goes from 80% to 150%",
      [std.SetSize(v) for v in (0.7, 0.8, 1.5, 1.6)] == [False, True, True, False])
std.SetSize(1.0)
check("a step of a tenth is kept exact", std.SetSize(1.0 - 0.1) and std.GetSize() == 0.9)
std.SetSize(1.0)
check("100% puts your own scale back", near(g.scale, 0.64))
check("bars start as All", std.GetView() == "all")
slash("active")
check("All and Active by themselves", std.GetView() == "active" and std.GetSize() == 1)
slash("all")
check("drawn as Pads to start with", std.GetKind() == "pads")
check("Pads or Bars can be chosen, and nothing else",
      std.SetKind("bars") and std.GetKind() == "bars" and std.SetKind("rings") is False and std.GetKind() == "bars")
slash("pads")
check("/std pads goes back", std.GetKind() == "pads")

slash("size 110%")
slash("size 9")
slash("size abc")
check("silly sizes rejected", near(g.scale, 0.64 * 1.1) and g.StandardDB.size == 1.1)

g.scale = 0.9
fire("UI_SCALE_CHANGED")
check("if the game changes the scale, the size builds on the new one", near(g.scale, 0.9 * 1.1))
slash("size 100")
check("and 100% returns to it", near(g.scale, 0.9))

g.inCombat = True
slash("size 130")
check("no resize during combat", near(g.scale, 0.9) and g.combatSets == 0)
check("says it will wait", said(g, "after combat"))
g.inCombat = False
fire("PLAYER_REGEN_ENABLED")
check("resizes when combat ends", near(g.scale, 0.9 * 1.3))

lua, g, fire = load_addon({"mode": "big", "bigSize": 1.2, "compactSize": 0.9, "sizes": 2, "view": "active",
                           "barScale": 1.3, "combatMode": "compact", "extra": 1})
db = g.StandardDB
check("Big's size carries over if Big was in use",
      near(g.scale, 0.64 * 1.2) and db.size == 1.2 and db.mode is None and db.bigSize is None)
check("drops old settings, keeps unknown ones", db.barScale is None and db.combatMode is None and db.extra == 1)
check("and the view is kept", db.view == "active")
lua, g, fire = load_addon({"mode": "compact", "bigSize": 1.5, "compactSize": 0.9, "sizes": 2})
check("else Compact's", near(g.scale, 0.64 * 0.9) and g.StandardDB.size == 0.9)

code = [line.split("--")[0] for line in source.splitlines()]
for word in ("CreateAnimationGroup", "MainActionBar", "MultiBar", "PetActionBar", "StanceBar"):
    check("code never mentions " + word, all(word not in line for line in code))
check("the only SetScale call is on UIParent",
      [line.strip() for line in code if "SetScale" in line] == ["UIParent:SetScale(target)"])

print()
if failures:
    print(f"{len(failures)} FAILED")
    sys.exit(1)
print("all passed")
