import { createHash, randomUUID } from 'node:crypto';
import { HttpError, parseBudget } from '../http.js';
import { transaction } from '../database/pool.js';

const minute = 60_000;
const day = 1_440;
const faisalabadOffset = 300;
const transferMinutes = 3;
const maxTransferWait = 45;
const maxLegs = 4;
const maxResults = 15;

function timeOf(minutes) {
  return new Date(minutes * minute).toISOString();
}

function* servicesBetween(service, offset, earliest, latest) {
  const firstDay = Math.floor((earliest + faisalabadOffset - offset) / day);
  const lastDay = Math.floor((latest + faisalabadOffset - offset) / day);
  for (let local = firstDay; local <= lastDay; local++) {
    for (const schedule of service.schedules) {
      const start = local * day + schedule.departureMinute - faisalabadOffset;
      const boarding = start + offset;
      if (boarding > latest) break;
      if (boarding >= earliest) yield { scheduleId: schedule.id, start };
    }
  }
}

function totalFare(legs) {
  return legs.some(leg => leg.farePaisa === null) ? null : legs.reduce((sum, leg) => sum + leg.farePaisa, 0);
}

function summarize(id, originId, destinationId, legs) {
  const first = legs[0];
  const last = legs.at(-1);
  const durationMinutes = (Date.parse(last.arrivalAt) - Date.parse(first.departureAt)) / minute;
  const rideMinutes = legs.reduce((total, leg) => total + (Date.parse(leg.arrivalAt) - Date.parse(leg.departureAt)) / minute, 0);
  return {
    id, originId, destinationId, origin: first.board, destination: last.alight,
    durationMinutes, rideMinutes, transferWaitMinutes: durationMinutes - rideMinutes,
    departureAt: first.departureAt, arrivalAt: last.arrivalAt,
    totalFarePaisa: totalFare(legs), transfers: legs.length - 1, legs
  };
}

const byArrival = (a, b) => Date.parse(a.arrivalAt) - Date.parse(b.arrivalAt);
const byDeparture = (a, b) => Date.parse(a.departureAt) - Date.parse(b.departureAt);
const byDuration = (a, b) => a.durationMinutes - b.durationMinutes;
const lineSequence = plan => plan.legs.map(leg => leg.routeId).join(',');

function sortChoices(choices, preference) {
  const fare = plan => plan.totalFarePaisa ?? Infinity;
  const byFare = (a, b) => fare(a) - fare(b);
  const byTransfers = (a, b) => a.transfers - b.transfers;
  const order = preference === 'cheapest' ? [byFare, byArrival] :
    preference === 'next' ? [byDeparture, byArrival] :
    preference === 'transfers' ? [byTransfers, byArrival] : [byArrival, byTransfers];
  return choices.sort((a, b) => order[0](a,b) || order[1](a,b) || byFare(a,b) ||
    byTransfers(a,b) || byDuration(a,b) || lineSequence(a).localeCompare(lineSequence(b)));
}

function usefulAlternatives(choices) {
  // Unknown prices cannot dominate confirmed fares or be compared against them.
  const bestByTransfers = { known: [], unknown: [] };
  return choices.sort((a,b) => byArrival(a,b) ||
    (a.totalFarePaisa ?? 0) - (b.totalFarePaisa ?? 0) ||
    a.transfers - b.transfers).filter(plan => {
    const best = plan.totalFarePaisa === null ? bestByTransfers.unknown : bestByTransfers.known;
    const fare = plan.totalFarePaisa ?? 0;
    const arrival = Date.parse(plan.arrivalAt);
    for (let transfers = 0; transfers <= plan.transfers; transfers++) {
      const previous = best[transfers];
      if (previous && previous.fare <= fare &&
          (previous.fare < fare || previous.arrival < arrival || transfers < plan.transfers)) return false;
    }
    if (!best[plan.transfers] || fare < best[plan.transfers].fare) {
      best[plan.transfers] = { fare, arrival };
    }
    return true;
  });
}

async function serviceNetwork(database) {
  const { rows } = await database.query(
    'SELECT r.id,r.code,r.name,f.amount_paisa AS "farePaisa", ' +
    ' (SELECT json_agg(json_build_object(\'id\',s.id,\'departureMinute\',s.departure_minute) ORDER BY s.departure_minute)' +
    ' FROM schedules s WHERE s.route_id=r.id) AS schedules,' +
    ' (SELECT json_agg(json_build_object(\'id\',t.id,\'name\',t.name,\'offset\',rs.offset_minutes,' +
    ' \'latitude\',t.latitude,\'longitude\',t.longitude) ORDER BY rs.position)' +
    ' FROM route_stops rs JOIN stops t ON t.id=rs.stop_id WHERE rs.route_id=r.id) AS stops' +
    ' FROM routes r LEFT JOIN fares f ON f.route_id=r.id WHERE r.active ORDER BY r.id'
  );
  const atStop = new Map();
  const routesArrivingAt = new Map();
  for (const service of rows) {
    if (!service.schedules?.length || !service.stops?.length) continue;
    service.stops.forEach((stop, index) => {
      const position = { service, index };
      if (index < service.stops.length - 1) {
        if (!atStop.has(stop.id)) atStop.set(stop.id, []);
        atStop.get(stop.id).push(position);
      }
      if (index > 0) {
        if (!routesArrivingAt.has(stop.id)) routesArrivingAt.set(stop.id, []);
        routesArrivingAt.get(stop.id).push(position);
      }
    });
  }
  return { atStop, routesArrivingAt };
}

function minimumLegsToDestination(routesArrivingAt, destinationId) {
  const legs = new Map([[destinationId,0]]);
  const pending = [destinationId];
  for (let cursor = 0; cursor < pending.length; cursor++) {
    const stopId = pending[cursor];
    const count = legs.get(stopId) + 1;
    if (count > maxLegs) continue;
    for (const {service,index} of routesArrivingAt.get(stopId) ?? []) {
      for (const previous of service.stops.slice(0,index)) {
        if (legs.has(previous.id)) continue;
        legs.set(previous.id,count);
        pending.push(previous.id);
      }
    }
  }
  return legs;
}

function collectPlans(network, originId, destinationId, requested, preference) {
  const minimumLegs = minimumLegsToDestination(network.routesArrivingAt,destinationId);
  if (!minimumLegs.has(originId)) return [];
  const choices = new Map();
  const horizon = requested + day;
  let explored = 0;
  function visit(stopId, earliest, latest, legs, passed, routeIds) {
    for (const { service, index } of network.atStop.get(stopId) ?? []) {
      if (routeIds.has(service.id)) continue;
      const board = service.stops[index];
      const nextRoutes = new Set([...routeIds, service.id]);
      for (const trip of servicesBetween(service, board.offset, earliest, latest)) {
        const traversed = new Set(passed);
        for (let final = index + 1; final < service.stops.length; final++) {
          if (++explored > 250000) throw new HttpError(503, 'SEARCH_BUSY', 'This search is too broad. Try a different starting point or time.');
          const stop = service.stops[final];
          if (traversed.has(stop.id)) break;
          traversed.add(stop.id);
          const arrival = trip.start + stop.offset;
          if (arrival > horizon) break;
          const remainingLegs = minimumLegs.get(stop.id);
          if (remainingLegs === undefined || legs.length + 1 + remainingLegs > maxLegs) continue;
          const segment = {
            routeId: service.id, code: service.code, name: service.name,
            scheduleId: trip.scheduleId, boardId: board.id, board: board.name,
            alightId: stop.id, alight: stop.name, departureAt: timeOf(trip.start + board.offset),
            arrivalAt: timeOf(arrival), farePaisa: service.farePaisa,
            stops: service.stops.slice(index, final + 1).map(item => ({
              id: item.id, name: item.name, at: timeOf(trip.start + item.offset),
              latitude: item.latitude, longitude: item.longitude
            }))
          };
          const next = [...legs, segment];
          if (stop.id === destinationId) {
            const plan = summarize(null, originId, destinationId, next);
            const key = lineSequence(plan);
            const previous = choices.get(key);
            const sooner = previous && ((preference === 'next' && byDeparture(plan,previous)) ||
              byArrival(plan,previous) || byDuration(plan,previous));
            if (!previous || sooner < 0) choices.set(key, plan);
            break;
          }
          visit(stop.id, arrival + transferMinutes, Math.min(arrival + maxTransferWait,horizon), next, traversed, nextRoutes);
        }
      }
    }
  }
  visit(originId, requested, horizon, [], new Set([originId]), new Set());
  return [...choices.values()];
}

async function storeChoices(database, choices) {
  if (!choices.length) return [];
  return transaction(database, async client => {
    const output = [];
    for (const plan of choices) {
      const signature = createHash('sha256').update(JSON.stringify(plan.legs)).digest('hex');
      const inserted = await client.query(
        'INSERT INTO journeys(id,signature,origin_id,destination_id) VALUES($1,$2,$3,$4) ON CONFLICT(signature) DO NOTHING RETURNING id',
        [randomUUID(),signature,plan.originId,plan.destinationId]
      );
      const id = inserted.rows[0]?.id ??
        (await client.query('SELECT id FROM journeys WHERE signature=$1',[signature])).rows[0].id;
      if (inserted.rowCount) {
        for (const [index, leg] of plan.legs.entries()) {
          await client.query('INSERT INTO journey_legs VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)',
            [id,index,leg.routeId,leg.scheduleId,leg.code,leg.name,leg.boardId,leg.alightId,leg.departureAt,leg.arrivalAt,leg.farePaisa]);
          await client.query(
            'INSERT INTO journey_leg_stops(journey_id,leg_position,position,stop_id,at)' +
            ' SELECT $1,$2,(ordinality-1)::smallint,(item->>\'id\')::int,(item->>\'at\')::timestamptz' +
            ' FROM jsonb_array_elements($3::jsonb) WITH ORDINALITY AS stops(item,ordinality)',
            [id,index,JSON.stringify(leg.stops)]
          );
        }
      }
      output.push({ ...plan, id });
    }
    return output;
  });
}

async function findPlans(database, search) {
  if (search.originId === search.destinationId) {
    throw new HttpError(400,'SAME_STOP','Choose a different destination.');
  }
  const { rowCount } = await database.query('SELECT id FROM stops WHERE id=ANY($1::int[])', [[search.originId,search.destinationId]]);
  if (rowCount !== 2) throw new HttpError(404,'STOP_NOT_FOUND','Choose a starting point and destination from the available stops.');
  const requested = Math.ceil((search.departAt ? Date.parse(search.departAt) : Date.now()) / minute);
  const network = await serviceNetwork(database);
  const choices = collectPlans(network,search.originId,search.destinationId,requested,search.preference);
  const plans = search.preference === 'next' ? choices : usefulAlternatives(choices);
  return sortChoices(plans,search.preference).map(plan => ({
    ...plan, waitBeforeDepartureMinutes: Date.parse(plan.departureAt) / minute - requested
  }));
}

export async function searchJourneys(database, search) {
  const plans = await findPlans(database,search);
  return { journeys: await storeChoices(database, plans.slice(0,maxResults)) };
}

export async function budgetJourneys(database, search, amount) {
  const budgetPaisa = parseBudget(amount);
  const plans = await findPlans(database,search);
  const known = plans.filter(plan => plan.totalFarePaisa !== null);
  const minimumPaisa = known.length ? known.reduce((min, plan) => Math.min(min,plan.totalFarePaisa),Infinity) : null;
  const affordable = known.filter(plan => plan.totalFarePaisa <= budgetPaisa);
  const overBudget = known.filter(plan => plan.totalFarePaisa > budgetPaisa);
  const unknown = plans.filter(plan => plan.totalFarePaisa === null);
  const selected = [...affordable.slice(0,maxResults),...overBudget.slice(0,3),...unknown.slice(0,3)];
  const saved = await storeChoices(database, selected);
  const annotate = plan => ({
    ...plan, remainingPaisa: plan.totalFarePaisa === null ? null : budgetPaisa - plan.totalFarePaisa
  });
  return {
    budgetPaisa, minimumPaisa, hasJourneys: plans.length !== 0,
    affordable: saved.filter(plan => plan.totalFarePaisa !== null && plan.totalFarePaisa <= budgetPaisa).map(annotate),
    alternatives: saved.filter(plan => plan.totalFarePaisa === null || plan.totalFarePaisa > budgetPaisa).map(annotate)
  };
}

export async function getJourney(database, id) {
  const { rows } = await database.query(
    'SELECT j.origin_id AS "originId",j.destination_id AS "destinationId",l.route_id AS "routeId",' +
    ' l.route_code AS code,l.route_name AS name,l.schedule_id AS "scheduleId",l.board_id AS "boardId",' +
    ' b.name AS board,l.alight_id AS "alightId",a.name AS alight,l.departure_at AS "departureAt",' +
    ' l.arrival_at AS "arrivalAt",l.fare_paisa AS "farePaisa",' +
    ' (SELECT json_agg(json_build_object(\'id\',s.id,\'name\',s.name,\'at\',ls.at,' +
    ' \'latitude\',s.latitude,\'longitude\',s.longitude) ORDER BY ls.position)' +
    ' FROM journey_leg_stops ls JOIN stops s ON s.id=ls.stop_id' +
    ' WHERE ls.journey_id=j.id AND ls.leg_position=l.position) AS stops' +
    ' FROM journeys j JOIN journey_legs l ON l.journey_id=j.id JOIN stops b ON b.id=l.board_id' +
    ' JOIN stops a ON a.id=l.alight_id WHERE j.id=$1 ORDER BY l.position', [id]
  );
  if (!rows.length) throw new HttpError(404,'JOURNEY_NOT_FOUND','This journey is unavailable. Search for a new route.');
  const { originId, destinationId } = rows[0];
  return summarize(id, originId, destinationId, rows.map(({ originId, destinationId, ...leg }) => leg));
}
