// Line icons drawn for this project on a 24x24 grid.
export const paths = {
  plus: 'M12 5v14M5 12h14',
  refresh: 'M20 11a8 8 0 1 0-2 6M20 4v7h-7',
  play: 'M8 5l11 7-11 7z',
  update: 'M12 19V6M6 12l6-6 6 6',
  repair: 'M14 7a4 4 0 0 0 5 5l-8 8a2.5 2.5 0 0 1-3.5-3.5l8-8M14 7l3-3',
  trash: 'M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13',
  image: 'M4 5h16v14H4zM4 16l5-5 5 5 3-3 3 3M15 9h.01',
  chat: 'M4 5h16v11H9l-5 4z',
  terminal: 'M3 5h18v14H3zM7 9l3 3-3 3M13 15h4',
  alert: 'M12 4l9 16H3zM12 10v4M12 17h.01',
  // Pictures a person can give an app.
  briefcase: 'M4 8h16v11H4zM9 8V5h6v3M4 13h16',
  home: 'M4 11l8-7 8 7M6 10v10h12V10M10 20v-6h4v6',
  code: 'M9 7l-5 5 5 5M15 7l5 5-5 5',
  star: 'M12 4l2.4 5.2 5.6.6-4.2 3.8 1.2 5.6-5-2.9-5 2.9 1.2-5.6L4 9.8l5.6-.6z',
  heart: 'M12 20S4 15 4 9.5A4.2 4.2 0 0 1 12 7a4.2 4.2 0 0 1 8 2.5C20 15 12 20 12 20z',
  flask: 'M9 4h6M10 4v6l-5 9h14l-5-9V4M8 15h8',
  book: 'M5 5a2 2 0 0 1 2-2h12v15H7a2 2 0 0 0-2 2zM5 20a2 2 0 0 0 2 1h12v-3',
};

export function icon(name, className = 'icon') {
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  svg.setAttribute('viewBox', '0 0 24 24');
  svg.setAttribute('class', className);
  svg.setAttribute('aria-hidden', 'true');
  const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
  path.setAttribute('d', paths[name]);
  svg.append(path);
  return svg;
}
