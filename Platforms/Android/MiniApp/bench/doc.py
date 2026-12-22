# doc.py <out>: writes the markdown file both apps show, about 3300 blocks. Same output every time.
import random,sys
r=random.Random(7); W="the list scroll layout text frame value each when a paragraph measures draws keeps state from one row to another without doing extra work while fingers move quickly over long documents with many different styles inside".split()
def words(n): return ' '.join(r.choice(W) for _ in range(n))
def rich(n):
    o=[]
    while n>0:
        k=r.randint(3,9); n-=k; t=words(k); s=r.random()
        o.append('**%s**'%t if s<.15 else '*%s*'%t if s<.27 else '`%s`'%words(2).replace(' ','.') if s<.42 else '[%s](https://example.com/%d)'%(words(2),r.randint(1,999)) if s<.5 else t)
    return (' '.join(o)).capitalize()+'.'
L=['# A long markdown document','',rich(40),'']
for c in range(1,331):
    L+=['## %d. %s'%(c,words(4).capitalize()),'',rich(r.randint(35,90)),'','### '+words(3).capitalize(),'',rich(r.randint(20,60)),'']
    k=c%4
    if k==0: L+=['- '+rich(r.randint(4,18)) for _ in range(5)]
    if k==1: L+=['```swift']+['    '*r.randint(0,2)+'let %s = %s(%d)  // %s'%(words(1),words(1),r.randint(0,999),words(r.randint(2,9))) for _ in range(9)]+['```']
    if k==2: L+=['> '+rich(30)]
    if k==3: L+=['| Name | Value | Notes |','|---|---|---|']+['| %s | %d | %s |'%(words(1),r.randint(0,9999),words(3)) for _ in range(5)]
    L+=['']
open(sys.argv[1],'w').write('\n'.join(L))
