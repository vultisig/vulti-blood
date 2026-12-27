"""handover.py CSV...: pictures whose handing over took 7 ms or more, and the longest run of them (the file holds a header for each scene)"""
import csv,sys
for f in sys.argv[1:]:
    n=k=run=best=0
    for q in csv.DictReader(open(f)):
        if not q['submit_work_ns'].isdigit(): run=0; continue
        n+=1; s=int(q['submit_work_ns'])>=7_000_000; k+=s; run=run+1 if s else 0; best=max(best,run)
    print(f.split('/')[-1],n,'pictures,',k,'of 7 ms or more, longest run',best)
