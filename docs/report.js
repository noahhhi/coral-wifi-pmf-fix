// Keep the language preference on the patch, diff and existing Gerrit anchors.
const url = new URL(location.href);
const zh = (url.searchParams.get('lang') || navigator.language).startsWith('zh');
document.documentElement.lang = zh ? 'zh-CN' : 'en';
document.addEventListener('DOMContentLoaded', () => {
  const toggle = document.querySelector('.language');
  toggle.textContent = zh ? 'English' : '中文';
  toggle.hreflang = zh ? 'en' : 'zh-CN';
  const updateToggle = () => {
    toggle.href = (zh ? '?lang=en' : '?lang=zh') + location.hash;
  };
  updateToggle();
  window.addEventListener('hashchange', updateToggle);
  for (const a of document.querySelectorAll('.diff-link')) {
    a.search = zh ? '?lang=zh' : '?lang=en';
  }
  if (zh) document.title = document.querySelector('h1 [lang="zh-CN"]').textContent;
});
