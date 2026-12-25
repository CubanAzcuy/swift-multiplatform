import re,sys,statistics as st
runs,cur={},{}
for l in open(sys.argv[1]):
    app,_,x=l.rstrip().partition('|')
    if x=='END':
        if len(cur)!=4: sys.exit('NOT A RESULT: a run of %s gave only %s'%(app,sorted(cur)))
        runs.setdefault(app,[]).append(cur); cur={}; continue
    for name in ('cpu-cycles','instructions','task-clock'):
        m=re.match(r'\s*([\d,.]+)(?:\(ms\))?\s+'+name,x)
        if m: cur[name]=float(m[1].replace(',',''))
    m=re.search(r'Total frames rendered: (\d+)',x)
    if m: cur['frames']=int(m[1])
frames={a:st.median(r['frames'] for r in v) for a,v in runs.items()}
for name,unit in (('cpu-cycles',1e6),('instructions',1e6),('task-clock',1)):
    v={a:sorted(r[name]/r['frames']/unit for r in rs) for a,rs in runs.items()}
    print('%-13s'%name,'  '.join('%s %.2f [%.2f-%.2f]'%('ours' if a=='mini' else 'google',st.median(x),x[0],x[-1]) for a,x in v.items()),' ours/google %.2f'%(st.median(v['mini'])/st.median(v['kt'])))
print('frames       ',frames)
if abs(frames['mini']-frames['kt'])>0.02*frames['kt']: print('The two did not draw the same number of frames: compare only the numbers a frame.')
