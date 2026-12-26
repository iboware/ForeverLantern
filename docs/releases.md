# Automated releases

[Build and release](https://github.com/iboware/ForeverLantern/actions/workflows/release.yml) tests pull requests and pushes to `main`. Use **Run workflow** on `main` to build all packages and check the CurseForge token and WoW Forever version without publishing.

Update the [README](../README.md) version, download links and any illustrated controls that changed. Check the CurseForge project description separately. The upload sends the file changelog and leaves the project description untouched.

Push one new tag on a commit reachable from `main`. For example, after merging the changes and updating your local branch, use the following commands with the next unused version and a real changelog.

```sh
git tag -a v0.8.1 -m "Describe the changes for players here"
git push origin refs/tags/v0.8.1
```

- A stable tag such as `v0.8.0` publishes a GitHub release and a CurseForge release. A suffix such as `-beta.1` or `-alpha.1` creates a GitHub prerelease and the matching CurseForge channel.
- The tag sets the version in the packaged add-on, desktop panel and bundled README. The workflow never commits to `main`. Annotated tag messages supply release notes for both sites. Lightweight tags use recent commit subjects. Keep notes suitable for CurseForge and omit external downloads.
- GitHub receives the standalone guide, Windows and Linux packages and `SHA256SUMS`. Only the standalone guide with its MIT license goes to [CurseForge](https://www.curseforge.com/wow/addons/forever-lantern). Leave CurseForge automatic packaging off to prevent duplicate uploads.
- The original repository uses its built-in GitHub token and the Actions secret `CURSEFORGE_TOKEN`. The CurseForge project is `1896006` for WoW Forever 1.60.1 and 1.60.2. The workflow requires exactly one distinct ID per version. Keep the main and reply module interfaces, preparation check and CurseForge mapping in sync.
- If the CurseForge upload fails, check the project’s Files tab first. If the file is absent, re-run **only the failed jobs** while the build artifact is available (seven days). Approval is separate from upload.
