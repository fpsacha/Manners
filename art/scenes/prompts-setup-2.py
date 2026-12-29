import paint19 as p, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
HERO="It is the big opening picture of a guide, very wide: the two figures stand LARGE in the middle-right, whole, heads clear of the top; the left third and the lowest fifth are plain and dark. "
KEY="It is a wide page header: the subject stands in the RIGHT half, whole and large; the LEFT half is plain and dark. "
p.V={"hero":(HERO,"Colours: deep teal dusk, gold and one bright blue. Scene: on a forest road a mage has just pressed a big flat BLUE rune the size of a head onto a warrior's shoulder plate, and at the same moment the warrior, turning round, presses a big flat GOLD rune onto the mage's: a buff returned. The two runes are the brightest things in the picture."),
"key":(KEY,"Colours: brass on dark green. Scene: one HUGE brass key button, square with a blank round-cornered face, as big as a table, set in a stone floor; an armoured hand as big as the button comes down from above with one finger pressing it; from the pressed button a flat GOLD rune springs up. Only the hand, the button and the rune."),
"looks":(KEY,"Colours: crimson and gold workshop light. Scene: a goblin sign painter on a stool holds a brush before a wall of five small picture frames, every frame of a different kind: iron with spikes, gold laurel, wood with antlers, violet crystal, plain silver. The frames are empty."),
"where":(KEY,"Colours: sky blue and sand. Scene: a dwarf carries a big golden picture frame on his shoulder and looks for the right place on a huge empty blue wall, one hand up to measure.")}
jobs=[(k,n) for k in p.V for n in (1,2,3)]
def run(a):
    k,n=a; pre=f"v-{k}{n}"; shape,scene=p.V[k]
    try: subprocess.run([sys.executable,p.G,"--out",p.S+"/wiz","--prefix",pre,"--count","1","--aspect","16:9","--size","1K","--ref",["art/scenes/card-friend.jpg","art/scenes/card-party.jpg","art/scenes/combat.jpg"][n-1],"--prompt",p.ST+shape+scene],capture_output=True,text=True,timeout=75)
    except subprocess.TimeoutExpired: return pre+" late"
with ThreadPoolExecutor(12) as ex: print([r for r in ex.map(run,jobs) if r])
o=Image.new("RGB",(3*484,4*274),(20,22,28))
for i,(k,n) in enumerate(jobs):
    f=f"{p.S}/wiz/v-{k}{n}-01.jpg"
    if os.path.exists(f): o.paste(Image.open(f).convert("RGB").resize((480,270),Image.LANCZOS),((i%3)*484,(i//3)*274))
o.save(p.S+"/wiz/sheet2.png")
