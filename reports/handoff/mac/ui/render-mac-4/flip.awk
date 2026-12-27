# per "on" phase: pictures with a whole ring (two arcs), and how long it lasted
$1=="#"{next}
$3=="A"{split($2,a,"-"); if(a[2]=="on"){k=a[1]; if(!(k in t0))t0[k]=$1; if($4>1190){d[k]++; if(!(k in f))f[k]=$1-t0[k]; l[k]=$1-t0[k]} n[k]++; if($4>0&&$4<900&&$1-t0[k]>0.05)low[k]++}}
END{for(k in n){c++; if(d[k]){dd++; printf "  step %s: double from %.0f to %.0f ms of the step, %d pictures\n",k,f[k]*1000,l[k]*1000,d[k]}; if(low[k])ll++} print c" handovers, "dd+0" with a double arc, "ll+0" with a broken arc"}
