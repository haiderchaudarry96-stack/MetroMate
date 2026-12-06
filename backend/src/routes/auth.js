import { randomUUID } from 'node:crypto';
import { Router } from 'express';
import { rateLimit } from 'express-rate-limit';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { z } from 'zod';
import { HttpError, parse } from '../http.js';
import { transaction } from '../database/pool.js';

const email = z.email('Enter a valid email address.').trim().toLowerCase();
const phone = z.string().trim().regex(/^03\d{9}$/, 'Enter an 11-digit phone number beginning with 03.');
const credentials = z.object({
  identifier: z.string().trim().toLowerCase().min(1,'Enter your email or phone.').max(200),
  password: z.string().min(1,'Enter your password.').max(72)
});
const registration = z.object({
  name: z.string().trim().min(2,'Enter your full name.').max(100), email, phone,
  password: z.string().min(12,'Use at least 12 characters for your password.')
    .refine(value => Buffer.byteLength(value,'utf8') <= 72,'Keep the password at or below 72 UTF-8 bytes.')
});
const accountQuery = 'SELECT u.id,u.name,u.email,u.phone,r.name AS role FROM users u JOIN roles r ON r.id=u.role_id';

export function authentication(database, { secret, sessionHours }) {
  const router = Router();
  const fallbackHash = bcrypt.hashSync(randomUUID(),12);
  const attemptLimit = rateLimit({
    windowMs: 60_000, limit: 40, standardHeaders: 'draft-8', legacyHeaders: false,
    message: { error: {code:'RATE_LIMIT',message:'Too many attempts. Wait a minute before trying again.'} }
  });

  async function issue(client, user) {
    const id = randomUUID();
    const expires = new Date(Date.now() + sessionHours * 3_600_000);
    await client.query('INSERT INTO sessions(id,user_id,expires_at) VALUES($1,$2,$3)',[id,user.id,expires]);
    return {
      token: jwt.sign({}, secret, {
        algorithm: 'HS256', subject: String(user.id), jwtid: id, issuer: 'metromate',
        expiresIn: sessionHours * 3600, audience: 'metromate-android'
      }),
      user
    };
  }

  async function authorize(req, res, next) {
    const token = req.get('authorization')?.match(/^Bearer ([^\s]+)$/i)?.[1];
    let payload;
    try {
      if (!token) throw new Error('missing');
      payload = jwt.verify(token,secret,{algorithms:['HS256'],issuer:'metromate',audience:'metromate-android'});
      if (!z.uuid().safeParse(payload.jti).success || !/^\d+$/.test(payload.sub)) throw new Error('invalid');
    } catch (error) {
      const expired = error.name === 'TokenExpiredError';
      throw new HttpError(401,expired ? 'SESSION_EXPIRED' : 'UNAUTHORIZED','Please sign in to continue using MetroMate.');
    }
    const { rows } = await database.query(accountQuery +
      ' JOIN sessions s ON s.user_id=u.id WHERE s.id=$1 AND u.id=$2 AND s.expires_at>now()', [payload.jti,payload.sub]);
    if (!rows.length) throw new HttpError(401,'SESSION_EXPIRED','Your session has ended. Please sign in again.');
    req.user = rows[0];
    req.sessionId = payload.jti;
    next();
  }

  router.post('/register',attemptLimit,async (req,res) => {
    const input = parse(registration,req.body);
    const hash = await bcrypt.hash(input.password,12);
    try {
      const response = await transaction(database,async client => {
        const { rows } = await client.query(
          "INSERT INTO users(role_id,name,email,phone,password_hash) VALUES((SELECT id FROM roles WHERE name='passenger'),$1,$2,$3,$4)" +
          " RETURNING id,name,email,phone,'passenger' AS role", [input.name,input.email,input.phone,hash]);
        await client.query('INSERT INTO user_preferences(user_id) VALUES($1)',[rows[0].id]);
        return issue(client,rows[0]);
      });
      res.status(201).json(response);
    } catch (error) {
      if (error.code === '23505') throw new HttpError(409,'ACCOUNT_EXISTS','That email or phone number is already registered.');
      throw error;
    }
  });

  router.post('/login',attemptLimit,async (req,res) => {
    const input = parse(credentials,req.body);
    const { rows } = await database.query(
      'SELECT u.id,u.name,u.email,u.phone,r.name AS role,u.password_hash FROM users u JOIN roles r ON r.id=u.role_id' +
      ' WHERE u.email=$1 OR u.phone=$1', [input.identifier.replace(/^03[\d ]+$/g, text => text.replaceAll(' ',''))]);
    const record = rows[0];
    const valid = await bcrypt.compare(input.password,record?.password_hash ?? fallbackHash);
    if (!record || !valid || Buffer.byteLength(input.password,'utf8') > 72) {
      throw new HttpError(401,'WRONG_CREDENTIALS','The email, phone, or password is incorrect.');
    }
    const { password_hash: passwordHash, ...user } = record;
    res.json(await issue(database,user));
  });

  router.post('/logout',authorize,async (req,res) => {
    await database.query('DELETE FROM sessions WHERE id=$1',[req.sessionId]);
    res.status(204).end();
  });

  return { router, authorize };
}

export function requireRole(...roles) {
  return (req,res,next) => {
    if (!roles.includes(req.user.role)) throw new HttpError(403,'FORBIDDEN','Your account cannot use this feature.');
    next();
  };
}
