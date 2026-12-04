const express = require('express');
const os = require('os');
const { Pool } = require('pg');

const app = express();
const port = Number(process.env.PORT || 3000);
const version = process.env.APP_VERSION || 'v1.0.0';

if (!process.env.DB_PASSWORD) {
  console.error(JSON.stringify({ level: 'fatal', msg: 'Falta DB_PASSWORD; revisa el Secret db-credentials.' }));
  process.exit(1);
}

const pool = new Pool({
  host: process.env.DB_HOST || 'postgres',
  port: Number(process.env.DB_PORT || 5432),
  database: process.env.DB_NAME || 'andesmarket',
  user: process.env.DB_USER || 'andesapp',
  password: process.env.DB_PASSWORD,
  max: Number(process.env.DB_POOL_MAX || 10),
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 5000,
});

pool.on('error', (error) => {
  console.error(JSON.stringify({ level: 'error', msg: 'Error inesperado en el pool PostgreSQL', error: error.message }));
});

app.disable('x-powered-by');
app.set('trust proxy', true);
app.use(express.json({ limit: '16kb' }));
app.use((_req, res, next) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  next();
});
app.use((req, res, next) => {
  const startedAt = Date.now();
  res.on('finish', () => {
    console.log(JSON.stringify({
      level: 'info',
      method: req.method,
      path: req.path,
      status: res.statusCode,
      durationMs: Date.now() - startedAt,
      ip: req.ip,
      hostname: os.hostname(),
      version,
    }));
  });
  next();
});

// Liveness: solo confirma que el proceso responde. No depende de la base de datos.
app.get('/health', (_req, res) => {
  res.json({ status: 'ok', version, hostname: os.hostname() });
});

// Readiness: confirma que la API puede hablar con PostgreSQL.
app.get('/ready', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'ready' });
  } catch (error) {
    console.error(JSON.stringify({ level: 'error', msg: 'Readiness falló: PostgreSQL no disponible', error: error.message }));
    res.status(503).json({ status: 'not-ready' });
  }
});

app.get('/api/products', async (_req, res) => {
  try {
    const result = await pool.query('SELECT id, name, description, price, created_at FROM products ORDER BY id');
    res.json(result.rows);
  } catch (error) {
    console.error(JSON.stringify({ level: 'error', msg: 'No se pudieron listar productos', error: error.message }));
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
    console.error(JSON.stringify({ level: 'error', msg: 'No se pudo crear el producto', error: error.message }));
    res.status(503).json({ error: 'Base de datos no disponible' });
  }
});

app.get('/api/version', (_req, res) => {
  res.json({ version, hostname: os.hostname() });
});

app.use((error, _req, res, _next) => {
  console.error(JSON.stringify({ level: 'error', msg: 'Error no controlado', error: error.message }));
  res.status(500).json({ error: 'Error interno' });
});

const server = app.listen(port, () => {
  console.log(JSON.stringify({ level: 'info', msg: `Andes Market API escuchando en puerto ${port}`, version }));
});

server.requestTimeout = 30000;
server.keepAliveTimeout = 65000;
server.headersTimeout = 66000;

async function shutdown(signal) {
  console.log(JSON.stringify({ level: 'info', msg: `Recibida señal ${signal}; cerrando ordenadamente` }));
  server.close(async () => {
    try {
      await pool.end();
      process.exit(0);
    } catch (error) {
      console.error(JSON.stringify({ level: 'error', msg: 'Error cerrando PostgreSQL', error: error.message }));
      process.exit(1);
    }
  });

  setTimeout(() => process.exit(1), 10000).unref();
}

process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
