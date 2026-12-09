const CACHE='tamroi-shell-v11';
const SHELL=['./','./index.html','./manifest.webmanifest','./apple-touch-icon.svg','./supabase-config.js','./supabase-cloud.js'];
self.addEventListener('install',event=>event.waitUntil(caches.open(CACHE).then(cache=>cache.addAll(SHELL)).then(()=>self.skipWaiting())));
self.addEventListener('activate',event=>event.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(key=>key.startsWith('tamroi-shell-')&&key!==CACHE).map(key=>caches.delete(key)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',event=>{
  const request=event.request;
  if(request.method!=='GET'||new URL(request.url).origin!==location.origin)return;
  if(request.mode==='navigate'){
    event.respondWith(fetch(request).then(response=>{if(response.ok){const copy=response.clone();caches.open(CACHE).then(cache=>cache.put(request,copy))}return response}).catch(async()=>{const cache=await caches.open(CACHE);return await cache.match(request)||cache.match('./index.html')}));
    return;
  }
  event.respondWith(caches.open(CACHE).then(async cache=>await cache.match(request)||fetch(request).then(response=>{if(response.ok){const copy=response.clone();cache.put(request,copy)}return response})).catch(async()=>await (await caches.open(CACHE)).match('./index.html')));
});
