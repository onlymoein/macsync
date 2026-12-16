# Changelog

## 2.0.10

- **Homebrew apps from other people's taps install on every Mac:** an app such as `alixrezax/tap/plume` was listed as just `plume`, which Homebrew couldn't find on a Mac without the tap, or refused because it didn't trust it. MacSync now uses the full name to install, update and uninstall it, so Homebrew adds the tap and trusts that one app. Only install these from taps you trust.
- **Update MacSync on every Mac:** a Mac on 2.0.9 or older shows such an app as missing even when it has it. An app like this that you'd switched off may be offered once more.

## 2.0.9

- **See what fills your disk:** the bar in Free Up Space is split into what takes the space: Apps, Documents, Code and projects, Photos, Music and Movies, iCloud Drive, Mail and Messages, App data, Developer tools, Caches, Temporary files, Other files, macOS and System Data. Each has its own colour, and the legend lists them biggest first. System Data is only what's left over now, so your own files don't hide in it. It's added up after the scan, so the list shows up as fast as before. `macsync clean --sizes` prints it too.

## 2.0.8

- **Quit Messages and Move works:** Messages takes more than 10 seconds to quit. Quit and Move gave up before it did, so its attachments stayed waiting. It now waits up to two minutes, brings Messages forward after ten seconds in case it's asking something, and keeps trying until what waited is in the Trash. Only then does it open Messages again.
- **A progress bar while moving:** quitting an app or moving to the Trash shows a bar under the space bar. It fills as files move, with a percentage.

## 2.0.7

- **Free Up Space says what it's waiting for:** when something you ticked belongs to an app that's open (Raycast's cache, say), Apply sets it to wait until that app quits. The panel now says so under the space bar, naming the app and the size, with a Quit and Move button, and the group reads "Waits for Raycast to quit". Before, it only said "1 waiting until you quit its app".

## 2.0.6

- **Totals only count what MacSync can free:** a group in Free Up Space added in things you have to free elsewhere, so its total was bigger than what Free Up could move. Each group's total now counts only what can go to the Trash, and its line says how many are shown only to be freed elsewhere ("3 to move · 2 elsewhere").
- **A group's total matches its rows:** totals now count each item's age choice, and an item picked to "A month or older" shows how much of it goes, such as "7.6 GB of 17.3 GB".

## 2.0.5

- **Free Up Space counts what you'll really free:** the headline, the menu and the Summary tile counted every Mail and Messages attachment, even with "A month or older" picked. They now count only what each item's age choice frees.
- **Waiting attachments stay waiting:** moving Mail's attachments made MacSync forget the Messages ones still waiting for Messages to quit, so they never moved. They now keep waiting, and move as soon as Messages quits.

## 2.0.4

- **Quit Mail and Move tells you what it's doing:** the row says "Quitting Mail…" while it works. If Mail or Messages is still open after 10 seconds (asking about a draft, say), it's brought forward so you can answer, and the window says so; what's waiting moves to the Trash the moment it quits.
- **A coffee button in the menu:** next to Share in the bottom row.

## 2.0.3

- **Quit Mail and Move:** Mail and Messages attachments you ticked while Mail or Messages was open now have a link next to them that quits the app, moves them to the Trash and opens the app again. If the app doesn't quit (a draft to save, say), nothing moves and it stays open.
- **The menu's progress bar no longer covers Sync Now:** it's the thin line above the bottom row, filling as the work goes.

## 2.0.2

- **Removed from all Macs has its own box:** on the Apps page, apps removed from every Mac sit in a box of their own that folds away, closed until you want one back, instead of a long list under Shared from this Mac. Each row says which Mac removed it, with Bring Back.

## 2.0.1

Free Up Space only counts what you can free, and finishes what it started.

- **Only what can be freed:** purgeable space and Time Machine snapshots are no longer listed. macOS manages them itself and nothing can free them, so they made the list look bigger than it was. What stays either moves to the Trash, or has a button to the place that can free it (Docker, Messages in System Settings).
- **Mail and Messages attachments move when you quit the app:** ticked while Mail or Messages was open, they used to wait and never move. The row now says "Moves when you quit Mail", and they go to the Trash as soon as you do, or the next time MacSync looks if it wasn't running.
- The website shows the real app: new window pictures, real pictures for Free Up Space, App Updates, AI apps and Share, and the options as 2.0 has them.

## 2.0.0

MacSync 2.0: a new window, built the way Apple's own Mac apps are, with a summary and one-click sync at the top.

- **Liquid Glass, for real:** MacSync was built so macOS treated it as an older app and drew it without Liquid Glass (a Swift 6.4 build bug, swiftlang/swift-build#1887). It's now marked as built with the current SDK, so the window, toolbar and buttons get the system's glass.
- **Summary first:** a short summary of what's waiting, written on your Mac by Apple Intelligence when it's on (plain words otherwise, and nothing leaves your Mac), and **Sync Everything**: one click saves this Mac, applies the Dock, settings and files, installs the apps from your other Macs and runs the updates. A restore point is saved first; Free Up Space is never part of it. Six tiles below jump to each page.
- **Your preferences, top left:** like the Apple Account row in System Settings, this Mac's name opens MacSync Preferences: syncing, updates, versions, open at login, and the rest of what was in the menu's Settings.
- **Your Macs, like Family:** under your preferences, a row with your other Macs as coloured circles opens a page listing every Mac: when it last saved, its macOS and MacSync versions, and whether it's in sync. Each Mac has its own shape (laptop, Mac Studio, mini) and its own colour everywhere.
- **Settings, like System Settings:** one box per group (Appearance, Dock, Finder, Hot corners, Keyboard, Trackpad…), with lines between rows and the words System Settings uses: "List" rather than "Nlsv", "On" and "Off", and what macOS does for a setting nobody changed rather than "default". Each hot corner is one row with its key beside it.
- **The Dock page, redone:** a big preview that looks like the Dock, with plain steps under it (drag an icon to reorder, click one to take it off every Mac), the order choice in its own box, and what's waiting for Apply with Reset Order.
- **AI and Config Files in clean boxes:** each group of files is a row with an arrow to open its list and one switch. Files kept back for a key or token sit in their own box that folds. AI apps you don't have yet are a section of their own that folds away.
- **Creative Apps:** apps with no Mac release are no longer listed until they have one, and the install location is its own row with Show in Finder and Change.
- **App Updates:** the Updates page is now App Updates, so it doesn't read like updates to MacSync. Free Up Space and History have their own sections in the sidebar.
- **A progress bar** in the window's status corner while MacSync works, counting steps for Update All ("2 of 5 · netlify-cli").
- **Search:** a search field at the top of the sidebar, as in System Settings, finds a page by name or by what's on it (try "trackpad", "mcp" or "cache").
- **A sidebar, like System Settings:** Dock, Apps, Creative Apps, AI, Settings, Config Files, Login and Sign-In, App Updates, Free Up Space and History, each with a coloured icon and a count of what's waiting. Each page opens with its icon, name and a line saying what it's for.
- **A toolbar:** Import and Share, then Apply on the right as the one blue button. Undo shows there after an Apply.
- **Clean boxes:** light grey groups on white, one spacing throughout, and a section never repeats its page's name.
- Free Up Space's groups each sit in their own box, with a thin line between items. The menu has lines between Your Macs, Updates and Storage.

## 1.1.6

A calmer, simpler look, and clearer words in Free Up Space.

- **Less on screen:** panels are quiet grey boxes on a plain window, without the glass and colour wash. Section icons are plain symbols, not coloured tiles. Glass is kept for the bar with Apply.
- **A slimmer menu:** a plain header, and one row along the bottom: Sync Now, then History, Share and Settings as icons. Open a Shared Setup and Buy Me a Coffee are in the Settings menu.
- **Free Up Space has one way to move things:** the window's Apply button. Scan Again and the row buttons are plain links, the Trash shows once, and long descriptions are two lines (point at one for the rest).
- **Rows you can't tick are set apart:** in each group, what MacSync can move comes first. Below a short note come the rows it only shows so you know what takes space, like Messages attachments in use, Docker's disk, the Trash and purgeable space. Their button opens the place that can remove them.
- **Names say why they're safe:** *Mail attachments, also on your server* and *Messages attachments, also in iCloud*. Their descriptions are shorter and start with what matters.
- **Check first** replaces Look first, and the summary reads *Up to 128 GB to free, 52 GB of it safe to remove · scanned just now*.

## 1.1.5

- **Clearer Messages rows:** the attachments Messages still uses are now called *Messages attachments in use*, so they no longer look like a second copy of *Messages attachments in iCloud*. Only the iCloud row can be moved to the Trash; the ones in use always stay.

## 1.1.4

A careful look at removing Mail and Messages attachments, and fixes for what it found.

- **Asked again right before moving:** Mail and Messages attachments are checked once more just before they go. One Messages started using again, or every one when Messages in iCloud was turned off since the scan, stays; so does one whose mailbox is no longer on the server. MacSync says how many stayed.
- **Mail goes by Mail's own list of mailboxes:** only attachments in mailboxes Mail lists as on an IMAP or Exchange server go. Mailboxes kept only on this Mac stay, even in a server account, and drafts stay in any language.
- **Messages is stricter:** a folder any attachment in Messages points to stays, not only the one it was found by.
- **Dates read right:** two-digit years, CR LF line ends, folded and long headers, zones by name. An attachment whose date isn't known now counts as new, so it only goes with All, never by age.
- **Nothing lost when things happen at once:** Empty Trash and Remove Old Simulators wait until moving is done, Empty Trash only deletes what was there when you confirmed, and the Trash's size, a move and a scan no longer overwrite each other's results.
- When only some of an item moved, what moved is counted and the rest stays listed.

## 1.1.3

- **Pick how old:** Mail and Messages attachments have a menu: All, A month or older, or A year or older (a month unless you pick). Each attachment is dated by its message. Also `macsync clean --older-than all|month|year`.
- **Only attachments:** for Mail, only the attachment files of each message go; the messages stay. For Messages, only attachment files; your conversations stay.
- What's left after moving part of them stays listed, so you can move more later.

## 1.1.2

- **Mail and Messages, removable when they're synced:** Free Up Space now lists Mail attachments from IMAP and Exchange accounts, which your mail server keeps (Mail downloads one again when you open it), and old copies of Messages attachments that are in iCloud, which Messages itself no longer uses. Mailboxes kept only on this Mac, POP accounts, drafts, the outbox, and every attachment when Messages in iCloud is off stay. Each waits until you quit Mail or Messages, and goes to the Trash first.
- **Apply moves what you ticked:** the Apply button in the sync window now moves what you ticked in Free Up Space to the Trash (it asks first), so it's no longer greyed out with Nothing to apply.
- **Empty Trash and the other buttons work during a scan,** and the Trash's size is measured again each time you open the menu.

## 1.1.1

- **Empty Trash, right there:** moving things to the Trash doesn't free space until it's emptied, so Free Up Space now says how much is in the Trash and has an Empty Trash button (it asks first). Also `macsync clean --empty-trash`.
- **A button for what can't go to the Trash:** Messages attachments and Mail open the list in System Settings where you can remove the big ones, Docker's disk opens Docker, and simulators for iOS versions you no longer have are removed with Xcode's own tool.
- **It finds much more:** Xcode's test devices, build folders outside DerivedData (like DerivedData-myapp), the moving wallpapers macOS downloaded (the one you use stays), Android emulator images and emulators, all your simulators, and Mail.
- MacSync's own copies of ArtCraft downloads no longer pile up: they go after three days and never take more than 2 GB.

## 1.1.0

- **Free Up Space:** see what fills this Mac's disk, in plain words, and move what you don't need to the Trash. It finds app caches and logs, developer files (Xcode's build folder and device symbols, the Homebrew, npm, uv, pip, pnpm, Bun, Gradle and Cargo caches), data left by apps you deleted, big files you haven't opened in a while, old installers in Downloads, exact duplicates, and what's inside System Data: iPhone backups, Messages attachments, Docker's disk, the Trash, Time Machine snapshots and purgeable space.
- Only what makes itself again is ticked for you. Leftovers, big files and duplicates say Look first, and one copy of each duplicate always stays. Code projects are skipped, and so are files only in iCloud.
- Nothing is deleted: what you pick goes to the Trash, from your home folder only, and only what the last scan listed. An item whose app is open waits until you quit it. Nothing it finds is synced to your other Macs.
- In the menu under Storage, in the sync window as Free Up Space, as `macsync clean` (`--safe`, `--trash id,id`, `--json`), and in Raycast as Check Disk Space and Free Up Space. `macsync://disk` opens it.
- Full Disk Access is optional; with it, MacSync also sees iPhone backups, Mail and Messages attachments and apps' containers.

## 1.0.0

- The anonymous install count treats Macs that sync with each other as one install, and the menu no longer asks about it. Settings, Count This Install Anonymously turns it off.

## 0.8.30

- MacSync counts how many Macs use it. Each Mac makes a random number and sends it with MacSync's version and macOS's major version, at most once a day: nothing about you, your Mac or what's on it. The menu says so before anything is sent, and Settings, Count This Mac Anonymously turns it off.
- An app that already updated itself (Dropbox, say) is no longer listed as waiting because Homebrew's record is behind. MacSync goes by the version of the app on disk.
- An open app that's waiting for an update is updated shortly after you quit it, when automatic updates are on. Before, it waited for the next six-hourly check.
- Long build hashes no longer show after version numbers.
- Adobe's button is a plain Open Creative Cloud, and the "Your Macs match" screen has a coffee link.

## 0.8.29

- Homebrew's list of Craft apps stays true. ArtCraft Launcher updates them by itself, hours before Homebrew catches up, so Homebrew and Raycast showed updates that were already installed. MacSync keeps the disk image the launcher downloads and, once Homebrew knows that version, hands it to Homebrew: its record matches the app again and nothing is downloaded twice. ArtCraft and your Homebrew settings aren't changed.
- An npm or uv package that's already on this Mac another way (codex or vercel from Homebrew, say) isn't offered from your other Macs, and a failed npm install says what went wrong instead of where its log is.

## 0.8.28

- Every section of the sync window starts folded when the window opens. Developer setup and Adobe apps used to open expanded.
- Adobe apps sit under ArtCraft in the sync window, with the other creative apps.

## 0.8.27

- The icon is in Apple's new format, so macOS 26 and later show it full size in Finder, Spotlight and thumbnails instead of shrinking it onto a pale tile.
- Adobe apps move out of the menu into their own section of the sync window: every Adobe app with its version, Remove on an older yearly version, and Update All (Adobe's updater on company installs, Creative Cloud on personal plans).

## 0.8.26

- Adobe apps get a row in the menu's Updates. When an app has an older yearly version next to a newer one (InDesign 2026 and 2027, say), Remove Old takes it away with Adobe's own installer, keeping your settings; macOS asks for your password. Updates go through Adobe's updater on company installs and through Creative Cloud on personal plans.
- A Safari web app in the Dock (File > Add to Dock, like X) now moves with the rest of the Dock. Safari gives each Mac's copy its own ID, so MacSync matches web apps by name and place.
- The icon's arrows are bigger, and a darker edge keeps it full size on Finder's blue selection.
- The refresh buttons' arrow is centred in its circle.

## 0.8.25

- ArtCraft apps install the way they did before 0.8.24, from ArtCraft's own downloads. The change in 0.8.24 is undone.

## 0.8.24

- ArtCraft apps install and update with Homebrew, straight into the ArtCraft folder, so there's no disk image to open and close. MacSync still checks each app's signature and adds it to ArtCraft Launcher's list. ArtCraft's own download is used only when Homebrew isn't installed, doesn't have the app yet, or fails.

## 0.8.23

- A new icon: white sync arrows on a blue tile, the same mark as in the menu.
- The menu keeps its height while MacSync works. The progress bar is a thin line along its bottom edge, and the line under "MacSync" says what's happening. Before, the bar coming and going could leave empty glass above and below the menu.

## 0.8.22

- The two update channels are now **Stable** and **Beta** (Beta was called New). Your choice is kept. Pick one in Settings, MacSync Versions.
- On Stable, the MacSync row says when a newer version is out in beta and waiting for Apple's check, instead of "Up to date".
- The menu no longer keeps empty glass above and below it after its content gets shorter.
- Smaller refresh buttons in the Updates rows.

## 0.8.21

- Fixes can now reach MacSync without a new version. MacSync reads a small rules file from its website: which apps are the same under different names or sources, Homebrew renames, apps not to offer, a note in the menu, and switches that pause an automatic action everywhere. It's signed, and MacSync ignores any file that isn't, so it can't be used to change what MacSync does. It's data only: anything that changes how MacSync works still comes as an update.
- "Behind" next to a Mac now means its Dock really differs. A Safari web app (File > Add to Dock) gets a new ID on each Mac, so it matches by name and place, and an app that Mac doesn't have installed doesn't count against it.
- The Homebrew row in the menu has a refresh button, like MacSync's. It looks for newer versions; nothing is installed until you press Update All.

## 0.8.20

- While MacSync works, a bar at the bottom of the menu shows it: how far an install has got and what's next, or a moving bar for a sync or an update, with a line on what's happening. The menu bar icon turns until it's done (it stays still with Reduce Motion on).
- An app downloaded on this Mac that another Mac installed with Homebrew (Tailscale from its website here, from Homebrew on the other Mac) counts as installed, so it isn't offered again.

## 0.8.19

- A welcome window the first time MacSync opens. If it's running from Downloads or a disk image, it shows MacSync and Applications so you drag one onto the other, or Move to Applications does it for you. It also asks which versions you want.
- Two update channels. **Stable**, the default, only takes versions Apple has notarized. **New** takes each version as soon as it's out, before Apple has finished checking it. Every version is signed with MacSync's Developer ID either way. Change it in Settings, MacSync Versions.
- MacSync now comes as a disk image as well, whose window shows where to drag it. The website's download button gives you the notarized image of the latest Stable version.

## 0.8.18

- In the menu, checking for updates is a small refresh button, so it doesn't read like the Mac status labels above it.

## 0.8.17

- After Apply, the result says what went wrong when a file, package or login item didn't apply; before, it only said "Some changes didn't apply". It also lists the files, login items and packages that did.
- A Dock app that isn't installed here yet is a calm note, not a failure, and apps you switched off aren't mentioned.

## 0.8.16

- ArtCraft apps in their own folder (Applications/Artcraft) now count as on this Mac, so they aren't offered again from your other Macs. The ArtCraft chip at the top counts the way the ArtCraft section does.

## 0.8.15

- The chips at the top of the sync window are filters: click "12 apps to get" and only those sections show, opened, with Show Everything to go back. ArtCraft apps get their own chip, so the count matches what you see.
- Share shows how big the file is as you choose sections, and how your friend opens it. Files are compressed, about a third of the size; older files still open.
- An Import button, next to Share in the sync window and in the menu, opens a setup a friend shared.
- The menu's toolbar has Coffee in place of Undo (Undo is still in History).

## 0.8.14

- **Developer setup**: Xcode themes, key bindings, snippets and templates, and Android Studio keymaps, code styles, colors and templates sync like config files. Provisioning profiles, signing files and adb keys never leave the Mac.
- Xcode simulators and Android SDK packages (platforms, build tools, system images) are listed per Mac, with Install for the missing ones through Xcode and Google's sdkmanager. Android licenses are never accepted for you.
- Apps whose installer needs your Mac password now say so calmly, by name, and Install in Terminal works for developer apps Homebrew publishes too (Tailscale). Several at once get one "Install N in Terminal" button, and rows show Check while Terminal works.
- **A new menu layout**: Review Changes at the top, then Your Macs, then one Updates group for apps, tools and MacSync itself, and a toolbar with Sync, Undo, History, Share and Settings. Quit is in Settings. The menu no longer leaves an empty box above itself.
- MacSync's own update now installs while the sync window is open (it waits only while MacSync is busy). That window being open is what kept other Macs on an old version. A manual check's "up to date" note now goes away on its own.

## 0.8.13
- A command-line tool that's already on the Mac another way (vercel from npm, a binary you put there) is no longer offered again and again: its command in Homebrew's bin folder counts, and so does Homebrew saying it's already installed another way.
- In AI apps, the ones not on this Mac fold away under "Not on this Mac yet", closed until you open it.
- An update only counts when the new version is really on disk. A Mac whose Homebrew list is out of date said "already installed", MacSync took that as done, reopened on the old version, found the same update and went round in a loop. Now it stops and says what to do (brew update, then brew reinstall --cask macsync), and tries a failed version only once per run.

## 0.8.12
- **AI apps:** a section of its own with the well-known AI apps (ChatGPT, Claude, Gemini, Grok, Grok Bot, Muse from Meta, Microsoft 365 Copilot, GitHub Copilot, Perplexity, Comet, Codex, Cursor, Dia, Poe, Ollama, LM Studio and more), whether or not you have them. Install one or Install All, on all your Macs or this Mac only. See your version and Update or Update All. Homebrew apps install by themselves; App Store apps open their page.
- **MacSync no longer stalls when many things load at once.** Slow work (downloads, Homebrew, icons) used to run on Swift's shared threads; twenty icons loading together could take every one, and then syncs and installs couldn't start ("Starting…", "Preparing…"). It now runs on threads of its own.
- An ArtCraft install starts without looking ArtCraft's catalog up again, and a catalog that comes back incomplete (no icons or signing teams, when GitHub is limiting requests) no longer replaces the saved one. Only the next app says Preparing; the rest say Waiting.
- Config files, AI setup and Login items have an All on switch for what this Mac shares, and each login item can be kept to this Mac.
- An installer that needs your Mac password (Adobe Creative Cloud) says so, with Install in Terminal: Terminal opens with the install ready, and you type the password there.

## 0.8.11
- A Craft app's signature is read with Apple's codesign first (15 seconds), which doesn't check certificates over the network, and the Security framework second.
- Why an ArtCraft app didn't install stays on its row until it installs, whatever else refreshes the list.
- Every ArtCraft step is logged with its timing and result to ~/Library/Logs/MacSync/craft.log, and to MacSync/logs in your iCloud Drive so it can be read from your other Macs.
- A tool that moved from a Homebrew formula to a cask (vercel) counts as installed either way, so it's no longer offered again.

## 0.8.10
- **Apps that update themselves** (ChatGPT, Claude, Grok, Dropbox, TablePlus…) and weren't installed with Homebrew are now in the updates list when Homebrew publishes a newer version than the one on the Mac. Updating hands the app to Homebrew, which keeps it current from then on. App Store apps are listed too when `mas` is installed. The section is now App and Homebrew updates.
- Versions compare by their numbers only, so a nightly build (8.12.48-19.NIGHTLY) isn't mistaken for an older one.
- An ArtCraft install starts straight away even while MacSync is syncing; taking back a "removed on another Mac" mark now happens after the install. Rows say Preparing… until the first step.
- A sync can't hang: login items (which can wait on a macOS permission prompt), Homebrew taps, editor extensions, npm and uv are each read with a time limit.
- If MacSync is stopped while it has ArtCraft Launcher closed, it reopens the launcher, hidden, the next time it starts.

## 0.8.9
- Downloads can't sit silently: the row says "Connecting to ArtCraft's downloads" before the first byte, a connection that doesn't answer in 30 seconds or a download that stalls for a minute is retried twice and then stops with a plain reason (stopped making progress, couldn't be reached, too many requests), and the Install button tries again. App downloads from developers get the same limits.
- ArtCraft Launcher is made to quit if it declines, before MacSync writes its list, so it can't write its old list back over the new one.

## 0.8.8
- An ArtCraft Install pressed while a batch is running waits its turn ("After CADCraft") and runs right after, instead of starting a second batch alongside that overwrote the first one's progress and could leave the app showing Install with no error.
- A refresh of the ArtCraft list asked for while one is already running now runs again after it, so a finished install always shows as Installed.

## 0.8.7
- A Craft app's signature check waits at most 15 seconds. After 8 it says macOS is busy checking new apps. When the download matched ArtCraft's published checksum, the app installs right after, without asking macOS a second time; macOS checks the signature itself when the app first opens.

## 0.8.6
- ArtCraft installs copy the app off its disk image first, close the image, and check the copy on this Mac's own disk. Reading the freshly opened image is what held "Checking the signature" on some Macs while macOS scanned it. If macOS still doesn't answer, Apple's codesign gets a second try; if neither answers and the download matched ArtCraft's published checksum, the app installs and the row says why.
- macOS 26 and later open disk images with diskutil, which Apple now recommends over hdiutil.
- A tool that ignores being stopped can no longer freeze MacSync: it's stopped, then forced, then left behind.
- Each ArtCraft app goes into ArtCraft Launcher's list the moment it's installed, not at the end of the batch, with the launcher closed while the apps go in so it can't overwrite its list, and reopened hidden afterwards.
- Craft apps already in the install folder but missing from ArtCraft Launcher's list (installed by an earlier MacSync, like AniCraft) are added to it once, after a signature check, so the launcher stops offering to install them again.
- MacSync only quits and reopens ArtCraft Launcher for your real home folder, so its own tests no longer touch the launcher.

## 0.8.5
- A Homebrew install no longer holds up everything else while it runs. An ArtCraft install started during one (CADCraft after btop) sat on Waiting until Homebrew finished; now it starts straight away.
- Waiting says what it's after ("After btop"), and the progress line always names the item and count, even before its first step ("1 of 1 · CADCraft · starting").
- Each ArtCraft app shows its result the moment it's done, Installed or why it wasn't, instead of only after the whole batch. An app that failed no longer looks like it's still Waiting.
- Closing a Craft app's disk image gets 30 seconds, so a disk image something is still reading can't hold up the rest.
- Checking a Craft app's signature no longer runs Apple's codesign tool, which could sit on "Checking the signature" indefinitely. MacSync reads the signing team itself through macOS's Security framework, on the Mac with no network, and gives up after a minute with an error so you can try again.

## 0.8.4
- ArtCraft installs say which step they're on: Downloading, Verifying, Opening the disk image, Checking the signature, Copying into the folder.
- No step can wait forever: opening a disk image stops after 3 quiet minutes and copying after 10, with an error and the Install button to try again. A disk image with a license agreement is answered automatically.

## 0.8.3
- Homebrew installs say what they're doing on the row as it happens: Downloading btop… 12 MB (watched as it arrives), Installing, Installing what it needs, Building from source, or Waiting for another Homebrew job to finish.
- When Homebrew wants your Mac password, or Apple's Command Line Tools, the row says so and how to do it, instead of sitting on Installing.
- If Homebrew prints nothing for 10 minutes, MacSync stops it and says so, with Try Again.
- Automatic Homebrew updates wait while apps are installing, since Homebrew does one job at a time.

## 0.8.2
- The update check also reads GitHub's releases feed. GitHub's "latest release" address is cached and can point at the previous release for a while, which made a new release look missing ("0.8.0 is the latest version" when 0.8.1 was out).
- New MacSync releases show up sooner: opening the menu checks when it's been a couple of minutes, and MacSync looks every 10 minutes instead of every 30. `macsync://update` checks now.

## 0.8.1
- ArtCraft Launcher always installs first, and comes along when you install any Craft app on a Mac that doesn't have it.
- The ArtCraft section shows where apps go ("Installs into /Applications/Artcraft"), with Change…, and Install All asks first: Install, or Choose Another Folder…. A new Mac gets the launcher's own folder, /Applications/Artcraft, not Applications itself.
- A download without a published size shows how much has arrived (Downloading AniCraft… 84 MB) instead of sitting on Starting.
- The progress line shows how long the current item has taken once it's been a while (btop · 2 min), so slow doesn't look stuck.

## 0.8.0
- **Share My Setup:** the Share button in the sync window (or the settings menu) makes a .macsync file for a friend. Switch on the sections to give: apps, App Store apps, command-line tools and taps, extensions and plugins, settings, config files, AI setup, login items. Save it, or send it with AirDrop, Messages or Mail.
- Your friend double-clicks the file (or uses Open a Shared Setup…): everything in it shows up as "Your name's setup", with the usual preview and a switch on each item. Apps download from where they're published. A Shared with you section lists it, with Remove.
- **You can see it working:** installs, removals, ArtCraft and Homebrew updates show a progress bar with how many are done, what's happening now and what's next. Rows waiting their turn say Waiting; the one in progress says what it's doing. "Nothing to apply" no longer shows while something is running.
- The menu shows the same progress bar and what's next while MacSync works. The row being downloaded has its own bar.
- ArtCraft downloads show their percentage, then Installing. An icon that couldn't be fetched is tried again instead of staying blank.
- `macsync upgrade` updates everything from Terminal, and Raycast has Check Homebrew Updates, Update Homebrew Apps and Share My Setup. `macsync://share` opens the share sheet.
- ArtCraft apps whose icons haven't arrived yet show their first letter on blue instead of a grey square.
- Comparing shared files is worked out once per version instead of on every sync, so a big folder of skills doesn't keep the Mac busy or hold up installs.
- **Sign in to new apps** lists only apps MacSync installed that need an account (not every app on the Mac), with Sign In, a check mark and Clear; it hides when empty.
- Every section starts folded each time the window opens. Homebrew updates sits right after the Dock.
- Never in a shared setup: passwords, keys, tokens or any file with one, your fonts, app data, your Dock, your history, or apps' own preferences.

## 0.7.6
- The menu shows Homebrew at a glance: how many updates are waiting and which, with Update All, or what was just updated. Click it to open the window.
- The settings menu is grouped: Sync, Homebrew and MacSync, each with its own switches and Check for Updates Now.
- Each Mac's row shows its MacSync version only when it needs updating, and the version no longer repeats in the footer.

## 0.7.5
- **Homebrew updates** is its own section at the top of the window: what needs updating (from → to), Update and Update All, and an Install automatically switch. It opens by itself when something is waiting.
- The menu's items say what they do: Install Homebrew Updates Automatically, and Check Homebrew for Updates (which only lists them when automatic is off).

## 0.7.4
- **See what needs updating:** the Updates section lists every Homebrew app and tool, npm package and uv tool with a newer version, from → to, with Update on each row and Update All. With Automatic off, MacSync still checks on open and every six hours and lists them; with it on, it installs them.
- `macsync outdated` lists the same from Terminal.

## 0.7.3
- No more "Checking your Macs…" forever: files another Mac shares that are still in iCloud download in the background and show as still arriving, instead of being waited for one by one.
- Many files from one place (a folder of skills) fold into one row with Show, and a switch for all of them.
- A formula that's on this Mac as another one's dependency (poppler, ruby) is no longer offered as missing.
- The ArtCraft section shows ArtCraft's logo in its blue tile.
- The file, login item and package lists have one dropdown, not two: shared files sit under a heading, a row per group, with Show.
- Updates says Check Again when everything is up to date.
- A folder over 300 MB (presets, fonts) stops being copied past that size.
- After adding or removing a Craft app, ArtCraft Launcher comes back hidden in the menu bar, the way it was, instead of opening its window.
- Automatic updates leave Craft apps to ArtCraft Launcher, which keeps them up to date itself.

## 0.7.1
- **Apps and tools stay up to date:** on open and every six hours, MacSync updates every Homebrew app and command-line tool, including apps that update themselves like Raycast, plus npm global packages and uv tools. An app that's open waits, with a Quit and Update button, so nothing quits under you. Switch it off in the menu or the new Updates section.
- **Self-update no longer goes through Homebrew:** MacSync replaces itself directly, which macOS allows, instead of asking Homebrew to, which macOS can block halfway and leave no app behind ("It seems the App source '/Applications/MacSync.app' is not there").
- An app deleted after MacSync installed it is offered again instead of still showing Installed.
- Warnings use a darker amber that's easier to read on the menu's glass.

## 0.7.0
- **Config files:** shell (zsh, fish, bash, Starship), Git, editors (VS Code, Cursor, Zed, Neovim), terminals (Ghostty, kitty, Alacritty, WezTerm, tmux), Raycast's config folder and your fonts. The newest copy wins; a newer edit on this Mac is never replaced; each change shows its lines before you apply it. Files a dotfiles folder manages through links are left alone.
- **AI setup:** skills (`~/.agents`, Claude, Codex, Cursor), CLAUDE.md and AGENTS.md, agents, commands, rules, Claude Code settings, Claude Code and Claude app MCP servers, Codex config, Cursor rules and MCP servers. JSON files travel with secret-looking values taken out, and each Mac keeps its own keys when it's updated.
- **Secrets stay home:** any file with a key, token or password in it is kept on its Mac, and the window says which line. SSH and GPG keys, `~/.aws`, the 1Password and GitHub CLI config, shell history and `.env` files are never read. Every cleaned file is scanned again before it leaves the Mac.
- **More settings:** hot corners, input sources, keyboard shortcuts, app menu shortcuts, the fn key, and every trackpad gesture (built-in and Magic Trackpad).
- **Login items:** apps that open at login on your other Macs are added here when you apply.
- **Extensions and packages:** Homebrew taps, VS Code and Cursor extensions, npm global packages, uv tools, Claude Code plugins (with their marketplaces) and Steam games (downloaded by Steam).
- **App data:** Photoshop and Camera Raw presets; iStat Menus settings, without its license.
- **Better app matching:** apps installed from a .pkg (Office, Zoom) are matched to their Homebrew cask by bundle ID and uninstall paths, so other Macs install them with Homebrew.
- **Sign in to your apps:** after apps install, the ones that need an account are listed with a hint each, password manager first. MacSync opens each app; it never types a password.
- **Remove from this Mac or all Macs, everywhere:** every Remove now asks which, for apps, command-line tools, files, login items and packages.
- Undo and History put changed files back too.
- `macsync files` lists what this Mac shares and what it keeps back.

## 0.6.6
- Removing an ArtCraft app, one or all, asks: Remove from All Macs, or from This Mac Only. Other Macs mark apps removed elsewhere, with a Remove button, and stop offering them; installing one again brings it back everywhere.

## 0.6.5
- Remove and Remove All in the ArtCraft section: apps go to the Trash and come off ArtCraft Launcher's list.

## 0.6.4
- ArtCraft has its own section with every app in ArtCraft Launcher's catalog, official and community, as it grows: version, installed or not, update available, real icons. Install All and Update All.
- Craft apps come from their official downloads, checked against their published SHA-256 and their signing team, go into ArtCraft Launcher's install folder, and are recorded in the launcher's list so it knows them and keeps them updated.
- Checking for MacSync updates no longer uses GitHub's API, so GitHub's request limit never blocks it.
- An update that finds the sync window open installs as soon as you close it.

## 0.6.3
- The ArtCraft suite is always offered as one row, even when none of your Macs has it. Get All installs the missing Craft apps with Homebrew into the folder you choose.

## 0.6.2
- Get All on a group asks which folder to install into, and remembers it (for example Applications/ArtCraft).
- A downloaded app that Homebrew also publishes installs fully through Homebrew instead of opening its installer.
- Apps from one developer show as one row: the ArtCraft suite is a single "ArtCraft · 11 apps" row with one Get All and one switch, and opens to show each app.

## 0.6.1
- An app installed with Homebrew on one Mac and downloaded on another shows once, as the Homebrew one.
- A Homebrew package that is already on the Mac another way counts as installed; one Homebrew no longer has stops being offered.
- Updates arrive soon after you start using the Mac: MacSync checks when it wakes, unlocks or you log in, and at most every 30 minutes. Homebrew copies refresh Homebrew first.
- Support MacSync in the gear menu.

## 0.6.0
- Signed with a Developer ID and notarized by Apple: no more "Move to Trash" or "Open Anyway".
- Settings and App settings sit lower in the sync window, after the Dock and apps.
- Apply Dock changes when you open the lid is on by default. History is in the gear menu.
- macsync:// links open the sync window or History; Raycast gains Open Sync Window and Show History.

## 0.5.7
- Each system setting has its own switch: keep one to this Mac, applied with Apply. The Settings section sits at the bottom when nothing needs applying.
- Uninstall any app or command-line tool from all your Macs right from the lists of apps on your other Macs.
- Clearer message when Homebrew no longer has a package.

## 0.5.6
- Apply Dock changes when you open the lid is now on by default.
- History is in the gear menu, and the History section shows even before your first Apply.

## 0.5.5
- Homebrew installs and upgrades work whether MacSync is open or not: a running MacSync restarts itself into the new version when its app is replaced.

## 0.5.4
- History: every Apply is saved, and you can go back to before any of the last 20, not only the last one (sync window, or `macsync restore <id>`).
- Updates and Homebrew now come from github.com/onlymoein/macsync: `brew tap onlymoein/tap && brew trust onlymoein/tap && brew install --cask macsync`.

## 0.5.3
- Optional: apply Dock changes from your other Macs when you open the lid.

## 0.5.0 – 0.5.2
- A full review of the sync window: switches are never lost to a running sync, errors stay on screen, Dock drag lands where you let go.
- App settings wait for Apply. The Settings section always shows what's in sync. The sync window follows your Dock live.

## 0.4.x
- Remove apps from all Macs (Homebrew uninstalls; others go to the Trash, App Store apps ask for your password). Choose what this Mac shares.
- Choose which Mac's Dock order every Mac keeps; rearrange and remove Dock icons in the sync window.
- App Store apps get their own section. Each Mac shows its MacSync version.
- The Dock is saved to iCloud a few seconds after you change it.

## 0.3.x
- Docks combined across Macs, with no main Mac. Removals reach every Mac.
- Apps you downloaded yourself come from the developer's own download, not iCloud.
- Switch off apps a Mac doesn't need. Collapsible sections with all on/off switches.
- MacSync updates itself.

## 0.2.0
- First test build: Dock, apps and settings through iCloud Drive, with preview, restore points and undo.
