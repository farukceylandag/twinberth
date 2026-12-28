// Choosing the picture of an app: the original icon tinted, a drawn one, or the person's own file.
import { element } from './dom.js';
import { iconHue } from './form.js';
import { icon, paths } from './icons.js';
import { text } from './strings.js';

const size = 256;

function canvas(draw) {
  const node = element('canvas', { width: size, height: size });
  draw(node.getContext('2d'));
  return node.toDataURL('image/png');
}

const drawn = (name, color) =>
  canvas((pen) => {
    pen.fillStyle = `hsl(${iconHue(color)} 55% 52%)`;
    pen.beginPath();
    pen.roundRect(0, 0, size, size, 56);
    pen.fill();
    pen.translate(40, 40);
    pen.scale((size - 80) / 24, (size - 80) / 24);
    Object.assign(pen, { strokeStyle: '#fff', lineWidth: 1.7, lineCap: 'round', lineJoin: 'round' });
    pen.stroke(new Path2D(paths[name]));
  });

const contained = (image) =>
  canvas((pen) => {
    const scale = size / Math.max(image.width, image.height);
    const [width, height] = [image.width * scale, image.height * scale];
    pen.drawImage(image, (size - width) / 2, (size - height) / 2, width, height);
  });

// `group` keeps the radio names of two pickers apart. `onError` hears about a file that is no picture.
export function createPicker(group, onChange, onError) {
  // 'original', a glyph name, 'upload', or null for "nothing chosen yet".
  let chosen = 'original';
  let upload = null;

  const file = element('input', { type: 'file', accept: 'image/png,image/jpeg,image/webp', className: 'sr-only', tabIndex: -1 });
  const uploadButton = element(
    'button',
    { type: 'button', className: 'pick', title: text.iconUpload, ariaLabel: text.iconUpload },
    icon('image'),
  );
  uploadButton.addEventListener('click', () => file.click());

  const radios = Object.entries({ original: text.iconOriginal, ...text.glyphs }).map(([value, label]) => {
    const input = element('input', { type: 'radio', name: group, value, className: 'sr-only' });
    input.addEventListener('change', () => (show(value), onChange()));
    const content = value === 'original' ? element('span', { textContent: label }) : icon(value);
    return element('label', { className: 'pick', title: label }, input, content);
  });

  function show(value) {
    chosen = value;
    for (const label of radios) label.firstChild.checked = label.firstChild.value === value;
    uploadButton.ariaPressed = String(value === 'upload');
  }

  file.addEventListener('change', () => {
    const [picked] = file.files;
    if (!picked) return;
    const reader = new FileReader();
    reader.onload = () => {
      const image = new Image();
      image.onload = () => ((upload = contained(image)), show('upload'), onChange());
      image.onerror = () => onError(text.errors.bad_icon);
      image.src = reader.result;
    };
    reader.readAsDataURL(picked);
    file.value = '';
  });

  show(chosen);
  return {
    node: element('div', { className: 'picker' }, ...radios, uploadButton, file),
    // The picture as a data URI, '' for the original icon, or null when nothing is chosen.
    picture(color) {
      if (chosen === null) return null;
      if (chosen === 'upload') return upload;
      return chosen === 'original' ? '' : drawn(chosen, color);
    },
    // What to remember across a reload, and how to put it back.
    state: () => ({ chosen, upload }),
    restore(state) {
      upload = state.upload;
      show(state.chosen);
    },
    reset(value = 'original') {
      upload = null;
      show(value);
    },
  };
}

// The engine wants the base64 text without the data URI prefix.
export const iconData = (picture) => picture.slice(picture.indexOf(',') + 1);
