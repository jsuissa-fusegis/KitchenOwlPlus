// KitchenOwlPlus: Android's Share menu -> recipe import.
//
// The installed app is a share target (see share_target in manifest.json): Android posts
// what was shared to share-target/. This worker answers that request on the phone and
// passes the data on in the URL fragment, like the bookmarklet does, so shared text never
// reaches the server's (or a proxy's) request logs. Its scope is only share-target/; it
// doesn't cache anything or touch any other request.
//
// .js files are cached for a year: raise ?v= in index.html when this file changes.
'use strict';

const MAX_TEXT = 40000; // same as the bookmarklet

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

function encode(payload) {
  let binary = '';
  for (const byte of new TextEncoder().encode(JSON.stringify(payload))) {
    binary += String.fromCharCode(byte);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

async function handleShare(request) {
  const importPage = new URL('../import-recipe', self.registration.scope);
  try {
    const form = await request.formData();
    const field = (name) => String(form.get(name) || '').slice(0, MAX_TEXT);
    importPage.hash = encode({
      s: { title: field('title'), text: field('text'), url: field('url') },
    });
  } catch (e) {
    // Without a payload the import page says there's nothing to import.
  }
  return Response.redirect(importPage.href, 303);
}

self.addEventListener('fetch', (event) => {
  if (event.request.method === 'POST') event.respondWith(handleShare(event.request));
});
