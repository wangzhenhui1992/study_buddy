{{flutter_js}}
{{flutter_build_config}}

// Resolve against <base>, including when installed under a subdirectory.
// No CDN or remote font lookup is permitted on a child's device.
_flutter.loader.load({
  config: {
    canvasKitBaseUrl: new URL('canvaskit/', document.baseURI).href,
    fontFallbackBaseUrl: new URL('assets/assets/fonts/', document.baseURI).href,
  },
});
