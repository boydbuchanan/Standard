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
check("starts compact and changes nothing", std.GetMode() == "compact" and g.sets == 0)

slash("big")
check("/std big enlarges the interface", near(g.scale, 0.64 * 1.5) and g.StandardDB.mode == "big")
slash("big")
fire("UI_SCALE_CHANGED")
fire("PLAYER_ENTERING_WORLD")
check("repeating does not stack the size", near(g.scale, 0.64 * 1.5) and g.sets == 1)
slash("compact")
check("/std compact puts your own scale back", near(g.scale, 0.64))
check("sizes start at 100% and 150%", (std.GetSize("compact"), std.GetSize("big")) == (1, 1.5))
check("compact goes from 80% to 110%",
      [std.SetSize("compact", v) for v in (0.7, 0.8, 1.1, 1.2)] == [False, True, True, False])
check("and has its own size", near(g.scale, 0.64 * 1.1))
check("big goes from 110% to 150%",
      [std.SetSize("big", v) for v in (1.0, 1.1, 1.5, 1.6)] == [False, True, True, False])
std.SetSize("compact", 1.0)
check("a step of a tenth is kept exact", std.SetSize("compact", 1.0 - 0.1) and std.GetSize("compact") == 0.9)
std.SetSize("compact", 1.0)
check("bars start as All", std.GetView() == "all")
slash("large")
check("Large is Big and Active", (std.GetMode(), std.GetView()) == ("big", "active"))
slash("small")
check("Small is Compact and All", (std.GetMode(), std.GetView()) == ("compact", "all"))
slash("active")
check("All and Active by themselves", std.GetView() == "active" and std.GetMode() == "compact")
slash("all")
check("drawn as Pads to start with", std.GetKind() == "pads")
check("Pads or Bars can be chosen, and nothing else",
      std.SetKind("bars") and std.GetKind() == "bars" and std.SetKind("rings") is False and std.GetKind() == "bars")
slash("pads")
check("/std pads goes back", std.GetKind() == "pads")

slash("big")
slash("size 110")
check("/std size changes how big Big is", near(g.scale, 0.64 * 1.1) and g.StandardDB.bigSize == 1.1)
slash("size 9")
slash("size abc")
check("silly sizes rejected", near(g.scale, 0.64 * 1.1) and g.StandardDB.bigSize == 1.1)

g.scale = 0.9
fire("UI_SCALE_CHANGED")
check("if the game changes the scale, Big builds on the new one", near(g.scale, 0.9 * 1.1))
slash("compact")
check("and Compact returns to it", near(g.scale, 0.9))

g.inCombat = True
slash("big")
check("no resize during combat", near(g.scale, 0.9) and g.combatSets == 0)
check("says it will wait", said(g, "after combat"))
g.inCombat = False
fire("PLAYER_REGEN_ENABLED")
check("resizes when combat ends", near(g.scale, 0.9 * 1.1))

lua.execute('seen = "" Standard.Register(function(m) seen = seen .. m .. ";" end) Standard.Register(function() error("broken addon") end)')
slash("compact")
slash("compact")
check("callback fires once per change", g.seen == "compact;")
check("broken callback reported, not fatal", said(g, "broken addon") and near(g.scale, 0.9))
check("bad mode rejected", std.SetMode("huge") is False and std.GetMode() == "compact")

lua, g, fire = load_addon({"mode": "big", "bigSize": 1.25, "barScale": 1.3, "combatMode": "compact", "extra": 1})
db = g.StandardDB
check("a size from before starts again at the new default", near(g.scale, 0.64 * 1.5) and db.bigSize == 1.5)
check("drops old settings, keeps unknown ones", db.barScale is None and db.combatMode is None and db.extra == 1)
lua, g, fire = load_addon({"mode": "big", "bigSize": 1.2, "sizes": 2, "view": "active"})
check("sizes and view saved since are kept", near(g.scale, 0.64 * 1.2) and g.StandardDB.view == "active")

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
