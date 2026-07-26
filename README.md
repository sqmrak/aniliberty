# aniliberty

russian client for aniliberty / anilibria on old ios (5-10)

---

## features

* latest releases from the public api
* search by title
* genres (chips under search)
* title page: poster, description, episodes, torrents
* hls player inside the app (480 / 720 / 1080)
* local lists: watching, watch later, watched + ratings
* downloads tab for `.torrent` files (no torrent engine inside)
* light / dark theme in settings

no accounts, no comments, no peer downloads.

## api

tries these hosts in order (no key):

* `https://aniliberty.top/api/v1`
* `https://anilibria.top/api/v1`
* `https://api.anilibria.app/api/v1`

examples:

* `/anime/releases/latest?limit=30`
* `/app/search/releases?query=...`
* `/anime/genres`
* `/anime/catalog/releases?f[genres]=ID&limit=40`
* `/anime/releases/{idOrAlias}`

lists and ratings stay on the phone.

## runtime

* bundle: `com.sqmrak.aniliberty`
* min os: **5.0**
* arch: armv7 (fat armv7+arm64 via `./build_fat.sh`)
* version: `aniliberty-v1.0.0-stable`

---

## install

### ipa

1. get `AniLiberty-v1.0.0-stable.ipa`
2. drop it on the phone (e.g. `/var/mobile/`)
3. installipa / appsync / ipainstaller:

```bash
installipa -c /var/mobile/AniLiberty-v1.0.0-stable.ipa
```

### scp as system app

```bash
# host
scp -r build/Aniliberty.app root@<ip>:/Applications/

# device
chown -R root:admin /Applications/Aniliberty.app
chmod 755 /Applications/Aniliberty.app/Aniliberty
ldid -S /Applications/Aniliberty.app/Aniliberty
uicache
```

---

## build

```bash
export THEOS=/path/to/theos
export ANILIBRIA_SDK_V7=/path/to/iphoneos-armv7.sdk
export ANILIBRIA_SDK_V64=/path/to/iphoneos-arm64.sdk   # fat only
```

```bash
make clean all          # armv7
./build_fat.sh          # armv7 + arm64
./build_ipa.sh          # fat + ipa
```

`build_ipa.sh` spits out `AniLiberty-v1.0.0-stable.ipa` (gitignored).  
set `ANILIBRIA_TC` if your clang/ldid/lipo are not under theos.

---

## tree

```
app/            code
app/icons/      icons / launch / player
Info.plist
Makefile
build_fat.sh
build_ipa.sh
LICENSE
```

---

## license

[gpl v2](LICENSE)
