export function createNavigation(isScreen, render) {
  const hashScreen = () => {
    const key = location.hash.slice(1);
    return isScreen(key) ? key : 'splash';
  };

  function current() {
    return hashScreen();
  }

  function open(key, { replace = false } = {}) {
    if (!isScreen(key)) return;
    const trail = history.state?.metroMateTrail ?? [];
    const previous = current();
    if (previous === key) {
      render(key);
      return;
    }
    const nextTrail = replace ? trail : [...trail, previous];
    history[replace ? 'replaceState' : 'pushState']({ metroMateTrail: nextTrail }, '', '#' + key);
    render(key);
  }

  function back(fallback) {
    if (history.state?.metroMateTrail?.length) history.back();
    else open(fallback, { replace: true });
  }

  window.addEventListener('popstate', () => render(current()));
  return { current, open, back };
}
