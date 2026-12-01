const express = require('express');
const { Pool } = require('pg');

const app = express();
const port = Number(process.env.PORT || 3000);
const pool = new Pool({
  host: process.env.DB_HOST || 'postgres',
  port: Number(process.env.DB_PORT || 5432),
  database: process.env.DB_NAME || 'andesmarket',
  user: process.env.DB_USER || 'andesapp',
  password: process.env.DB_PASSWORD,
});

app.use(express.json());
app.get('/health', (_req, res) => res.json({ status: 'ok' }));
app.get('/api/products', async (_req, res) => {
  try {
    const result = await pool.query('SELECT id, name, description, price, created_at FROM products ORDER BY id');
    res.json(result.rows);
  } catch (error) {
    console.error('No se pudieron listar productos:', error.message);
    res.status(503).json({ error: 'Base de datos no disponible' });
  }
});
app.post('/api/products', async (req, res) => {
  const { name, description = '', price } = req.body || {};
  const parsedPrice = Number(price);
  if (typeof name !== 'string' || !name.trim() || !Number.isFinite(parsedPrice) || parsedPrice < 0) {
    return res.status(400).json({ error: 'Envía name y un price numérico mayor o igual a cero' });
  }
  try {
    const result = await pool.query(
      'INSERT INTO products (name, description, price) VALUES ($1, $2, $3) RETURNING id, name, description, price, created_at',
      [name.trim(), String(description), parsedPrice]
    );
    res.status(201).json(result.rows[0]);
  } catch (error) {
    console.error('No se pudo crear el producto:', error.message);
    res.status(503).json({ error: 'Base de datos no disponible' });
  }
});
app.get('/api/version', (_req, res) => res.json({ version: process.env.APP_VERSION || 'v1.0.0' }));

app.listen(port, () => console.log(`Andes Market API escuchando en puerto ${port}`));
