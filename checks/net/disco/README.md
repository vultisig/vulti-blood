# Checks of blood/net/disco

Report: `reports/net/direct.md`. The packets its tests hold are `tailcat-peer disco`'s. Against the real tailcat: `checks/net/libtailcat/{live,homes}.sh`.

    checks/net/tailcat/stage.sh W && cd W && blood test --release blood/net/disco blood/net/tailcat
    checks/net/disco/broken.py SCRATCH       # three at a time, about 5 minutes
