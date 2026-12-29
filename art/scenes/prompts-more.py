import sys,os; S=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,S)
import subprocess
from concurrent.futures import ThreadPoolExecutor
src=open(S+"/paint15.py",encoding="utf-8").read(); ns={"__file__":S+"/paint15.py"}; exec(src[:src.index("def run(k)")],ns)
V={"myself":"A small mage's tower room seen through its open side at night on a crag, robes on a peg, an armour stand, a mirror; one tiny figure buckles a glove, near the right. The left half is dark sky and rock.",
 "prompt":"A goblin sign painter's yard at dusk, big blank shields and signboards hanging from crooked beams, a ladder; a tiny goblin paints one, near the right. The left half is dark shed wall and sky.",
 "help":"A tall crooked library hall at night, round window, leaning shelves and a long ladder; a tiny gnome with a book at a desk near the right. The left half is dark shelves."}
def run(a):
    k,n=a; r=subprocess.run([sys.executable,ns["G"],"--out",S+"/load","--prefix",f"{k}{n}","--count","1","--aspect","21:9","--size","1K","--ref",S+"/nine/s2-01.jpg","--prompt",ns["ST"]+"Scene: "+V[k]],capture_output=True,text=True,timeout=100); return k,n,(r.stdout+r.stderr).strip()[-24:]
with ThreadPoolExecutor(6) as ex:
    for r in ex.map(run,[(k,n) for k in V for n in (1,2)]): print(*r,flush=True)
from PIL import Image
o=Image.new("RGB",(1300,3*282),(20,22,28))
for i,k in enumerate(V):
    for n in (1,2): o.paste(Image.open(f"{S}/load/{k}{n}-01.jpg").convert("RGB").resize((645,276)),((n-1)*650,i*282))
o.save(S+"/load/sheet3.png")
