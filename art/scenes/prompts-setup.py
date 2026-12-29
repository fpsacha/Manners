import paint19 as p, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
p.V={
"silent":(p.SQ,"Colours: moonlit blue-grey, calm. Scene: a hooded priest presses a big flat GOLD rune onto a passing warrior's back with one hand and lays one finger of the other hand on their own lips: the good deed done in silence."),
"thank":(p.SQ,"Colours: butter yellow and meadow green. Scene: a troll with a mohawk bows low, one arm swept wide, to a mage whose hand still holds a small flat BLUE rune."),
"polite":(p.SQ,"Colours: warm tavern amber. Scene: a cheerful armoured human raises a hand in greeting and speaks to a dwarf who turns round, a plain empty cream speech scroll unrolling from the human's mouth like in an old painting. The scroll is completely blank."),
"character":(p.SQ,"Colours: crimson stage curtain and gold. Scene: a tauren in a feathered hat strikes a grand theatrical pose, one hoof forward, one hand on the heart and one flung out, before two delighted gnomes."),
"key":(p.WIDE,"Colours: brass and engine-room green. Scene: a gnome jumps with both feet onto one huge brass key button as big as a table set in the floor; from it a pipe runs to a mage whose raised hand holds a flat GOLD rune."),
"ready":(p.WIDE,"Colours: gold sunrise over blue hills. Scene: a mage sets out on the road at sunrise, staff in one hand, a small flat BLUE rune ready in the other, and travellers coming the other way wave."),
}
jobs=[(k,n) for n in (1,2) for k in p.V]
def run(a):
    k,n=a; pre=f"w-{k}{n}"; shape,scene=p.V[k]
    try: subprocess.run([sys.executable,p.G,"--out",p.S+"/wiz","--prefix",pre,"--count","1","--aspect","16:9" if shape is p.WIDE else "1:1","--size","1K","--ref","art/scenes/card-friend.jpg" if n==1 else "art/scenes/card-party.jpg","--prompt",p.ST+shape+scene],capture_output=True,text=True,timeout=70)
    except subprocess.TimeoutExpired: return pre+" late"
with ThreadPoolExecutor(12) as ex: print([r for r in ex.map(run,jobs) if r])
o=Image.new("RGB",(4*324,3*324),(20,22,28))
for i,(k,n) in enumerate(jobs):
    f=f"{p.S}/wiz/w-{k}{n}-01.jpg"
    if os.path.exists(f): im=Image.open(f).convert("RGB"); im.thumbnail((320,320)); o.paste(im,((i%4)*324,(i//4)*324))
o.save(p.S+"/wiz/sheet.png")
