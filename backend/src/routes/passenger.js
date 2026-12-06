import { Router } from 'express';
import { z } from 'zod';
import { departure, HttpError, integerId, journeyId, parse, preference, searchSchema } from '../http.js';
import { budgetJourneys, getJourney, searchJourneys } from '../services/routing.js';
import { answer } from '../services/assistant.js';

export function passengerRoutes(database) {
  const router = Router();
  router.get('/me',(req,res) => res.json(req.user));

  router.get('/stops',async (req,res) => {
    const { rows } = await database.query('SELECT id,name,latitude,longitude FROM stops ORDER BY name');
    res.json({ stops:rows });
  });
  router.get('/routes',async (req,res) => {
    const { rows } = await database.query('SELECT id,code,name FROM routes WHERE active ORDER BY code');
    res.json({ routes:rows });
  });
  router.post('/journeys/search',async (req,res) => {
    res.json(await searchJourneys(database,parse(searchSchema,req.body)));
  });
  router.post('/journeys/budget',async (req,res) => {
    res.json(await budgetJourneys(database,parse(searchSchema,req.body),req.body?.budget));
  });
  router.get('/journeys/:id',async (req,res) => {
    res.json(await getJourney(database,parse(journeyId,req.params.id)));
  });
  router.post('/assistant',async (req,res) => {
    const input = parse(z.object({
      question:z.string().trim().min(1,'Enter a travel question.').max(240),
      originId:z.number().int().positive().max(2147483647).optional(),
      departAt:departure.optional()
    }),req.body);
    res.json(await answer(database,input));
  });

  router.get('/saved',async (req,res) => {
    const { rows } = await database.query(
      'SELECT s.journey_id AS id,o.name AS origin,d.name AS destination,s.created_at AS "savedAt"' +
      ' FROM saved_routes s JOIN journeys j ON j.id=s.journey_id JOIN stops o ON o.id=j.origin_id JOIN stops d ON d.id=j.destination_id' +
      ' WHERE s.user_id=$1 ORDER BY s.created_at DESC',[req.user.id]);
    res.json({ saved:rows });
  });
  router.put('/saved/:id',async (req,res) => {
    const id = parse(journeyId,req.params.id);
    try {
      const { rowCount } = await database.query(
        'INSERT INTO saved_routes(user_id,journey_id) VALUES($1,$2) ON CONFLICT DO NOTHING',[req.user.id,id]);
      res.status(rowCount ? 201 : 200).json({ id, created:rowCount === 1 });
    } catch (error) {
      if (error.code === '23503') throw new HttpError(404,'JOURNEY_NOT_FOUND','Search for a new journey before saving.');
      throw error;
    }
  });
  router.delete('/saved/:id',async (req,res) => {
    const id = parse(journeyId,req.params.id);
    await database.query('DELETE FROM saved_routes WHERE user_id=$1 AND journey_id=$2',[req.user.id,id]);
    res.status(204).end();
  });

  router.get('/notifications',async (req,res) => {
    const { rows } = await database.query(
      'SELECT id,title,message,created_at AS "createdAt",read_at AS "readAt" FROM notifications WHERE user_id=$1 ORDER BY created_at DESC,id DESC',
      [req.user.id]);
    res.json({ notifications:rows, unread:rows.filter(row => row.readAt === null).length });
  });
  router.patch('/notifications/:id',async (req,res) => {
    const id = parse(integerId,req.params.id);
    const { rowCount } = await database.query(
      'UPDATE notifications SET read_at=COALESCE(read_at,now()) WHERE id=$1 AND user_id=$2',[id,req.user.id]);
    if (!rowCount) throw new HttpError(404,'NOTIFICATION_NOT_FOUND','This notification is unavailable.');
    res.status(204).end();
  });
  router.post('/notifications/read-all',async (req,res) => {
    await database.query('UPDATE notifications SET read_at=now() WHERE user_id=$1 AND read_at IS NULL',[req.user.id]);
    res.status(204).end();
  });

  router.get('/preferences',async (req,res) => {
    const { rows } = await database.query('SELECT notifications,route_preference AS "routePreference" FROM user_preferences WHERE user_id=$1',[req.user.id]);
    res.json(rows[0]);
  });
  router.patch('/preferences',async (req,res) => {
    const changes = parse(z.object({ notifications:z.boolean().optional(),routePreference:preference.optional() }),req.body);
    const { rows } = await database.query(
      'UPDATE user_preferences SET notifications=COALESCE($2,notifications),route_preference=COALESCE($3,route_preference)' +
      ' WHERE user_id=$1 RETURNING notifications,route_preference AS "routePreference"',
      [req.user.id,changes.notifications ?? null,changes.routePreference ?? null]);
    res.json(rows[0]);
  });
  return router;
}
