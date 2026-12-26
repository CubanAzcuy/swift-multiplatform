import re,sys,statistics as st
runs,cur={},{'cpu':[],'up':[]}
for l in open(sys.argv[1]):
    app,_,x=l.rstrip().partition('|')
    if x=='END':
        if len(cur['cpu'])!=2 or len(cur['up'])!=2 or not cur.get('frames'): sys.exit('NOT A RESULT: a run of %s gave only %s'%(app,cur))
        ms=(cur['cpu'][1]-cur['cpu'][0])*10; s=cur['up'][1]-cur['up'][0]
        runs.setdefault(app,[]).append({'ms a frame':ms/cur['frames'],'frames a second':cur['frames']/s,'processor %':ms/s/10,'late %':cur.get('late',0),'median ms':cur.get('p50',0),'90th ms':cur.get('p90',0),'99th ms':cur.get('p99',0),'memory MB':cur.get('mem',0)})
        cur={'cpu':[],'up':[]}; continue
    if re.match(r'\d+ \(.*\) \w ',x):
        f=x.rsplit(')',1)[1].split(); cur['cpu'].append(int(f[11])+int(f[12]))      # utime and stime, in hundredths of a second
    elif re.match(r'[\d.]+ [\d.]+$',x): cur['up'].append(float(x.split()[0]))
    for k,p in (('frames',r'Total frames rendered: (\d+)'),('late',r'Janky frames: \d+ \(([\d.]+)%'),('p50',r'50th percentile: (\d+)'),('p90',r'90th percentile: (\d+)'),('p99',r'99th percentile: (\d+)')):
        m=re.search(p,x)
        if m and k not in cur: cur[k]=float(m[1])
    m=re.match(r' *TOTAL:? +(\d+)',x)
    if m: cur['mem']=int(m[1])/1024
for k in next(iter(runs.values()))[0]:
    print('%-16s'%k,'  '.join('%s %.1f [%.1f-%.1f]'%('ours' if a=='mini' else 'google',st.median(r[k] for r in v),min(r[k] for r in v),max(r[k] for r in v)) for a,v in runs.items()))
