<script setup lang="ts">
// Windows and Linux in the Music page's install row (change: restyle-music-page; spec
// `site-music-downloads`): two columns beside the store ones, the Linux steps folded behind « How
// to ». The account page keeps the full cards (`MusicDownloadsIsland.vue`); the state, the call and
// the checks on the release are the same composable. The server render is the idle state: the
// download button leads to the releases page, and the folded steps are in the page, so the section
// works without scripts.
import { computed, onMounted, ref } from "vue";
import { useLatestDesktopRelease } from "../composables/useLatestDesktopRelease";
import { detectPlatform, type DesktopPlatform, formatSize, msStoreUrl, RELEASES_PAGE } from "../lib/desktop-release";
import { formatDate, t, type Lang } from "../lib/i18n";

const props = defineProps<{ lang: Lang; storeProductId: string | null }>();
const { linux, load } = useLatestDesktopRelease();
const storeUrl = computed(() => msStoreUrl(props.storeProductId));
const platform = ref<DesktopPlatform>(null);
const release = computed(() => (linux.value.kind === "ready" ? linux.value : null));

onMounted(() => {
  platform.value = detectPlatform(globalThis.navigator?.userAgent ?? "");
  void load();
});
</script>

<template>
  <div class="install-desktop">
    <div data-testid="dl-windows">
      <h3>{{ t(lang, "dlWindowsTitle") }}</h3>
      <p>{{ t(lang, storeUrl ? "dlWindowsShort" : "dlWindowsSoon") }}</p>
      <a v-if="storeUrl" :class="['btn', { 'btn-primary': platform === 'windows' }]" :href="storeUrl" rel="noopener">
        Microsoft Store
      </a>
    </div>

    <div data-testid="dl-linux">
      <h3>Linux</h3>
      <p>{{ t(lang, linux.kind === "unavailable" ? "dlLinuxUnavailable" : "dlLinuxShort") }}</p>
      <details>
        <summary>{{ t(lang, "dlLinuxHow") }}</summary>
        <ul>
          <li>{{ t(lang, "dlLinuxOneFile") }}</li>
          <li>{{ t(lang, "dlLinuxExecutable") }}</li>
          <li>{{ t(lang, "dlLinuxFolder") }}</li>
          <li>{{ t(lang, "dlLinuxFuse") }}</li>
          <li>{{ t(lang, "dlLinuxMenu") }}</li>
        </ul>
        <template v-if="release">
          <p>{{ t(lang, "dlLinuxRelease", { version: release.version, date: formatDate(lang, release.releasedAt) }) }} ({{ formatSize(lang, release.size) }})</p>
          <p>{{ t(lang, "dlLinuxSha") }} <code data-testid="dl-linux-sha">{{ release.sha256 }}</code></p>
          <p v-if="release.notesUrl">
            <a :href="release.notesUrl" rel="noopener" data-testid="dl-linux-notes">{{ t(lang, "dlLinuxNotes") }}</a>
          </p>
          <p><a :href="release.tagUrl" rel="noopener">{{ t(lang, "dlLinuxTarball") }}</a></p>
        </template>
        <p v-else-if="linux.kind === 'fallback'" data-testid="dl-linux-fallback">{{ t(lang, "dlLinuxFallback") }}</p>
        <p><a :href="RELEASES_PAGE" rel="noopener" data-testid="dl-releases">{{ t(lang, "dlReleasesPage") }}</a></p>
      </details>
      <a
        v-if="linux.kind !== 'unavailable'"
        :class="['btn', { 'btn-primary': platform === 'linux' }]"
        :href="release?.url ?? RELEASES_PAGE"
        rel="noopener"
        data-testid="dl-linux-download"
      >{{ t(lang, "dlDownload") }}</a>
    </div>
  </div>
</template>
