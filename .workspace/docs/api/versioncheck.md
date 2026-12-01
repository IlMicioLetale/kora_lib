---
title: Version check
---

# Version check

Server-side helper for comparing a resource's installed version against the version in the raw `main` fxmanifest.lua of its repository and printing the update-notes link when an update is available.

See the module guide (../../modules/versioncheck/docs.md) for setup.

## Functions

### Kora.versioncheck.check(remoteManifestUrl, updateNotesUrl) -- server

Starts an asynchronous request for the remote fxmanifest.lua (raw.githubusercontent.com only; no GitHub API call). If the caller's installed version differs, it prints the version comparison and the update-notes URL. `updateNotesUrl` is only printed, never fetched; use `https://github.com/KoraFiveM/<repo>/releases`. Raw GitHub file URLs are converted to their GitHub page URL. Resources keep the call in `server/kora_versioncheck.lua`. The calling resource is identified through the export invocation; its installed version comes from its fxmanifest.lua metadata.

    Kora.versioncheck.check(
        'https://raw.githubusercontent.com/KoraFiveM/server-checker/main/fxmanifest.lua',
        'https://github.com/KoraFiveM/server-checker/releases'
    )
