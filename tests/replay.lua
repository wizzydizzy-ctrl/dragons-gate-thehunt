local now, sent, notices, timers, handlers, trigger = 100, {}, {}, {}, {}
function getEpoch() return now end
function getMudletHomeDir() return arg[2] end
function echo(message) notices[#notices+1]=message end
function send(command)
    sent[#sent+1]=command
    for _, entry in pairs(handlers) do
        if entry[1]=="sysDataSendRequest" then entry[2](entry[1], command) end
    end
end
function isActive() return 0 end
function exists() return 0 end
function tempTimer(_, handler) timers[#timers+1]=handler; return #timers end
function killTimer(id) timers[id]=false end
function tempRegexTrigger(_, fn) trigger=trigger or fn; return 42 end
function killTrigger() end
local wsetHandler
function tempAlias(_, handler) wsetHandler=handler; return 65 end
function killAlias() end
function registerAnonymousEventHandler(name,fn) handlers[#handlers+1]={name,fn}; return #handlers end
function killAnonymousEventHandler(id) handlers[id]=false end
function getMudletVersion() return "5.1.2" end
lfs = {mkdir=function() return true end, attributes=function() return "directory" end}
local savedVigor
yajl = {
    to_value=function(bytes)
        if bytes=="vigor-test" then return savedVigor end
        local saved=bytes:match('"huntStance":"(%a+)"')
        return saved and {["monitanian:fighter:"]={huntStance=saved}} or {}
    end,
    to_string=function(settings)
        if settings.tester then savedVigor=settings; return "vigor-test" end
        local profile=settings["monitanian:fighter:"] or {}
        return '{"monitanian:fighter:":{"huntStance":"'..(profile.huntStance or "auto")..'"}}'
    end,
}
local vitals = {hp=186,hp_max=186,fatigue=74,fatigue_max=74,roundtime=0,
    position=0,weapon_readied=false,shield_readied=false}
gmcp = {Char={Status={name="Tester",class="Cleric",race="Leuian"},Vitals=vitals},
    Room={Info={name="Haunted House, Wet Bar",num=1902}}}
local function line(value)
    matches={value,value}
    trigger()
end
local function step(secs)
    now=now+(secs or 1)
    for _, fn in ipairs(timers) do if fn then fn() end end
    return sent[#sent]
end
local function expected(command,seconds)
    local before=#sent
    local actual=step(seconds)
    assert(#sent==before+1 and actual==command,"expected "..command..", got "..table.concat(sent,", "))
end
gmcp.Char.Status = {name="Tester",class="Fighter",race="Monitanian"}
vitals.weapon_readied = true
standing, sitting = true, false
assert(loadfile(arg[1]))()
local entry = DGCombatPackages.entries.TheHunt
local engine
for index = 1, 25 do
    local key, value = debug.getupvalue(entry.isRunning, index)
    if key == "engine" then engine = value; break end
end
assert(engine)
local function nextCommand(command)
    local before = #sent
    for _ = 1, 20 do
        step(0.25)
        if #sent > before then break end
    end
    assert(#sent == before + 1 and sent[#sent] == command,
        "expected " .. command .. ", got " .. table.concat(sent, ", ") .. "\n" .. table.concat(notices, "\n"))
end
gmcp.Char.Status = {name="Tester",class="Fighter",race="Hithual"}
vitals.weapon_readied=false;vitals.shield_readied=true
local function view(text)
 line("["..gmcp.Room.Info.name.."]")
 if text then line(text) end
 line("Obvious exits: north* south*.")
 line(">")
end
gmcp.Room.Info = {name="Spiraling Tunnel",num=5849}
local function event(name)
 for _,e in ipairs(handlers) do if e and e[1]==name then e[2](name) end end
end
local function noSend(seconds)
 local n=#sent
 step(seconds)
 assert(n==#sent,"unexpected "..tostring(sent[#sent]).." at "..now)
end
local state={character={name="Tester"}, skills={items={{name="Spellcasting",level=10,remain=85}}}}
local snapshot={age=1,ranks={{offset=1,groups={{name="silver golem",count=1}}}}}
DGHUD={controller={last_state=state,tactical={room=5849,status=function() return snapshot end}}}
local mob="You see the 1st silver golem."
local function start(style, text)
 entry.run("start","thehunt")
 entry.run("loot off","thehunt")
 entry.run("wset "..style,"thehunt")
 view(text)
 assert(engine.running)
end
local function stop() entry.run("stop","thehunt");assert(not engine.running) end
local function reset()
 if engine.running then stop() end
 vitals.hp=186;vitals.position=0;vitals.fatigue=74;vitals.roundtime=0
 vitals.weapon_readied=false
 now=now+65
end
local function skills()
 event("gmcp.Char.Vitals")
end
entry.run("stats");entry.run("debug");entry.run("status")
assert(#sent==0 and not engine.running)
if arg[3]=="rank" then
 start("claws",mob)
 nextCommand("advance golem")
 line("You advance another 1 UD!")
 nextCommand("claw golem")
 line("You claw at the silver golem!")
 line("[3 sec. delay]")
 noSend(3)
 nextCommand("claw golem")
 line("Your race does not possess the proper claws to scratch at anything!")
 nextCommand("punch golem")
 assert(engine.wsetMode=="claws")
 line("You punch at the silver golem!")
 reset()
 snapshot.ranks[1].offset=-1
 vitals.weapon_readied=true
 start("weapon",mob)
 nextCommand("retreat golem")
 line("You must advance to that target.")
 nextCommand("advance golem")
 line("You advance another 1 UD!")
 nextCommand("kill golem")
 reset()
 snapshot.age=7
 start("bite",mob)
 nextCommand("bite golem")
 reset()
 snapshot.age=1;snapshot.ranks[1].groups[1].count=2
 start("claws",mob)
 nextCommand("claw golem")
 reset()
 snapshot.ranks[1].groups[1].count=1
 start("claws",mob)
 line("The silver golem advances towards Tester.")
 nextCommand("claw golem")
 reset()
 start("missile",mob)
 nextCommand("nock dart")
 nextCommand("fire golem")
elseif arg[3]=="cavern" then
 snapshot.stale=true
 gmcp.Room.Info={name="Crystal Cavern",num=10656}
 gmcp.Char.Status={name="Tester",class="Draco",race="Dragon"}
 state.spells={known=true,items={{number=1,name="dragon dart"},{number=2,name="dragon vigor"}}}
 state.runes={items={{name="Dragon",remaining=53},{name="Vigor",remaining=45}}}
 state.runes_read_at=now
 local spider="the 1st turquoise crystalline spider"
 local bats="the 1st immense lichen bat and the 2nd immense lichen bat"
 local mixed="the 1st immense lichen bat, the 2nd immense lichen bat, and "..spider
 local function cavern(list,exits,player)
  line("[Crystal Cavern]")
  line("This area is not illuminated.")
  if list then line("You see "..list..".") end
  if player then line("In the area is "..player.." the Drake.") end
  line("Obvious paths: "..(exits or "north northeast south* west northwest.") )
  line(">")
 end
 local function setup()
  reset()
  entry.run("start","thehunt")
  entry.run("loot off","thehunt")
  entry.run("wset spells","thehunt")
  entry.run("group on","thehunt")
  entry.run("monlimit 1","thehunt")
  entry.run("monlimit on","thehunt")
  state.runes_read_at=now
 end
 line("Ally is following you.")
 line("Attack strategy set to: Frenzied")
 setup()
 cavern(mixed,nil,"Ally")
 assert(engine.livingMobCount==1 and engine.target=="spider")
 assert(table.concat(engine.exits,",")=="north,northeast,west,northwest")
 nextCommand("invoke 1 at spider")
 line("The turquoise crystalline spider turns and runs south!")
 assert(not engine.pursuit)
 setup()
 cavern(bats)
 assert(engine.roomClear and not engine.target)
 entry.run("scout off","thehunt")
 entry.run("walk on","thehunt")
 cavern(bats,"s* west.")
 nextCommand("west")
 setup()
 cavern(spider,nil,"Stranger")
 noSend(1)
 setup()
 entry.run("strip on","thehunt")
 cavern("the 1st immense lichen bat corpse and "..spider.." corpse")
 nextCommand("strip spider")
 setup()
 entry.run("scout on","thehunt")
 entry.run("walk on","thehunt")
 cavern(nil,"north south* west.")
 local before=#sent
 step(1)
 assert(#sent==before+2 and sent[before+1]=="look north" and sent[before+2]=="look west",table.concat(sent,", "))
 cavern(bats)
 cavern(mixed)
 nextCommand("west")
 setup()
 vitals.hp=40
 cavern(spider,"south* east.")
 nextCommand("east")
 setup()
 cavern(spider.." and the 1st amethyst crystalline spider","west south*.")
 nextCommand("west")
 setup()
 cavern("the 1st matron crystalline spider (wearing a small gold collar) and "..spider)
 assert(not engine.target)
 assert(engine.blockedExit("10656","s") and not engine.blockedExit(10656,"southeast"))
 assert(not engine.blockedExit(10655,"south"))
 for _,command in ipairs(sent) do assert(command~="south" and command~="look south",command) end
 assert(engine.scoutRoomCount(mixed,1,false,true)==1)
 assert(engine.scoutRoomCount(bats,1,false,true)==0)
 assert(engine.scoutRoomCount("the 1st silver golem",1,false,false)==1)
 assert(engine.scoutRoomCount("the 1st silver golem",1,false,true)==0)
elseif arg[3]=="posture" then
 vitals.hp=120
 start("claws")
 nextCommand("sit")
 noSend(2.25)
 vitals.position=2; skills()
 nextCommand("treat Tester")
 line("You tend your wounds.")
 line("[5 sec. delay]")
 vitals.hp=186;vitals.roundtime=6;skills()
 noSend(5.75)
 vitals.roundtime=0;skills()
 nextCommand("stand");noSend(2)
 line("You stand up.");noSend(3.5)
 assert(not engine.postureReply)
 reset()
 vitals.hp=120;start("claws")
 nextCommand("sit");noSend(3.3);nextCommand("sit")
 noSend(3.3);assert(not engine.running)
 reset()
 vitals.hp=120;vitals.position=2;start("claws")
 nextCommand("treat Tester");noSend(13);nextCommand("treat Tester")
 noSend(13);assert(not engine.running)
 reset();entry.run("start")
 expected("look",4);noSend(4);assert(not engine.running)
elseif arg[3]=="dragon" then
 gmcp.Char.Status={name="Tester",class="Dragon",race="Dragon",subclass="Dragon/1st"}
 state.spells={known=true,items={{number=1,name="dragon dart"},{number=2,name="dragon vigor"}}}
 state.runes={items={{name="Dragon",remaining=53},{name="Vigor",remaining=45}}}
 state.runes_read_at=now
 start("spells",mob)
 nextCommand("invoke 1 at golem")
 line("You lose control of the runes and they fly apart!")
 line("Weaving those runes cost you 3 FPs.")
 assert(not engine.dragonDartUntil and engine.runeCounts.dragon==52)
 line("[3 sec. delay]"); noSend(3)
 nextCommand("invoke 1 at golem")
 line("You need 4 fatigue points for this runespell!  Your invocation fails.")
 line("But the runes quickly fly apart after being called!")
 vitals.fatigue=10;skills()
 nextCommand("invoke 2 at Tester")
 line("You lose control of the runes and they fly apart!")
 line("Weaving those runes cost you 3 FPs.")
 assert(not engine.dragonVigorUntil)
 line("[4 sec. delay]");noSend(4)
 nextCommand("invoke 2 at Tester")
 line("Weaving those runes cost you 3 FPs.")
 line("[3 sec. delay]")
 vitals.fatigue=17;skills()
 nextCommand("invoke 1 at golem")
 assert(engine.dragonDartUntil)
 line("Weaving those runes cost you 3 FPs.")
 line("[3 sec. delay]");noSend(5)
 line("The dragon dart explodes into tiny sparks!")
 nextCommand("invoke 1 at golem")
elseif arg[3]=="vigor" then
 gmcp.Char.Status={name="Tester",class="Drake",race="Dragon"}
 event("gmcp.Char.Status")
 snapshot.age=9
 matches={"wset claws","claws",""}
 wsetHandler()
 assert(claws and not weapon and engine.wsetMode=="claws")
 entry.run("wset bite","thehunt")
 assert(bite and not claws)
 entry.run("wset claws","thehunt")
 state.spells={known=true,items={{number=1,name="dragon dart"},{number=2,name="dragon vigor"},{number=3,name="dragon vigor"}}}
 state.runes={items={{name="Dragon",remaining=53},{name="Vigor",remaining=45}}}
 local function check(value,enabled,slot)
  entry.run("vigor "..value,"thehunt")
  local active,number=engine.vigorPreference(gmcp.Char.Status.name)
  assert(active==enabled and number==slot,notices[#notices])
 end
 local function combat(fatigue,command)
  reset()
  vitals.fatigue=fatigue
  state.runes_read_at=now
  start("claws",mob)
  nextCommand(command)
 end
 check("status",true,nil)
 entry.run("vig 3","thehunt")
 check("status",true,3)
 assert(notices[#notices]:lower():find("3 %(dragon vigor%)"))
 entry.run("status","thehunt")
 assert(notices[#notices]:find("Vigor slot") and notices[#notices]:find("Self Vigor"))
 combat(10,"invoke 3 at Tester")
 check("off",false,3)
 combat(10,"claw golem")
 check("",true,3)
 check("0",true,3)
 check("-2",true,3)
 check("2.5",true,3)
 check("2 at other",true,3)
 check("1",true,1)
 combat(10,"claw golem")
 assert(table.concat(notices," "):find("no eligible Vigor"))
 check("auto",true,nil)
 combat(10,"invoke 2 at Tester")
 check("2",true,2)
 combat(11,"claw golem")
 combat(10,"invoke 2 at Tester")
 reset()
 send("forget 2")
 state.runes_read_at=now
 vitals.fatigue=10
 start("claws",mob)
 nextCommand("info runespells")
 line(">You have prepared the following corridors...")
 line("  2          Dragon dart         (dart    )[N] 78")
 line("  3          Dragon vigor        (vig     )[N] 23")
 line(">")
 nextCommand("claw golem")
 check("status",true,2)
 assert(notices[#notices]:find("check info runespells"))
 check("3",true,3)
 combat(10,"invoke 3 at Tester")
 reset()
 check("2",true,2)
 check("off",false,2)
 gmcp.Char.Status.name="Other"
 event("gmcp.Char.Status")
 check("status",true,nil)
 check("3",true,3)
 gmcp.Char.Status.name="Tester"
 event("gmcp.Char.Status")
 check("status",false,2)
 assert(loadfile(arg[1]))()
 entry=DGCombatPackages.entries.TheHunt
 entry.run("vigor status","thehunt")
 assert(notices[#notices]:find("OFF, slot 2"))
 entry.run("vigor on","thehunt")
 assert(notices[#notices]:find("ON, slot 2"))
elseif arg[3]=="heart" then
 gmcp.Char.Status={name="Tester",class="Cleric",race="Leuian",subclass="Heart"}
 state.spells={known=true,items={{number=2,name="vigor touch"}}}
 state.runes={items={{name="Vigor",remaining=45}}}
 state.runes_read_at=now
 start("brawl",mob)
 vitals.hp=40;vitals.fatigue=6;skills()
 nextCommand("sit");line("You sit down.");vitals.position=2;skills()
 nextCommand("lay hands on Tester")
 vitals.fatigue=0;skills()
 line("You are too tired to lay hands on anyone!")
 assert(not engine.treatReply)
 noSend(2);noSend(12)
 assert(engine.running)
 vitals.fatigue=4;skills()
 nextCommand("invoke 2 at Tester")
 line("Weaving those runes cost you 3 FPs.")
 line("[4 sec. delay]");noSend(4)
 vitals.fatigue=17;skills()
 nextCommand("lay hands on Tester")
 line("You place your hands upon your chest and pray for a moment.")
 vitals.hp=180;skills()
 line("[5 sec. delay]");noSend(5)
 nextCommand("stand")
 reset()
 state.spells.items[2]={number=7,name="vigor touch"}
 state.runes_read_at=now
 vitals.fatigue=14
 entry.run("vigor 7","thehunt")
 start("brawl",mob)
 nextCommand("invoke 7 at Tester")
elseif arg[3]=="stats" then
 vitals.gold=2;vitals.silver=60
 start("brawl",mob)
 line("The silver golem whirs to a stop.")
 line("But the silver golem is dead!")
 line("With a crash, everything it was carrying falls to the ground before you.")
 line("You pick up 1 gold coin.");line("You pick up 3 silver coins.")
 line("You remove 42 silver coins from your open cloth bag.")
 line("You pick up a barbed polished brass spear.")
 line("  Your right leg takes 14 points of slash damage!")
 vitals.gold=3;vitals.silver=105;vitals.hp=172;skills()
 vitals.hp=180;skills()
 state.skills.items[1].remain=82
 now=now+60
 local count=#sent
 entry.run("stats");entry.run("debug");entry.run("stat")
 local s=engine.session
 assert(s.kills==1 and s.silver==45 and s.gold==1 and s.damage==14 and s.healed==8 and s.uses==3)
 assert(s.value==23 and s.pickups==1)
 assert(#sent==count)
 line("You drop the barbed polished brass spear.")
 assert(s.value==0)
 local save=entry.pauseForUpdate()
 entry.resumeAfterUpdate(save)
 assert(engine.running and not s.ended and engine.session.kills==1)
 stop()
 now=now+120;entry.run("stats")
 assert(s.ended==160)
 print(notices[#notices])
elseif arg[3]=="packing" then
 snapshot.stale=true
 start("brawl",mob)
 entry.run("loot on")
 local mace="steelwood handled iron flanged mace"
 engine.lootInventoryCount=7
 local p=engine.lairPacking()
 p.inventory={{bag="reed basket",name="reed basket",keyword="basket",state="open",carried=true,quantity=1}}
 p.active="reed basket";p.scanned=true;p.itemCount=0
 engine.collectDrops=true
 line("[Spiraling Tunnel]");line("A "..mace.." is here.");line(mob);line("Obvious exits: north* south*.");line(">")
 nextCommand("get flanged")
 line("You pick up a "..mace..".");line(">")
 nextCommand("look");view(mob)
 assert(#p.pending==1)
 nextCommand("punch golem")
 line("You punch at the silver golem!")
 line("The silver golem whirs to a stop.")
 nextCommand("look");view()
 nextCommand("put flanged in basket")
 line("You place the "..mace.." within your open reed basket.")
 assert(p.itemCount==1 and #p.pending==0)
elseif arg[3]=="retry" then
 start("brawl")
 entry.run("loot on")
 view("You see the 1st silver golem corpse.")
 nextCommand("strip golem")
 expected("look",13);view("You see the 1st silver golem corpse.")
 nextCommand("strip golem")
 line("You strip the silver golem's body.")
 line("You find its silver coins.")
 line("[4 sec. delay]")
 nextCommand("get coin")
 expected("look",13);view("Some silver coins are here.")
 nextCommand("inventory")
 line("Items equipped:");line("Items carried:");line("Your inventory totals 10.0 lbs.");line(">")
 nextCommand("get coin")
 noSend(13)
 assert(not engine.running)
elseif arg[3]=="bags" then
 snapshot.stale=true
 start("brawl",mob)
 entry.run("loot on")
 engine.lootInventoryCount=7
 engine.freshOrkDrops={confirmed=true,onGround={}}
 engine.orkContainers={{name="reed basket",keyword="basket",nest=true,fromStrip=true}}
 nextCommand("get basket")
 line("You pick up a closed reed basket.");line(">")
 nextCommand("look");view(mob)
 nextCommand("punch golem")
 assert(#engine.savedBags==1)
 line("You punch at the silver golem!")
 line("The silver golem whirs to a stop.")
 nextCommand("look");view()
 nextCommand("inventory")
 line("Items equipped:")
 line("A short iron mace [2.5 lbs] (right hand)")
 line("Items carried:")
 line("An open large leather backpack [17.5 lbs]")
 line("A closed reed basket [2.4 lbs]")
 line("A steelwood handled iron flanged mace [2.5 lbs]")
 line("Your inventory totals 25.0 lbs.")
 nextCommand("open basket");line("You open the closed reed basket.")
 nextCommand("get coin from basket");line("You remove 2 gold coins from your open reed basket.")
 nextCommand("get coin from basket");line("You remove 5 silver coins from your open reed basket.")
 nextCommand("look in basket");line("There is nothing inside that.")
 nextCommand("put flanged in basket")
 line("You place the steelwood handled iron flanged mace within your open reed basket.")
 assert(engine.session.gold==2 and engine.session.silver==5)
 assert(engine.lairLoot.itemCount==1 and #engine.savedBags==0)
 assert(not table.concat(sent,","):find("backpack"))
elseif arg[3]=="reserve" then
 gmcp.Char.Status={name="Tester",class="Cleric",race="Hithual",subclass="Hand"}
 state.spells={known=true,items={{number=1,name="spirit vigor"},{number=2,name="holy water"}}}
 state.runes={items={{name="Holy",remaining=53},{name="Vigor",remaining=45}}}
 state.runes_read_at=now
 vitals.fatigue=7
 start("spells",mob)
 nextCommand("invoke 1 at Tester")
 line("Weaving those runes cost you 3 FPs.")
 line("[4 sec. delay]"); noSend(4)
 vitals.fatigue=24;skills()
 nextCommand("invoke 2 at golem")
 reset()
 vitals.fatigue=6
 state.runes_read_at=now
 start("brawl","You see the 1st skeleton.")
 entry.run("turn on")
 nextCommand("invoke 1 at Tester")
 reset()
 vitals.fatigue=5
 state.runes_read_at=now
 start("claws",mob)
 nextCommand("invoke 1 at Tester")
elseif arg[3]=="limits" then
 snapshot.stale=true
 start("claws",mob)
 vitals.weapon_readied=true;skills()
 nextCommand("kill golem")
 line("You swing a mace at the silver golem!")
 line("[4 sec. delay]")
 reset()
 start("brawl",mob)
 nextCommand("punch golem")
 expected("look",11)
 view(mob)
 nextCommand("punch golem")
 noSend(11)
 assert(not engine.running)
 reset()
 start("brawl")
 engine.lootSwap={stage="drop",deadline=now+12}
 noSend(13)
 assert(not engine.running)
 reset()
 start("brawl",mob)
 engine.weaponPractice={skills={},pending={kind="skill",deadline=now+1}}
 expected("skill",2)
 noSend(9)
 assert(not engine.running)
elseif arg[3]=="nest" then
 start("brawl")
 entry.run("loot on")
 local function inv()
  nextCommand("inventory")
  line("Items equipped:");line("A short iron mace [2.4 lbs] (right hand)")
  line("Items carried:");line("An open large leather backpack [15.0 lbs]")
  line("An open dirty lionskin pouch [2.0 lbs]")
  line("A closed reed basket [1.0 lb]")
  line("A steelwood handled iron flanged mace [2.5 lbs]")
  line("Your inventory totals 22.2 lbs.");line(">")
 end
 nextCommand("look");view()
 inv()
 nextCommand("look in pouch")
 line("Inside the open dirty lionskin pouch you see 5 acorns.")
 inv()
 nextCommand("open basket");line("You open the closed reed basket.")
 nextCommand("get coin from basket");line([[I don't see any "coin" in there!]])
 nextCommand("put pouch in basket");line("You place the open dirty lionskin pouch within your open reed basket.")
 nextCommand("look in basket");line("Inside the open reed basket you see an open dirty lionskin pouch.")
 nextCommand("put flanged in basket")
 line("You place the steelwood handled iron flanged mace within your open reed basket.")
 assert(engine.lairLoot.itemCount==2 and #engine.lairLoot.pending==0)
 assert(not table.concat(sent,","):find("backpack"))
else error("Unknown scenario")
end
print("PASS",arg[3],table.concat(sent,", "))
