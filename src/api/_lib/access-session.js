'use strict';

const { createHmac, timingSafeEqual } = require('node:crypto');
const { Buffer } = require('node:buffer');

const COOKIE_NAME = 'gta_ghibli_session';
const SESSION_TTL_SECONDS = 6 * 60 * 60;

function getCookieHeader(req) {
  const value = req && req.headers && req.headers.cookie;
  return typeof value === 'string' ? value : '';
}

function readCookie(req, name = COOKIE_NAME) {
  const prefix = name + '=';
  for (const part of getCookieHeader(req).split(';')) {
    const item = part.trim();
    if (item.startsWith(prefix)) return item.slice(prefix.length);
  }
  return '';
}

function safeEqual(left, right) {
  if (typeof left !== 'string' || typeof right !== 'string') return false;
  const a = Buffer.from(left, 'utf8');
  const b = Buffer.from(right, 'utf8');
  return a.length === b.length && a.length > 0 && timingSafeEqual(a, b);
}

function signature(encodedPayload, secret) {
  return createHmac('sha256', secret).update(encodedPayload).digest('base64url');
}

function createSessionToken(secret, now = Date.now()) {
  if (typeof secret !== 'string' || secret.length < 32) {
    throw new TypeError('A session signing secret of at least 32 characters is required.');
  }
  const issuedAt = Math.floor(now / 1000);
  const payload = Buffer.from(JSON.stringify({
    version: 1,
    issuedAt,
    expiresAt: issuedAt + SESSION_TTL_SECONDS,
  }), 'utf8').toString('base64url');
  return payload + '.' + signature(payload, secret);
}

function hasValidSession(req, env = process.env, now = Date.now()) {
  const secret = env && env.GTA_GHIBLI_SESSION_SECRET;
  if (typeof secret !== 'string' || secret.length < 32) return false;

  const token = readCookie(req);
  const parts = token.split('.');
  if (parts.length !== 2 || !parts[0] || !parts[1]) return false;

  const expected = signature(parts[0], secret);
  if (!safeEqual(parts[1], expected)) return false;

  try {
    const payload = JSON.parse(Buffer.from(parts[0], 'base64url').toString('utf8'));
    const current = Math.floor(now / 1000);
    return payload.version === 1 &&
      Number.isSafeInteger(payload.issuedAt) &&
      Number.isSafeInteger(payload.expiresAt) &&
      payload.issuedAt <= current + 60 &&
      payload.expiresAt > current &&
      payload.expiresAt - payload.issuedAt === SESSION_TTL_SECONDS;
  } catch {
    return false;
  }
}

function sessionCookie(token) {
  return COOKIE_NAME + '=' + token +
    '; Path=/; HttpOnly; Secure; SameSite=Strict; Max-Age=' + SESSION_TTL_SECONDS;
}

function clearSessionCookie() {
  return COOKIE_NAME + '=; Path=/; HttpOnly; Secure; SameSite=Strict; Max-Age=0';
}

module.exports = {
  COOKIE_NAME,
  SESSION_TTL_SECONDS,
  clearSessionCookie,
  createSessionToken,
  hasValidSession,
  readCookie,
  safeEqual,
  sessionCookie,
};
