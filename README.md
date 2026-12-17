# TextPin

TextPin is a macOS menu bar app that translates, edits and explains selected text. Select a phrase in the app you're using and press <kbd>Control</kbd> + <kbd>Option</kbd> + <kbd>T</kbd>.

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/suggestion.png">
  <img src="docs/textpin.gif" width="640" alt="TextPin suggests changing I am agree to I agree in a draft. Replace changes only the selected words and leaves the explanation in TextPin.">
</picture>

Choose **Replace** to change the selection in place, or **Copy** to use the suggestion elsewhere. Both buttons use the text shown under **Copy / Replace**, including any spaces around the selection. The explanation stays in TextPin.

## Install

Download the TextPin ZIP from [Releases](https://github.com/vlaloban/textpin/releases/latest), unzip it, and drag TextPin into Applications. Requires macOS 14 or newer on Intel or Apple silicon. The app is signed with Developer ID and notarized by Apple.

Launch TextPin and open its settings from the menu bar. Enable Accessibility to read and replace selections. Choose native and work languages, then choose a provider. ChatGPT requires Codex CLI, and Claude requires Claude Code. An OpenAI-compatible API works without either command-line tool. API keys are stored in the macOS Keychain.

## Settings

In **General**, set your shortcut and model. Choose your native and work languages. **Translate** detects which of the two you selected and translates into the other. Explanations use your native language.

<img src="docs/settings.png" width="548" alt="TextPin settings with Spanish explanations, English translations and Claude Sonnet connected.">

## What gets sent

Your provider receives selected text, the source app name and your instructions. If you enable screen context, recognized text from visible windows on the current display can also be sent. Screenshots stay on your Mac. New API profiles need separate permission for screen context.

## Updates

Users on 1.0.x need to install 1.1.0 or later manually once. Starting with 1.1.0, TextPin uses Sparkle to check for signed releases daily. Use Check for Updates in the menu bar for an immediate check, or turn off Automatic Updates there.

## Build from source

Use a Mac with Xcode and its command line tools. Run the following in the project directory.

```sh
./build.sh
open .build/local/TextPin.app
```

The build downloads the pinned Sparkle release and verifies its SHA-256 digest. Local builds use ad hoc signing by default and have automatic updates disabled. To keep the same development identity across rebuilds, set `TEXTPIN_SIGN_IDENTITY` to your Apple Development certificate. Quit any other running copy before launching your build.

## Tests

Run `bash Tests/run.sh` with Python 3 installed. It starts a local mock API, uses a temporary test key in Keychain and checks response handling. No provider account is needed.

The optional `bash Tests/replace.sh` test opens a temporary text editor, takes focus and exercises the clipboard. It requires Accessibility permission for the process running the test.

## License

TextPin is available under the [MIT license](LICENSE). The app bundles [Sparkle](https://github.com/sparkle-project/Sparkle) and includes its license in the application resources.
