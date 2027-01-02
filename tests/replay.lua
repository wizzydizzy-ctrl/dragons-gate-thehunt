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
local fullCatalog = DGCore and DGCore.modules.lootCatalog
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
if arg[3]~="defaults" then
 entry.run("walk off","thehunt")
 entry.run("scout off","thehunt")
end
if arg[3]=="defaults" then
 entry.run("start","thehunt")
 assert(engine.walk and engine.scoutEnabled and engine.groupEnabled and not engine.shareAll)
 assert(engine.itemsEnabled and engine.coinsEnabled and engine.stripEnabled and engine.healUpEnabled)
 assert(not engine.breakBagsEnabled and not engine.monLimitEnabled and engine.monLimit==3 and engine.crowdEnabled==false)
 assert(engine.huntStance=="auto" and engine.targetMode=="both" and engine.weaponRotationEnabled==nil)
 entry.run("walk off","thehunt")
 entry.run("group off","thehunt")
 entry.run("scout off","thehunt")
 reset()
 entry.run("start","thehunt")
 assert(not engine.walk and not engine.groupEnabled and not engine.scoutEnabled)
elseif arg[3]=="equippedonly" or arg[3]=="equippedscan" or arg[3]=="lootlimit" or arg[3]=="badslots"
 or arg[3]=="slotrefresh" or arg[3]=="slotrefusal" or arg[3]=="slotscan" or arg[3]=="slottransfer"
 or arg[3]=="slotloose" or arg[3]=="slotfull" then
 local test=arg[3]
 snapshot.stale=true
 gmcp.Char.Status={name="Tester",class="Drake",race="Dragon"}
 event("gmcp.Char.Status")
 vitals.shield_readied=false
 gmcp.Room.Info={name="Crystal Cavern",num=10657}
 entry.run("group off","thehunt");entry.run("wset claws","thehunt")
 entry.run("walk off","thehunt");entry.run("scout off","thehunt")
 entry.run("start","thehunt")
 local coffer="closed small shiny bronze coffer"
 local function room(loot)
  line("[Crystal Cavern]")
  if loot then line("The miner does not acknowledge your presence at all.  A "..coffer.." is here.") end
  line("This area is not illuminated.")
  if test=="equippedonly" then line("You see the 1st amethyst crystalline spider corpse.") end
  line("Obvious paths: north northeast east southeast south southwest west northwest.")
  line(">")
 end
 local function report(count,broken)
  line("Items equipped:")
  line("  A leather vest [3.0 lbs] (body armor)")
  line("  A closed leather backpack [5.0 lbs] (on back)")
  line("  A blue cloak [1.0 lb] (over shoulders)")
  line("  A gold ring [0.1 lbs] (on left hand)")
  line("  An open small sheath [0.1 lbs] (on belt)")
  if broken then line("A wooden torch [1.0 lb]") end
  if count and count>0 then
   line("Items carried:")
   for i=1,count do line("  A silver ring [0.1 lbs]") end
  end
  line("You have 20 silver pieces and 2 gold pieces.")
  line("You are carrying a total net worth of 220 silver.")
  line(("Your inventory totals %.1f lbs."):format(9.4+(count or 0)/10));line(">")
 end
 local function carriedSix()
  line("Items equipped:")
  line("A green mantis carapace [22.5 lbs] (body armor)")
  line("A closed large leather backpack [17.5 lbs] (on back)")
  line("A blue cloak of mist [4.0 lbs] (over shoulders)")
  line("A twinkling diamond ring of bondmates [0.1 lbs] (on left hand)")
  line("An open small hardened leather sheath [0.1 lbs] (on belt)")
  line("Items carried:")
  line("A small canteen [1.5 lb]")
  line("A fresh baked apple pie [0.2 lbs]")
  line("A fresh baked apple pie [0.2 lbs]")
  line("A small canteen [1.5 lb]")
  line("A large glistening black sac of ichor [0.2 lbs]")
  line("A cold cherry tart [0.2 lbs]")
  line("You have 20 silver pieces and 2 gold pieces.")
  line("Your inventory totals 48.2 lbs.");line(">")
 end
 if test=="slotrefresh" then
  room(true);nextCommand("inventory");report(19)
  assert(engine.gearInventoryFull)
  line("Items carried:");line("A silver ring [0.1 lbs]");line("Your inventory totals 12.0 lbs.")
  assert(engine.gearInventoryFull and not engine.inventoryRetry)
  send("inv");carriedSix()
  assert(engine.lootInventoryCount==11 and not engine.gearInventoryFull,"inv did not correct stale 24/24")
  entry.run("status","thehunt")
  assert(table.concat(notices):find("11/24",1,true))
  nextCommand("get coffer")
 elseif test=="slotloose" then
  room(false);nextCommand("inventory");report(16)
  view("A mining pick is here.");nextCommand("get mining")
  line("No room in your inventory for that object!");line(">")
  nextCommand("inventory");report(16)
  assert(not engine.gearInventoryFull and not engine.lootSwap)
  nextCommand("look");view("A mining pick is here.");nextCommand("get mining")
  line("You pick up a mining pick.")
  assert(engine.lootInventoryCount==22 and not engine.refusedPickups["mining pick"])
  assert(not engine.lootMisses["mining pick"])
 elseif test=="slotfull" then
  room(false);nextCommand("inventory");report(18)
  room(true);nextCommand("get coffer")
  line("No room in your inventory for that object!");line(">")
  nextCommand("inventory");report(19)
  nextCommand("look");room(true)
  assert(engine.gearInventoryFull and engine.lootInventoryCount==24)
  for i=1,40 do noSend(1) end
  line("You place the silver ring within your open faded calfhide bag.")
  assert(not engine.gearInventoryFull and engine.lootInventoryCount==23)
  nextCommand("look");room(true);nextCommand("get coffer")
 elseif test=="slotrefusal" then
  room(true);nextCommand("inventory");report(16)
  nextCommand("get coffer");line("No room in your inventory for that object!");line(">")
  assert(not engine.gearInventoryFull,"one refusal incorrectly marked inventory full")
  nextCommand("inventory");carriedSix()
  assert(engine.lootInventoryCount==11 and not engine.gearInventoryFull)
  nextCommand("look");room(true);nextCommand("get coffer")
  line("No room in your inventory for that object!");line(">")
  view("A "..coffer.." and a closed reed basket are here.")
  nextCommand("get basket")
  assert(engine.running and not engine.gearInventoryFull)
  for _,cmd in ipairs(sent) do assert(not cmd:match("^drop ")) end
 elseif test=="slotscan" then
  room(false);nextCommand("inventory");report(18)
  room(true);nextCommand("get coffer");line("You pick up a "..coffer..".")
  assert(engine.gearInventoryFull)
  nextCommand("inventory")
  line("Items equipped:");line("A leather vest [3.0 lbs] (body armor)")
  line("Items carried:");line("A "..coffer.." [4.0 lbs]")
  line("Your inventory totals 7.0 lbs.");line(">")
  assert(engine.lootInventoryCount==2 and not engine.gearInventoryFull,"bag scan did not update slots")
  nextCommand("open coffer")
 elseif test=="slottransfer" then
  room(false);nextCommand("inventory");carriedSix()
  assert(engine.lootInventoryCount==11)
  line("You place the open dusty pouch within your open large shiny titanium chest.")
  assert(engine.lootInventoryCount==10,"nest did not free a slot")
  line("You remove 24 silver coins from your open large shiny titanium chest.")
  line("You pick up 1 gold coin.")
  line("Sorry, but that cannot hold anything else.")
  assert(engine.lootInventoryCount==10)
  line("You remove the open dusty pouch from your open large shiny titanium chest.")
  assert(engine.lootInventoryCount==11)
 elseif test=="equippedonly" then
  room(false)
  nextCommand("look at spider")
  line("He looks like an average amethyst crystalline spider.")
  line("He appears to be dead.");line("Fighting him alone would be an easy fight.")
  line("He is also carrying the following item:");line("  A "..coffer);line(">")
  nextCommand("strip spider")
  line("You strip the amethyst crystalline spider's body.")
  line("You find its "..coffer..".");line("[4 sec. delay]");line(">")
  nextCommand("inventory");report()
  assert(engine.lootInventoryCount==5 and not engine.inventoryRetry,"equipped-only count check failed")
  nextCommand("get coffer");line("You pick up a "..coffer..".")
  assert(engine.lootInventoryCount==6 and not engine.gearInventoryFull)
 elseif test=="equippedscan" then
  room(false);nextCommand("inventory");report()
  assert(not engine.inventoryPaused and not engine.inventoryRetry and engine.lootInventoryCount==5,"equipped-only packing scan failed")
  assert(#engine.lairLoot.pending==0 and #engine.lairLoot.inventory==5)
  for _,item in ipairs(engine.lairLoot.inventory) do assert(not item.carried) end
  entry.run("walk on","thehunt");entry.run("scout on","thehunt")
  room(true);nextCommand("get coffer")
 elseif test=="badslots" then
  room(false);nextCommand("inventory");report(nil,true)
  assert(engine.inventoryRetry and not engine.lootInventoryCount)
  nextCommand("inventory");report(nil,true)
  assert(engine.inventoryPaused and not engine.lootInventoryCount)
 else
  room(true);nextCommand("inventory");report(18)
  assert(engine.lootInventoryCount==23 and not engine.gearInventoryFull)
  nextCommand("get coffer");line("You pick up a "..coffer..".")
  assert(engine.lootInventoryCount==24 and engine.gearInventoryFull)
  entry.run("status","thehunt")
  assert(table.concat(notices," "):find("24/24",1,true))
  reset();entry.run("start","thehunt");room(true);nextCommand("inventory");report(19)
  assert(engine.lootInventoryCount==24 and engine.gearInventoryFull)
  for i=1,12 do noSend(0.25) end
  line("You drop a silver ring.")
  assert(engine.lootInventoryCount==23 and not engine.gearInventoryFull)
  nextCommand("look");room(true);nextCommand("inventory");report(18);nextCommand("get coffer")
 end
elseif arg[3]=="carriedonly" or arg[3]:match("^inventory") then
 local test=arg[3]
 gmcp.Char.Status={name="Tester",class="Drake",race="Dragon"}
 event("gmcp.Char.Status")
 snapshot.stale=true
 vitals.shield_readied=test=="inventoryunsafe"
 entry.run("walk off","thehunt");entry.run("scout off","thehunt")
 entry.run("group off","thehunt")
 entry.run("wset claws","thehunt")
 entry.run("start","thehunt")
 view()
 local function carried()
  line("Items carried:")
  line("  A wooden torch [1.0 lb]")
  line("  A closed large leather backpack [12.0 lbs]")
  line("Your inventory totals 13.0 lbs.")
  line(">")
 end
 local function incomplete()
  if test=="inventorytimeout" then noSend(13)
  elseif test=="inventoryunsafe" then carried()
  elseif test=="inventorycapacity" then
   line("Items carried:");line("A ring [0.2 lbs]");line("Your inventory totals 40.0 lbs.")
  else
   line("Items equipped:");line("A ring [0.2 lbs] (on hand)");line("Your inventory totals 0.2 lbs.")
  end
 end
 if test=="inventorycapacity" then
  entry.run("breakbags on","thehunt")
  engine.refreshInventory=true
 end
 nextCommand("inventory")
 if test=="carriedonly" then
  carried()
  assert(engine.lootInventoryCount==2 and #engine.lairLoot.inventory==2)
  for _=1,32 do noSend(0.25) end
 else
  incomplete()
  assert(engine.inventoryRetry and not engine.inventoryPaused)
  noSend(0.5)
  nextCommand("inventory")
  if test=="inventoryretry" then
   line("Items equipped:");carried()
   assert(not engine.inventoryRetry and engine.lootInventoryCount==2)
  else
   incomplete()
   assert(engine.inventoryPaused and engine.itemsEnabled and not engine.lootInventoryCount)
   for _=1,32 do noSend(0.25) end
   view("Some silver coins are here.")
   nextCommand("get coin");line("You pick up 4 silver coins.")
   nextCommand("look");view(mob)
   nextCommand("claw golem")
   entry.run("items on","thehunt")
   assert(engine.itemLootActive() and not engine.inventoryRetry)
  end
 end
 assert(engine.running)
elseif arg[3]=="crowd" then
 snapshot.stale=true
 gmcp.Room.Info={name="Crystal Cavern",num=10657}
 entry.run("walk on","thehunt")
 local function crowded(n,role,following,exits)
  reset()
  line("You leave the group.")
  if role then line(following and "You follow Ally." or "Ally is following you.") end
  line("Attack strategy set to: Frenzied")
  entry.run("start","thehunt")
  entry.run("loot off","thehunt")
  entry.run("wset brawl","thehunt")
  assert(sent[#sent]=="look")
  line("[Crystal Cavern]")
  local list={}
  for i,ordinal in ipairs({"1st","2nd","3rd","4th","5th","6th"}) do
   if i<=n then list[i]="the "..ordinal.." turquoise crystalline spider" end
  end
  line("You see "..table.concat(list,", ",1,n-1)..", and "..list[n]..".")
  if role then line("In the area is Ally the "..role..".") end
  line("Obvious paths: "..(exits or "north.") )
  line(">")
  assert(engine.livingMobCount==n)
 end
 crowded(5,"Drake")
 assert(engine.crowdEnabled==false and engine.groupEnabled)
 nextCommand("punch spider")
 entry.run("cro on","thehunt")
 crowded(4,"Drake")
 assert(engine.crowdEnabled and not engine.monLimitEnabled)
 nextCommand("punch spider")
 crowded(5,"Drake")
 nextCommand("north")
 assert(engine.crowdEscape)
 crowded(5,"Drake",true)
 nextCommand("punch spider")
 entry.run("healer Ally","thehunt")
 crowded(5,"Drake")
 nextCommand("punch spider")
 entry.run("healer off","thehunt")
 crowded(5)
 nextCommand("punch spider")
 entry.run("monlimit 6","thehunt")
 entry.run("monlimit on","thehunt")
 crowded(5,"Drake")
 nextCommand("punch spider")
 entry.run("monlimit off","thehunt")
 crowded(6,"Drake")
 engine.exits={}
 noSend(0.5)
 assert(engine.crowdEscape)
 entry.run("crowd","thehunt")
 assert(not engine.crowdEscape and not engine.crowdEnabled and engine.groupEnabled)
 nextCommand("punch spider")
 entry.run("crowd on","thehunt")
 entry.run("crowd off","thehunt")
 assert(not engine.crowdEnabled)
 crowded(5,"Drake")
 vitals.hp=50
 nextCommand("north")
 assert(engine.lowHealthRetreat and not engine.crowdEscape)
 crowded(5,"Drake")
 entry.run("monlimit 4","thehunt")
 entry.run("monlimit on","thehunt")
 nextCommand("north")
 assert(engine.lowHealthRetreat and engine.lowHealthRetreat.monLimit)
 entry.run("monlimit off","thehunt")
 entry.run("monlimit 7","thehunt")
 crowded(5,"Drake")
 engine.scoutDirection(now)
 assert(engine.scoutScan.limit==7)
 entry.run("crowd on","thehunt")
 assert(engine.scoutScan.discard)
 crowded(4,"Drake")
 engine.scoutDirection(now)
 assert(engine.scoutScan.limit==4 and engine.monLimit==7)
elseif arg[3]=="tunnelmusic" then
 snapshot.stale=true
 start("claws");entry.run("loot on");entry.run("walk off")
 local name="delicately crafted gold music box"
 local mace="steelwood handled iron flanged mace"
 engine.lootInventoryCount=7
 local p=engine.lairPacking()
 p.inventory={{bag="large cloth bag",name="large cloth bag",keyword="bag",state="open",carried=true,quantity=1}}
 p.active="large cloth bag";p.scanned=true;p.itemCount=0;p.bagCounts={["large cloth bag"]=0}
 view("You see the 1st gnomish tinkerer corpse.")
 nextCommand("strip tinkerer")
 line("You strip the gnomish tinkerer's body.")
 line("You find its "..mace..".");line("You find its silver coins.")
 line("You find its closed "..name..".")
 line("The gnomish tinkerer turns to dust.");line("[6 sec. delay]");line(">")
 assert(#engine.orkContainers==0)
 expected("get coin",0.25)
 noSend(5);line("You pick up 14 silver coins.")
 nextCommand("look")
 view("A "..mace.." and a closed "..name.." are here.")
 local function collect(word,item,other)
  nextCommand("get "..word)
  line("You pick up a "..item..".");line(">")
  if engine.needsLook then nextCommand("look");view(other) end
  nextCommand("put "..word.." in bag")
  line("You place the "..item.." within your open large cloth bag.")
 end
 if fullCatalog then
  collect("flanged",mace,"A closed "..name.." is here.")
  collect("music","closed "..name)
 else
  collect("music","closed "..name,"A "..mace.." is here.")
  collect("flanged",mace)
 end
 assert(#p.pending==0 and p.itemCount==2)
 assert(not engine.nestAllowed("tiny wooden chest","large cloth bag"))
 assert(not engine.nestAllowed(name,"large cloth bag"))
 view("A closed "..name.." is here.")
 nextCommand("get music")
 line("    Dragon's Gate Menu")
 assert(not engine.running)
 noSend(15)
 local paused=entry.pauseForUpdate()
 entry.resumeAfterUpdate(paused)
 assert(not engine.running)
 noSend(15)
elseif arg[3]=="tunnelwalk" then
 snapshot.stale=true
 start("claws");entry.run("walk on");entry.run("scout on")
 local function fork()
  line("[Spiraling Tunnel]");line("Obvious exits: east* southwest*.");line(">")
 end
 local function southwest()
  local n=#sent;step(0.5)
  assert(#sent==n+2 and engine.scoutScan,table.concat(sent,", "))
  for _,exit in ipairs(engine.scoutScan.exits) do
   view(exit.direction=="southwest" and mob or nil)
  end
  nextCommand("southwest")
 end
 fork();southwest()
 line("As you attempt to move, you slip and lose your balance!")
 line("    You stumble and fall down!")
 nextCommand("stand");noSend(0.25)
 line("You stand up.");nextCommand("look");fork()
 assert(engine.walk and not engine.pendingDirection and not engine.loopExits[5849])
 southwest()
 noSend(1);nextCommand("look");fork()
 southwest()
 gmcp.Room.Info.num=5850;view(mob)
 assert(engine.lastDirection=="southwest" and not engine.pendingDirection)
 nextCommand("claw golem")
 line("You claw at the silver golem!")
 line("    You stumble and fall down!")
 line("[3 sec. delay]");noSend(3);nextCommand("stand")
 line("You stand up.");nextCommand("claw golem")
 -- A slip during a chase needs another preview before retrying the exit.
 reset();start("claws",mob);entry.run("walk on")
 nextCommand("claw golem");line("You claw at the silver golem!")
 line("The silver golem turns and runs south!")
 nextCommand("look");view();nextCommand("look south");view(mob);nextCommand("south")
 line("As you attempt to move, you slip and lose your balance!")
 line("    You stumble and fall down!")
 nextCommand("stand");line("You stand up.");nextCommand("look");view()
 nextCommand("look south");view(mob);nextCommand("south")
elseif arg[3]=="tunnelrank" then
 snapshot.stale=true
 local function setup()
  reset();gmcp.Room.Info.num=5849;start("claws",mob)
 end
 local miss="You must move closer to your opponent's rank to engage in combat."
 local function behind()
  line("Standing in this rank is:");line("Tester")
  line("Standing behind you at 3 UDs, is:");line("silver golem");line(">")
  nextCommand("retreat golem")
  line("You retreat 3 UDs to the rear!");line("[3 sec. delay]");noSend(3)
  nextCommand("claw golem");line("You claw at the silver golem!")
 end
 setup()
 for i=1,2 do
  nextCommand("claw golem");line(miss);nextCommand("tac");behind()
  gmcp.Room.Info.num=5849+i;view(mob)
 end
 nextCommand("tac");behind()
 line("[4 sec. delay]");noSend(4);nextCommand("claw golem")
 gmcp.Room.Info.num=5852;view(mob)
 nextCommand("tac");line("Standing in this rank are:");line("Tester, silver golem");line(">")
 nextCommand("claw golem")
 gmcp.Room.Info.num=5853;view(mob);nextCommand("claw golem")
 line(miss);nextCommand("tac");behind()
 gmcp.Room.Info.num=5854;view(mob);nextCommand("tac");noSend(1);nextCommand("claw golem")
 setup();engine.tunnelMisses=2
 line("The silver golem advances towards Tester.");nextCommand("claw golem")
 setup();engine.tunnelMisses=2;snapshot.stale=false;nextCommand("advance golem")
 setup();engine.tunnelMisses=2;snapshot.stale=true
 view("You see the 1st silver golem and the 2nd silver golem.");nextCommand("claw golem")
 setup();engine.tunnelMisses=2;gmcp.Room.Info.name="A Different Place";view(mob);nextCommand("claw golem")
elseif arg[3]=="tunnelarrival" then
 snapshot.stale=true
 local function enter(side,list,advanced)
  reset();start("claws")
  line("A silver golem just wandered in "..side.." you at 4 UDs!")
  nextCommand("look")
  if advanced then line("The silver golem advances towards Tester.") end
  view(list or mob)
 end
 enter("behind");nextCommand("retreat golem")
 enter("in front of");nextCommand("advance golem")
 enter("in front of",nil,true);nextCommand("claw golem")
 enter("behind","You see the 1st silver golem and the 2nd silver golem.");nextCommand("claw golem")
 enter("behind");expected("claw golem",6)
 enter("behind");snapshot.stale=false;nextCommand("advance golem")
elseif arg[3]=="tunnelcoins" then
 snapshot.stale=true
 local function setup(name,coin,extra)
  reset();start("claws");entry.run("loot on")
  view("You see the 1st "..name.." corpse"..(extra or "")..".")
  nextCommand("strip "..name:match("%a+$"))
  line("You strip the "..name.."'s body.")
  if name=="gnomish tinkerer" then line("You find its steelwood handled iron flanged mace.") end
  if coin then line("You find its "..coin..".") end
  line("The "..name.." turns to dust.")
  line("[4 sec. delay]");line(">")
 end
 setup("silver golem","silver coins")
 noSend(0.03);expected("get coin",0.125);noSend(4);noSend(4)
 line("You pick up 80 silver coins.");nextCommand("look");view(mob);nextCommand("claw golem")
 setup("silver golem","gold coin"," and the 2nd silver golem")
 nextCommand("get coin");line("You pick up 1 gold coin.");noSend(3)
 nextCommand("look");view(mob);nextCommand("claw golem")
 setup("gnomish tinkerer","silver coins");nextCommand("get coin");noSend(2)
 line("You pick up 19 silver coins.");noSend(1);nextCommand("look")
 setup("silver golem","silver coins");line("The silver golem just picked up some silver coins.");noSend(3)
 setup("silver golem","silver coins");entry.run("coins off");noSend(3)
 setup("silver golem","silver coins");send("stat");noSend(3)
 setup("gnomish tinkerer");noSend(3)
 setup("silver golem","silver coins");nextCommand("get coin")
 -- A queued pickup has a full reply window after the game delay.
 noSend(13);nextCommand("look")
 setup("silver golem","silver coins");line("** Command Queue Cleared.");noSend(3)
 setup("silver golem","silver coins");line("Ally strips the silver golem's body.");noSend(3)
elseif arg[3]=="rank" then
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
  entry.run("walk off","thehunt")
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
 local function inspect(name,alive,loot)
  line("He looks like an average "..name.." crystalline spider.")
  line("He looks like a violet crystalline spider, glittering in the dark.")
  line(alive and "He appears to be in good shape." or "He appears to be dead.")
  line("Fighting him alone would be a very dangerous fight.")
  if loot then line("He is also carrying the following item:"); line("  A closed sack") end
  line(">")
 end
 nextCommand("look at spider")
 inspect("turquoise",false,true)
 nextCommand("strip spider")
 setup()
 entry.run("strip on","thehunt")
 local two="the 1st amethyst crystalline spider corpse and the 2nd amethyst crystalline spider corpse"
 cavern(two)
 nextCommand("look at spider")
 inspect("amethyst",false,false)
 nextCommand("look at 2 spider")
 inspect("amethyst",false,true)
 nextCommand("strip 2 spider")
 line("You strip the amethyst crystalline spider's body.")
 line("[1 sec. delay]")
 line(">")
 nextCommand("look")
 cavern(two)
 noSend(1)
 setup()
 entry.run("strip on","thehunt")
 cavern(two)
 nextCommand("look at spider")
 inspect("amethyst",true,true)
 nextCommand("look at 2 spider")
 inspect("turquoise",false,true)
 noSend(1)
 setup()
 entry.run("strip on","thehunt")
 cavern(two)
 nextCommand("look at spider")
 inspect("amethyst",false,true)
 line("Ally strips the amethyst crystalline spider's body.")
 nextCommand("look")
 cavern(two)
 nextCommand("look at spider")
 noSend(4)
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
 nextCommand("invoke 1 at spider")
 setup()
 entry.run("walk on","thehunt")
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
 setup()
 entry.run("strip on","thehunt")
 cavern(bats)
 line("A wide-eyed crazed miner leaps from the shadows! ...")
 nextCommand("look")
 local miner="the 1st wide-eyed crazed miner"
 cavern("the 1st immense lichen bat and "..miner,nil,"Ally")
 assert(engine.scoutRoomCount(miner,1,false,true)==1 and engine.livingMobCount==1)
 nextCommand("invoke 1 at miner")
 line("Weaving those runes cost you 3 FPs.")
 line("[3 sec. delay]")
 line("The dragon dart explodes into tiny sparks!")
 line("The wide-eyed crazed miner just died.")
 nextCommand("look")
 cavern(miner.." corpse")
 nextCommand("look at miner")
 line("She looks like an average wide-eyed crazed miner.")
 line("She appears to be dead.")
 line("Fighting her alone would be a very dangerous fight.")
 line("She is also carrying the following items:")
 line("  A mining pick")
 line("  A closed smooth iron chest")
 line(">")
 nextCommand("strip miner")
 line("You strip the wide-eyed crazed miner's body.")
 line("The wide-eyed crazed miner turns to dust.")
 line("[1 sec. delay]")
 nextCommand("look")
 cavern(bats)
 noSend(1)
 assert(engine.scoutRoomCount("the 1st silver golem",1,false,false)==1)
 assert(engine.scoutRoomCount("the 1st silver golem",1,false,true)==0)
elseif arg[3]=="south" then
 snapshot.stale=true
 gmcp.Room.Info={name="Crystal Cavern",num=10656}
 local spider="You see the 1st amethyst crystalline spider."
 local function sight(list,player,exits)
  line("[Crystal Cavern]")
  if list then line(list) end
  if player then line("In the area is Stranger the Drake.") end
  line("Obvious paths: "..(exits or "north southeast*."))
  line(">")
 end
 local function flee()
  start("brawl",spider)
  entry.run("walk on","thehunt")
  nextCommand("punch spider")
  line("You punch at the amethyst crystalline spider!")
  line("The amethyst crystalline spider turns and runs south!")
  nextCommand("look")
  sight(nil,false,"south* west.")
  nextCommand("look south")
 end
 flee()
 entry.run("walk off","thehunt")
 sight(spider)
 nextCommand("look")
 sight(nil,false,"south* west.")
 noSend(4)
 reset()
 flee()
 sight(spider,true)
 nextCommand("west")
 reset()
 flee()
 sight("You see the 1st turquoise crystalline spider.")
 nextCommand("west")
 reset()
 flee()
 sight(spider)
 nextCommand("south")
 gmcp.Room.Info.num=10655;event("gmcp.Room.Info")
 sight(spider)
 nextCommand("punch spider")
 line("You punch at the amethyst crystalline spider!")
 line("The amethyst crystalline spider just died.")
 nextCommand("look")
 sight("You see the 1st amethyst crystalline spider corpse and the 1st turquoise crystalline spider.")
 nextCommand("north")
 gmcp.Room.Info.num=10656;event("gmcp.Room.Info")
 sight(nil,false,"south* west.")
 assert(not engine.cavernReturn)
 nextCommand("west")
elseif arg[3]=="groupstrip" then
 gmcp.Room.Info={name="Beast's Nest",num=5849}
 local first="You see the 1st wild snarling beast corpse"
 local pair=first.." and the 2nd wild snarling beast corpse."
 local peer="Vasha strips the wild snarling beast's body."
 local function inspect(loot)
  line("It looks like a large wild snarling beast.")
  line("It looks like a wild, smelly, dirty beast with wirey hair and a vicious temperament.")
  line("It appears to be dead.")
  line("Fighting it alone would be an even match.")
  if loot then line("It is also carrying the following item:");line("  Some silver coins") end
  line(">")
 end
 line("Vasha is following you.");line("Attack strategy set to: Frenzied")
 start("brawl");entry.run("strip on");view(pair)
 nextCommand("look at beast");inspect(true)
 line(peer);line(peer)
 nextCommand("look");view(pair)
 nextCommand("look at beast");inspect(false)
 nextCommand("look at 2 beast");inspect(true)
 nextCommand("strip 2 beast")
 line("You strip the wild snarling beast's body.");line("[3 sec. delay]")
 nextCommand("look");view(pair);noSend(1)
 -- A peer can strip while an older look is still arriving.
 line("[Beast's Nest]");line(first..".");line(peer);line("Obvious paths: west.");line(">")
 nextCommand("look");view(pair);noSend(1)
 reset();line("You leave the group.")
 start("brawl");entry.run("strip on");view(first..".")
 nextCommand("strip beast")
 reset();start("brawl");entry.run("strip on");view(pair)
 line(peer);nextCommand("look");view(pair)
 nextCommand("look at beast")
 line("It looks like a large wild snarling beast.");line("It appears to be dead.")
 line(peer);line("It is also carrying the following item:");line("  Some silver coins");line(">")
 nextCommand("look");view(pair)
 nextCommand("look at beast");inspect(false)
 nextCommand("look at 2 beast");inspect(false)
 view(pair);noSend(2)
 -- When a duplicate vanishes, the previously empty first slot can be new.
 view(first..".");nextCommand("look at beast");inspect(true);nextCommand("strip beast")
 reset();start("brawl");entry.run("strip on");view(first..".")
 line(peer);nextCommand("look")
 -- A second strip predates the title of the outstanding look.
 line(peer);noSend(0.25);view(first..".")
 nextCommand("look");view(first..".");nextCommand("look at beast");inspect(false);noSend(1)
elseif arg[3]=="peerscout" then
 gmcp.Room.Info={name="Crystal Cavern",num=10657}
 start("brawl");entry.run("strip on");entry.run("walk on");entry.run("scout on")
 local function room(list)
  line("[Crystal Cavern]")
  if list then line("You see "..list..".") end
  line("Obvious paths: east west.");line(">")
 end
 room()
 local before=#sent;step(1)
 assert(#sent==before+2 and engine.scoutScan)
 line("[Crystal Cavern]")
 line("Vortex strips the wide-eyed crazed miner's body.")
 line("The wide-eyed crazed miner turns to dust.")
 line("A closed smooth iron chest is here.")
 line("Obvious paths: east west.");noSend(0.25)
 room("the 1st turquoise crystalline spider")
 nextCommand("look")
 entry.run("walk off")
 room("the 1st turquoise crystalline spider corpse")
 assert(not engine.orkContainers[1])
 nextCommand("look at spider")
 line("He looks like an average turquoise crystalline spider.")
 line("He appears to be dead.");line("He is also carrying the following item:");line("  A closed sack")
 line("Vortex strips the turquoise crystalline spider's body.")
 nextCommand("look");room();noSend(1)
elseif arg[3]=="stripqueue" or arg[3]=="stripguards" then
 snapshot.stale=true
 gmcp.Room.Info={name="Crystal Cavern",num=10657}
 local corpse="You see the 1st turquoise crystalline spider corpse"
 local mixed=corpse.." and the 2nd turquoise crystalline spider."
 local function inspect(item)
  line("He looks like an average turquoise crystalline spider.")
  line("He appears to be dead.");line("Fighting him alone would be suicide.")
  if item then line("He is also carrying the following item:");line("  A "..item) end
  line(">")
 end
 local function setup(item,count,alone)
  reset();start("brawl");entry.run("loot on");engine.lootInventoryCount=count
  view(alone and corpse.."." or mixed)
  nextCommand("look at spider");inspect(item)
  nextCommand("strip spider")
  line("You strip the turquoise crystalline spider's body.")
  line("You find its "..item..".")
 end
 local function delay() line("[4 sec. delay]");line(">") end
 local box="closed nicked titanium box"
 local coffer="closed gold coffer"
 if arg[3]=="stripqueue" then
  setup(box,8);noSend(0.5);delay()
  noSend(0.03);expected("get box",0.125)
  line("The 3rd turquoise crystalline spider just picked up a "..box..".")
  line(">");noSend(1);noSend(4);noSend(7)
  line('I see no "box" in the room!');nextCommand("look");view(mixed)
  nextCommand("punch 2nd spider")
  line("You punch at the 2nd turquoise crystalline spider!")
  line("The 2nd turquoise crystalline spider just died.")
  nextCommand("look");view(corpse.." and the 2nd turquoise crystalline spider corpse.")
  nextCommand("look at 2 spider");inspect(nil)
  assert(not engine.corpse)
  setup(coffer,9);line("You find its silver coins.")
  line("Vortex is following you.");line("In the area is Vortex the Drake.")
  line("Attack strategy set to: Frenzied");delay()
  vitals.roundtime=4;skills();expected("get coffer",0.25)
  vitals.roundtime=0;skills()
  line("Vortex just picked up some silver coins.")
  line("You pick up a "..coffer..".");line(">")
  noSend(2);nextCommand("look");view(mixed);nextCommand("punch 2nd spider")
  setup("bronze battle-axe",10);delay();expected(fullCatalog and "get battle-axe" or "get batt",0.25)
  line("You pick up a bronze battle-axe.");line(">");noSend(2);nextCommand("look")
  setup("mining pick",10);delay();expected("get mining",0.25)
  line("The 2nd turquoise crystalline spider just picked up a mining pick.")
  noSend(5);line('I see no "mining" in the room!');nextCommand("look")
  assert(not engine.lootMisses["mining pick"])
  setup("silver coins",9);delay();expected("get coin",0.25)
  line(">");noSend(5);line("You pick up 75 silver coins.");nextCommand("look")
 else
  setup(box,nil);delay();noSend(2);nextCommand("inventory")
  setup(box,24);engine.gearInventoryFull=true;delay();noSend(2)
  setup(box,8,true);delay();noSend(2)
  setup(box,8);line("Stranger just entered from the west.");delay();noSend(2)
  setup(coffer,8);delay()
  line("The 2nd turquoise crystalline spider just picked up a "..coffer..".")
  noSend(2);nextCommand("look")
  setup("silver coins",8);delay()
  line("Vasha just picked up some silver coins.");noSend(2);nextCommand("look")
  setup("silver coins",8);delay()
  line("The 2nd turquoise crystalline spider just picked up 37 silver coins.");noSend(2);nextCommand("look")
  setup(box,8);line("You find its closed iron box.");delay();noSend(2)
  setup(box,8);line("Vortex strips the turquoise crystalline spider's body.");delay();noSend(2);nextCommand("look")
  setup(box,8);vitals.position=2;delay();noSend(2)
  setup("broken box",8);delay();noSend(2)
  setup("backpack",8);line("You find its barrel of water.");delay();noSend(2)
  setup(box,8);entry.run("loot items off");delay();noSend(2)
  setup(box,8);vitals.hp=40;delay();noSend(2)
  setup(box,8);delay();line("** Command Queue Cleared.");noSend(2)
  setup(box,8);delay();send("health");noSend(2)
  setup(box,8);engine.rememberFixedGroundLoot("nicked titanium box");delay();noSend(2)
 end
elseif arg[3]=="loosefirst" then
 gmcp.Room.Info={name="Crystal Cavern",num=10657}
 start("brawl");entry.run("loot on");engine.lootInventoryCount=12
 view("A mining pick and a bronze battle-axe are here.")
 nextCommand(fullCatalog and "get battle-axe" or "get batt")
 line("You pick up a bronze battle-axe.");line(">")
 nextCommand("get mining")
 line("You pick up a mining pick.");line(">")
 nextCommand("inventory")
elseif arg[3]=="spiderloot" then
 snapshot.stale=true
 gmcp.Room.Info={name="Crystal Cavern",num=10657}
 line("Ally is following you.")
 line("Attack strategy set to: Frenzied")
 start("brawl")
 entry.run("loot on")
 engine.lootInventoryCount=8
 local function room(first,loot)
  line("[Crystal Cavern]")
  if loot then line(loot) end
  line("You see the 1st turquoise crystalline spider"..(first or "").." and the 2nd turquoise crystalline spider.")
  line("In the area is Ally the Drake.")
  line("Obvious paths: east west.")
  line(">")
 end
 nextCommand("look");room()
 nextCommand("punch spider")
 line("You punch at the turquoise crystalline spider!")
 line("The turquoise crystalline spider just died.")
 nextCommand("look");room(" corpse")
 nextCommand("look at spider")
 line("He looks like an average turquoise crystalline spider.")
 line("He appears to be dead.")
 line("Fighting him alone would be suicide.")
 line("He is also carrying the following items:")
 noSend(0.25)
 line("  A gold coin")
 line("  Some silver coins")
 line("  A bronze tinkerer's hammer");line(">")
 nextCommand("strip spider")
 line("You strip the turquoise crystalline spider's body.")
 line("You find its gold coin.")
 line("You find its silver coins.")
 line("You find its bronze tinkerer's hammer.")
 line("[2 sec. delay]");line(">")
 nextCommand("get coin")
 noSend(0.5)
 line("You pick up 1 gold coin.");line(">")
 nextCommand("look");room(" corpse","Some silver coins and a bronze tinkerer's hammer are here.")
 nextCommand("get coin")
 line("You pick up 12 silver coins.");line(">")
 nextCommand("get tinkerer's")
 noSend(0.5)
 line("You pick up a bronze tinkerer's hammer.");line(">")
 nextCommand("look");room(" corpse")
 nextCommand("punch 2nd spider")
elseif arg[3]=="floorloot" then
 snapshot.stale=true
 gmcp.Room.Info={name="Crystal Cavern",num=10657}
 start("brawl")
 entry.run("loot on")
 engine.lootInventoryCount=7
 local function room(bead,quiver)
  line("[Crystal Cavern]")
  if bead then line("A luminous red obsidian bead is here.") end
  line(quiver and "A quiver of sleek birch arrows, a barrel of water, and a backpack are here." or "A barrel of water and a backpack are here.")
  line("You see the 1st turquoise crystalline spider.")
  line("Obvious paths: east west.")
  line(">")
 end
 nextCommand("look");room(true,true)
 if fullCatalog then
  nextCommand("get arrow")
  line("You pick up a quiver of sleek birch arrows.");line(">")
  if engine.needsLook then nextCommand("look");room(true,false) end
 end
 nextCommand("get bead")
 line("You pick up a luminous red obsidian bead.");line(">")
 nextCommand("look");room(false,not fullCatalog)
 nextCommand("punch spider")
elseif arg[3]=="spiderbags" then
 snapshot.stale=true
 gmcp.Room.Info={name="Crystal Cavern",num=10657}
 start("brawl")
 entry.run("loot on")
 local function report(extra)
  nextCommand("inventory")
  line("Items equipped:");line("A light leather buckler [2.4 lbs] (shield arm)")
  line("Items carried:");line("An open large leather backpack [15.0 lbs]")
  line("An open large leather backpack [7.5 lbs]")
  line("Some yellowed ork teeth [0.5 lbs]")
  line("An embroidered lupine hide cloak [2.0 lbs]")
  line("A cracked ruddy clay pottery shard [0.1 lbs]")
  line("A closed crude gold box [1.0 lb]")
  line("A closed delicate silver box [1.0 lb]")
  line("A closed bronze coffer [1.0 lb]")
  line("A closed titanium coffer [1.0 lb]")
  if extra then line("A closed sack [1.0 lb]");line("An open flowery lionskin pouch [1.0 lb]") end
  line("Your inventory totals 35.2 lbs.");line(">")
 end
 nextCommand("look");view("A closed sack is here.")
 report(false)
 nextCommand("get sack");line("You pick up a closed sack.");line(">")
 report(true)
 nextCommand("open sack");line("You open the closed sack.")
 nextCommand("get coin from sack");line("You remove 85 silver coins from your open sack.")
 nextCommand("look in pouch");line("Inside the open flowery lionskin pouch you see a smooth white sharpening stone.")
 -- Locked or closed hard containers must never become soft-bag contents.
 nextCommand("put ork in pouch");line("Sorry, but that cannot hold anything else.")
 nextCommand("look in sack");line("There is nothing inside that.")
 nextCommand("put pouch in sack")
 line("You place the open flowery lionskin pouch within your open sack.")
 for _,pair in ipairs({{"ork","yellowed ork teeth"},{"lupine","embroidered lupine hide cloak"},{"pottery","cracked ruddy clay pottery shard"}}) do
  nextCommand("put "..pair[1].." in sack")
  line("You place the "..pair[2].." within your open sack.")
 end
 assert(engine.lairLoot.itemCount==4 and #engine.lairLoot.pending==0)
 assert(not table.concat(sent,","):match("put box") and not table.concat(sent,","):match("put coffer"))
 assert(not table.concat(sent,","):find("backpack"))
elseif arg[3]=="recoveryroom" then
 snapshot.stale=true
 gmcp.Room.Info={name="Crystal Cavern",num=10656}
 local function room(mobs,player)
  line("[Crystal Cavern]")
  if mobs then line("You see "..mobs..".") end
  if player then line("In the area is "..player.." the Drake.") end
  line("Obvious paths: south* east.")
  line(">")
 end
 local spider="the 1st turquoise crystalline spider"
 local function begin(hp)
  reset(); standing,sitting=true,false
  vitals.hp=hp
  gmcp.Room.Info.num=10656
  entry.run("start","thehunt");entry.run("loot off","thehunt")
  entry.run("wset brawl","thehunt")
  line("Attack strategy set to: Frenzied")
 end
 -- A player and corpses in a clear room must not start a chain of moves.
 begin(49)
 room(spider.." corpse and the 2nd turquoise crystalline spider corpse","Visitor")
 nextCommand("sit")
 line("You sit down."); vitals.position=2;skills()
 nextCommand("treat Tester");line("You tend your wounds.");line("[7 sec. delay]")
 vitals.hp=162;skills();step(7.5)
 assert(sent[#sent]=="stand",table.concat(sent,","))
 line("You stand up.");vitals.position=0;skills()
 nextCommand("show follow");line("You are not in a group.")
 noSend(4);assert(not engine.lowHealthRetreat and not engine.walk)
 -- A live mob still triggers the emergency escape with walking disabled.
 begin(50)
 room(spider,"Ally")
 nextCommand("east")
 gmcp.Room.Info.num=10657; event("gmcp.Room.Info")
 room(nil,"Ally")
 nextCommand("sit")
 line("You sit down."); vitals.position=2;skills()
 nextCommand("treat Tester")
 assert(not engine.walk)
 -- An ignored living bat still occupies a recovery room.
 begin(49);room("the 1st immense lichen bat","Visitor")
 nextCommand("east")
 -- An unrelated player never grants permission to fight.
 begin(186);room(spider,"Visitor")
 nextCommand("show follow"); noSend(0.4)
 line("You are not in a group.");noSend(5)
 begin(186);room(spider,"Visitor")
 nextCommand("show follow"); noSend(5); noSend(5)
 -- Confirmed followers can fight together after a cold start.
 begin(186);room(spider,"Ally")
 nextCommand("show follow")
 line("Ally is following you.");line("Your group has 2 people!")
 nextCommand("punch spider")
 entry.run("status","thehunt")
 assert(table.concat(notices):find("Followers") and table.concat(notices):find("ally"))
 stop()
 local idle=entry.pauseForUpdate()
 assert(idle.wasIdle and idle.party.followers.ally)
 engine.party={followers={}}
 entry.resumeAfterUpdate(idle)
 assert(not engine.running and engine.party.followers.ally)
 begin(186);room(spider,"Ally")
 nextCommand("punch spider")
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
elseif arg[3]=="publictargets" then
 DGHUD=nil
 gmcp.Char.Status={name="Tester",class="Drake",race="Dragon"}
 gmcp.Room.Info={name="Test Area",num=2769}
 for _,setting in ipairs({"wset claws","group off","walk off","scout off","loot off"}) do entry.run(setting,"thehunt") end
 local function see(name,command)
  reset()
  start("claws","You see the 1st "..name..".")
  if command then nextCommand(command) else noSend(1) end
 end
 see("ork","claw ork")
 if fullCatalog then
  see("sea tark","claw tark")
  see("tark shaman","claw shaman")
  see("yellow-skinned ogre shaman","claw ogre")
  see("sea tark (wearing a small gold collar)")
  -- Every catalog entry in an unrestricted area, followed by its pet variant.
  for name,word in pairs(DGCore.modules.monsterCatalog) do
   view("You see the 1st "..name..".")
   if name=="mercenary instructor" then assert(not engine.target)
   else assert(engine.target==word,name) end
   view("You see the 1st "..name.." (wearing a small gold collar).")
   assert(not engine.target,name)
  end
 else
  see("sea tark")
 end
elseif arg[3]=="bagprefix" then
 snapshot.stale=true
 gmcp.Room.Info={name="Crystal Cavern",num=10657}
 start("claws")
 entry.run("walk off","thehunt")
 entry.run("loot on","thehunt")
 nextCommand("look");view();nextCommand("inventory")
 line("Items equipped:")
 line("A copper armor [33.0 lbs] (body armor)")
 line("Items carried:")
 line("An open large leather backpack [12.0 lbs]")
 line("An open large enchanting bag [4.5 lbs]")
 line("An open small flowery leopardskin bag [1.1 lb]")
 line("An open small baggy hemp sack [2.5 lbs]")
 line("A shovel [2.5 lbs]")
 line("Your inventory totals 55.6 lbs.");line(">")
 local p=engine.lairLoot
 local rows=p.inventory
 assert(engine.lairBagSelector(rows,"large enchanting bag")=="bag")
 assert(engine.lairBagSelector(rows,"small flowery leopardskin bag")=="2 bag")
 assert(not engine.lairBagSelector(rows,"large leather backpack"))
 assert(not engine.lairBagSelector({rows[5],rows[3]},"large enchanting bag"))
 assert(not engine.lairBagSelector({rows[3],rows[5],rows[3]},"large enchanting bag"))
 nextCommand("look in bag")
 line("Inside the open large enchanting bag you see a silver dagger.")
 nextCommand("put shovel in bag")
 line("You place the shovel within your open large enchanting bag.")
 view("You see the 1st turquoise crystalline spider.")
 nextCommand("claw spider")
elseif arg[3]=="winged" then
 gmcp.Char.Status={name="Tester",class="None",race="Dragon"}
 gmcp.Room.Info={name="Crystal Cavern",num=10657}
 state.spells={known=true,items={{number=2,name="dragon vigor"}}}
 state.runes={items={{name="Dragon",remaining=53},{name="Vigor",remaining=45}}}
 entry.run("vigor auto","thehunt")
 vitals.fatigue=20;state.runes_read_at=now
 start("claws","You see the 1st turquoise crystalline spider.")
 line("You are Another Dragon, a 1st stage Dragon.")
 assert(engine.dragonHuntStage()=="")
 nextCommand("info")
 line("You are Tester Example, a massive boned and muscular bodied 125 year old Chaotic Male 2nd stage, winged white Dragon.  You are standing.")
 line(">")
 assert(engine.dragonHuntStage()=="dragon/2nd",engine.dragonHuntStage())
 entry.run("status","thehunt")
 assert(notices[#notices]:find("2nd stage Dragon"),notices[#notices])
 nextCommand("invoke 2 at Tester")
elseif arg[3]=="drakeguard" then
 gmcp.Char.Status={name="Tester",class="Drake",race="Dragon"}
 snapshot.age=9
 state.spells={known=true,items={{number=2,name="dragon vigor"}}}
 state.runes={items={{name="Dragon",remaining=53},{name="Vigor",remaining=45}}}
 entry.run("vigor 2","thehunt")
 vitals.fatigue=10;state.runes_read_at=now
 start("claws",mob)
 nextCommand("invoke 2 at Tester")
 line("Weaving those runes cost you 3 FPs.");line("[4 sec. delay]")
 line("Dozens of sparkling silver lights suddenly swirl around your body!")
 vitals.fatigue=5;skills();noSend(5)
 entry.run("debug","thehunt")
 assert(notices[#notices]:find("Waiting for pulses"),notices[#notices])
 vitals.fatigue=7;skills();noSend(1)
 vitals.fatigue=8;skills();nextCommand("claw golem")
 reset();vitals.fatigue=3;state.runes_read_at=now
 start("claws",mob);noSend(1)
 vitals.fatigue=4;skills();nextCommand("invoke 2 at Tester")
 reset();vitals.fatigue=6;state.runes.items[2].remaining=9;state.runes_read_at=now
 start("claws",mob);noSend(1)
 entry.run("debug","thehunt")
 assert(notices[#notices]:find("Vigor 9"),notices[#notices])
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
 combat(20,"claw golem")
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
 combat(21,"claw golem")
 combat(20,"invoke 2 at Tester")
 combat(11,"invoke 2 at Tester")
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
 p.active="reed basket";p.scanned=true;p.itemCount=0;p.bagCounts={["reed basket"]=0}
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
elseif arg[3]=="longspear" or arg[3]=="chestcoins" or arg[3]=="lockedchest" or arg[3]=="bulky"
    or arg[3]=="waitfordrop" or arg[3]=="largechest" then
 snapshot.stale=true
 start("brawl")
 entry.run("loot on")
 local which=arg[3]
 local sack,box,pouch="crafted hemp sack","scuffed steelwood box","large enchanting bearskin pouch"
 local chest,coffer="large shiny titanium chest","bronze coffer"
 local spear,mace="two-handed longspear","steelwood handled iron flanged mace"
 local function report()
  nextCommand("inventory")
  line("Items equipped:")
  line("A copper armor [33.0 lbs] (body armor)")
  line("A grey sash of Unknown [0.2 lbs] (on belt)")
  line("Items carried:")
  line("An open large leather backpack [17.8 lbs]")
  line("An open crafted hemp sack [1.5 lb]")
  line("An open scuffed steelwood box [5.1 lbs]")
  if which~="waitfordrop" then line("An open large enchanting bearskin pouch [8.6 lbs]") end
  if which=="bulky" or which=="lockedchest" then line("An open bronze coffer [1.5 lb]") end
  if which=="chestcoins" or which=="lockedchest" then line("A closed large shiny titanium chest [7.7 lbs]") end
  if which=="largechest" then
   line("An open small bronze chest [1.0 lb]")
   line("An open large shiny titanium chest [7.5 lbs]")
  end
  if which=="bulky" then line("A steelwood handled iron flanged mace [2.5 lbs]")
  else line("A two-handed longspear [5.0 lbs]") end
  line("A steelwood handled iron flanged mace [2.5 lbs]")
  line("Your inventory totals 68.5 lbs.");line(">")
 end
 local function put(item,key,dest,outer)
  nextCommand("put "..key.." in "..dest)
  line("You place the "..item.." within your open "..outer..".")
 end
 local function inspectSack()
  nextCommand("look in sack");line("Inside the open crafted hemp sack you see a quiver of painted yew arrows.")
 end
 nextCommand("look");view()
 report()
 local p=engine.lairLoot
 if which=="longspear" then
  nextCommand("look in pouch");line("Inside the open large enchanting bearskin pouch you see a worn leather money belt.")
  put(spear,"longspear","pouch",pouch)
  put(mace,"flanged","pouch",pouch)
 elseif which=="largechest" then
  nextCommand("look in 2 chest");line("There is nothing inside that.")
  put(spear,"longspear","2 chest",chest)
  inspectSack();put(mace,"flanged","sack",sack)
 elseif which=="waitfordrop" then
  inspectSack();put(mace,"flanged","sack",sack)
  assert(#p.pending==1 and p.pending[1].name==spear and not engine.planPacking(p))
  view("A closed large shiny titanium chest is here.")
  nextCommand("get chest");line("You pick up a closed large shiny titanium chest.")
  nextCommand("inventory");line("Items equipped:");line("Items carried:")
  line("An open crafted hemp sack [4.0 lbs]");line("An open scuffed steelwood box [5.1 lbs]")
  line("A two-handed longspear [5.0 lbs]");line("A closed large shiny titanium chest [7.7 lbs]")
  line("Your inventory totals 21.8 lbs.")
  nextCommand("open chest");line("You open the closed large shiny titanium chest.")
  nextCommand("get coin from chest");line([[I don't see any "coin" in there!]])
  nextCommand("look in chest");line("There is nothing inside that.")
  put(spear,"longspear","chest",chest)
 elseif which=="bulky" then
  inspectSack();nextCommand("put flanged in sack")
  line("It's too small to hold something that large!")
  nextCommand("look in coffer");line("There is nothing inside that.")
  put(mace,"flanged","coffer",coffer)
  assert(p.rejectedNests[mace][sack] and not p.retired[sack])
  nextCommand("put flanged in coffer")
  line("It's too small to hold something that large!")
  nextCommand("look in coffer");line("Inside the open bronze coffer you see a "..mace..".")
  nextCommand("look in box");line("Inside the open scuffed steelwood box you see a closed old tattered vellum encyclopedia.")
  nextCommand("put flanged in box");line("It's too small to hold something that large!")
  nextCommand("look in pouch");line("There is nothing inside that.")
  put(mace,"flanged","pouch",pouch)
 else
  if which=="lockedchest" then
   nextCommand("look in coffer");line("There is nothing inside that.")
   nextCommand("put longspear in coffer");line("It's too small to hold something that large!")
  end
  report()
  nextCommand("open chest")
  if which=="lockedchest" then
   line("It's locked.")
   nextCommand("look in pouch");line("There is nothing inside that.")
   put(spear,"longspear","pouch",pouch)
   put(mace,"flanged","pouch",pouch)
  else
   line("You open the closed large shiny titanium chest.")
   nextCommand("get coin from chest");line("You remove 1 gold coin from your open large shiny titanium chest.")
   nextCommand("get coin from chest");line("You remove 8 silver coins from your open large shiny titanium chest.")
   nextCommand("look in chest");line("There is nothing inside that.")
   put(spear,"longspear","chest",chest)
   inspectSack();put(mace,"flanged","sack",sack)
  end
 end
 assert(#p.pending==0 and engine.running and not engine.containerWork)
 assert(not table.concat(sent,","):match("backpack"))
 view(mob);nextCommand("punch golem")
elseif arg[3]=="sackfull" or arg[3]=="weightlimit" or arg[3]=="checkweight" or arg[3]=="checknest" or arg[3]=="loadchoice" or arg[3]=="nofit"
    or arg[3]=="carryall" or arg[3]=="inspectfail" or arg[3]=="barrel" or arg[3]=="usecalfhide" then
 snapshot.stale=true
 start("brawl")
 entry.run("loot on")
 local which=arg[3]
 local sack,bag,pouch="crafted hemp sack","large discolored burlap bag","large enchanting bearskin pouch"
 local box,chest,small="large dented titanium box","large shiny titanium chest","small faded burlap bag"
 local mace,helm="steelwood handled iron flanged mace","slick hardened snakeskin helm"
 local carry="multicolored patched cotton carry-all"
 local function inside(selector,name,contents)
  nextCommand("look in "..selector)
  line("Inside the open "..name.." you see "..contents..".")
 end
 local function put(selector,item,to,outer)
  nextCommand("put "..selector.." in "..to)
  line("You place the "..item.." within your open "..outer..".")
 end
 local function report(rows)
  nextCommand("inventory");line("Items equipped:")
  line("A copper armor [33.0 lbs] (body armor)")
  line("A closed clerical bag [0.1 lb] (on belt)")
  line("Items carried:");line("An open large leather backpack [17.8 lbs]")
  for _,row in ipairs(rows) do line(row) end
  line("Your inventory totals 100.0 lbs.");line(">")
 end
 local function open(name,weight) return "An open "..name.." ["..weight.." lbs]" end
 local function loose(name) return "A "..name.." [2.5 lbs]" end
 local function heavy() line("Sorry, but that's too heavy to put in there.") end
 local function full() line("Sorry, but that cannot hold anything else.") end
 nextCommand("look")
 if which=="carryall" then
  view("A closed "..carry.." is here.")
  report({})
  nextCommand("get carry");line("You pick up a closed "..carry..".")
  report({"A closed "..carry.." [2.5 lbs]"})
  nextCommand("open carry");line("You open the closed "..carry..".")
  nextCommand("get coin from carry");line("You remove 12 silver coins from your open "..carry..".")
  inside("carry",carry,"a small pearl")
 else view() end
 local p=engine.lairPacking()
 if which=="sackfull" then
  report({open(sack,11.5),open(pouch,19.1),open(chest,7.5),open(small,1.1),open(box,5.5),loose(mace),loose(helm)})
  inside("sack",sack,"a quiver of painted yew arrows, a "..mace..", a "..mace..", a "..mace..", and a "..mace)
  put("flanged",mace,"sack",sack)
  nextCommand("put helm in sack");full()
  nextCommand("look in sack")
  line("Inside the open "..sack.." you see a "..mace..", a "..mace..", a steelwood handled iron")
  line("flanged mace, a "..mace..", a "..mace..", and a quiver of painted yew arrows.")
  assert(p.bagCounts[sack]==6 and p.retired[sack])
  inside("box",box,"a marble")
  put("sack","open "..sack,"box",box)
  inside("pouch",pouch,"a worn leather money belt")
  put("helm",helm,"pouch",pouch)
  assert(p.bagCounts[box]==2 and not p.retired[sack])
 elseif which=="weightlimit" then
  report({open(carry,32.5),loose(mace),loose("bronze rapier"),
      "Some light antique bronze battle-plating [30.0 lbs]","A "..helm.." [0.5 lb]"})
  inside("carry",carry,"a marble")
  nextCommand("put flanged in carry")
  line("You expend 1 fatigue keeping up the dragon vigor on yourself.")
  line("You feel invigorated!")
  heavy()
  -- Skip both the equal-weight rapier and heavier armor. Still try a light helm.
  put("helm",helm,"carry",carry)
  assert(#p.pending==3 and not engine.planPacking(p))
  assert(p.inventory[4].rejectedWeight==2.5)
  -- A different open container can take the heavier items immediately.
  p.inventory[#p.inventory+1]={bag=box,name=box,carried=true,keyword="box",state="open",weight=5.5,quantity=1}
  inside("box",box,"a marble")
  nextCommand("put carry in box");heavy()
  assert(p.inventory[#p.inventory].rejectedWeight==33)
  inside("carry",carry,"a marble and a "..helm)
  put("flanged",mace,"box",box)
  put("rapier","bronze rapier","box",box)
  put("battle-plating","light antique bronze battle-plating","box",box)
 elseif which=="checkweight" then
  report({open(bag,23.1),open(pouch,19.1),open(chest,7.5),open("scuffed steelwood box",5.1),
      open(box,5.5),open(small,1.1),loose(mace)})
  inside("2 bag",bag,"an open "..sack..", a closed "..carry..", and a "..helm)
  nextCommand("put flanged in 2 bag");heavy()
  inside("2 box",box,"a marble")
  put("2 bag","open "..bag,"2 box",box)
  inside("chest",chest,"a scorched platinum chain")
  put("flanged",mace,"chest",chest)
  assert(p.bagCounts[box]==2 and p.bagCounts[chest]==2)
 elseif which=="checknest" then
  report({open(pouch,19.4),open("scuffed steelwood box",5.1),open(box,31.1),open(chest,12.5),
      open("dented bronze coffer",4.5),loose("bronze rapier"),loose(mace)})
  inside("pouch",pouch,"a worn leather money belt and a two-handed longspear")
  nextCommand("put rapier in pouch");full()
  inside("chest",chest,"a scorched platinum chain")
  nextCommand("put pouch in chest");heavy()
  inside("coffer","dented bronze coffer","a small jade statue")
  put("pouch","open "..pouch,"coffer","dented bronze coffer")
  -- The chest still accepts a smaller item after the heavy pouch failed.
  put("rapier","bronze rapier","chest",chest)
  put("flanged",mace,"chest",chest)
  assert(p.bagCounts[chest]==3 and not p.retired[chest])
 elseif which=="loadchoice" then
  report({open("large crude silver chest",30),open(chest,31.9),open(box,31.1),
      open("dusty iron chest",7),loose(mace),loose(mace)})
  inside("3 chest","dusty iron chest","a closed reed basket")
  put("flanged",mace,"3 chest","dusty iron chest")
  put("flanged",mace,"3 chest","dusty iron chest")
 elseif which=="barrel" then
  report({open("large crude silver chest",30),open("dented bronze coffer",26),loose(mace)})
  inside("chest","large crude silver chest","a large barrel of water")
  inside("coffer","dented bronze coffer","a small jade statue")
  put("flanged",mace,"coffer","dented bronze coffer")
  assert(not table.concat(sent,","):find("barrel") and not table.concat(sent,","):find("in chest, put"))
 elseif which=="usecalfhide" then
  local spike="crudely sharpened obsidian spike"
  report({open(small,1.1),open("faded calfhide bag",1.1),open(chest,31.9),loose("bronze rapier"),loose(mace),loose(spike)})
  inside("3 bag","faded calfhide bag","a worn leather money belt")
  put("rapier","bronze rapier","3 bag","faded calfhide bag")
  put("flanged",mace,"3 bag","faded calfhide bag")
  inside("2 bag",small,"a gleaming tiger's eye quartz marble")
  put("spike",spike,"2 bag",small)
 elseif which=="nofit" then
  report({open(sack,14),open(chest,24),open("scuffed steelwood box",5.1),loose(mace)})
  inside("sack",sack,"a quiver of painted yew arrows")
  nextCommand("put flanged in sack");full()
  inside("box","scuffed steelwood box","a closed old tattered vellum encyclopedia")
  nextCommand("put sack in box");line("It's too small to hold something that large!")
  inside("chest",chest,"a scorched platinum chain")
  nextCommand("put sack in chest");heavy()
  nextCommand("put flanged in box");line("It's too small to hold something that large!")
  nextCommand("put flanged in chest");heavy()
  assert(#p.pending==1 and p.pending[1].name==mace and p.retired[sack])
  assert(not engine.planPacking(p) and not engine.planPacking(p))
  assert(not table.concat(sent,","):find("backpack") and not table.concat(sent,","):find("drop "))
  view(mob);nextCommand("punch golem")
  print("PASS",which,table.concat(sent,", "))
  return
 elseif which=="inspectfail" then
  report({open(bag,25),open(box,5.5),open(chest,7.5),loose(mace)})
  inside("2 bag",bag,"an open "..sack)
  nextCommand("put flanged in 2 bag");heavy()
  nextCommand("look in box");noSend(13)
  inside("chest",chest,"a scorched platinum chain")
  put("2 bag","open "..bag,"chest",chest)
  put("flanged",mace,"chest",chest)
  assert(not engine.retrying.container and p.bagCounts[box]==false)
 end
 assert(engine.running and #engine.lairLoot.pending==0 and not engine.containerWork)
 assert(not table.concat(sent,","):find("backpack") and not table.concat(sent,","):find("put chest"))
 view(mob);nextCommand("punch golem")
elseif arg[3]=="softfirst" or arg[3]=="oversized" or arg[3]=="squeeze" or arg[3]=="nesttimeout" or arg[3]=="trychest" then
 snapshot.stale=true
 start("brawl")
 entry.run("loot on")
 local chest, first, second = "large gilded steelwood chest", "small striped canvas pouch", "small cheap leather pouch"
 local mace="steelwood handled iron flanged mace"
 local crowded=arg[3]=="squeeze" or arg[3]=="nesttimeout"
 local function inventory()
  nextCommand("inventory")
  line("Items equipped:")
  line("A copper armor [33.0 lbs] (body armor)")
  line("A grey sash of Unknown [0.2 lbs] (on belt)")
  line("Items carried:")
  line("An open large leather backpack [17.8 lbs]")
  line("An open "..chest.." [22.2 lbs]")
  line("An open "..first.." [1.2 lb]")
  if arg[3]~="oversized" then line("An open "..second.." [3.5 lbs]") end
  if crowded then line("16 copper coins [0.1 lbs]")
  else line("A "..mace.." [2.5 lbs]") end
  line("Your inventory totals 79.8 lbs.");line(">")
 end
 nextCommand("look");view();inventory()
 local p=engine.lairLoot
 local function seeChest()
  nextCommand("look in chest")
  line("Inside the open "..chest.." you see a "..mace..", a "..mace..", a steelwood handled iron")
  line("flanged mace, an open large filthy buckskin sack, and a closed canvas sack.")
 end
 assert(not engine.nestAllowed(chest,first) and not engine.nestAllowed(chest,"filthy silver chest"))
 assert(not engine.nestAllowed("large leather bag",second) and not engine.nestAllowed("open large leather backpack",chest))
 assert(engine.nestAllowed(first,chest))
 if crowded then seeChest() end
 nextCommand("look in pouch");line("Inside the open "..first.." you see a cold cherry tart.")
 if crowded then
  nextCommand("look in 2 pouch");line("Inside the open "..second.." you see a closed raccoonskin pack.")
  nextCommand("put pouch in 2 pouch")
  if arg[3]=="nesttimeout" then
   expected("look",14)
   assert(engine.running and p.rejectedNests[first][second] and not p.inventory and not engine.containerWork)
   view();inventory()
   seeChest()
   nextCommand("look in pouch");line("Inside the open "..first.." you see a cold cherry tart.")
   nextCommand("look in 2 pouch");line("Inside the open "..second.." you see a closed raccoonskin pack.")
  else line("It's too small to hold something that large!");line(">") end
  nextCommand("put pouch in chest");line("You place the open "..first.." within your open "..chest..".")
  assert(engine.lootInventoryCount==21)
  nextCommand("put pouch in chest");line("You place the open "..second.." within your open "..chest..".")
  assert(engine.lootInventoryCount==20 and p.bagCounts[chest]==7)
 elseif arg[3]=="softfirst" then
  nextCommand("put flanged in pouch");line("You place the "..mace.." within your open "..first..".")
  assert(p.bagCounts[first]==2 and #p.pending==0 and not engine.planPacking(p))
 elseif arg[3]=="oversized" then
  nextCommand("put flanged in pouch");line("It's too small to hold something that large!")
  assert(not p.retired[first] and p.rejectedNests[mace][first])
  seeChest()
  nextCommand("put flanged in chest");line("You place the "..mace.." within your open "..chest..".")
  assert(p.bagCounts[chest]==6 and #p.pending==0)
 else
  nextCommand("put flanged in pouch");line("Sorry, but that cannot hold anything else.")
  seeChest()
  nextCommand("put pouch in chest");line("You place the open "..first.." within your open "..chest..".")
  nextCommand("look in pouch");line("Inside the open "..second.." you see a closed raccoonskin pack.")
  nextCommand("put flanged in pouch");line("You place the "..mace.." within your open "..second..".")
  assert(p.bagCounts[second]==2 and #p.pending==0)
 end
 assert(engine.running and not engine.containerWork and not engine.retrying.container)
 assert(not table.concat(sent,","):match("put chest") and not table.concat(sent,","):match("backpack"))
 view(mob);nextCommand("punch golem")
elseif arg[3]=="nest" or arg[3]=="biggerbag" then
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
 assert(engine.isDepositBox("safety-deposit box") and engine.isDepositBox("safety deposit box"))
 line("Inside the open dirty lionskin pouch you see 5 acorns.")
 nextCommand("put flanged in pouch")
 if arg[3]=="biggerbag" then
  line("You place the steelwood handled iron flanged mace within your open dirty lionskin pouch.")
  assert(engine.lairLoot.itemCount==6 and not engine.lairLoot.full and #engine.lairLoot.pending==0)
  print("PASS",arg[3],table.concat(sent,", "))
  return
 end
 line("Sorry, but that's too heavy to put in there.")
 inv()
 nextCommand("open basket");line("You open the closed reed basket.")
 nextCommand("get coin from basket");line([[I don't see any "coin" in there!]])
 nextCommand("look in basket");line("There is nothing inside that.")
 nextCommand("put pouch in basket");line("You place the open dirty lionskin pouch within your open reed basket.")
 nextCommand("put flanged in basket")
 line("You place the steelwood handled iron flanged mace within your open reed basket.")
 assert(engine.lairLoot.itemCount==2 and #engine.lairLoot.pending==0)
 assert(not table.concat(sent,","):find("backpack"))
elseif arg[3]=="backpacks" then
 assert(not engine.backpackEnabled)
 entry.run("bac on","thehunt")
 assert(engine.backpackEnabled,table.concat(notices," "))
 local api=DGCore and DGCore.modules.huntPacks
 if api and api.load("Tester").beginRun then
  local bag="large leather backpack"
  local function inventory(extra)
   line("Items equipped:")
   line("An iron shield [4.0 lbs] (left hand)")
   line("Items carried:")
   line("An open large leather backpack [7.5 lbs]")
   line("An open large leather backpack [9.0 lbs]")
   line("A short iron mace [2.0 lbs]")
   if extra then line(extra.." [1.0 lb]") end
   line("Your inventory totals 22.5 lbs.")
  end
  local function begin(restart)
   local n=#sent
   entry.run("start","thehunt")
   if #sent==n then nextCommand("inventory") else assert(sent[#sent]=="inventory",table.concat(sent,",")) end
   inventory()
   nextCommand("look in backpack")
   line("Inside the open large leather backpack you see a short iron rapier, an iron shield,")
   line("a small lantern, and a wooden torch.")
   nextCommand("look in 2 backpack")
   line(restart and "Inside the open large leather backpack you see a mining pick." or "There is nothing inside that.")
   nextCommand("look")
   assert(engine.packSession and engine.packSession.phase=="ready")
   assert(not engine.packSession.book:canStore(bag,"iron shield"))
  end
  begin(false)
  view("A mining pick is here.")
  nextCommand("inventory");inventory()
  nextCommand("get mining");line("You pick up a mining pick.")
  -- Use the acknowledged pickup in the current inventory.
  nextCommand("put mining in backpack")
  assert(not api.load("Tester"):pending())
  line("Sorry, but that cannot hold anything else.")
  assert(not engine.gearInventoryFull and engine.lootInventoryCount==5)
  nextCommand("put mining in 2 backpack")
  line("You place the mining pick within your open large leather backpack.")
  assert(not engine.gearInventoryFull and engine.lootInventoryCount==4)
  assert(api.load("Tester"):pending() and not api.load("Other"):pending())
  reset()
  begin(true)
  assert(api.load("Tester").data[bag].loot["mining pick"]==1)
  assert(api.load("Tester").data[bag].base["wooden torch"]==1)
  assert(not engine.packEligible("iron shield") and not engine.packEligible("wooden torch"))
  view("A closed reed basket is here.")
  nextCommand("inventory");inventory()
  nextCommand("get basket");line("You pick up a closed reed basket.")
  nextCommand("inventory");inventory("A closed reed basket")
  nextCommand("open basket");line("You open the closed reed basket.")
  nextCommand("get coin from basket");line([[I don't see any "coin" in there!]])
  nextCommand("look in basket");line("There is nothing inside that.")
  nextCommand("put basket in backpack")
  line("It's too small to hold something that large!")
  nextCommand("put basket in 2 backpack")
  line("Sorry, but that's too heavy to put in there.")
  assert(not engine.storeBackpack(engine.lairLoot))
  assert(not api.load("Tester").data[bag].loot["reed basket"])
  entry.run("backpack off")
  assert(not engine.packSession and api.load("Tester"):pending())
  stop()
  line("You remove the mining pick from your open large leather backpack.")
  assert(not api.load("Tester"):pending())
  reset()
  entry.run("start","thehunt")
  view("You see the 1st silver golem.")
  entry.run("backpack on","thehunt")
  nextCommand("inventory")
  inventory()
  nextCommand("look in backpack")
  line("Inside the open large leather backpack you see a short iron rapier.")
  nextCommand("look in 2 backpack")
  line("There is nothing inside that.")
  step(1)
  assert(engine.packSession.phase=="ready" and engine.packSession.checked==2)
  assert(api.load("Tester"):personal()["short iron mace"])
  stop()
  gmcp.Char.Status.name="Other"
  entry.run("status")
  assert(not engine.backpackEnabled)
 else
  entry.run("start")
  assert(engine.running and not engine.packSession)
 end
else error("Unknown scenario")
end
print("PASS",arg[3],table.concat(sent,", "))
