# Experimental chat

## Policy and the experimental desktop link

The [Blizzard EU license agreement](https://www.blizzard.com/en-gb/legal/08b946df-660a-40e4-a072-1fbde65173b1/blizzard-end-user-license-agreement) restricts unauthorized software and data collection. See also the [UI add-on policy](https://eu.forums.blizzard.com/en/wow/t/wow-user-interface-add-on-development-policy/1642) and [third-party software notice](https://eu.forums.blizzard.com/en/wow/t/prohibitions-on-third-party-software/583048). We have no confirmation from Blizzard that reading a visual request from the game window and writing a reply module during play is permitted. We recommend leaving the experimental link off. This project has no Blizzard endorsement and cannot guarantee account safety.

The game and companion each start with the link **off**, even after a restart. The guide uses the game UI and add-on APIs. It does not operate the character, accept or turn in quests, choose rewards or send game inputs.

## Optional desktop builds

Use the [Windows or Linux download](../README.md#optional-desktop-builds), or [build from source](../README.md#source-and-tests). Both desktop packages include the optional experimental integration.

**Windows** — Extract the Windows zip. Run **ForeverLantern.exe**. The app opens its control panel in your browser. Close WoW, paste your actual `_forever_` path, for example `D:\BATTLE.NET\World of Warcraft\_forever_`, then choose **Install add-on**. The folder must contain Wow.exe and Interface\AddOns. Start the game again. Use windowed or borderless mode with WoW in front. The executable is an unsigned personal build.

**Linux** — If the guide was installed for you, fully restart the game once. For a fresh install, run `./forever-lantern --install "/absolute/path/to/World of Warcraft/_forever_"` with WoW closed. Use a game folder under your home directory. Open **Forever Lantern** in the application menu or run `./forever-lantern` to use the optional chat feature. It requires X11 or XWayland. Native Wine Wayland capture is unsupported.

For chat, keep the 96 small ForeverLantern_Rnnn modules installed and enabled. They are loaded on demand, separate from the main guide. A full game restart discovers new modules. The installer targets only Lantern's own folders under the selected Forever client. No Retail changes or synchronization between operating systems.

**Updating an existing installation** — Close WoW, quit the companion and replace the old executable. If the panel already recognizes the installation, run the new binary with the install option to update the embedded addon. On Windows, in PowerShell in the extracted folder, use `.\ForeverLantern.exe --install "D:\BATTLE.NET\World of Warcraft\_forever_"` with your own game path. Restart the game completely for the new Lua files.

## Using the link

The companion listens only on [the local control panel](http://127.0.0.1:23471). It does not read the game window at startup. The full build has two independent controls. The desktop **Resume link** action asks for confirmation before reading the game window. The in-game `/lantern link on` setting lasts only until the next UI reload or logout. Neither opt-in is saved. The guide-only package cannot enable the link.

**Pause link** or **Quit Lantern** stops desktop checks. Closing the browser tab leaves the desktop process running. Use `/lantern link off` to cancel any pending in-game request and return to **Details**. This command affects the in-game interface only.

The following describes the experimental integration when both controls are enabled.

1. With the game in front, type `/lantern test`. A small Lantern badge appears in the top-left corner. Its dark border carries the request to the desktop app. Leave the badge visible. The test stops after two missed replies (about six seconds outside combat). The expected reply begins with “Connected.” No model or login is needed for this test.
2. On the desktop panel choose **Continue with ChatGPT** and grant plan usage if you want AI answers. Review the selected model and your [usage limits](https://chatgpt.com/settings/usage). The first listed model is selected initially. Your eligible plan allowance or available credits apply. No API key, local model or access to existing ChatGPT conversations is needed.
3. Open **Menu → Details** then click **Ask AI**, type a question and press Enter. **Explain step** asks about the current goal. Or use `/lantern Where do I hand this in?`. Scroll the answer with your mouse wheel. Each request is independent. Check important advice against your quest log.

Only the question (up to 440 UTF-8 bytes), class, level, zone, guide mode and up to three suggested steps are included in each AI request. Route details may be shortened to fit. Questions are sent only on request. Do not enter secrets. Cancelling stops waiting for a reply but cannot retract data already sent. The assistant does not play, press keys, click or read process memory.

Update the desktop app and add-on together. The program checks a 36 × 3 pixel marker in WoW's upper left corner. It reads a 288 × 96 patch only when the marker is present. No image is recorded or sent. The panel and game never receive credentials. The app uses the [OpenAI sign-in flow](https://developers.openai.com/siwc/token-sharing-open-source/sign-in) and [Responses API](https://developers.openai.com/siwc/token-sharing-open-source/models-and-inference). It keeps encrypted tokens in the app's config directory with a key in the OS keyring. Without keyring access a new login lasts only for this process. **Disconnect** revokes the session. Choose **Use a different account** to forget a disconnected registration.

Replies are written as escaped text in a preinstalled on-demand addon. They normally clear after 25 seconds without a request or at a clean shutdown. A crash may leave the last reply in the local module. One question may consume several of 96 slots. Use `/reload` to replenish them, outside combat. If the test times out, check the panel status, window mode, UI scaling and HDR. Keep the corner visible. If an update removes a module, close the game and run the installer again.
