'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { hasValidSession } = require('./_lib/access-session');

function setPrivateHeaders(res) {
  res.setHeader('Cache-Control', 'no-store, private, max-age=0');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('Vary', 'Cookie');
}

function sendNotFound(res, html, method = 'GET') {
  res.statusCode = 404;
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  setPrivateHeaders(res);
  res.setHeader('X-Robots-Tag', 'noindex, nofollow, noarchive');
  res.end(method === 'HEAD' ? '' : html);
}

function createHandler({
  env = process.env,
  validateSession = hasValidSession,
  read404 = () => fs.readFileSync(path.join(__dirname, '..', '404.html'), 'utf8'),
  readGame = () => fs.readFileSync(path.join(__dirname, '..', 'index.html'), 'utf8'),
} = {}) {
  return async function siteGateHandler(req, res) {
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      res.setHeader('Allow', 'GET, HEAD');
      sendNotFound(res, '<!doctype html><html lang="ar" dir="rtl"><meta charset="utf-8"><title>404</title><h1>404</h1></html>', req.method);
      return;
    }

    if (!validateSession(req, env)) {
      sendNotFound(res, read404(), req.method);
      return;
    }

    setPrivateHeaders(res);
    if (req.query && req.query.mode === 'game') {
      res.statusCode = 200;
      res.setHeader('Content-Type', 'text/html; charset=utf-8');
      res.end(req.method === 'HEAD' ? '' : readGame());
      return;
    }

    res.statusCode = 307;
    res.setHeader('Location', '/index.html');
    res.end();
  };
}

module.exports = createHandler();
module.exports.createHandler = createHandler;
