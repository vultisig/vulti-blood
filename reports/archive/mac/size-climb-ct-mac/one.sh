# one.sh <program tag> <op> <secret>
D=SCRATCH/mac3/e102/tr; cd $D; mkdir -p o
env -i ${CT_RAW:+CT_RAW=$CT_RAW} PATH=/usr/bin:/bin HOME=$D/x CT_OP=$2 CT_SECRET=$(printf %03d $3) CT_FN=$D/$1.fn CT_OUT=$D/o/$1.$2.$(printf %03d $3) ${CT_SEQ:+CT_SEQ=$CT_SEQ} ./run $D/trace.dylib $D/x/ct-scratch-$1 2>&1; echo "rc $?"
