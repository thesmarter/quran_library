# Build branch: `build/no-bundled-qcf4-fonts`

This branch carries **one build-only customization** for the Muslim app
(`muslimapp`, which depends on this repo by path): the 604 QCF4 Mushaf
page fonts (~65 MB) are **not bundled** as assets. The host app seeds
the library's on-disk font cache (`quran_fonts_cache/page{N}.ttf`) by
downloading the fonts on demand, so **no library Dart code changes**.

> **Never merge this branch into the public release** and never open a
> PR from it to `alheekmahlib/quran_library`. Font-offloading is a
> host-app build choice, not a library feature.

## Branch map

```
upstream/main (alheekmahlib/quran_library)   <- pristine public release
        ^
origin/main (thesmarter/quran_library)       <- our fork's main
        ^
fix/audio-playback                           <- upstreamable fixes
        |                                     (PRs to upstream welcome)
build/no-bundled-qcf4-fonts                  <- THIS branch, build-only
```

- `fix/audio-playback`: our contributions to the library (audio fixes).
  Keep following the library's conventions; PR upstream when ready.
- `build/no-bundled-qcf4-fonts`: `fix/audio-playback` + exactly one
  delta commit (`build(muslimapp): do not bundle QCF4 page fonts`)
  touching only `pubspec.yaml` (asset lines) and the font-cache test
  expectations. **No `lib/` changes ever on this branch.**

## Updating (new upstream release available)

```bash
# 1. Bring the upstreamable-fixes branch up to date first
git fetch upstream origin
git checkout fix/audio-playback
git rebase upstream/main        # or: git merge upstream/main
flutter test                    # sanity

# 2. Rebase the build delta on top (should be conflict-free:
#    it only touches pubspec asset lines + one test file)
git checkout build/no-bundled-qcf4-fonts
git rebase fix/audio-playback
flutter test test/quran_fonts_service_cache_version_test.dart

# 3. Host app picks it up automatically via its path dependency
cd ../muslimapp && flutter pub get
```

The host app also ships `tools/update_quran_library.sh` automating
steps 1–3 with safety checks.

## Rules

1. New library fixes/improvements → branch off `fix/audio-playback`
   (or a new `fix/...` / `feat/...` branch from it), never on this
   branch.
2. This branch's delta stays minimal: if a change here ever needs
   `lib/` edits, stop — that belongs in the host app or upstream.
3. Push this branch to `origin` (our fork) only when CI needs it;
   never to `upstream`.
4. After updating, verify the Muslim app still builds and the Mushaf
   opens offline-after-first-download fonts correctly.
