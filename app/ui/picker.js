// Choosing the picture of an app: the original icon tinted, a drawn one, or the person's own file.
import { element } from './dom.js';
import { iconHue } from './form.js';
import { icon, paths } from './icons.js';
import { text } from './strings.js';

const glyphs = ['briefcase', 'home', 'code', 'star', 'heart', 'flask', 'book'];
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

// `group` keeps the radio names of two pickers apart.
export function createPicker(group, onChange) {
  let chosen = 'original';
  let upload = null;

  const choice = (value, label, content) => {
    const input = element('input', { type: 'radio', name: group, value, className: 'sr-only', checked: value === chosen });
    input.addEventListener('change', () => ((chosen = value), onChange()));
    return element('label', { className: 'pick', title: label, ariaLabel: label }, input, content);
  };

  const file = element('input', { type: 'file', accept: 'image/png,image/jpeg,image/webp', className: 'sr-only' });
  const uploadChoice = choice('upload', text.iconUpload, icon('image'));
  file.addEventListener('change', () => {
    const [picked] = file.files;
    if (!picked) return;
    const reader = new FileReader();
    reader.onload = () => {
      const image = new Image();
      image.onload = () => {
        upload = contained(image);
        chosen = 'upload';
        uploadChoice.querySelector('input').checked = true;
        onChange();
      };
      image.src = reader.result;
    };
    reader.readAsDataURL(picked);
  });
  uploadChoice.addEventListener('click', () => file.click());

  const original = choice('original', text.iconOriginal, element('span', { textContent: text.iconOriginal }));
  const node = element(
    'div',
    { className: 'picker' },
    original,
    ...glyphs.map((name) => choice(name, name, icon(name))),
    uploadChoice,
    file,
  );

  return {
    node,
    // The picture as a data URI, or '' for the original icon.
    picture(color) {
      if (chosen === 'upload') return upload ?? '';
      return chosen === 'original' ? '' : drawn(chosen, color);
    },
    reset() {
      chosen = 'original';
      upload = null;
      file.value = '';
      original.querySelector('input').checked = true;
    },
  };
}

// The engine wants the base64 text without the data URI prefix.
export const iconData = (picture) => picture.slice(picture.indexOf(',') + 1);
