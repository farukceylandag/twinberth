import { icon } from './icons.js';

export function element(tag, properties = {}, ...children) {
  const node = Object.assign(document.createElement(tag), properties);
  node.append(...children);
  return node;
}

export function button(label, iconName, onclick, classes, disabled = false) {
  return element('button', { type: 'button', onclick, disabled, className: `btn ${classes}` }, icon(iconName), label);
}
