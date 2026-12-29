# The options window's page icons (sources)

Fifteen square pictures, one per page of the options window and one for its links button,
painted with an image model in November and December 2026 in the style of a classic fantasy MMO's own item icons:
one chunky object, a bold dark outline, a few tones of hand-painted shading, a
plain coloured ground that runs to every edge. `python tools/make_menu_icons.py` turns them into
`Textures/Menu/<Name>.tga` (64 x 64), which is what ships; this folder does not.

| File | Page | Object |
|---|---|---|
| icon-start.jpg | Home | a rolled map |
| icon-who.jpg | Buffs I give | a hand holding a rune stone |
| icon-people.jpg | People | two travellers, one in a helm, one in a hood |
| icon-when.jpg | Top-ups and favours | an hourglass |
| icon-say.jpg | Words and emotes | a quill in an inkwell |
| icon-look.jpg | Prompt look | a paint brush and pot |
| icon-profiles.jpg | Profiles | two tomes |
| icon-diagnostics.jpg | Diagnostics | a spyglass |
| icon-fight.jpg | In a fight | two crossed swords |
| icon-quiet.jpg | When I hold back | a snuffed candle with a brass snuffer |
| icon-self.jpg | My own buffs | a hand mirror with a star in its glass |
| icon-pet.jpg | Pets | a leather collar with a paw-print tag |
| icon-services.jpg | Services | a loaf against a blue jug |
| icon-extras.jpg | Extras | a satchel with a loaf and a flask |
| icon-achievements.jpg | Achievements | a crimson shield with a laurel and a star |
| icon-links.jpg | the Manners links button | a sealed letter |

To change one, replace its picture here and run the tool; never edit a texture.
A new one is painted with two of these as the pictures to follow, and has to read at 16 px
on the sidebar's dark ground: an object on black vanishes there.
