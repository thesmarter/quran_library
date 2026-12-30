# Branch rule (fixed): two branches only

This fork (`thesmarter/quran_library`) has exactly two long-lived
branches:

```
upstream/main (alheekmahlib/quran_library)   <- pristine public release
        ^
main (origin/main)                           <- PUBLIC branch
        ^
build/no-bundled-qcf4-fonts                  <- SHIPPING branch, build-only
```

## 1. `main` — the public branch

- Always = `upstream/main` + **upstreamable fixes only**: changes that
  are compatible with upstream's policy (general library behaviour, no
  Muslim-app-specific hacks, no host-seeding assumptions).
- This is the only branch ever published upstream (PRs target
  upstream's `main` from here). Examples already merged upstream: the
  audio-playback fix. Web lazy font loading lives here too.
- Regularly synced: fetch upstream and rebase `main` onto it.

## 2. `build/no-bundled-qcf4-fonts` — the shipping branch

- Distinctive name on purpose: this is **our shipped version**, the one
  the Muslim app (`muslimapp`, path dependency) builds against.
- Always = `main` + exactly one build-only delta commit
  (`build(muslimapp): do not bundle QCF4 page fonts`: the pubspec asset
  lines and the font-cache test expectations) + this file. The 604
  QCF4 Mushaf page fonts (~65 MB) are **not bundled**; the host app
  seeds the library's on-disk font cache (`quran_fonts_cache/page{N}.ttf`)
  by downloading the fonts on demand, so **no library Dart code changes
  are needed to achieve that**.
- **Never merge this branch into `main`, never open a PR from it to
  `alheekmahlib/quran_library`, and never add `lib/` changes here.** If
  a change needs `lib/` edits, it belongs on `main` first (rule 1).

## There is no third branch

The former `fix/audio-playback` branch was retired (2026-12-23): its
audio fix was merged upstream, the web lazy-font fix landed on `main`,
and the branch was deleted. New fixes go straight to `main`.

## Updating to a new upstream release

```bash
git fetch upstream origin
git checkout main
git rebase upstream/main        # our public fixes replay on top
flutter test                    # sanity on the public branch

git checkout build/no-bundled-qcf4-fonts
git rebase main                 # the build delta replays on top
flutter test test/quran_fonts_service_cache_version_test.dart

cd ../muslimapp && flutter pub get
```

`../muslimapp/tools/update_quran_library.sh` automates exactly this.

## Rules

1. New fix → commit on `main` first, and only if upstreamable. Then
   rebase `build/no-bundled-qcf4-fonts` onto `main`.
2. A host-specific change never enters the library — keep it in the
   host app instead.
3. The build delta stays minimal: `pubspec.yaml` (asset lines),
   the font-cache test expectations, and this file. Anything else on
   the build branch is a mistake.
