"""Exercise the assembled package with simulated Mudlet and game events."""
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from xml.etree import ElementTree
from zipfile import ZipFile

CASES = "slotrefresh slotrefusal slotscan slottransfer slotloose slotfull equippedonly equippedscan badslots lootlimit backpacks carriedonly inventoryretry inventorypause inventorytimeout inventorycapacity inventoryunsafe tunnelmusic tunnelwalk tunnelrank tunnelarrival tunnelcoins rank cavern groupstrip peerscout stripqueue stripguards loosefirst spiderbags spiderloot floorloot south defaults crowd recoveryroom posture dragon vigor drakeguard winged bagprefix publictargets heart stats packing retry bags reserve limits nest biggerbag softfirst oversized squeeze nesttimeout trychest longspear chestcoins lockedchest bulky waitfordrop largechest sackfull weightlimit checkweight checknest loadchoice carryall inspectfail barrel usecalfhide nofit".split()


def main(archive, core=None):
    with ZipFile(archive) as package:
        root = ElementTree.fromstring(package.read("TheHunt.xml"))
        script = root.findtext(".//Script/script")
        if not script:
            raise ValueError("Missing TheHunt script")
    if core:
        with ZipFile(core) as package:
            shared = ElementTree.fromstring(package.read("DragonGateCore.xml")).findtext(".//Script/script")
            script = "(function()\n" + shared + "\nend)()\n" + script
    with TemporaryDirectory() as work:
        runtime = Path(work) / "TheHunt.lua"
        runtime.write_text(script, encoding="utf-8")
        for case in CASES:
            profile = Path(work) / case
            (profile / "DragonGateCombat" / "TheHunt").mkdir(parents=True)
            (profile / "DragonGateCoreData").mkdir()
            subprocess.run(
                [os.environ.get("LUA", "lua"), Path(__file__).with_name("replay.lua"),
                 runtime, profile, case], check=True,
            )


if __name__ == "__main__":
    main(*sys.argv[1:])
