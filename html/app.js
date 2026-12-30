const byId = (id) => document.getElementById(id);

/** The texts have the colours of GTA: ~r~ starts the red, ~s~ ends it. */
const write = (element, text) => {
    element.textContent = '';

    text.split(/(?=~[rs]~)/).forEach((part) => {
        const span = document.createElement('span');
        span.className = part.startsWith('~r~') ? 'red' : '';
        span.textContent = part.replace(/~[rs]~/g, '');
        element.append(span);
    });
};

const showDown = ({ title, help, progress }) => {
    byId('down').hidden = !title;
    if (!title) return;

    write(byId('title'), title);
    write(byId('help'), help || '');
    byId('hold').hidden = !progress;
    byId('hold').firstElementChild.style.width = `${progress * 100}%`;
};

/** Medal runs on the PC of the player. Without it, the request goes nowhere. */
const saveClip = ({ endpoint, publicKey, body }) => {
    fetch(endpoint, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json; charset=utf-8',
            publicKey
        },
        body: JSON.stringify(body)
    }).catch(() => {});
};

window.addEventListener('message', ({ data }) => {
    if (data?.action === 'down') showDown(data);
    if (data?.action === 'medal:invoke') saveClip(data);
});
