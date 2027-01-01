# An unlock with many logins, in the core alone (queue 177)

1 January 2027, branch vulti-wip/phone-unlock f49551fca, `mac/differential/unlock.sh phone` with the pin's compiler and VB_BLOOD=0.0.27. Made-up logins; no app.

```
built 334 functions, 14124420 bytes, sha256 a173723735820a7b
Pixel 10a, Android 17
8 cores:  4 1950000 3 2600000 1 3105000 
 1 threads   1000 logins: all     377 ms = log    2 + key   3 + first reconcile     372 (of it the opening about 363); a reconcile again 8
 2 threads   1000 logins: all     237 ms = log    2 + key   3 + first reconcile     232 (of it the opening about 223); a reconcile again 9
 4 threads   1000 logins: all     141 ms = log    2 + key   3 + first reconcile     135 (of it the opening about 127); a reconcile again 9
 6 threads   1000 logins: all     134 ms = log    2 + key   3 + first reconcile     129 (of it the opening about 120); a reconcile again 9
 7 threads   1000 logins: all     133 ms = log    2 + key   3 + first reconcile     128 (of it the opening about 119); a reconcile again 9
 8 threads   1000 logins: all     130 ms = log    3 + key   3 + first reconcile     124 (of it the opening about 114); a reconcile again 10
core 0 alone   1000 logins: all    1858 ms = log   11 + key  17 + first reconcile    1831 (of it the opening about 1794); a reconcile again 37
core 7 alone   1000 logins: all     376 ms = log    2 + key   3 + first reconcile     371 (of it the opening about 362); a reconcile again 9
 1 threads  10000 logins: all    3904 ms = log   24 + key   3 + first reconcile    3876 (of it the opening about 3754); a reconcile again 123
 2 threads  10000 logins: all    2368 ms = log   26 + key   3 + first reconcile    2339 (of it the opening about 2214); a reconcile again 125
 4 threads  10000 logins: all    1487 ms = log   27 + key   3 + first reconcile    1456 (of it the opening about 1328); a reconcile again 128
 6 threads  10000 logins: all    1383 ms = log   29 + key   3 + first reconcile    1350 (of it the opening about 1223); a reconcile again 127
 7 threads  10000 logins: all    1319 ms = log   27 + key   3 + first reconcile    1288 (of it the opening about 1161); a reconcile again 127
 8 threads  10000 logins: all    1253 ms = log   31 + key   3 + first reconcile    1219 (of it the opening about 1090); a reconcile again 128
```

## The same on a Mac

`unlock.sh here`: M5 Max, 18 threads, macOS 26.6, load 6.6 before it.

```
18 cores:
 1 threads   1000 logins: all     163 ms = log    0 + key   1 + first reconcile     161 (of it the opening about 158); a reconcile again 3
 2 threads   1000 logins: all      84 ms = log    0 + key   1 + first reconcile      82 (of it the opening about 80); a reconcile again 3
 4 threads   1000 logins: all      45 ms = log    0 + key   1 + first reconcile      43 (of it the opening about 41); a reconcile again 3
 6 threads   1000 logins: all      33 ms = log    0 + key   1 + first reconcile      31 (of it the opening about 28); a reconcile again 3
17 threads   1000 logins: all      17 ms = log    0 + key   1 + first reconcile      15 (of it the opening about 13); a reconcile again 3
18 threads   1000 logins: all      17 ms = log    0 + key   1 + first reconcile      15 (of it the opening about 12); a reconcile again 3
 1 threads  10000 logins: all    1610 ms = log    4 + key   1 + first reconcile    1604 (of it the opening about 1565); a reconcile again 38
 2 threads  10000 logins: all     847 ms = log    4 + key   1 + first reconcile     842 (of it the opening about 804); a reconcile again 38
 4 threads  10000 logins: all     454 ms = log    4 + key   1 + first reconcile     448 (of it the opening about 408); a reconcile again 40
 6 threads  10000 logins: all     327 ms = log    4 + key   1 + first reconcile     321 (of it the opening about 282); a reconcile again 39
17 threads  10000 logins: all     177 ms = log    4 + key   1 + first reconcile     171 (of it the opening about 131); a reconcile again 40
18 threads  10000 logins: all     173 ms = log    4 + key   1 + first reconcile     168 (of it the opening about 128); a reconcile again 40
```

## Hiding a key in a picture, same phone (queue 179)

Branch vulti-wip/picture-speed e38b01106, three runs asked, the app's own gallery picture, a made-up key.

```
cores: 8; before: 108 MB
hide: 31.34 s; most memory 269 MB; the window's thread: 0 of 1851 pictures missed, 7 ms late at the worst; bytes 57234bed8170dbd7
read back: 2.31 s, a key
hide: 30.83 s; most memory 270 MB; the window's thread: 0 of 1822 pictures missed, 9 ms late at the worst; bytes 57234bed8170dbd7
read back: 2.35 s, a key
hide: 31.48 s; most memory 270 MB; the window's thread: 0 of 1859 pictures missed, 7 ms late at the worst; bytes 57234bed8170dbd7
read back: 2.20 s, a key
done
```
