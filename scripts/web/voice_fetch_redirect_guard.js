(() => {
  "use strict";

  const approvedVoicePrefix = "https://resource2.heygen.ai/";
  const originalFetch = globalThis.fetch;

  if (typeof originalFetch !== "function") {
    globalThis.__GTA_GHIBLI_VOICE_FETCH_GUARD__ = false;
    return;
  }

  globalThis.__GTA_GHIBLI_VOICE_FETCH_GUARD__ = true;

  globalThis.fetch = function (input, init) {
    const requestUrl =
      typeof input === "string"
        ? input
        : input && typeof input.url === "string"
          ? input.url
          : input && typeof input.href === "string"
            ? input.href
            : "";

    if (requestUrl.startsWith(approvedVoicePrefix)) {
      const options = Object.assign({}, init || {}, { redirect: "error" });
      return originalFetch.call(this, input, options);
    }

    return originalFetch.call(this, input, init);
  };
})();
