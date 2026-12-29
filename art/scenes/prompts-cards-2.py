import paint19 as p, os
from concurrent.futures import ThreadPoolExecutor
p.V={"xfriend":(p.SQ,"Colours: teal dusk and pale gold sky. Scene: a priest and a mage stand face to face, close, each pressing a palm to the other's shoulder. Under the priest's palm is a big flat GOLD rune the size of a head, under the mage's palm a big flat BLUE rune the size of a head: they give each other a blessing at the same moment. The two runes are the brightest things in the picture."),
"xparty":(p.SQ,"Colours: torch orange and cave brown. Scene: a robed priest seen from behind in the middle foreground lifts both arms, a big flat GOLD rune the size of a shield between the raised hands, before three adventurers who stand facing him in a row: a horned tauren, an orc and a small gnome. The rune is the brightest thing in the picture.")}
with ThreadPoolExecutor(6) as ex: print(list(ex.map(p.run,[(k,n) for k in p.V for n in (1,2,3)])))
from PIL import Image
o=Image.new("RGB",(6*324,320))
for i,(k,n) in enumerate([(k,n) for k in p.V for n in (1,2,3)]):
    f=f"{p.S}/ctx/{k}{n}-01.jpg"
    if os.path.exists(f): o.paste(Image.open(f).convert("RGB").resize((320,320)),(i*324,0))
o.save(p.S+"/ctx/x.png")
