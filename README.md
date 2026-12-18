# Instagram-Like

SwiftUI · iPhone · iOS 17+

An unofficial Instagram UI replica for iPhone. Explore a feed, Reels, stories, messages, profiles and creator insights using local demo data. No Instagram login, API key or server is required.

**[Download the iPhone IPA](https://github.com/MqMrMqR/Instagram-Like/releases/latest/download/Instagram-Like.ipa)** · [Release notes](https://github.com/MqMrMqR/Instagram-Like/releases/latest) · [Contribute](#contribute)

The IPA is unsigned. Sign it with your own Apple development credentials before installing it on an iPhone. To try it in Simulator, [run the project in Xcode](#try-it).

<p align="center">
  <img src="Preview/Home.png" width="30%" alt="Home feed">
  <img src="Preview/Inbox.png" width="30%" alt="Messages and notes">
  <img src="Preview/Profile.png" width="30%" alt="Profile">
</p>

**Creator** · Search for `@_.wp1` on Instagram. The in-app profile uses a bundled photo and a static snapshot. Editing it here has no effect on the real account.

On a fresh install, the creator profile shows **16.8K followers** and follows **28 fictional profiles**. Eight sample conversations and five friends’ notes are included. Mentions open a local profile. No messages are sent outside the app.

## Try it

1. Open [InstagramLike.xcodeproj](InstagramLike.xcodeproj) on a Mac with Xcode. The project was checked with Xcode 26.5.
2. Select the **InstagramLike** scheme, choose an iPhone simulator running iOS 17 or later, and press Run. The home-screen label is **Instagram**.
3. Open **Profile → ☰** to customize the demo. Tap your display name to switch accounts, or use **Add Instagram** to create a local one. The app never asks for a password.

For a physical device, use your own development team and a unique bundle identifier in your local copy. Keep your signing settings out of shared changes. No third-party packages are required.

## Explore the UI

| Screen | Things to try |
| --- | --- |
| Home and Reels | Swipe between tabs, scroll to shrink the floating dock, open stories and play bundled videos. |
| Profile | Change the avatar, crop photos, edit post dates and captions, or create another local account. |
| Messages | Try chat folders, replies, reactions, notes and map pins. Each account keeps its own conversations. |
| Notes map | Search for a city by name, enter coordinates such as `24.7, 46.7`, or tap the map to place a pin. |
| Creator dashboard | Tap the settings gear to edit simulated statistics and apply follower-based presets. |
| Settings | Import media, manage local accounts, export a backup or recover a previous save. |

## Data and privacy

- The app ships with seven demo photos, two short videos and local example profiles. Search and profile images use the local directory. There is no account authorization, remote profile lookup, analytics SDK or live post delivery.
- The map uses [bundled Natural Earth data](ASSET_SOURCES.md#offline-map). It has city search and manual pins without location permission or online street search.
- **Settings → Accounts → Import Connections** reads a JSON file you choose and adds up to 50 usernames per import. No personal exports are included.
- Backups can contain messages, media, account information and manually selected locations. Treat them as private. Integrity checks do not encrypt backups.
- Opening a web link that you add can launch the system browser. Photos and Files use the system pickers.

## Contribute

**First pull request? Welcome!** If you spot a detail that feels off, a small fix is a great place to start. [Report a bug or suggest an idea](https://github.com/MqMrMqR/Instagram-Like/issues/new) or [open a pull request](https://github.com/MqMrMqR/Instagram-Like/compare) directly.

- **Design** · Compare the Notes bubbles on small and large iPhones. Share a screenshot or adjust the spacing.
- **Accessibility** · Try navigating the floating dock with VoiceOver. Improve a label or the focus order.
- **Testing** · Add a regression test for a tricky crop, a map pin or a note that wraps across lines.

**AI-assisted contributions are welcome.** Feel free to use AI for code, tests, design ideas or documentation. Review the changes yourself and tell us what you tested. Keep private conversations, signing credentials and personal exports out of prompts and commits.

Fork the repo, make a focused change on a branch and open a PR against `main`. Include a before-and-after screenshot for visual changes if you can. Draft PRs are welcome if you want feedback along the way.

## Check a clean checkout

Run these commands from the repository root before opening the project or changing signing settings.

```sh
xcrun python3 Scripts/check_public.py
sh Scripts/test.sh
xcodebuild -project InstagramLike.xcodeproj -scheme InstagramLike \
  -configuration Release -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO build
```

The first check reviews the file set and selected settings. It does not inspect a repository’s history or the GitHub account used to publish it. The test script checks map placement, city search, note handling and crop geometry.

To generate and verify an **unsigned** iPhone package with the example bundle identifier, use a new output path.

```sh
xcrun python3 Scripts/package_ipa.py build ../Instagram-Like.ipa
xcrun python3 Scripts/package_ipa.py check ../Instagram-Like.ipa
```

## Credits

This independent UI study has no affiliation with Instagram or Meta. Some controls simulate interactions locally. See [Asset sources](ASSET_SOURCES.md) for artwork, demo media and map credits. Review redistribution rights before reusing any third-party material.
