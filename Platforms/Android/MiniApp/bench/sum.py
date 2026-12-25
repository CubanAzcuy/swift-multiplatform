import re,sys,glob,statistics as st
d=sys.argv[1]; R={}
for f in glob.glob(d+'/*-*.txt'):
    app=f.split('/')[-1].split('-')[0]
    for l in open(f):
        m=re.match(r'(animation|sideways|drag|fling|memory) (.*)',l)
        if m:
            for k,v in re.findall(r'(\w+)=([\d.]+)',m[2]): R.setdefault((m[1],k),{}).setdefault(app,[]).append(float(v))
print('%-10s %-10s %28s %28s  swift/kotlin'%('','','swift median [min-max]','kotlin median [min-max]'))
for (p,k),v in sorted(R.items()):
    a,b=v.get('mini',[0]),v.get('kt',[0]); A,B=st.median(a),st.median(b)
    print('%-10s %-10s %28s %28s  %s'%(p,k,'%.2f [%.2f-%.2f] n%d'%(A,min(a),max(a),len(a)),'%.2f [%.2f-%.2f] n%d'%(B,min(b),max(b),len(b)),'%.2f'%(A/B) if B else '-'))
s={}
import os
for l in (open(d+"/start.txt") if os.path.exists(d+"/start.txt") else []):
    m=re.match(r'(\w+) TotalTime: (\d+)',l)
    if m: s.setdefault(m[1],[]).append(int(m[2]))
    elif 'temp' in l: print(l.strip())
for k,v in s.items(): print('cold start',k,'median',st.median(v),sorted(v))
rounds=len(glob.glob(d+'/mini-*.txt')); short=['%s %s: %d'%(a,p,len(v.get(a,[]))) for (p,k),v in sorted(R.items()) if k=='frames' for a in ('mini','kt') if len(v.get(a,[]))!=rounds]
if not R or short: sys.exit('NOT A RESULT: %d rounds, but some gave no numbers (see the files in %s): %s'%(rounds,d,short or 'all'))
