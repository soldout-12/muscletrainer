from pathlib import Path
import sys
from PIL import Image,ImageDraw
names=sys.argv[1:]
out=Image.new('RGB',(1260,((len(names)+3)//4)*170),'white')
d=ImageDraw.Draw(out)
for i,n in enumerate(names):
 x=i%4*315;y=i//4*170
 for j,k in enumerate([0,35]):
    path=Path('build/studio')/f'{n}{k}.png'
    if path.exists():
        p=Image.open(path).resize((156,137),Image.Resampling.LANCZOS)
        out.paste(p,(x+j*156,y),p.getchannel('A'))
 d.text((x+10,y+140),n,'black')
out.save('build/studio/poses.png')
