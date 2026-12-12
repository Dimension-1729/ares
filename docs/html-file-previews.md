# HTML file previews

Files, session files and attachment previews display already-authorised `.html`, `.htm` and `.xhtml` documents using the same isolated HTML renderer as transcript artefacts. Source text remains available with the Source toggle; original download/edit behaviour stays with the owning file route.

The viewer never creates a file loader, supplies gateway credentials/base URLs, or installs a chat-send callback. Existing sandbox CSP and navigation restrictions remain in force: inline document presentation and local scripts are isolated, network/frames and authenticated app-origin access are not enabled. This change does not make HTML eligible for shared-bot document forwarding.

Source length and markup density are bounded before parsing. Oversized/dense input stays available as bounded source with the existing size notice. Replacing the document resets view state; existing owner/controller keys and request fences continue to revoke stale previews.

Android, iOS and macOS use the existing system WebView; Windows uses the existing isolated WebView2 host. Platforms without an inline engine retain the existing readable document-text/browser fallback rather than displaying HTML tags as a rendered page. No dependencies or platform pins changed.

Focused tests cover default rendered selection, exact filename matching, source/UTF-8 preservation, replacement, hostile dense markup and unchanged Markdown rendering. Sandbox and attachment regressions are included. Actual native HTML drawing remains a final APK/device smoke gate, not a claim based on headless Flutter tests.
