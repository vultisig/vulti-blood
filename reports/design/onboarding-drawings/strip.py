import sys
from PIL import Image
out,h,*fs=sys.argv[1:]; h=int(h); im=[Image.open(f).convert('RGB') for f in fs]; im=[i.resize((i.width*h//i.height,h),Image.LANCZOS) for i in im]
W=sum(i.width for i in im)+16*(len(im)+1); o=Image.new('RGB',(W,h+32),(150,150,150)); x=16
for i in im: o.paste(i,(x,16)); x+=i.width+16
o.save(out); print(out,o.size)
