---
layout: install
title: Install iPerf test builds
---

<style>
  .builds { list-style: none; padding: 0 !important; }
  .builds li, #selected { border: 1px solid #d1d9e0; border-radius: 6px; padding: 16px; margin: 12px 0; }
  .install { display: inline-block; background: #1f883d; color: white !important; border-radius: 6px; padding: 6px 16px; margin: 8px 12px 0 0; font-weight: 600; }
  .build-date { display: block; color: #59636e; font-size: 14px; }
</style>

# Install [iPerf test builds](https://github.com/ndfred/iperf-ios/releases)

Open in Safari on a registered iPhone or iPad. The build must include your device; older builds may have expired.

<section id="selected" aria-label="Selected build" hidden></section>

## Available builds

<p id="status" role="status">Loading builds…</p>
<ul id="releases" class="builds"></ul>

[View all releases on GitHub](https://github.com/ndfred/iperf-ios/releases)

<noscript>Enable JavaScript to list and install builds.</noscript>
<script>
  const repository = 'https://github.com/ndfred/iperf-ios';
  const api = 'https://api.github.com/repos/ndfred/iperf-ios/releases';
  const validTag = tag => /^ota-(?:latest|[0-9a-f]{7,40})$/.test(tag);
  const status = document.getElementById('status');
  const list = document.getElementById('releases');

  function links(tag, container) {
    const install = document.createElement('a');
    install.className = 'install';
    install.textContent = 'Install ' + tag;
    const manifest = `${repository}/releases/download/${encodeURIComponent(tag)}/manifest.plist`;
    install.href = 'itms-services://?action=download-manifest&url=' + encodeURIComponent(manifest);
    const details = document.createElement('a');
    details.textContent = 'Release details';
    details.href = `${repository}/releases/tag/${encodeURIComponent(tag)}`;
    container.append(install, details);
    return install.href;
  }

  // Direct release links remain usable even if the GitHub API is unavailable.
  const tag = new URLSearchParams(location.search).get('tag');
  if (tag) {
    const selected = document.getElementById('selected');
    selected.hidden = false;
    if (validTag(tag)) {
      const url = links(tag, selected);
      const hint = document.createElement('p');
      hint.textContent = 'If installation does not start, tap Install.';
      selected.prepend(hint);
      // Safari may require a user gesture; keep the explicit link as a fallback.
      window.addEventListener('load', () => { window.location.href = url; }, { once: true });
    }
    else selected.textContent = 'Invalid build tag. Choose a build below.';
  }

  async function load() {
    status.textContent = 'Loading builds…';
    try {
      const response = await fetch(`${api}?per_page=100`, {
        headers: { Accept: 'application/vnd.github+json' }
      });
      if (!response.ok) throw new Error('GitHub request failed');
      const releases = await response.json();
      // The rolling master release may be older than the first API page.
      if (!releases.some(release => release.tag_name === 'ota-latest')) {
        const latest = await fetch(`${api}/tags/ota-latest`).catch(() => null);
        if (latest && latest.ok) releases.push(await latest.json());
      }
      releases.sort((a, b) => {
        if (a.tag_name === 'ota-latest') return -1;
        if (b.tag_name === 'ota-latest') return 1;
        return new Date(b.published_at) - new Date(a.published_at);
      });
      for (const release of releases) {
        if (release.draft || !validTag(release.tag_name)) continue;
        const uploaded = name => release.assets.some(asset => asset.name === name && asset.state === 'uploaded');
        if (!uploaded('manifest.plist') || !release.assets.some(asset => /\.ipa$/i.test(asset.name) && asset.state === 'uploaded')) continue;
        const item = document.createElement('li');
        const title = document.createElement('strong');
        title.textContent = release.name || release.tag_name;
        const date = document.createElement('span');
        date.className = 'build-date';
        date.textContent = release.tag_name === 'ota-latest'
          ? 'Latest build from master'
          : new Date(release.published_at).toLocaleString();
        item.append(title, date);
        links(release.tag_name, item);
        list.append(item);
      }
      status.textContent = list.children.length ? '' : 'No installable builds found yet.';
    } catch {
      status.textContent = 'Could not load builds. GitHub may be temporarily unavailable or rate limiting requests. You can still use a release’s direct installation link.';
    }
  }
  load();
</script>
