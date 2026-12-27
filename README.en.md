<img src="Resources/Pano.png" width="112" alt="Pano">

# Pano

[![Download for macOS](https://img.shields.io/badge/Download%20for%20macOS-v1.3.2-087f68?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/kadiruysal57/Pano/releases/download/v1.3.2/Pano-1.3.2.dmg)

[🇹🇷 Türkçe](README.md) · **English** · [Install](#install) · [Try a card](#try-a-card) · [Shortcuts](#shortcuts)

**Copy once. Paste a different value into each field.** Pano is a native macOS menu bar app for text you reuse. Save a contact, a server profile or a support reply as a card. Pick it with **⌥V**, then paste each value in order without switching back to your notes.

![A single contact card fills three fields, one paste at a time](docs/pano.gif)

## Install

### Install without Terminal

On macOS 13 or later (Intel or Apple Silicon), [download the DMG](https://github.com/kadiruysal57/Pano/releases/download/v1.3.2/Pano-1.3.2.dmg), open it and drag **Pano** to **Applications**. Launch Pano from Applications and press **⌥V** to get started.

This build is ad hoc signed. It has no Developer ID signature or Apple notarization, so macOS may block the first launch. Review [Apple’s security guidance](https://support.apple.com/en-us/102445) before proceeding.

### Homebrew

This repository provides its own [Homebrew cask](Casks/pano.rb). Review it and run these commands if you trust it.

```sh
brew tap kadiruysal57/pano https://github.com/kadiruysal57/Pano.git
brew trust --cask kadiruysal57/pano/pano
brew install --cask kadiruysal57/pano/pano
```

### Build from source

You need **macOS 13 Ventura or later** and Apple's Command Line Tools. If you don't have the tools, run `xcode-select --install` in Terminal and wait for installation to finish.

```sh
git clone https://github.com/kadiruysal57/Pano.git
cd Pano
bash kur.sh
```

Or [download the ZIP](https://github.com/kadiruysal57/Pano/archive/refs/heads/main.zip), extract it and run `bash kur.sh` in the extracted folder.

The [installer](kur.sh) compiles Swift locally, signs the app on your Mac and opens it from `/Applications` or `~/Applications`. To update a Git checkout, save any open draft, then run `git pull --ff-only && bash kur.sh` in the project folder. After replacing the running app, you may need to grant Accessibility access again.

## Cards or Quick Queue?

**Cards** keep text for reuse. **Quick Queue** collects a temporary list.

1. Press **⌥⇧V** and copy text across apps with **⌘C**. A multiline selection counts as one item.
2. Click the collecting indicator to show or hide a preview. Drag rows in the preview to change the paste order. Drag the header to move the indicator. Pano remembers its position. Choose **Settings → General → Reset Quick Queue position** to return it to the top right. Press **⌥⇧V** again to review, drag to reorder, remove items or choose **Save as card**. Use **Add from cards** to append a whole card or a single row. Browsing cards while collecting leaves the clipboard alone.
3. In the destination app, the first **⌘V** ends collection and pastes the first item. Each **⌘V** pastes the next item without reopening Pano. If macOS asks for Accessibility access, enable Pano. The active queue resumes automatically.

While collecting, Pano monitors text changes on the system clipboard and skips items marked as concealed. The temporary list stays in memory. Cancel from the menu bar or press **Esc** in automatic mode. The queue ends after the last paste, if you copy something new while pasting, or after five minutes of inactivity. The last text remains on the system clipboard.

## Try a card

Try this example with a three-field contact form.

```text
Name: Deniz Kaya
Email: deniz@example.com
Company: Studio 57
```

1. Copy the three lines above. Open Pano with **⌥V** and choose **Add from clipboard**. Pano turns each labeled line into a step.
2. Name the card `Demo` and press **⌘Return** to save. Press **Esc** to close Pano.
3. Click the first field in your form. Press **⌥V**, type `Demo`, then press **Return** to start the sequence.
4. Paste with **⌘V**. When the progress indicator shows the next step, press **Tab** to move to the next field and paste again. Repeat for the company.

**Want just the email?** Click the copy icon on the second row or press **⌘2** with the card selected.

### Automatic or manual advance

Open **Settings → Permissions** to check access for the running copy of Pano. Select **Open Accessibility Settings** to go directly to the macOS permission screen.

For automatic advance, enable Pano in **System Settings → Privacy & Security → Accessibility**. While a sequence is active, Pano listens for **⌘V** and **⌘⇧V** in other apps. It detects the shortcut even if the receiving app rejects the paste. Copying something else stops the sequence.

Without permission, or when pasting from a context menu, press **⌥B** after each paste to prepare the next value. The menu bar lets you cancel the sequence or change the two global shortcuts.

## Shortcuts

| Action | Default |
| --- | --- |
| Show or hide Pano | ⌥V |
| Start or review Quick Queue | ⌥⇧V |
| Find a card or step | Start typing or press ⌘F |
| Browse cards | Arrow keys or scroll |
| Start a card | Return |
| Copy one step | ⌘1 through ⌘9 |
| Create, import or edit a card | ⌘N, ⌘V or ⌘E in the card view |
| Move between editor fields | Tab or ⇧Tab |
| Save a card | ⌘Return |
| Enter delete mode | ⌘Delete, then click the card to remove |
| Undo the last deletion | ⌘Z within 8 seconds while Pano stays open |

## Make it yours

Open **Settings** in the upper left or press **⌘,**. By default, **System** follows your Mac’s preferred supported language. Choose **English** or **Türkçe** to override it. Your saved card content stays unchanged.

![Pano settings with English selected](docs/settings.png)

Choose **Jarvis**, [**Minimal**](build/Minimal.png) or [**Amber**](build/Kehribar.png). Use the **Background transparency** slider in Settings. Each theme remembers its background transparency from 0% to 100%. macOS **Reduce Transparency** takes precedence.

Turn off **Auto-copy** if you prefer to browse cards without changing your clipboard. This setting controls copying on selection, independently of automatic advance after pasting.

## Updates and removal

Starting with 1.1.0, open **Settings → App** to check your version, select **Check now**, or disable daily GitHub checks. These requests include the app version and exclude your cards and clipboard. Older releases need a one-time manual upgrade.

When a release is available, click the download icon or the version in the menu bar. Save any draft and select **Update**. [Sparkle](https://sparkle-project.org/) verifies the update signature and requests confirmation. The build script downloads Sparkle on first use and verifies its SHA-256 checksum. Sparkle retains its own license.

**Uninstall Pano → Move to Trash** removes the running app from `/Applications` or `~/Applications` and unregisters its login item. Keychain cards and preferences are preserved. For Homebrew installs, use `brew upgrade --cask kadiruysal57/pano/pano` or `brew uninstall --cask kadiruysal57/pano/pano` to keep the package record in sync.

## Privacy

Pano saves cards in macOS Keychain. Mark a step **Hidden** in the [editor](docs/editor.png) to mask its value and exclude it from search. Keep sensitive text out of visible titles and labels.

Pano marks hidden values for local clipboard use and asks clipboard managers to skip them. Other apps may still read or retain clipboard contents. If Pano is running and the clipboard is unchanged, it clears a hidden value after 90 seconds.

---

If Pano saves you a few trips back to your notes, a **star** helps others find it. [Report a bug or suggest a workflow](https://github.com/kadiruysal57/Pano/issues) with sample data and your macOS version.

## License

You may use Pano for free at home and at work, modify it, and contribute to the project. Copies needed for installation, backups and development are permitted. Selling or redistributing Pano or modified versions requires prior written permission. See the [Pano Use and Development License](LICENSE) in Turkish for the full terms.
