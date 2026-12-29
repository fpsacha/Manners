import subprocess,sys,os,glob
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
S=os.path.dirname(os.path.abspath(__file__)); G="tools/gemini.py"
ST=("A hand-painted picture in the manner of a 2004 World of Warcraft loading screen, by the same painter as the reference picture (take its matte brushwork, blocky shapes and dusk palette, not its scene). It is a small card in a menu, so it must be understood in one second at the size of a stamp: ONE clear thing happening, two or three big simple shapes, strong light-against-dark silhouettes, almost no small detail. "
 "The figures are the subject and fill about half the picture's height, chunky Warcraft builds with huge shoulder plates, seen from behind or from the side with hoods, helmets or hair hiding most of the face. The action sits in the upper two thirds; the lowest third is plain dark ground. Visible broad brush strokes, dusk blue shadows and one warm ochre light. No glow round people, no sparkles, nobody posing at the viewer. No lettering, no border, no interface. Scene: ")
V={"friend":"at a campfire a cloaked priest stands behind a big seated warrior and lays one hand firmly on his shoulder plate; the warrior turns his helmet up toward the priest.",
 "party":"five very different adventurers, a huge horned tauren, an orc, a night elf, a dwarf and a gnome, stand shoulder to shoulder seen from behind, black against the bright mouth of a cave.",
 "passer":"two strangers meet on a country road at dusk, one with a huge pack walks past to the right, the other, on the left, raises a hand to greet him; open sky behind them.",
 "services":"a hooded mage behind a rough market table hands a loaf and a jug across to a waiting dwarf seen from behind.",
 "pets":"a stout dwarf hunter kneels and scratches the neck of a big bear that sits beside him, both seen from the side.",
 "achievements":"an orc on tiptoe hangs a big round shield on a wall that already holds two others, seen from behind."}
def run(a):
    k,n=a; p=f"{k}{n}"
    if os.path.exists(f"{S}/cards2/{p}-01.jpg"): return p,"have it"
    try: r=subprocess.run([sys.executable,G,"--out",S+"/cards2","--prefix",p,"--count","1","--aspect","1:1","--size","1K","--ref",S+"/load/friend-01.jpg" if n%2 else S+"/load/passer-01.jpg","--prompt",ST+V[k]],capture_output=True,text=True,timeout=52); return p,(r.stdout+r.stderr).strip()[-24:]
    except subprocess.TimeoutExpired: return p,"timed out"
if __name__=="__main__":
    with ThreadPoolExecutor(9) as ex:
        for r in ex.map(run,[(k,n) for k in V for n in (1,2,3)]): print(*r,flush=True)
    o=Image.new("RGB",(6*290,3*290),(20,22,28))
    for i,k in enumerate(V):
        for n in (1,2,3):
            p=f"{S}/cards2/{k}{n}-01.jpg"
            if os.path.exists(p): o.paste(Image.open(p).convert("RGB").resize((284,284),Image.LANCZOS),(i*290,(n-1)*290))
    o.save(S+"/cards2/sheet.png")
