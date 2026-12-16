// Everything the site says, in one place.

export const links = {
  // The notarized disk image of the latest release, which is always Stable.
  download: "https://github.com/onlymoein/macsync/releases/latest/download/MacSync.dmg",
  releases: "https://github.com/onlymoein/macsync/releases",
  github: "https://github.com/onlymoein/macsync",
  changelog: "https://github.com/onlymoein/macsync/blob/main/CHANGELOG.md",
  support: "https://buymeacoffee.com/onlymoein",
  raycast: "https://www.raycast.com/onlymoein/macsync",
  liquidglass: "https://github.com/onlymoein/liquidglass",
};

/** Filled in at build time from the app's source; the page also checks GitHub for a newer one. */
export const version = typeof __MACSYNC_VERSION__ === "string" ? __MACSYNC_VERSION__ : "";
export const releaseNotes = (v) => `https://github.com/onlymoein/macsync/releases/tag/v${v}`;

export const brew = "brew tap onlymoein/tap\nbrew trust onlymoein/tap\nbrew install --cask macsync";

export const nav = [
  { id: "features", label: "Features" },
  { id: "space", label: "Free up space" },
  { id: "options", label: "Options" },
  { id: "inside", label: "Inside" },
  { id: "ai", label: "AI apps" },
  { id: "faq", label: "FAQ" },
];

// The rest, in the phone menu only.
export const navMore = [
  { id: "guides", label: "Guides" },
  { id: "install", label: "Install" },
  { id: "homebrew", label: "Homebrew" },
  { id: "developers", label: "Developers" },
  { id: "share", label: "Share" },
  { id: "glass", label: "Glass" },
];

export const facts = ["Free and open source", "Signed and notarized by Apple", "Your own iCloud Drive, no account", "macOS 13 or later"];

export const features = [
  { icon: "dock", color: "#0a84ff", title: "One Dock", text: "Add an app to the Dock on one Mac and it's on all of them, in the same order.",
    points: ["Drag to rearrange, click to remove", "Pick which Mac's order wins", "Saved seconds after a change", "Applied when you open the lid, if you like"] },
  { icon: "apps", color: "#5e5ce6", title: "The same apps", text: "Apps on one Mac are offered on the others, one click each or all at once.",
    points: ["Homebrew apps install by themselves", "App Store apps open their page", "Downloaded apps come from the developer", "Every download checked against its checksum"] },
  { icon: "sliders", color: "#30b0c7", title: "The same settings", text: "Trackpad, keyboard, Finder, hot corners and more feel the same everywhere.",
    points: ["Old value shown next to new", "Keep any setting to one Mac", "The settings of apps you pick", "Passwords and keys never read"] },
  { icon: "mug", color: "#ff9f0a", title: "Homebrew, handled", text: "Every Homebrew app and tool stays current on every Mac, like Raycast does it.",
    points: ["Updates install on their own", "A list of what's out of date", "npm and uv tools too", "Open apps are never quit under you"] },
  { icon: "brush", color: "#ff3b30", title: "Adobe apps", text: "Photoshop, Illustrator, InDesign and the rest, kept tidy and current, on a personal plan or a company one.",
    points: ["Every Adobe app and its version, on the Creative Apps page", "Remove uses Adobe's own installer and keeps your settings", "Company installs update with Adobe's updater", "Spots an older year left behind, like InDesign 2026 next to 2027"] },
  { icon: "sparkles", color: "#bf5af2", title: "AI apps", text: "Every well-known AI app in one list, installed and kept current on all your Macs.",
    points: ["ChatGPT, Claude, Gemini, Grok and more", "Install on all Macs or this one", "Update All in one click", "Apps you don't have are listed too"] },
  { icon: "doc", color: "#64d2ff", title: "Config files", text: "Your shell, Git, editors and terminals come with you.",
    points: ["zsh, fish, bash, Starship", "VS Code, Cursor, Zed, Neovim, Ghostty", "The fonts you installed", "A file with a key in it stays home"] },
  { icon: "brain", color: "#ff375f", title: "AI setup", text: "Skills, rules and MCP servers for Claude, Codex and Cursor, on every Mac.",
    points: ["CLAUDE.md, AGENTS.md, agents, commands", "MCP servers with keys taken out", "Claude Code plugins", "Checked again for secrets before it leaves"] },
  { icon: "hammer", color: "#32d74b", title: "Developer setup", text: "Xcode and Android Studio set up the way you like them, on every Mac.",
    points: ["Xcode themes, key bindings, snippets", "Simulators each Mac has", "Android SDK platforms and images", "Signing files never leave the Mac"] },
  { icon: "share", color: "#ffd60a", title: "Share my setup", text: "Give a friend your whole setup in one file, with only the parts you choose.",
    points: ["Pick sections with switches", "Send with AirDrop, Messages or Mail", "They pick what to take", "Secrets left out"] },
  { icon: "trash", color: "#ff453a", title: "Remove everywhere", text: "Remove an app from all your Macs at once, or from just this one.",
    points: ["Homebrew uninstalls its apps", "Everything else goes to the Trash", "Each Mac asks before removing", "Bring Back if you change your mind"] },
  { icon: "disk", color: "#34c759", title: "Free up space", text: "See what fills your disk, in plain words, and move what you don't need to the Trash.",
    points: ["Caches and developer files, ticked for you", "Mail and Messages attachments your server or iCloud keeps", "Big old files, installers and exact duplicates", "Empty Trash, right there"] },
  { icon: "clock", color: "#8e8e93", title: "Safe by design", text: "Nothing changes until you press Apply, and every Apply can be undone.",
    points: ["Preview everything first", "A restore point before each Apply", "Go back to any of the last 20", "Updates itself while you work"] },
  { icon: "key", color: "#ac8e68", title: "Ready to work", text: "The same apps open at login, extensions are in place, and a list helps you sign in.",
    points: ["Login items", "VS Code and Cursor extensions", "Steam games, through Steam", "A sign-in list, password manager first"] },
];

// Every option a person can change, as MacSync names it.
export const optionGroups = [
  {
    title: "MacSync Preferences",
    note: "At the top of the sync window's sidebar, under your Mac's name. The gear in the menu has them too.",
    items: [
      { label: "Sync automatically", detail: "Saves this Mac's setup to iCloud seconds after a change, and checks the others.", on: true },
      { label: "Apply Dock changes when I open the lid", detail: "Brings the Dock up to date by itself when you sit down at a Mac.", on: true },
      { label: "Update apps and tools automatically", detail: "Homebrew apps, command-line tools, npm and uv, kept current. Off gives you a list in App Updates instead.", on: true },
      { label: "Update MacSync automatically", detail: "Installs new versions of MacSync when it's idle, and reopens.", on: true },
      { label: "Open at login", detail: "Starts MacSync when you log in, in the menu bar.", on: true },
      { label: "Count this install anonymously", detail: "A random number your Macs share, once a day, so there's a count of installs. Nothing about you or your Macs.", on: true },
    ],
  },
  {
    title: "Pages of the sync window",
    note: "In the sidebar, like System Settings. Each box has an All on switch, and every row has its own.",
    items: [
      { label: "Dock", detail: "The same apps, in the same order, in every Mac's Dock. You pick whose order it follows.", on: true },
      { label: "Apps", detail: "Apps, App Store apps, command-line tools, and extensions and packages from your other Macs.", on: true },
      { label: "Creative Apps", detail: "ArtCraft apps and Adobe apps.", on: true },
      { label: "AI", detail: "Well-known AI apps, and your AI setup: skills, rules, CLAUDE.md and MCP servers, with keys taken out.", on: true },
      { label: "Settings", detail: "Trackpad, keyboard, Finder, Dock behaviour, hot corners, and the apps you pick.", on: true },
      { label: "Config Files", detail: "Shell, Git, editors, terminals, app presets, and your Xcode and Android Studio setup.", on: true },
      { label: "Login and Sign-In", detail: "Apps that open when you log in, and new apps to sign in to.", on: false },
      { label: "App Updates", detail: "What's out of date, from → to, with Update All.", on: true },
      { label: "Free Up Space", detail: "What takes room on this Mac. Only what's safe is ticked; your own files never are.", on: true },
    ],
  },
];

export const versions = [
  { value: "stable", label: "Stable" },
  { value: "beta", label: "Beta" },
];

export const rowActions = [
  { icon: "power", title: "Not needed here", text: "Switch a row off and this Mac stops offering it. MacSync remembers." },
  { icon: "pin", title: "Keep on this Mac only", text: "A setting, file or login item that stays put, while the rest syncs." },
  { icon: "trash", title: "Remove from this Mac or all", text: "Every Remove asks which. Others ask again before they remove." },
  { icon: "undo", title: "Keep Here and Bring Back", text: "Change your mind about a removal, on any Mac." },
  { icon: "terminal", title: "Install in Terminal", text: "For installers that need your password. MacSync never types it." },
  { icon: "clock", title: "Undo and History", text: "Put this Mac back as it was before any of the last 20 applies." },
];

// The sync window, section by section. `shot` names docs/assets/section-<shot>-<light|dark>.png.
export const sections = [
  { id: "menu", label: "Menu bar", shot: "menu", wide: false, title: "The menu bar menu",
    text: "Click the MacSync icon at the top of your screen.",
    points: ["Your Macs, each in its own colour, and which has the latest changes", "Warns when a Mac needs a MacSync update", "Updates for apps, tools and MacSync in one place", "Sync Now, History, Share and Settings in one slim row"] },
  { id: "dock", label: "Dock", shot: "dock", title: "One Dock for all your Macs",
    text: "A big preview of the Dock every Mac will get.",
    points: ["Drag an icon to change the order", "Click one to take it off every Dock", "Pick whose order wins", "Reset Order before you apply"] },
  { id: "apps", label: "Apps", shot: "apps", title: "Apps on your other Macs",
    text: "Apps another Mac has and this one doesn't.",
    points: ["Each with its icon and what it does", "Homebrew installs; the rest download from the developer", "Get All, or one at a time", "Installers that need a password open in Terminal"] },
  { id: "appStore", label: "App Store", shot: "appStore", title: "App Store apps",
    text: "Listed apart, because only the App Store can install them.",
    points: ["Open in App Store goes straight to the app", "Click Get there", "Switch one off and it isn't offered again"] },
  { id: "tools", label: "Tools", shot: "tools", title: "Command-line tools",
    text: "Homebrew packages, like ripgrep or bat.",
    points: ["Install All in one go, or one by one", "Dependencies are never offered on their own", "Remove a tool from every Mac"] },
  { id: "updates", label: "App Updates", shot: "updates", title: "App Updates",
    text: "What's out of date on this Mac, and what was just updated.",
    points: ["From → to for each app and tool", "Update or Update All", "Open apps update when you quit them, or with Quit and Update", "Self-updating apps like ChatGPT stay current too"] },
  { id: "aiApps", label: "AI apps", shot: "ai-apps", title: "AI apps",
    text: "Every well-known AI app, whether or not you have it yet.",
    points: ["Install on All Macs, or This Mac Only", "Your version next to the newest", "Update All", "The ones you don't have fold away"] },
  { id: "artcraft", label: "ArtCraft", shot: "artcraft", title: "ArtCraft",
    text: "Every app in ArtCraft Launcher's catalog.",
    points: ["Install All, Update All or Remove All", "Checked against checksums and the signature", "Installed in the launcher's folder", "A bar with each step and its percent", "Homebrew's list kept true, nothing downloaded twice"] },
  { id: "disk", label: "Free Up Space", shot: "disk", title: "Free Up Space",
    text: "What takes room on this Mac, each thing explained, with a tick to move it to the Trash.",
    points: ["A bar split into what fills the disk, by kind, biggest first in its legend, so System Data no longer hides your own files",
      "App caches and developer files: Xcode builds and test devices, Homebrew, npm, uv, Gradle, Android images and more", "Data left by apps you deleted, grouped by app",
      "Big files you haven't opened in a while, old installers, exact duplicates and downloaded moving wallpapers",
      "Mail and Messages attachments, only those your mail server or iCloud keeps: all, a month or older, or a year or older",
      "Inside System Data: iPhone backups, Docker, snapshots and purgeable space, each with a button to deal with it",
      "Apply moves what you ticked to the Trash, and Empty Trash gets the space back"] },
  { id: "toRemove", label: "Removed", shot: "toRemove", title: "Removed on your other Macs",
    text: "Apps you deleted somewhere else.",
    points: ["Uninstall here, or Keep Here", "Homebrew uninstalls; the rest go to the Trash", "Nothing is lost"] },
  { id: "settings", label: "Settings", shot: "settings", title: "Settings",
    text: "Trackpad, keyboard, Finder, Dock, appearance, screenshots and more.",
    points: ["Grouped like System Settings", "Values in plain words: List, On, Genie", "Hot corners, gestures, input sources, shortcuts", "Switch off any one to keep it here"] },
  { id: "config", label: "Config files", shot: "config", title: "Config files",
    text: "Shell, Git, editors, terminals, Raycast and fonts.",
    points: ["The lines that change, before you apply", "Your own newer edits are never replaced", "A file with a secret stays on its Mac", "Remove from this Mac or all of them"] },
  { id: "aiSetup", label: "AI setup", shot: "ai", title: "AI setup",
    text: "Claude Code, Codex, Cursor and the Claude app.",
    points: ["Skills, agents, commands and rules", "MCP servers, keys taken out", "Claude Code plugins from their marketplace", "Each Mac keeps its own keys"] },
  { id: "signin", label: "Sign in", shot: "signin", title: "Sign in to new apps",
    text: "After apps install, the ones that need an account.",
    points: ["Your password manager first", "A hint for each app", "Open, sign in, Done", "MacSync never types a password"] },
  { id: "share", label: "Share", shot: "share", title: "Share My Setup",
    text: "Choose sections, save one file, send it.",
    points: ["A switch for each section, and the file's size", "Login items start off", "Your friend clicks Import, or double-clicks the file", "Remove it any time"] },
  { id: "history", label: "History", shot: "history", title: "History",
    text: "A restore point for every Apply.",
    points: ["This Mac's Dock and settings saved first", "Restore any point, not just the last", "The last 20 are kept"] },
];

export const spacePoints = [
  "A bar that shows what fills the disk: apps, documents, code, photos, app data, temporary files, macOS and System Data",
  "Caches and developer files: Xcode, Homebrew, npm, uv, Gradle, Cargo",
  "Leftovers of apps you deleted, grouped by app",
  "Big files you haven't opened in months, old installers, exact duplicates",
  "Mail and Messages attachments your mail server or iCloud already keeps, a month or a year or older",
  "Only attachments go: your messages and conversations stay",
  "Only what makes itself again is ticked for you",
  "Everything goes to the Trash first, then Empty Trash gets the space back",
];

// The demo in the Free Up Space section: made-up items, sizes in GB.
export const spaceDemo = [
  { kind: "Developer", name: "Xcode build files", gb: 18.4, color: "#32d74b", safe: true },
  { kind: "Caches", name: "App caches and logs", gb: 6.2, color: "#0a84ff", safe: true },
  { kind: "Developer", name: "Homebrew and npm downloads", gb: 4.1, color: "#30b0c7", safe: true },
  { kind: "Leftover", name: "Apps you deleted (7)", gb: 3.3, color: "#ff9f0a", safe: false },
  { kind: "Big file", name: "Old installers in Downloads", gb: 9.7, color: "#bf5af2", safe: false },
  { kind: "Duplicate", name: "Exact copies (23 files)", gb: 2.6, color: "#ff375f", safe: false },
  { kind: "Mail", name: "Attachments on the mail server, a year or older", gb: 6.8, color: "#64d2ff", safe: false },
  { kind: "Messages", name: "Attachments in iCloud, a month or older", gb: 7.5, color: "#5e5ce6", safe: false },
];

export const homebrewPoints = [
  "Install something with Homebrew on one Mac and the others offer it",
  "Apps from other people's taps too: Homebrew adds the tap and trusts just that app",
  "Each Mac checks when MacSync opens and every six hours",
  "Apps, command-line tools, and apps that update themselves",
  "npm global packages and uv tools are kept current too",
  "An open app is never quit under you: it updates after you quit it",
  "Rather choose? Turn automatic off and get a list, with Update All",
  "Uninstall on one Mac and the others offer to remove it, or keep it",
];

export const outdatedDemo = [
  { name: "Visual Studio Code", from: "1.105.0", to: "1.106.1", kind: "App" },
  { name: "ffmpeg", from: "8.0", to: "8.0.1", kind: "Tool" },
  { name: "vercel", from: "48.2.0", to: "48.4.1", kind: "npm" },
  { name: "Raycast", from: "1.103.2", to: "1.104.0", kind: "App" },
];

export const aiApps = [
  ["ChatGPT", "OpenAI"], ["Claude", "Anthropic"], ["Gemini", "Google"], ["Grok", "xAI"], ["Muse from Meta", "Meta"],
  ["Codex", "OpenAI"], ["ChatGPT Atlas", "OpenAI"], ["Microsoft 365 Copilot", "Microsoft"], ["GitHub Copilot", "GitHub"],
  ["Perplexity", "Perplexity"], ["Comet", "Perplexity"], ["Dia", "The Browser Company"], ["Cursor", "Anysphere"],
  ["Grok Bot", "xAI"], ["Poe", "Quora"], ["HuggingChat", "Hugging Face"], ["Ollama", "Ollama"], ["LM Studio", "LM Studio"],
  ["Msty", "Msty"], ["Jan", "Jan"], ["GPT4All", "Nomic"], ["Diffusion Bee", "Diffusion Bee"], ["Draw Things", "Draw Things"],
  ["Superwhisper", "Superwhisper"], ["MacWhisper", "Good Snooze"], ["Granola", "Granola"], ["Muse", "Muse"],
];

export const shareSections = [
  { label: "Apps", detail: "Homebrew apps and apps from their developers", on: true },
  { label: "App Store apps", detail: "Opens each one's App Store page", on: true },
  { label: "Command-line tools", detail: "Homebrew command-line tools and taps", on: true },
  { label: "Extensions, plugins and packages", detail: "VS Code and Cursor extensions, npm, uv, Claude Code plugins", on: true },
  { label: "Settings", detail: "Trackpad, keyboard, Finder, Dock behaviour, hot corners", on: true },
  { label: "Config files", detail: "Shell, Git, editors, terminals (fonts stay with you)", on: true },
  { label: "AI setup", detail: "Skills, rules, CLAUDE.md, MCP servers, with keys taken out", on: true },
  { label: "Login items", detail: "Apps that open at login", on: false },
];

export const developer = [
  { icon: "hammer", title: "Xcode", syncs: ["Color themes", "Key bindings", "Code snippets", "File and project templates", "The simulators each Mac has, with Get for the missing ones"],
    never: "Provisioning profiles and signing certificates" },
  { icon: "android", title: "Android Studio", syncs: ["Keymaps", "Code styles", "Color schemes", "Live templates and file templates", "SDK platforms, build tools and system images, through Google's sdkmanager"],
    never: "adb keys and keystores. Licenses are never accepted for you" },
];

export const craftApps = ["photocraft", "vectorcraft", "pdfcraft", "wordcraft", "gridcraft", "deckcraft", "designcraft", "filmcraft", "effectcraft",
  "lightcraft", "anicraft", "cadcraft", "solidcraft", "soundcraft", "texturecraft", "materialcraft", "mailcraft", "figcraft", "craft-anything"];

export const install = [
  { title: "Download", points: ["A disk image, notarized by Apple", "Or install with Homebrew", "Free, for macOS 13 and later"] },
  { title: "Drag into Applications", points: ["The window shows where it goes", "Opened from Downloads? The welcome window moves it", "So it stays put and updates itself"] },
  { title: "Pick your versions", points: ["Stable: only versions Apple has notarized", "Beta: each version as soon as it's out", "Change it any time in MacSync Preferences"] },
];

export const channels = [
  { name: "Stable", icon: "shield", tag: "Recommended", text: "Only versions Apple has checked and notarized. macOS opens them without warnings. The download button and Homebrew always give you Stable." },
  { name: "Beta", icon: "sparkles", tag: "Early", text: "Each version as soon as it's out, signed with MacSync's Developer ID, before Apple has finished checking it. Only offered inside the app." },
];

export const steps = [
  { title: "Each Mac saves its setup", points: ["A small file per Mac in your iCloud Drive", "Dock, apps, chosen settings and files", "Updated seconds after a change"] },
  { title: "The others see what's new", points: ["Apps to add, Dock changes, settings", "All in one window, grouped", "The menu bar icon tells you"] },
  { title: "You press Apply", points: ["A restore point is saved first", "Undo in one click", "Or go back to any of the last 20"] },
];

export const kept = ["Dock apps, order, icon size and position", "Apps from Homebrew, the App Store and developers", "Command-line tools, npm and uv tools",
  "System settings and the app settings you pick", "Hot corners, input sources, shortcuts, gestures", "Config files, fonts, AI skills and rules, MCP servers",
  "Login items, extensions, Claude Code plugins", "Xcode and Android Studio setup, simulators, SDK packages"];
export const never = ["Passwords, tokens, API keys and license keys", "SSH and GPG keys, ~/.aws, shell history, .env files",
  "Provisioning profiles, keystores, adb keys", "Window positions and per-Mac details", "Your documents, photos and projects",
  "The apps themselves: they come from where they're published"];

export const raycast = ["Open Sync Window", "Sync Now", "Apply Dock Layout", "Undo", "Show Status", "Show History",
  "Check Homebrew Updates", "Update Homebrew Apps", "Share My Setup", "Check Disk Space", "Free Up Space"];

export const cli = `# each Mac and whether it's in sync
macsync status
# what applying would change, then apply it
macsync preview
macsync apply
# go back
macsync undo
macsync restore-points
# Homebrew: what's out of date, then update it all
macsync outdated
macsync upgrade
# what this Mac shares, and what it keeps back
macsync files
# what takes space, then move what's safe to the Trash
macsync clean
macsync clean --safe
macsync clean --sizes
macsync clean --empty-trash`;

export const faq = [
  ["What is MacSync?", "MacSync is a free, open-source menu bar app for macOS 13 and later that keeps several Macs set up the same way. It syncs the Dock, apps, system settings, config files, AI tools and developer setup through your own iCloud Drive, and changes nothing until you press Apply."],
  ["How do I sync the Dock between two Macs?", "Install MacSync on both Macs, signed in to the same Apple Account with iCloud Drive on. Arrange the Dock on one; MacSync saves it within seconds, and the other Mac takes the same apps in the same order when you open its lid or press Apply."],
  ["Does iCloud sync the Dock or installed apps?", "Not by itself. iCloud syncs files, photos, passwords and some app data, but macOS has no setting that keeps the Dock's layout, your installed apps or most system settings the same on two Macs. MacSync does that, using your iCloud Drive to carry the list."],
  ["How do I keep the same apps on all my Macs?", "MacSync lists the apps your other Macs have and this one doesn't. Homebrew apps install in one click, App Store apps open on their page, and others are downloaded from their developer and checked."],
  ["Is MacSync free?", "Yes. It's free and open source under the MIT license, with no account and no subscription. You can buy its developer a coffee."],
  ["Does MacSync collect any data?", "Only an anonymous count of installs. Your Macs share one random number and send it with MacSync's version and macOS's major version, at most once a day each. Nothing about you, your Macs, your apps or your settings is sent, and no IP addresses are kept. Count this install anonymously, in MacSync Preferences, turns it off."],
  ["macOS says it can't verify MacSync", "The download button gives you a version Apple has already notarized, so this shouldn't happen. If it does, open System Settings → Privacy & Security and click Open Anyway, then open MacSync again."],
  ["What are Stable and Beta?", "Two ways to get updates. Stable waits until Apple has notarized a version. Beta gets it as soon as it's out, before Apple has finished checking it. Every version is signed with MacSync's Developer ID either way. Pick one in the welcome window or in MacSync Preferences, MacSync versions."],
  ["Do I need an account or a server?", "No. Your setup only goes through your own iCloud Drive. Turn on iCloud Drive on each Mac, signed in to the same Apple Account."],
  ["Will it delete my apps?", "Only when you ask. Remove from All Macs uninstalls an app after you confirm, and each other Mac asks before removing it there. Homebrew uninstalls its own apps; anything else goes to the Trash."],
  ["Why does an app say Install in Terminal?", "Some installers, like Docker Desktop or Adobe's, need your Mac password. MacSync never types a password, so it opens Terminal with the install ready and you type it there. Several at once share one window."],
  ["How does it install apps I downloaded myself?", "It finds where the app is published, through Homebrew's public list or the app's own update feed, downloads it from there, checks it, and installs it or opens the installer."],
  ["Does it sync Xcode and Android Studio?", "Their settings, themes, key bindings and templates, plus the simulators and Android SDK packages each Mac has. Never provisioning profiles, keystores or adb keys, and Android licenses are never accepted for you."],
  ["Does it work with ArtCraft Launcher?", "Yes. Craft apps install into the launcher's folder and are recorded in its list, so the launcher shows them and keeps them updated."],
  ["How do I free up space on my Mac?", "Open MacSync's menu and click Free Up. It lists app caches, developer files like Xcode's build folder, data left by apps you deleted, big files you haven't used, exact duplicates, and what's inside System Data, each with what it is. Caches and developer files are ticked for you because they make themselves again; your own files never are. It also finds Mail and Messages attachments your mail server or iCloud already keeps, with a choice of all, a month or older, or a year or older. Everything you pick goes to the Trash, so you can put it back, and Empty Trash gets the space back."],
  ["Can it remove Mail and Messages attachments safely?", "Only the ones kept somewhere else, and only the attachments: your messages and conversations stay. For Mail, that's attachments in the mailboxes Mail itself lists as on your IMAP or Exchange server, which keeps every one; Mail downloads one again when you open its message. Mailboxes kept only on your Mac, POP accounts, drafts in any language and the outbox are never touched. For Messages, only with Messages in iCloud on, and only old copies no attachment in Messages points to. Attachments Messages still uses show as Messages attachments in use and always stay. Right before moving, MacSync asks Mail and Messages again, so anything that changed since the scan stays. Each waits until you quit Mail or Messages, and you pick how old: all, a month or older, or a year or older. An attachment whose date isn't known only goes with All."],
  ["Does Free Up Space delete anything?", "No. It moves what you tick to the Trash, where you can put it back, and only things a scan listed in your home folder. It never touches macOS itself, iCloud Drive's own folder or MacSync's sync folder, and nothing it finds is synced to your other Macs. The space comes back when you empty the Trash."],
  ["What if I don't like a change?", "Press Undo in the menu, or open History and restore any of the last 20 applies. Installed apps stay installed."],
  ["How does it stay up to date?", "MacSync checks for a new version when you open its menu and every ten minutes, and installs it once it isn't busy. Turn that off in MacSync Preferences, or click Check in the menu."],
  ["Is it open source?", "Yes, under the MIT license. The code is on GitHub, and this page's glass is liquidglass, from the same GitHub."],
];
