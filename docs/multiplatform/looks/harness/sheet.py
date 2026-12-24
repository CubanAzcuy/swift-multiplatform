import sys
from PIL import Image
looks=["breeze","adwaita","cosmic","mintY"]
for kind in ["","-date","-time","-dialog"]:
    for mode in ["light","dark"]:
        im=[Image.open(f"{sys.argv[1]}/{l}-{mode}{kind}@1x.png").convert("RGB") for l in looks]
        w,h=im[0].size
        out=Image.new("RGB",(w*2+12,h*2+12),(128,0,128))
        for i,x in enumerate(im): out.paste(x,((i%2)*(w+12),(i//2)*(h+12)))
        out.save(f"{sys.argv[2]}/four{kind or '-page'}-{mode}.png")
