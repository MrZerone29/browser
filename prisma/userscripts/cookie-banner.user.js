// ==UserScript==
// @name        Cookie Banner Dismisser
// @description Hides common cookie consent banners.
// @match       *://*/*
// @run-at      document-end
// ==/UserScript==

(function () {
  'use strict';
  var selectors = [
    '#onetrust-banner-sdk',
    '.cc-window',
    '#cookie-banner',
    '[id*="cookie-consent"]',
    '[class*="cookie-consent"]',
    '.gdpr-banner'
  ];
  function dismiss() {
    selectors.forEach(function (sel) {
      document.querySelectorAll(sel).forEach(function (el) { el.style.display = 'none'; });
    });
  }
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', dismiss);
  } else {
    dismiss();
  }
})();
