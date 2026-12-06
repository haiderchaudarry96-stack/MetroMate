import { Router } from 'express';
import { z } from 'zod';
import { HttpError, integerId, parse, journeyId } from '../http.js';
import { transaction } from '../database/pool.js';
import { requireRole } from './auth.js';

const routeInput = z.object({
  code:z.string().trim().toUpperCase().regex(/^[A-Z0-9-]{2,20}$/,'Use 2–20 letters, numbers, or hyphens as the route code.'),
  name:z.string().trim().min(2).max(100),
  active:z.boolean(),
  farePaisa:z.number().int().min(0).max(100000000).nullable(),
  stops:z.array(z.object({ stopId:z.number().int().positive().max(2147483647), offsetMinutes:z.number().int().min(0).max(720) })).min(2).max(50),
  departures:z.array(z.number().int().min(0).max(1439)).min(1).max(80)
}).superRefine(({ stops, departures },context) => {
  if (stops[0].offsetMinutes !== 0 || stops.some((stop,index) => index > 0 && stop.offsetMinutes <= stops[index-1].offsetMinutes)) {
    context.addIssue({code:'custom',message:'Start offsets at 0 and enter increasing minutes.'});
  }
  if (new Set(stops.map(stop => stop.stopId)).size !== stops.length || new Set(departures).size !== departures.length) {
    context.addIssue({code:'custom',message:'Stops and departure times must be unique within a route.'});
  }
});

async function writeRoute(database,input,routeId) {
  try {
    return await transaction(database,async client => {
      const data = [input.code,input.name,input.active];
      let result;
      if (routeId !== undefined) {
        const existing = await client.query('SELECT id FROM routes WHERE id=$1 FOR UPDATE',[routeId]);
        if (!existing.rowCount) throw new HttpError(404,'ROUTE_NOT_FOUND','Select an existing route.');
        const trip = await client.query("SELECT id FROM trips WHERE route_id=$1 AND status='active'",[routeId]);
        if (trip.rowCount) throw new HttpError(409,'ACTIVE_TRIP','End the active trip before changing its route.');
        result = await client.query('UPDATE routes SET code=$1,name=$2,active=$3 WHERE id=$4 RETURNING id',[...data,routeId]);
      } else {
        result = await client.query('INSERT INTO routes(code,name,active) VALUES($1,$2,$3) RETURNING id',data);
      }
      const id = result.rows[0].id;
      await client.query('DELETE FROM route_stops WHERE route_id=$1',[id]);
      await client.query(
        'INSERT INTO route_stops(route_id,position,stop_id,offset_minutes)' +
        " SELECT $1,ordinality-1,(node->>'stopId')::int,(node->>'offsetMinutes')::int" +
        ' FROM jsonb_array_elements($2::jsonb) WITH ORDINALITY AS stops(node,ordinality)',[id,JSON.stringify(input.stops)]);
      await client.query('DELETE FROM schedules WHERE route_id=$1 AND departure_minute<>ALL($2::int[])',[id,input.departures]);
      await client.query('INSERT INTO schedules(route_id,departure_minute) SELECT $1,unnest($2::int[]) ON CONFLICT DO NOTHING',[id,input.departures]);
      if (input.farePaisa === null) await client.query('DELETE FROM fares WHERE route_id=$1',[id]);
      else await client.query('INSERT INTO fares VALUES($1,$2) ON CONFLICT(route_id) DO UPDATE SET amount_paisa=excluded.amount_paisa',[id,input.farePaisa]);
      return id;
    });
  } catch (error) {
    if (error.code === '23505') throw new HttpError(409,'DUPLICATE_ROUTE','The route code is already in use.');
    if (error.code === '23503') throw new HttpError(400,'STOP_NOT_FOUND','Select only stops that are available.');
    throw error;
  }
}

const tripRows = `
  SELECT t.id,t.route_id AS "routeId",r.name AS "routeName",r.code AS "routeCode",b.code AS "busCode",
    to_char(t.service_date,'YYYY-MM-DD') AS "serviceDate",t.status,t.started_at AS "startedAt",t.ended_at AS "endedAt",
    (SELECT json_agg(json_build_object('id',s.id,'name',s.name,'offsetMinutes',rs.offset_minutes) ORDER BY rs.position)
     FROM route_stops rs JOIN stops s ON s.id=rs.stop_id WHERE rs.route_id=r.id) AS stops
  FROM trips t JOIN routes r ON r.id=t.route_id JOIN buses b ON b.id=t.bus_id`;

async function addPosition(client,trip) {
  const { rows } = await client.query(`
    SELECT s.latitude,s.longitude FROM route_stops rs JOIN stops s ON s.id=rs.stop_id
    WHERE rs.route_id=$1 ORDER BY rs.position`,[trip.route_id]);
  if (!rows.length) throw new HttpError(409,'NO_PATH','This route has no tracking path.');
  const { rows:[last] } = await client.query('SELECT max(sequence) AS sequence FROM bus_positions WHERE trip_id=$1',[trip.id]);
  const sequence = last.sequence === null ? 0 : last.sequence + 1;
  if (sequence >= rows.length) throw new HttpError(409,'AT_TERMINUS','The bus has reached the last stop. End the trip to finish.');
  const point = rows[sequence];
  await client.query('INSERT INTO bus_positions(trip_id,sequence,latitude,longitude) VALUES($1,$2,$3,$4)',
    [trip.id,sequence,point.latitude,point.longitude]);
}

async function updateTrip(database,userId,id,action) {
  try {
    return await transaction(database,async client => {
      const route = await client.query('SELECT r.id FROM trips t JOIN routes r ON r.id=t.route_id WHERE t.id=$1 AND t.driver_id=$2 FOR SHARE OF r',[id,userId]);
      if (!route.rowCount) throw new HttpError(404,'TRIP_NOT_FOUND','This trip is not assigned to you.');
      const { rows:[trip] } = await client.query(
        "SELECT t.*,r.active,(t.service_date=(now() AT TIME ZONE 'Asia/Karachi')::date) AS today" +
        " FROM trips t JOIN routes r ON r.id=t.route_id WHERE t.id=$1 AND t.driver_id=$2 FOR UPDATE OF t",[id,userId]);
      if (action === 'start') {
        if (trip.status !== 'assigned' || !trip.active || !trip.today) {
          throw new HttpError(409,'CANNOT_START','Only today’s assigned trips on active routes can be started.');
        }
        await client.query("UPDATE trips SET status='active',started_at=now() WHERE id=$1",[id]);
        await addPosition(client,trip);
      } else {
        if (trip.status !== 'active') throw new HttpError(409,'NOT_ACTIVE','Start this trip before updating it.');
        if (action === 'end') await client.query("UPDATE trips SET status='ended',ended_at=now() WHERE id=$1",[id]);
        else await addPosition(client,trip);
      }
      return (await client.query(tripRows + ' WHERE t.id=$1',[id])).rows[0];
    });
  } catch (error) {
    if (error.code === '23505') throw new HttpError(409,'ACTIVE_TRIP','The driver or bus already has an active trip.');
    throw error;
  }
}

export function operationsRoutes(database) {
  const router = Router();
  router.use('/admin',requireRole('admin'));
  router.use('/driver',requireRole('driver'));

  router.get('/admin/routes',async (req,res) => {
    const { rows } = await database.query(`
      SELECT r.id,r.code,r.name,r.active,f.amount_paisa AS "farePaisa",
        (SELECT json_agg(json_build_object('stopId',rs.stop_id,'offsetMinutes',rs.offset_minutes,'name',s.name) ORDER BY rs.position)
         FROM route_stops rs JOIN stops s ON s.id=rs.stop_id WHERE rs.route_id=r.id) AS stops,
        (SELECT array_agg(s.departure_minute ORDER BY s.departure_minute) FROM schedules s WHERE s.route_id=r.id) AS departures
      FROM routes r LEFT JOIN fares f ON f.route_id=r.id ORDER BY r.code`);
    res.json({ routes:rows });
  });
  router.post('/admin/routes',async (req,res) => {
    res.status(201).json({id:await writeRoute(database,parse(routeInput,req.body))});
  });
  router.put('/admin/routes/:id',async (req,res) => {
    res.json({id:await writeRoute(database,parse(routeInput,req.body),parse(integerId,req.params.id))});
  });
  router.delete('/admin/routes/:id',async (req,res) => {
    try {
      const { rowCount } = await database.query('DELETE FROM routes WHERE id=$1',[parse(integerId,req.params.id)]);
      if (!rowCount) throw new HttpError(404,'ROUTE_NOT_FOUND','Select an existing route.');
      res.status(204).end();
    } catch (error) {
      if (error.code === '23503') throw new HttpError(409,'ROUTE_IN_USE','This route has trip or journey history. Deactivate it instead.');
      throw error;
    }
  });

  router.get('/driver/trips',async (req,res) => {
    const {rows} = await database.query(tripRows +
      " WHERE t.driver_id=$1 AND (t.status='active' OR t.service_date >= (now() AT TIME ZONE 'Asia/Karachi')::date)" +
      " ORDER BY t.status='active' DESC,t.service_date,t.id",[req.user.id]);
    res.json({ trips:rows });
  });
  for (const action of ['start','position','end']) {
    router.post('/driver/trips/:id/' + action,async (req,res) => {
      res.json(await updateTrip(database,req.user.id,parse(integerId,req.params.id),action));
    });
  }

  router.get('/tracking',async (req,res) => {
    const journey = req.query.journeyId === undefined ? null : parse(journeyId,req.query.journeyId);
    const tripId = req.query.tripId === undefined ? null : parse(integerId,req.query.tripId);
    const {rows} = await database.query(`
      SELECT t.id AS "tripId",r.id AS "routeId",r.code AS "routeCode",r.name AS "routeName",b.code AS "busCode",
        p.latitude,p.longitude,p.recorded_at AS "recordedAt",
        (SELECT json_agg(json_build_object('name',s.name,'latitude',s.latitude,'longitude',s.longitude) ORDER BY rs.position)
         FROM route_stops rs JOIN stops s ON s.id=rs.stop_id WHERE rs.route_id=r.id) AS path
      FROM trips t JOIN routes r ON r.id=t.route_id JOIN buses b ON b.id=t.bus_id
      JOIN LATERAL (SELECT latitude,longitude,recorded_at FROM bus_positions p
        WHERE p.trip_id=t.id ORDER BY sequence DESC LIMIT 1) p ON true
      WHERE t.status='active' AND ($1::uuid IS NULL OR EXISTS(
        SELECT 1 FROM journey_legs l WHERE l.journey_id=$1 AND l.route_id=t.route_id))
      AND ($2::int IS NULL OR t.id=$2) ORDER BY t.id`,[journey,tripId]);
    res.json({ simulated:true,buses:rows });
  });
  return router;
}
