const API_URL = '/api/books';

const form = document.getElementById('book-form');
const titleInput = document.getElementById('title');
const authorInput = document.getElementById('author');
const list = document.getElementById('book-list');
const empty = document.getElementById('empty');
const stats = document.getElementById('stats');
const version = document.getElementById('version');
const search = document.getElementById('search');

async function loadBooks() {
  const query = search.value.trim();
  const res = await fetch(query ? `${API_URL}?q=${encodeURIComponent(query)}` : API_URL);
  const books = await res.json();
  list.innerHTML = '';
  empty.hidden = books.length > 0;

  const borrowed = books.filter((book) => !book.available).length;
  stats.textContent = books.length
    ? `${books.length} livre(s) · ${books.length - borrowed} disponible(s) · ${borrowed} emprunté(s)`
    : '';

  books.forEach((book) => {
    const li = document.createElement('li');

    const info = document.createElement('div');
    info.className = 'info';
    const title = document.createElement('strong');
    title.textContent = book.title;
    const author = document.createElement('span');
    author.textContent = book.author;
    info.append(title, author);

    const status = document.createElement('span');
    status.className = book.available ? 'status available' : 'status borrowed';
    status.textContent = book.available ? 'Disponible' : 'Emprunté';

    const toggle = document.createElement('button');
    toggle.textContent = book.available ? 'Emprunter' : 'Rendre';
    toggle.addEventListener('click', () => updateBook(book._id, !book.available));

    const del = document.createElement('button');
    del.textContent = 'Supprimer';
    del.className = 'delete';
    del.addEventListener('click', () => deleteBook(book._id));

    li.append(info, status, toggle, del);
    list.appendChild(li);
  });
}

async function addBook(title, author) {
  await fetch(API_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ title, author })
  });
  search.addEventListener('input', () => loadBooks());

loadBooks();
loadVersion();
}

async function updateBook(id, available) {
  await fetch(`${API_URL}/${id}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ available })
  });
  search.addEventListener('input', () => loadBooks());

loadBooks();
loadVersion();
}

async function deleteBook(id) {
  await fetch(`${API_URL}/${id}`, { method: 'DELETE' });
  search.addEventListener('input', () => loadBooks());

loadBooks();
loadVersion();
}

async function loadVersion() {
  const res = await fetch('/api/health');
  if (!res.ok) return;
  const info = await res.json();
  version.textContent = ` · Version ${info.version} · Node ${info.node}`;
}

form.addEventListener('submit', (e) => {
  e.preventDefault();
  const title = titleInput.value.trim();
  const author = authorInput.value.trim();
  if (!title || !author) return;
  titleInput.value = '';
  authorInput.value = '';
  addBook(title, author);
});

search.addEventListener('input', () => loadBooks());

loadBooks();
loadVersion();
