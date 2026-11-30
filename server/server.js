const express = require('express');
const mongoose = require('mongoose');

const PORT = process.env.PORT || 8001;
const MONGO_URL = process.env.MONGO_URL || 'mongodb://localhost:27017/library';
const APP_VERSION = process.env.APP_VERSION || 'dev';

const Book = mongoose.model('Book', new mongoose.Schema({
  title: { type: String, required: true },
  author: { type: String, required: true },
  available: { type: Boolean, default: true }
}));

const app = express();
app.use(express.json());

app.get('/api/health', (req, res) => {
  const dbUp = mongoose.connection.readyState === 1;
  res.status(dbUp ? 200 : 503).json({
    status: dbUp ? 'ok' : 'error',
    version: APP_VERSION,
    node: process.version,
    database: dbUp ? 'up' : 'down'
  });
});

function escapeRegex(text) {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

app.get('/api/books', async (req, res) => {
  const q = (req.query.q || '').trim();
  const pattern = new RegExp(escapeRegex(q), 'i');
  const filter = q ? { $or: [{ title: pattern }, { author: pattern }] } : {};
  const books = await Book.find(filter).sort({ _id: -1 });
  res.json(books);
});

app.post('/api/books', async (req, res) => {
  const title = (req.body.title || '').trim();
  const author = (req.body.author || '').trim();
  if (!title || !author) {
    return res.status(400).json({ error: 'title and author are required' });
  }
  const book = await Book.create({ title, author });
  res.status(201).json(book);
});

app.put('/api/books/:id', async (req, res) => {
  const book = await Book.findByIdAndUpdate(
    req.params.id,
    { available: Boolean(req.body.available) },
    { returnDocument: 'after' }
  );
  if (!book) {
    return res.status(404).json({ error: 'book not found' });
  }
  res.json(book);
});

app.delete('/api/books/:id', async (req, res) => {
  await Book.findByIdAndDelete(req.params.id);
  res.status(204).end();
});

mongoose.connect(MONGO_URL)
  .then(() => {
    const server = app.listen(PORT, () => console.log(`Backend ${APP_VERSION} running on port ${PORT} (Node ${process.version})`));
    process.on('SIGTERM', () => {
      server.close(() => mongoose.disconnect().then(() => process.exit(0)));
    });
  })
  .catch((err) => {
    console.error(err.message);
    process.exit(1);
  });
