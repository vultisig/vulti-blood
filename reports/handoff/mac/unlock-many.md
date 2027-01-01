# An unlock with many logins, in the core alone (queue 177)

1 January 2027, branch vulti-wip/phone-unlock f49551fca, `mac/differential/unlock.sh phone` with the pin's compiler and VB_BLOOD=0.0.27. Made-up logins; no app. The Mac's half is still to run, with nothing else running.

```
built 334 functions, 14124420 bytes, sha256 a173723735820a7b
/Users/dev/Dev/Vulti/test-now-mac/px177/target/unlock-phone/unlock: 1 file pushed, 0 skipped. 90.2 MB/s (7412904 bytes in 0.078s)
/Users/dev/Dev/Vulti/test-now-mac/px177/target/unlock-phone/all.sh: 1 file pushed, 0 skipped. 15.5 MB/s (869 bytes in 0.000s)
2 files pushed, 0 skipped. 38.1 MB/s (7413773 bytes in 0.186s)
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
