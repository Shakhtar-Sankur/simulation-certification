**Title:** Linux: `getAbsolutePath()` writes `realpath()` output into the 260-byte `InpDir` (crash on any relative input path with `_FORTIFY_SOURCE`; overflow for paths over 259 characters)

**Version:** 5.2.4 (tag `v5.2.4`); the same code is on `master` and `develop` today.

**What happens**

`swmm_open()` calls `getAbsolutePath(f1, InpDir, sizeof(InpDir))`. On Linux this does

```c
realpath(fname, absPath);          /* swmm5.c, getAbsolutePath() */
```

`realpath()` with a caller-supplied buffer requires `PATH_MAX` (4096) bytes, but `InpDir` is `char[MAXFNAME+1]` (260 bytes, globals.h). There is a second overflow in the absolute-path branch:

```c
sstrncpy(absPath, fname, strlen(fname));   /* copies the whole name whatever `size` is */
```

**Reproduce**

1. Build on Ubuntu 24.04 (gcc 13 turns on `_FORTIFY_SOURCE` at `-O2`):
   `cmake -B build -DCMAKE_BUILD_TYPE=Release && cmake --build build`
2. Run any model (for example [`order_a.inp`](https://github.com/Shakhtar-Sankur/simulation-certification/blob/main/swmm/repro/order_a.inp)) with a relative path:
   `cd some/folder && /path/to/runswmm model.inp model.rpt model.out`

   ```
   ... EPA SWMM 5.2 (Build 5.2.4)
    o  Retrieving project data
   *** buffer overflow detected ***: terminated
   ```
   The same run with an absolute path works.
3. Without fortify (for example the `swmm-toolkit` wheel), the run completes silently. With AddressSanitizer
   (`-fsanitize=address -D_FORTIFY_SOURCE=0`), running from a folder whose path is longer than 259 characters gives:

   ```
   ERROR: AddressSanitizer: global-buffer-overflow ... WRITE of size 326
       #0 realpath
       #1 getAbsolutePath  src/solver/swmm5.c:1593
       #2 swmm_open        src/solver/swmm5.c:288
   0x... is located 0 bytes after global variable 'InpDir' ... of size 260
   ```
   Passing the same long path as an absolute path overflows in `sstrncpy` (swmm5.c:1408, called from getAbsolutePath:1600).

**Fix (tested)** — [`inpdir_overflow.patch`](https://github.com/Shakhtar-Sankur/simulation-certification/blob/main/swmm/patches/inpdir_overflow.patch): resolve into a local `char[PATH_MAX]`, copy only if it fits, and bound the absolute-path copy by `size`.

```c
#else
{
    char resolved[PATH_MAX];
    if (realpath(fname, resolved) == NULL) return;
    if (strlen(resolved) >= size) return;
    sstrncpy(absPath, resolved, size - 1);
}
#endif
...
else
{
    if (strlen(fname) >= size) return;
    sstrncpy(absPath, fname, size - 1);
}
```

With the patch: the fortified build runs relative paths; ASan is clean for a 320-character relative path and a 320-character absolute path; the report and binary output files are identical to the unpatched build on normal runs.

All test files, patches and the full test report: https://github.com/Shakhtar-Sankur/simulation-certification
