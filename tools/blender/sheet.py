import sys
from PIL import Image
o=sys.argv[1]; a=[Image.open(f).convert("RGB") for f in sys.argv[2:]]; h=max(i.height for i in a); s=Image.new("RGB",(sum(i.width for i in a),h)); x=0
for i in a: s.paste(i,(x,0)); x+=i.width
s.thumbnail((2400,1200)); s.save(o)
