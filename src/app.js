const express = require('express');

const app = express();
app.disable('x-powered-by');

const VERSION = process.env.APP_VERSION || 'dev';

app.get('/', (req, res) => {
  res.json({ message: 'Hello from the DevOps lab!', version: VERSION });
});

// Liveness: the process is up and able to serve requests.
app.get('/healthz', (req, res) => {
  res.status(200).json({ status: 'ok' });
});

// Readiness: the app is ready to receive traffic (add dependency checks here).
app.get('/readyz', (req, res) => {
  res.status(200).json({ status: 'ready' });
});

module.exports = app;
