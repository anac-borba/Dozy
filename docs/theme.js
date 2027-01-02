const Theme = (() => {
  const KEY = 'dozy-theme';
  const dark = matchMedia('(prefers-color-scheme: dark)');
  const get = () => {
    try {
      const saved = localStorage.getItem(KEY);
      return saved === 'light' || saved === 'dark' ? saved : 'auto';
    } catch {
      return 'auto';
    }
  };
  let choice = get();
  const apply = () => {
    const isDark = choice === 'dark' || (choice === 'auto' && dark.matches);
    document.documentElement.dataset.theme = isDark ? 'dark' : 'light';
    document.querySelector('meta[name=theme-color]').content = isDark ? '#262425' : '#f1efef';
  };
  const set = (value) => {
    choice = value;
    try {
      localStorage.setItem(KEY, value);
    } catch {
      choice = value;
    }
    apply();
  };
  dark.addEventListener('change', apply);
  addEventListener('storage', (event) => {
    if (event.key !== KEY && event.key !== null) return;
    choice = get();
    apply();
  });
  apply();
  return { get: () => choice, set };
})();
