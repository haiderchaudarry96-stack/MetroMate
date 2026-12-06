import bcrypt from 'bcryptjs';
import { pathToFileURL } from 'node:url';
import { pool, transaction } from '../src/database/pool.js';

const stops = [
  ['FAST Campus',31.6132,73.0824,'fast nuces','campus','fast main gate','university'],
  ['Clock Tower',31.4181,73.0791,'ghanta ghar','clock tower chowk','city centre'],
  ['GTS Chowk',31.4264,73.1009,'gts','general bus stand'],
  ['D Ground',31.4095,73.1090,'d-ground','peoples colony'],
  ['Railway Station',31.4178,73.0935,'railway','train station','station'],
  ['University Town',31.5991,73.0890], ['Campus Interchange',31.5870,73.1003],
  ['Motorway Interchange',31.5428,73.1131], ['Allied Mor',31.4532,73.1165],
  ['Canal Road',31.4371,73.1173], ['Jaranwala Road',31.4327,73.1201],
  ['Susan Road',31.4247,73.1165], ['Madina Town',31.4213,73.1135],
  ['Kohinoor City',31.4112,73.1220], ['Lyallpur Galleria',31.4108,73.1336],
  ['Satiana Road',31.3978,73.1063], ['Batala Colony',31.3981,73.0934],
  ['Abdullahpur',31.4201,73.1072], ['Iqbal Stadium',31.4292,73.0831],
  ['Civil Lines',31.4273,73.0748], ['Company Bagh',31.4320,73.0720],
  ['Katchery Bazaar',31.4212,73.0790], ['Rail Bazaar',31.4179,73.0834],
  ['Aminpur Bazaar',31.4187,73.0754], ['Chiniot Bazaar',31.4210,73.0766],
  ['Gumti',31.4159,73.0780], ['Dijkot Road',31.3960,73.0763],
  ['Samundri Road',31.3830,73.0885], ['Novelty Pull',31.4021,73.0741],
  ['Samanabad',31.4018,73.0647], ['Ghulam Muhammad Abad',31.4248,73.0579],
  ['Gulberg',31.4137,73.0672], ['Jhang Bazaar',31.4173,73.0740],
  ['Sir Syed Town',31.3915,73.0674], ['Airport Road',31.3821,73.0405],
  ['Faisalabad Airport',31.3654,72.9948,'airport'],
  ['Chak Jhumra',31.5684,73.1844], ['Khurrianwala',31.5011,73.2645],
  ['Sahianwala',31.6928,73.1297], ['Millat Road',31.4753,73.0803],
  ['Sargodha Road',31.4616,73.0685], ['Nishatabad',31.4582,73.1090],
  ['UAF Main Gate',31.4372,73.0667,'university gate','uaf','agriculture university'],
  ['Agriculture University Library',31.4385,73.0708,'library'],
  ['Allied Hospital',31.4513,73.0682], ['DHQ Hospital',31.4248,73.0775],
  ['Chenab Club',31.4264,73.0790], ['Faisalabad Arts Council',31.4284,73.0804],
  ['Remote Research Farm',31.7200,73.3340,'research farm'], ['Canal Outpost',31.7200,73.3400,'outpost']
];

// Each line lists real stop IDs in travel order with offsets in minutes.
const lines = [
  ['Campus Shuttle','01',5000,[[1,0],[6,5],[7,13],[8,27]]],
  ['Green City Bus','02',7000,[[8,0],[9,12],[3,25],[2,35]]],
  ['Campus Express','03',18000,[[1,0],[8,15],[3,28],[2,35]]],
  ['Canal Connector','04',null,[[7,0],[10,18],[12,25],[4,36]]],
  ['City Loop East','05',4500,[[2,0],[23,4],[5,10],[18,18],[4,26]]],
  ['D Ground Return','06',4500,[[4,0],[18,7],[5,13],[23,20],[2,24]]],
  ['Station Express','07',3800,[[3,0],[18,7],[5,13],[23,20]]],
  ['Campus Return','08',5000,[[8,0],[7,14],[6,22],[1,27]]],
  ['City Green Return','09',7000,[[2,0],[3,10],[9,23],[8,35]]],
  ['Canal Local','10',3500,[[10,0],[11,6],[12,13],[13,20],[14,27]]],
  ['Kohinoor Link','11',4200,[[4,0],[14,8],[15,17],[11,27]]],
  ['Satiana Connector','12',5200,[[4,0],[16,9],[17,16],[28,28]]],
  ['Stadium Shuttle','13',3000,[[3,0],[19,7],[47,12],[48,15],[21,20]]],
  ['Civic Link','14',2800,[[2,0],[22,4],[46,8],[20,12],[21,18]]],
  ['West Bazaar','15',3000,[[2,0],[25,4],[24,8],[33,11],[32,19]]],
  ['Airport Shuttle','16',9500,[[2,0],[26,6],[29,15],[35,31],[36,52]]],
  ['Airport Return','17',9500,[[36,0],[35,21],[29,37],[26,46],[2,52]]],
  ['South Local','18',4500,[[29,0],[27,8],[34,16],[28,25]]],
  ['Samanabad Loop','19',3300,[[32,0],[30,7],[34,14],[27,23],[33,33]]],
  ['West Residential','20',4000,[[33,0],[31,10],[41,22],[40,35]]],
  ['University Link','21',2800,[[2,0],[20,10],[43,18],[44,22]]],
  ['Hospital Line','22',3200,[[46,0],[21,8],[43,14],[45,22],[41,27]]],
  ['North Corridor','23',5500,[[3,0],[42,12],[37,32],[39,58]]],
  ['Industrial Express','24',8500,[[5,0],[11,13],[38,42]]],
  ['Industrial Return','25',8500,[[38,0],[11,28],[5,42]]],
  ['Millat Link','26',2800,[[40,0],[42,12],[9,17],[3,29]]],
  ['Canal Campus Express','27',15000,[[1,0],[8,17],[10,38],[4,52]],false],
  ['Central Night Shuttle','28',4000,[[5,0],[3,12],[2,21]],false],
  ['Campus Station Direct','29',null,[[1,0],[8,19],[5,42]]],
  ['Farm Service','30',2000,[[49,0],[50,9]]]
];

// Feeder departures are staggered to meet their incoming services.
const campusDepartures = [360,480,660,780,960,1080,1170,1260];
const departureOffsets = new Map([
  ['01',0], ['02',35], ['03',0], ['04',20], ['05',75], ['06',110],
  ['07',65], ['08',40], ['09',0]
]);

// First departure, headway, and final departure limit in local minutes.
const serviceWindows = new Map([
  ['10',[368,30,1328]], ['11',[372,30,1332]], ['12',[381,30,1341]],
  ['13',[376,30,1336]], ['14',[370,30,1330]], ['15',[375,30,1335]],
  ['16',[378,40,1338]], ['17',[390,40,1350]], ['18',[365,30,1325]],
  ['19',[370,30,1330]], ['20',[379,30,1339]], ['21',[364,30,1324]],
  ['22',[378,30,1338]], ['23',[385,40,1345]], ['24',[383,40,1343]],
  ['25',[395,40,1355]], ['26',[367,30,1327]], ['27',[370,40,1330]],
  ['28',[393,40,1353]], ['29',[382,40,1342]], ['30',[405,120,1245]]
]);

// Bidirectional demo corridors share Clock Tower as a transfer point.
const districtLinks = [
  { code:32, name:'East–West City Link', fare:6500, headway:30,
    stops:[[15,0],[14,6],[13,14],[12,18],[11,23],[10,28],[2,47],
      [25,51],[24,55],[33,59],[32,65],[31,74],[41,84],[40,95]] },
  { code:34, name:'South–Civic Link', fare:6500, headway:30,
    stops:[[30,0],[34,7],[27,13],[28,21],[17,29],[16,35],[4,42],[18,49],[5,56],[23,62],
      [2,67],[22,71],[46,75],[47,80],[48,84],[19,89],[21,95],[45,105]] },
  { code:36, name:'North District Link', fare:10000, headway:60,
    stops:[[2,0],[3,8],[42,19],[37,42],[39,68]] },
  { code:38, name:'Farm District Link', fare:14000, headway:60,
    stops:[[2,0],[5,10],[38,48],[49,100],[50,109]] }
];

function baselineTimes(code, index) {
  const offset = departureOffsets.get(code);
  if (offset !== undefined) {
    return campusDepartures.map(start => start + offset);
  }
  return index < 10 ? [360,660,960,1260] : [360,660,960];
}

function serviceTimes(code, baseline) {
  const window = serviceWindows.get(code);
  if (!window) return baseline;
  const [first, headway, last] = window;
  const times = new Set(baseline);
  for (let minute = first; minute <= last; minute += headway) times.add(minute);
  return [...times].sort((a,b) => a - b);
}

async function extendUneditedTimetable(client, id, code, name, baseline, times) {
  if (times.length === baseline.length) return;
  const { rows } = await client.query(
    'SELECT array_agg(s.departure_minute ORDER BY s.departure_minute) AS times' +
    ' FROM schedules s JOIN routes r ON r.id=s.route_id' +
    ' WHERE r.id=$1 AND r.code=$2 AND r.name=$3', [id,code,name]
  );
  if (JSON.stringify(rows[0].times) !== JSON.stringify(baseline)) return;
  await insertTimetable(client,id,times.filter(minute => !baseline.includes(minute)));
}

async function insertTimetable(client, id, times) {
  await client.query(
    'INSERT INTO schedules(route_id,departure_minute) SELECT $1,unnest($2::int[]) ON CONFLICT DO NOTHING',
    [id,times]
  );
}

async function insertService(client, id, sequence, times, fare) {
  await insertTimetable(client,id,times);
  for (const [position, [stop, offset]] of sequence.entries()) {
    await client.query('INSERT INTO route_stops VALUES($1,$2,$3,$4)', [id,position,stop,offset]);
  }
  if (fare !== null) await client.query('INSERT INTO fares VALUES($1,$2)', [id,fare]);
}

async function insertAddedService(client, code, name, stops, departures, fare) {
  const { rows:[route] } = await client.query(
    'INSERT INTO routes(code,name,active) SELECT $1,$2,true' +
    ' WHERE NOT EXISTS (SELECT 1 FROM routes WHERE code=$1) RETURNING id',
    [code,name]
  );
  if (route) await insertService(client,route.id,stops,departures,fare);
}

async function seedNetworkLinks(client) {
  // Allocate generated IDs so an admin-created route can keep its ID.
  await client.query(
    "SELECT setval(pg_get_serial_sequence('routes','id'), GREATEST(" +
    " (SELECT max(id) FROM routes), pg_sequence_last_value(pg_get_serial_sequence('routes','id')::regclass)))"
  );
  // Arrive at Clock Tower 30 or 8 minutes before the City Green Return.
  const universityDepartures = campusDepartures.flatMap(minute => [minute - 52, minute - 30]);
  await insertAddedService(client,'MM-31','University Link Return',
    [[44,0],[43,4],[20,12],[2,22]],universityDepartures,2800);
  for (const {code,name,fare,headway,stops} of districtLinks) {
    const duration = stops.at(-1)[1];
    const reversed = stops.toReversed().map(([id,offset]) => [id,duration-offset]);
    for (const [direction,sequence] of [stops,reversed].entries()) {
      const hubOffset = sequence.find(([id]) => id===2)[1];
      const departures = [];
      for (let atClockTower = 380; atClockTower <= 1340; atClockTower += headway) {
        departures.push(atClockTower - hubOffset);
      }
      const label = direction === 0 ? name : name + ' Return';
      await insertAddedService(client,'MM-' + (code + direction),label,sequence,departures,fare);
    }
  }
}

export async function seed(database, password = process.env.DEMO_PASSWORD) {
  if (process.env.APP_ENV === 'production' || !password || password.length < 12) {
    throw new Error('Demo seeding requires a local environment and DEMO_PASSWORD of at least 12 characters.');
  }
  const hash = await bcrypt.hash(password, 12);
  await transaction(database, async client => {
    await client.query('SELECT pg_advisory_xact_lock(474922)');
    await client.query('LOCK TABLE routes IN SHARE ROW EXCLUSIVE MODE');
    // Explicit IDs make named demo stops stable while preserving later edits.
    for (const [index, [name, lat, lon, ...aliases]] of stops.entries()) {
      const id = index + 1;
      await client.query('INSERT INTO stops(id,name,latitude,longitude) VALUES($1,$2,$3,$4) ON CONFLICT DO NOTHING', [id,name,lat,lon]);
      for (const alias of aliases) {
        await client.query('INSERT INTO stop_aliases VALUES($1,$2) ON CONFLICT DO NOTHING', [id,alias]);
      }
    }
    for (const [index, [name, code, fare, sequence, active = true]] of lines.entries()) {
      const id = index + 1;
      const routeCode = 'MM-' + code;
      const inserted = await client.query(
        'INSERT INTO routes(id,code,name,active) VALUES($1,$2,$3,$4) ON CONFLICT DO NOTHING RETURNING id',
        [id,routeCode,name,active]
      );
      const baseline = baselineTimes(code, index);
      const times = serviceTimes(code, baseline);
      if (!inserted.rowCount) {
        await extendUneditedTimetable(client,id,routeCode,name,baseline,times);
        continue;
      }
      await insertService(client,id,sequence,times,fare);
    }
    await seedNetworkLinks(client);
    for (let id = 1; id <= 26; id++) {
      const role = id <= 15 ? 1 : id <= 25 ? 2 : 3;
      const label = role === 1 ? 'passenger' + id : role === 2 ? 'driver' + (id - 15) : 'admin';
      const name = role === 1 ? 'Demo Passenger ' + id : role === 2 ? 'Demo Driver ' + (id - 15) : 'MetroMate Demo Admin';
      await client.query('INSERT INTO users(id,role_id,name,email,phone,password_hash) VALUES($1,$2,$3,$4,$5,$6) ON CONFLICT DO NOTHING',
        [id,role,name,label + '@metromate.example.test','0300900' + String(id).padStart(4,'0'),hash]);
      await client.query('INSERT INTO user_preferences(user_id) VALUES($1) ON CONFLICT DO NOTHING',[id]);
      if (role === 2) await client.query('INSERT INTO drivers VALUES($1,$2) ON CONFLICT DO NOTHING',[id,'DRV-' + id]);
    }
    for (let id = 1; id <= 20; id++) {
      await client.query('INSERT INTO buses(id,code) VALUES($1,$2) ON CONFLICT DO NOTHING',[id,'BUS-' + String(id).padStart(2,'0')]);
      await client.query('INSERT INTO notifications(id,user_id,title,message) VALUES($1,$2,$3,$4) ON CONFLICT DO NOTHING',
        [id,id <= 5 ? 1 : id - 5,'Service bulletin ' + id,'MetroMate times and fares are simulated. Check the latest schedule before travelling.']);
    }
    for (let id = 1; id <= 50; id++) {
      const route = (id - 1) % 20 + 1;
      const driver = (id - 1) % 10 + 16;
      const days = Math.floor((id - 1) / 10);
      await client.query(
        "INSERT INTO trips(id,route_id,schedule_id,driver_id,bus_id,service_date) " +
        "SELECT $1,$2,(SELECT min(id) FROM schedules WHERE route_id=$2),$3,$4,(now() AT TIME ZONE 'Asia/Karachi')::date + $5::int ON CONFLICT DO NOTHING",
        [id,route,driver,route,days]);
    }
    for (const table of ['users','stops','schedules','buses','notifications','trips']) {
      await client.query("SELECT setval(pg_get_serial_sequence('" + table + "','id'), (SELECT max(id) FROM " + table + "))");
    }
  });
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    await seed(pool);
    console.log('Demo transit data is ready.');
  } finally { await pool.end(); }
}
