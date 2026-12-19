# Asset sources

The project's [MIT License](LICENSE) covers the original source code only. It excludes images, photos, screenshots, videos, logos, icons, wordmarks and other artwork, including the files in `InstagramLike/Assets.xcassets`, `InstagramLike/Media` and `Preview`, and the release videos. Map data follows the separate terms linked below. All trademarks belong to their respective owners.

Including an asset in this repository or a release grants no permission to redistribute it. Check the applicable terms or replace the asset before sharing your own build.

## Demo media

The project author supplied the profile avatar, seven sample photos (`DemoPhoto01` through `DemoPhoto07`) and two demo videos (`PreviewClip01.mp4` and `PreviewClip02.mp4`). The two poster images are still frames from those videos. The demo profile uses the creator's public handle and a bundled image. No profile fetch or login is involved.

## Preview recordings

The project author supplied the iPhone recordings. The walkthrough also uses an iOS simulator running a local demo account. The recordings are silent and the README preview uses English captions. They are separate from the media bundled with the app.

## Artwork

- The app icon and Instagram wordmark are branding references. The wordmark came from the Instagram interface. See the [Instagram brand resources](https://www.meta.com/brand/resources/instagram/instagram-brand/).
- The `IG_*` image sets use reference artwork from the [unofficial Instagram and Threads icon collection](https://github.com/hongyinull/instagram-threads-icons/tree/c66539ee6c9c98452f7995fde4d7eaa58df6d6c7). The [upstream license](https://raw.githubusercontent.com/hongyinull/instagram-threads-icons/c66539ee6c9c98452f7995fde4d7eaa58df6d6c7/LICENSE) explicitly excludes the icon artwork from its MIT terms.
- The app also uses system symbols and SwiftUI shapes. No external icon package runs in the app.

## Offline map

Made with [Natural Earth](https://www.naturalearthdata.com/about/terms-of-use/). The map is for visual previews. Boundaries and place names are approximate.

| Local resource | Derived from | Format |
| --- | --- | --- |
| `InstagramLike/Media/cities.tsv` | [Populated places, 1:10m](https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-populated-places/) v5.1.2 | One tab-separated row per place. Fields are English name, country, region, latitude, longitude and optional aliases. |
| `InstagramLike/Media/world.map` | [Land](https://www.naturalearthdata.com/downloads/50m-physical-vectors/50m-land/) v4.1.0, [lakes](https://www.naturalearthdata.com/downloads/50m-physical-vectors/50m-lakes-reservoirs/) v5.0.0 and [boundary lines](https://www.naturalearthdata.com/downloads/50m-cultural-vectors/) v5.1.0, all at 1:50m | Each row starts with `land`, `lake` or `line` followed by simplified Web Mercator x/y pairs in units of 1/100000 of the world width. |

The files are bundled with the project. No map service, access token or runtime download is used.
