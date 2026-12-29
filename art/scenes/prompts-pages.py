import subprocess,sys,os
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
S=os.path.dirname(os.path.abspath(__file__)); G="tools/gemini.py"
ST=("A hand-painted picture in the manner of a 2004 World of Warcraft loading screen. Take ONLY the brushwork and the blocky shapes from the reference picture: not its scene, not its people, not its colours. Seen at the size of a stamp it must say at once what is happening: ONE action, two or three big shapes, strong silhouettes against a lighter ground, almost no small detail. "
 "Chunky Warcraft builds with huge shoulder plates, seen from the side or behind, faces mostly hidden by hoods, helmets or hair. Matte paint, broad visible strokes. Magic, where the scene has it, is a small flat painted shape of one colour in the hand, like a brush mark: no bloom, no rays, no sparkles, no halo round people. Nobody poses at the viewer. No lettering, no border, no interface. ")
WIDE="It is a wide page header: the subject stands in the RIGHT half with clear room above the heads and the feet inside the picture; the LEFT half is plain and dark, almost empty. "
SQ="It is a square card: the subject fills the middle, heads clear of the top edge; the lowest quarter is plain dark ground. "
V={
 "general":(WIDE,"Colours: deep teal night, gold candlelight. Scene: outside an inn a hooded mage lays a hand holding a small flat blue rune on the shoulder plate of a tired armoured dwarf, who looks round in surprise."),
 "who":(WIDE,"Colours: violet and parchment. Scene: a priest at a lectern runs a finger down an enormous open spell book, and three different simple painted runes, one gold, one blue, one green, hang in the air over the pages for him to choose from."),
 "when":(WIDE,"Colours: dusty rose sunset and sand. Scene: a gnome turns over an hourglass as tall as himself whose last sand has just run out, a big warrior beside him tapping his foot, waiting."),
 "quiet":(WIDE,"Colours: moonlit blue and silver, one small candle. Scene: a night elf puts a finger to the lips and holds up a flat palm to stop a priest whose hand is already raised with a small gold rune; behind them people sleep in inn beds."),
 "click":(WIDE,"Colours: meadow green and butter yellow morning. Scene: a troll with a big mohawk bows low with one arm swept wide, thanking a human priest of nearly the same size, who raises a hand in answer."),
 "self":(WIDE,"Colours: warm red tent cloth and brass. Scene: a mage alone before a tall standing mirror presses a small flat blue rune to her OWN chest, her reflection does the same; three potion flasks and a roast on a chest at her side."),
 "combat":(WIDE,"Colours: scorched red and black smoke. Scene: in the middle of a fight a priest behind a crouching shield warrior reaches out and presses a small flat gold rune onto the warrior's back, while a huge ogre swings a club down at the shield."),
 "services":(WIDE,"Colours: lantern orange and plum market dusk. Scene: a mage at a rough table hands a stack of bread and a blue water jug to the first of a short queue of dusty adventurers holding out empty hands."),
 "pet":(WIDE,"Colours: forest green and moss with one amber light. Scene: a dwarf hunter with a braided beard holds a big raw steak out to a huge sitting bear, which leans in to sniff it."),
 "profiles":(WIDE,"Colours: slate and copper torchlight. Scene: a troll scratches his chin before three armour stands wearing three quite different outfits, a blue mage robe, a golden plate armour, a green hunter's hide, one empty stand beside them."),
 "diagnostics":(WIDE,"Colours: brass yellow and engine-room green. Scene: a gnome in goggles holds a big magnifying glass to the open side of a brass clockwork machine as tall as himself, looking for the broken cog, a lantern on the floor."),
 "card-friend":(SQ,"Colours: teal dusk and gold. Scene: two travellers face each other on a road, a priest and a mage, each reaching out a hand to the other: a small flat gold rune in the one hand, a small flat blue rune in the other, a fair swap."),
 "card-party":(SQ,"Colours: torch orange and cave brown. Scene: at a dungeon door a robed priest stands before a row of four adventurers, a tauren, an orc, an elf and a gnome, one hand raised over them with a small flat gold rune, the others waiting their turn."),
 "card-passer":(SQ,"Colours: open pale blue sky, dry gold grass. Scene: a mage at the side of a country road holds up a small flat blue rune toward a stranger riding past on a wolf, who turns the head to look."),
 "card-services":(SQ,"Colours: plum evening and lantern orange. Scene: a mage hands a loaf of bread over a market table with one hand while a swirling flat blue doorway, a portal, stands open behind."),
 "card-pets":(SQ,"Colours: forest green and amber. Scene: a dwarf hunter holds out a big raw steak to a huge sitting bear, nose to nose."),
 "card-achievements":(SQ,"Colours: trophy-hall crimson and gold. Scene: an orc on a ladder hangs a big golden shield in the last empty place on a wall of shields.")}
def run(a):
    k,n=a; p=f"{k}{n}"; shape,scene=V[k]
    if os.path.exists(f"{S}/ctx/{p}-01.jpg"): return p,"have"
    try: r=subprocess.run([sys.executable,G,"--out",S+"/ctx","--prefix",p,"--count","1","--aspect","16:9" if shape is WIDE else "1:1","--size","1K","--ref",S+("/cards2/passer1-01.jpg" if n==1 else "/cards2/party1-01.jpg"),"--prompt",ST+shape+scene],capture_output=True,text=True,timeout=55); return p,"ok" if os.path.exists(f"{S}/ctx/{p}-01.jpg") else (r.stdout+r.stderr).strip()[-80:]
    except subprocess.TimeoutExpired: return p,"timed out"
if __name__=="__main__":
    with ThreadPoolExecutor(17) as ex:
        for r in ex.map(run,[(k,n) for n in (1,2) for k in V]):
            if r[1] not in("ok","have"): print(*r,flush=True)
    W=[k for k in V if V[k][0] is WIDE]; C=[k for k in V if V[k][0] is SQ]
    o=Image.new("RGB",(4*484,6*274),(20,22,28))
    for i,k in enumerate(W):
        for n in (1,2):
            p=f"{S}/ctx/{k}{n}-01.jpg"; j=i*2+n-1
            if os.path.exists(p): o.paste(Image.open(p).convert("RGB").resize((480,270),Image.LANCZOS),((j%4)*484,(j//4)*274))
    o.save(S+"/ctx/wide.png")
    o=Image.new("RGB",(6*324,2*324),(20,22,28))
    for i,k in enumerate(C):
        for n in (1,2):
            p=f"{S}/ctx/{k}{n}-01.jpg"
            if os.path.exists(p): o.paste(Image.open(p).convert("RGB").resize((320,320),Image.LANCZOS),(i*324,(n-1)*324))
    o.save(S+"/ctx/cards.png")
