import subprocess,sys,os
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
S=os.path.dirname(os.path.abspath(__file__)); G="tools/gemini.py"
ST=("A hand-painted loading screen of World of Warcraft as in 2004, by the same painter as the reference picture (take its brushwork and palette, not its scene): the PLACE is the subject and any figures are small, a tenth of the picture's height at most, seen from behind or far off. Broad matte gouache strokes left visible, simplified blocky shapes, crooked fat timber and stone, few details, large quiet dark areas, blue-violet shadows against dull ochre light. "
 "Ordinary light, no beams, no sparkles, no haze of glowing dust, nobody posing. Original places and characters. Fills the frame, no lettering, no border, no logo, no interface. ")
V={"buff":("21:9","A mountain pass road at dusk with a fat stone watchtower and a wooden gate; near the right two tiny travellers have stopped to clasp arms. The left half is dark rock and sky."),
 "fight":("21:9","A ruined red-rock canyon fortress under a brown sky; near the right a tiny line of shield bearers holds a broken bridge. The left half is dark cliff."),
 "extras":("21:9","A goblin harbour market at evening, crooked stalls, cranes, awnings and ropes; tiny figures near the right. The left half is dark water and hulls."),
 "friend":("4:3","A campfire clearing among enormous old trees, two tiny travellers by a fallen trunk, one resting a hand on the other's shoulder."),
 "party":("4:3","Five tiny adventurers in a line on a long rope bridge leading to a huge barred dungeon gate in a cliff."),
 "passer":("4:3","A country crossroads with a crooked signpost and a windmill, one tiny traveller with a huge pack walking away."),
 "services":("4:3","A mage's table under an arched stone window: loaves, a water jug, a pile of odd stones and a small stone portal frame, unlit, in the corner. Nobody there."),
 "pets":("4:3","A hunter's lodge porch at dusk: a big boar asleep on the steps, a bowl, a collar on a nail, a bow by the door."),
 "achievements":("4:3","A dim trophy hall of dark timber, plain round shields and antlers on the wall, one dusty empty stand in the middle.")}
def run(k):
    if os.path.exists(f"{S}/load/{k}-01.jpg"): return k,"have it"
    try: r=subprocess.run([sys.executable,G,"--out",S+"/load","--prefix",k,"--count","1","--aspect",V[k][0],"--size","1K","--ref",S+"/nine/s2-01.jpg","--prompt",ST+"Scene: "+V[k][1]],capture_output=True,text=True,timeout=105); return k,(r.stdout+r.stderr).strip()[-30:]
    except subprocess.TimeoutExpired: return k,"timed out"
with ThreadPoolExecutor(9) as ex:
    for r in ex.map(run,V): print(r,flush=True)
o=Image.new("RGB",(1290,3*430),(20,22,28))
for i,k in enumerate(V):
    p=f"{S}/load/{k}-01.jpg"
    if os.path.exists(p): im=Image.open(p).convert("RGB"); im.thumbnail((425,420)); o.paste(im,((i%3)*430,(i//3)*330 if i<3 else 200+(i//3-1)*330))
o.save(S+"/load/sheet.png")
