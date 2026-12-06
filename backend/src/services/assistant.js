import { budgetJourneys, searchJourneys } from './routing.js';
import { money, parseBudget } from '../http.js';

const normalize = text => text.toLowerCase().replace(/[^a-z0-9]+/g,' ').trim();

function matchingStops(fragment, aliases) {
  const text = ' ' + normalize(fragment) + ' ';
  const matches = aliases.filter(stop => text.includes(' ' + stop.alias + ' '));
  const distinct = matches.filter(stop => !matches.some(other =>
    other.alias.length > stop.alias.length && (' ' + other.alias + ' ').includes(' ' + stop.alias + ' ')));
  return [...new Map(distinct.map(stop => [stop.id,stop])).values()];
}

const clarification = (code, message, stops = []) => ({ status:'clarification', code, message, stops });

export async function answer(database, { question, originId, departAt }) {
  const text = question.toLowerCase().replace(/\s+/g,' ').trim();
  const hasBudget = /(?:\bpkr\b|\brs\b|budget|afford|under \d|within \d)/.test(text);
  const asksSchedule = /\b(next|when|schedule|depart|departure)\b/.test(text);
  const asksFare = /\b(fare|cost|price|how much)\b/.test(text);
  const asksTransfers = /\b(transfer|transfers|change buses|connections?)\b/.test(text);
  const asksBoard = /\b(which stop|board|boarding)\b/.test(text);
  const preference = /cheap|lowest fare|least expensive/.test(text) ? 'cheapest' :
    asksTransfers ? 'transfers' : 'fastest';
  const travelRequest = /route|journey|travel|bus|reach|get to|way to|go to|cheapest|fastest/.test(text);
  if (!hasBudget && !asksSchedule && !asksFare && !asksTransfers && !asksBoard && !travelRequest) {
    return clarification('UNSUPPORTED','Ask me about routes, fares, budget, transfers, departure times, or boarding stops.');
  }

  const { rows } = await database.query(
    'SELECT id,name,lower(name) AS alias FROM stops UNION ALL SELECT s.id,s.name,a.alias FROM stops s JOIN stop_aliases a ON s.id=a.stop_id'
  );
  const from = text.match(/\bfrom\s+(.+?)(?=\s+to\s+|[?!.]|$)/)?.[1];
  const to = text.match(/\b(?:to|towards|reach|for)\s+(.+)$/)?.[1];
  const origins = from ? matchingStops(from,rows) : [];
  const targets = matchingStops(to ? to.split(/\s+from\s+/)[0] : from ? text.replace('from ' + from,'') : text,rows);
  if (origins.length > 1 || targets.length > 1) {
    return clarification('AMBIGUOUS_STOP','Choose one starting point and one destination.',[...new Set([...origins,...targets])]);
  }
  if (from && !origins.length) return clarification('ORIGIN_NOT_FOUND','I couldn’t match that starting point. Choose a stop from the list.');
  if (!targets.length) return clarification('DESTINATION_NOT_FOUND','Name a supported destination such as Clock Tower or Railway Station.');
  const origin = origins[0]?.id ?? originId;
  if (!origin) return clarification('ORIGIN_REQUIRED','Choose your starting stop or add it with “from” in your question.');
  const destination = targets[0];
  if (origin === destination.id) return clarification('SAME_STOP','Choose a destination different from your starting point.');

  const query = { originId:origin, destinationId:destination.id, preference:asksSchedule && !hasBudget ? 'next' : preference, departAt };
  let journey;
  let budget;
  if (hasBudget) {
    const amount = text.match(/(?:\bpkr\s*|\brs\.?\s*|\b(?:under|within|budget(?: of)?)\s+)(-?[\d,.]+)/)?.[1]
      ?? text.match(/(-?[\d,.]+)\s*(?:pkr|rupees)\b/)?.[1];
    if (!amount) return clarification('BUDGET_REQUIRED','Include a budget in PKR, such as PKR 150.');
    const numeric = amount.replace(/,$/,'').replace(/\.$/,'').replaceAll(',','');
    try { budget = parseBudget(numeric); }
    catch { return clarification('INVALID_BUDGET','Enter a positive PKR amount with up to two decimal places.'); }
    const results = await budgetJourneys(database,query,numeric);
    if (results.hasJourneys && !results.affordable.length) {
      const message = results.minimumPaisa === null ? 'The available journeys have unconfirmed fares.' :
        'The lowest confirmed fare is ' + money(results.minimumPaisa) + ', above your ' + money(budget) + ' budget.';
      return { status:'empty',code:'NO_AFFORDABLE',message };
    }
    journey = results.affordable[0];
  } else {
    const results = await searchJourneys(database,query);
    journey = asksFare ? results.journeys.find(plan => plan.totalFarePaisa !== null) ?? results.journeys[0] : results.journeys[0];
  }
  if (!journey) return { status:'empty',code:'NO_JOURNEY',message:'No scheduled route to ' + destination.name + ' is available from your starting point in the next 24 hours.' };
  const first = journey.legs[0];
  const timetableFormat = new Intl.DateTimeFormat('en-PK',{
    timeZone:'Asia/Karachi',day:'numeric',month:'short',hour:'numeric',minute:'2-digit'
  });
  const boarding = timetableFormat.format(new Date(first.departureAt));
  const arrival = timetableFormat.format(new Date(journey.arrivalAt));
  const fare = journey.totalFarePaisa === null ? 'The fare is unconfirmed.' : 'The total fare is ' + money(journey.totalFarePaisa) + '.';
  const line = 'Board ' + first.code + ' at ' + first.board + ' on ' + boarding + ' PKT.';
  const transfers = journey.transfers === 1 ? '1 transfer' : journey.transfers + ' transfers';
  const wait = journey.transferWaitMinutes ? ' including ' + journey.transferWaitMinutes + ' minutes between buses' : '';
  const trip = journey.origin + ' to ' + journey.destination + ' takes ' + journey.durationMinutes + ' minutes' +
    wait + ' with ' + transfers + '. Arrive on ' + arrival + ' PKT.';
  const message = budget !== undefined ? fare + ' You have ' + money(journey.remainingPaisa) + ' left. ' + line + ' ' + trip :
    asksSchedule || asksBoard ? line + ' ' + trip : asksFare ? fare + ' ' + trip : trip + ' ' + fare;
  return { status:'recommendation', message, journey };
}
