import assert from 'node:assert/strict';
import { once } from 'node:events';
import test from 'node:test';
import pg from 'pg';
import jwt from 'jsonwebtoken';
import { createApp } from '../src/create-app.js';
import { migrate } from '../src/database/migrate.js';
import { seed } from '../seeds/seed.js';

const secret = 'metromate_test_signing_key_which_is_test_only';
const date = '2030-01-01T00:00:00Z';

test('MetroMate REST and PostgreSQL integration', async t => {
  const dbName = 'metromate_test_' + process.pid;
  const adminDb = new pg.Pool({ database:'postgres',connectionTimeoutMillis:4000 });
  await adminDb.query('CREATE DATABASE ' + dbName);
  const db = new pg.Pool({ database:dbName });
  let httpServer;
  try {
    await migrate(db);
    await seed(db);
    await seed(db);
    httpServer = createApp(db,{secret,sessionHours:1}).listen(0,'127.0.0.1');
    await once(httpServer,'listening');
    const url = 'http://127.0.0.1:' + httpServer.address().port + '/api';
    async function call(path,{method='GET',token,body,status=200}={}) {
      const response = await fetch(url+path,{
        method, headers:{...(token?{Authorization:'Bearer '+token}:{}),...(body?{'Content-Type':'application/json'}:{})},
        body:body?JSON.stringify(body):undefined
      });
      const result = response.status === 204 ? {} : await response.json();
      assert.equal(response.status,status,JSON.stringify(result));
      return result;
    }
    const login = (name,status=200,password=process.env.DEMO_PASSWORD) =>
      call('/auth/login',{method:'POST',body:{identifier:name+'@metromate.example.test',password},status});
    const passenger = await login('passenger1');
    const other = await login('passenger2');
    const admin = await login('admin');
    const driver = await login('driver1');
    const secondDriver = await login('driver2');
    const token=passenger.token;
    const search = (originId=1,destinationId=2,preference='fastest',status=200,departAt=date) =>
      call('/journeys/search',{method:'POST',body:{originId,destinationId,preference,departAt},token,status});
    const budget = (amount,originId=1,destinationId=2,status=200) =>
      call('/journeys/budget',{method:'POST',body:{originId,destinationId,departAt:date,budget:amount},token,status});
    const assistant = (question,originId=1,status=200) =>
      call('/assistant',{method:'POST',body:{question,originId,departAt:date},token,status});

    await t.test('health and repeatable seed counts',async()=>{
      assert.equal((await call('/health')).status,'ready');
      for(const [table,count] of Object.entries({stops:50,routes:39,buses:20,schedules:956,drivers:10,trips:50,notifications:20,users:26})) {
        assert.equal((await db.query('SELECT count(*)::int AS count FROM '+table)).rows[0].count,count);
      }
    });
    const { rows:[unserved] }=await db.query(
      "INSERT INTO stops(name,latitude,longitude) VALUES('Unserved test stop',31.7,73.3) RETURNING id"
    );

    await t.test('login, invalid password, account isolation, token expiry and role guards',async()=>{
      assert.equal(passenger.user.role,'passenger');
      assert.notEqual(other.user.id,passenger.user.id);
      await login('passenger1',401,'incorrect');
      await call('/me',{token:'not.a.token',status:401});
      await call('/admin/routes',{token,status:403});
      await call('/driver/trips',{token,status:403});
      const expired=jwt.sign({},secret,{
        algorithm:'HS256',subject:String(passenger.user.id),jwtid:'5caaac4f-2134-44d6-a6d4-06bed84bd772',
        issuer:'metromate',audience:'metromate-android',expiresIn:-60
      });
      assert.equal((await call('/me',{token:expired,status:401})).error.code,'SESSION_EXPIRED');
    });

    await t.test('registration validation, duplicate prevention, hashing and real logout',async()=>{
      const identity={name:'New Rider',email:'new@example.test',phone:'03999999998',password:'some unique test password',role:'admin'};
      await call('/auth/register',{method:'POST',body:{...identity,email:'wrong'},status:400});
      await call('/auth/register',{method:'POST',body:{...identity,phone:'123'},status:400});
      const account=await call('/auth/register',{method:'POST',body:identity,status:201});
      assert.equal(account.user.role,'passenger');
      const {rows:[stored]}=await db.query('SELECT password_hash FROM users WHERE id=$1',[account.user.id]);
      assert.match(stored.password_hash,/^\$2[aby]\$/);
      assert.notEqual(stored.password_hash,identity.password);
      await call('/auth/register',{method:'POST',body:identity,status:409});
      await call('/auth/logout',{method:'POST',token:account.token,status:204});
      await call('/me',{token:account.token,status:401});
    });

    let direct;
    await t.test('routes use real timed graph, fares, transfers, and stable exact detail',async()=>{
      const fast=(await search()).journeys;
      assert.ok(fast.length>=2);
      direct=fast.find(plan=>plan.legs.length===1 && plan.legs[0].code==='MM-03');
      assert.equal(direct.totalFarePaisa,18000);
      assert.equal(direct.durationMinutes,35);
      assert.equal(direct.departureAt,'2030-01-01T01:00:00.000Z');
      const transfers=fast.find(plan=>plan.legs.length===2 && plan.legs[0].code==='MM-01' && plan.legs[1].code==='MM-02');
      assert.equal(transfers.totalFarePaisa,12000);
      assert.equal(transfers.durationMinutes,70);
      assert.equal(transfers.rideMinutes,62);
      assert.equal(transfers.transferWaitMinutes,8);
      assert.equal(transfers.waitBeforeDepartureMinutes,60);
      assert.equal(transfers.arrivalAt,'2030-01-01T02:10:00.000Z');
      assert.equal(transfers.legs[0].alightId,transfers.legs[1].boardId);
      const transferDetails=await call('/journeys/'+transfers.id,{token});
      assert.equal(transferDetails.rideMinutes,62);
      assert.equal(transferDetails.transferWaitMinutes,8);
      const fetched=await call('/journeys/'+direct.id,{token});
      assert.equal(fetched.id,direct.id);
      assert.equal(fetched.legs[0].routeId,direct.legs[0].routeId);
      assert.equal(fetched.totalFarePaisa,direct.totalFarePaisa);
      assert.deepEqual(fetched.legs[0].stops.map(stop=>stop.id),[1,8,3,2]);
      assert.deepEqual(fetched.legs[0].stops.map(stop=>({
        ...stop, at:new Date(stop.at).toISOString()
      })),direct.legs[0].stops);
      assert.equal(fetched.legs[0].stops[0].latitude,31.6132);
      assert.equal(fetched.legs[0].stops[0].longitude,73.0824);
      const { at:alightAt, ...alight }=transferDetails.legs[0].stops.at(-1);
      const { at:boardAt, ...board }=transferDetails.legs[1].stops[0];
      assert.deepEqual(alight,board);
      assert.ok(Date.parse(boardAt)>Date.parse(alightAt));
      assert.notEqual((await search(2,5)).journeys[0].destination,direct.destination);
      const multi=(await search(49,50)).journeys;
      assert.equal(multi[0].totalFarePaisa,2000);
    });

    await t.test('sort orders, multi-transfer alternatives, unknown fares and unavailable routes',async()=>{
      const cheap=(await search(1,2,'cheapest')).journeys;
      assert.equal(cheap[0].totalFarePaisa,12000);
      const multi=(await search(1,4,'cheapest')).journeys;
      assert.ok(multi.some(plan=>plan.transfers>=2 && plan.totalFarePaisa===16500));
      const fewer=(await search(1,2,'transfers')).journeys;
      assert.equal(fewer[0].transfers,0);
      const plans=(await search(1,5)).journeys;
      assert.ok(plans.some(plan=>plan.totalFarePaisa===null));
      assert.ok((await search(1,4)).journeys.every(plan=>plan.legs.every(leg=>leg.code!=='MM-27')));
      assert.deepEqual((await search(unserved.id,2)).journeys,[]);
    });

    await t.test('evening departures connect the same day and a missed connection can use a later first bus',async()=>{
      const evening=(await search(1,2,'cheapest',200,'2030-01-01T15:00:00Z')).journeys
        .filter(plan=>plan.totalFarePaisa!==null);
      assert.deepEqual(evening.map(plan=>Math.round(plan.totalFarePaisa/100)),[120,180]);
      assert.deepEqual(evening.map(plan=>plan.departureAt),[
        '2030-01-01T16:00:00.000Z','2030-01-01T16:00:00.000Z'
      ]);
      assert.deepEqual(evening.map(plan=>plan.arrivalAt),[
        '2030-01-01T17:10:00.000Z','2030-01-01T16:35:00.000Z'
      ]);
      const { rows:[changed] }=await db.query(
        "UPDATE schedules SET departure_minute=450 WHERE route_id=(SELECT id FROM routes WHERE code='MM-02')" +
        ' AND departure_minute=395 RETURNING id'
      );
      try {
        const after=(await search(1,2,'cheapest')).journeys;
        const connected=after.find(plan=>plan.totalFarePaisa===12000 && plan.transfers===1);
        assert.equal(connected.departureAt,'2030-01-01T03:00:00.000Z');
        assert.equal(connected.transferWaitMinutes,8);
      } finally {
        await db.query('UPDATE schedules SET departure_minute=395 WHERE id=$1',[changed.id]);
      }
    });

    await t.test('departure times and transfers are consistent outside FAST Campus',async()=>{
      const departure='2030-01-01T12:50:00Z';
      const examples=[
        [2,36,['MM-16'],'2030-01-01T13:18:00.000Z','2030-01-01T14:10:00.000Z',9500,52,0],
        [5,38,['MM-24'],'2030-01-01T13:23:00.000Z','2030-01-01T14:05:00.000Z',8500,42,0],
        [4,36,['MM-06','MM-16'],'2030-01-01T12:50:00.000Z','2030-01-01T14:10:00.000Z',14000,76,4],
        [30,40,['MM-19','MM-20'],'2030-01-01T13:17:00.000Z','2030-01-01T14:24:00.000Z',7300,61,6],
      ];
      for(const [origin,destination,codes,board,arrive,fare,ride,wait] of examples) {
        const plans=(await search(origin,destination,'fastest',200,departure)).journeys;
        const plan=plans.find(journey=>journey.legs.map(leg=>leg.code).join(',')===codes.join(','));
        assert.ok(plan, 'Missing planned connection ' + codes.join(' → '));
        assert.equal(plan.departureAt,board);
        assert.equal(plan.arrivalAt,arrive);
        assert.equal(plan.totalFarePaisa,fare);
        assert.equal(plan.rideMinutes,ride);
        assert.equal(plan.transferWaitMinutes,wait);
        assert.equal(plan.durationMinutes,ride+wait);
      }
    });

    await t.test('both Agriculture University stops connect back to FAST Campus',async()=>{
      const departure='2030-01-01T12:50:00Z';
      for(const [origin,board] of [[44,'2030-01-01T14:00:00.000Z'],[43,'2030-01-01T14:04:00.000Z']]) {
        const { journeys }=await search(origin,1,'fastest',200,departure);
        const plan=journeys[0];
        assert.ok(plan);
        assert.deepEqual(plan.legs.map(leg=>leg.code),['MM-31','MM-09','MM-08']);
        assert.deepEqual(plan.legs.map(leg=>leg.alight),['Clock Tower','Motorway Interchange','FAST Campus']);
        assert.equal(plan.departureAt,board);
        assert.equal(plan.arrivalAt,'2030-01-01T15:37:00.000Z');
        assert.equal(plan.transferWaitMinutes,13);
        assert.equal(plan.totalFarePaisa,14800);
      }
      assert.ok((await search(1,44,'fastest',200,departure)).journeys.length);
      const answer=await assistant('Find a route from Agriculture University to FAST Campus',43,200,departure);
      assert.equal(answer.journey.origin,'UAF Main Gate');
      assert.equal(answer.journey.destination,'FAST Campus');
    });

    await t.test('district connections reach the selected endpoint in both directions',async()=>{
      const pairs=[[1,50],[36,39],[17,45],[13,40]];
      for(const [first,second] of pairs) {
        for(const [origin,destination] of [[first,second],[second,first]]) {
          const request='2030-01-01T16:30:00Z';
          const { journeys:[plan] }=await search(origin,destination,'fastest',200,request);
          assert.ok(plan,`${origin} → ${destination}`);
          assert.ok(Date.parse(plan.departureAt)>=Date.parse(request));
          assert.ok(Date.parse(plan.arrivalAt)<=Date.parse(request)+86400000);
          assert.equal(plan.legs[0].stops[0].id,origin);
          assert.equal(plan.legs.at(-1).stops.at(-1).id,destination);
          for(const [index,leg] of plan.legs.entries()) {
            assert.ok(leg.stops.every(stop=>Number.isFinite(stop.latitude)&&Number.isFinite(stop.longitude)));
            if(index>0) assert.equal(leg.boardId,plan.legs[index-1].alightId);
          }
        }
      }
    });

    await t.test('every active service has an end-to-end result with coherent times and fares',async()=>{
      const {rows:lines}=await db.query(
        'SELECT r.code,array_agg(rs.stop_id ORDER BY rs.position) AS stops' +
        ' FROM routes r JOIN route_stops rs ON rs.route_id=r.id WHERE r.active GROUP BY r.id ORDER BY r.code'
      );
      assert.equal(lines.length,37);
      for(const {code,stops} of lines) {
        const plans=(await search(stops[0],stops.at(-1),'fastest',200,'2030-01-01T12:50:00Z')).journeys;
        assert.ok(plans.length, code);
        for(const plan of plans) {
          assert.equal(plan.durationMinutes,plan.rideMinutes+plan.transferWaitMinutes,code);
          assert.equal(plan.originId,stops[0],code);
          assert.equal(plan.destinationId,stops.at(-1),code);
          for(const [index,leg] of plan.legs.entries()) {
            if(index===0) continue;
            const previous=plan.legs[index-1];
            const wait=(Date.parse(leg.departureAt)-Date.parse(previous.arrivalAt))/60000;
            assert.equal(previous.alightId,leg.boardId,code);
            assert.ok(wait>=3 && wait<=45,code+' transfer wait '+wait);
          }
          const known=plan.legs.every(leg=>leg.farePaisa!==null);
          assert.equal(plan.totalFarePaisa,known?plan.legs.reduce((sum,leg)=>sum+leg.farePaisa,0):null,code);
        }
      }
    });

    await t.test('route input rejects missing, unknown and identical endpoints',async()=>{
      await search(1,1,'fastest',400);
      await search(1,999,'fastest',404);
      await call('/journeys/search',{token,method:'POST',body:{destinationId:2},status:400});
      await call('/journeys/search',{token,method:'POST',body:{originId:1},status:400});
      await call('/journeys/search',{token,method:'POST',body:{originId:'x',destinationId:1},status:400});
    });

    await t.test('budget input edge cases and results tied to selected fare',async()=>{
      for(const invalid of ['', '0', '-8', 'word', '1.000', '1000000.01', '20000000', null]) await budget(invalid,1,2,400);
      assert.deepEqual((await budget('119.99')).affordable,[]);
      const exact=await budget('120.00');
      assert.equal(exact.minimumPaisa,12000);
      assert.ok(exact.affordable.every(plan=>plan.totalFarePaisa===12000 && plan.remainingPaisa===0));
      const above=await budget('200.50');
      const express=above.affordable.find(plan=>plan.legs.some(leg=>leg.code==='MM-03') && plan.transfers===0);
      assert.equal(express.remainingPaisa,2050);
      assert.equal((await call('/journeys/'+express.id,{token})).totalFarePaisa,18000);
      const max=await budget('1000000',1,5);
      assert.ok(max.alternatives.some(plan=>plan.totalFarePaisa===null && plan.remainingPaisa===null));
      assert.ok(max.affordable.every(plan=>plan.totalFarePaisa!==null));
      assert.deepEqual((await budget('200',unserved.id,2)).affordable,[]);
    });

    await t.test('assistant intent, schedules, wording, budget and error paths',async()=>{
      const clock=await assistant('  HOW do I GET to Ghanta Ghar?  ');
      assert.equal(clock.journey.destinationId,2);
      const gts=await assistant('What is the fastest way to GTS?');
      assert.equal(gts.journey.destinationId,3);
      const cheapest=await assistant('What is the cheapest route to FAST Campus?',2);
      assert.equal(cheapest.journey.destinationId,1);
      const departure=await assistant('When is the next bus to GTS?');
      assert.match(departure.message,/Board .+ at .*:/);
      const fare=await assistant('What does it cost to reach Railway Station?');
      assert.match(fare.message,/fare/i);
      assert.equal((await assistant('Can I travel to D Ground with PKR 150?')).code,'NO_AFFORDABLE');
      const help=await assistant('Can I travel to D Ground with PKR 300?');
      assert.equal(help.journey.destinationId,4);
      assert.equal((await assistant('Get to Clock Tower or GTS')).code,'AMBIGUOUS_STOP');
      assert.equal((await assistant('How do I get to Mercury?')).code,'DESTINATION_NOT_FOUND');
      assert.equal((await assistant('What is your favorite food?')).code,'UNSUPPORTED');
      const noOrigin=await call('/assistant',{token,method:'POST',body:{question:'Bus to Clock Tower'}});
      assert.equal(noOrigin.code,'ORIGIN_REQUIRED');
      assert.equal((await assistant('How do I get to Clock Tower?',unserved.id)).code,'NO_JOURNEY');
      assert.equal((await assistant('Can I get to Clock Tower with PKR 10?')).code,'NO_AFFORDABLE');
      await assistant(' ',1,400);
    });

    await t.test('saved exact journey and Undo remain account scoped across sessions',async()=>{
      const save = (credential,status=201) => call('/saved/'+direct.id,{method:'PUT',token:credential,status});
      assert.equal((await save(token)).created,true);
      assert.equal((await save(token,200)).created,false);
      const reopened=await login('passenger1');
      assert.equal((await call('/saved',{token:reopened.token})).saved[0].id,direct.id);
      assert.deepEqual((await call('/saved',{token:other.token})).saved,[]);
      await call('/saved/'+direct.id,{method:'DELETE',token,status:204});
      assert.deepEqual((await call('/saved',{token})).saved,[]);
      await save(reopened.token);
      assert.equal((await call('/saved',{token})).saved[0].id,direct.id);
    });

    await t.test('preferences and notification mutations and read isolation',async()=>{
      await call('/preferences',{method:'PATCH',token,body:{routePreference:'cheapest',notifications:false}});
      assert.equal((await call('/preferences',{token})).routePreference,'cheapest');
      assert.equal((await call('/preferences',{token:other.token})).routePreference,'fastest');
      const {rows:[alert]}=await db.query("INSERT INTO notifications(user_id,title,message) VALUES($1,'Added alert','Test record') RETURNING id",[passenger.user.id]);
      assert.ok((await call('/notifications',{token})).notifications.some(row=>row.id===alert.id));
      await call('/notifications/'+alert.id,{method:'PATCH',token:other.token,status:404});
      await call('/notifications/'+alert.id,{method:'PATCH',token,status:204});
      await call('/notifications/read-all',{method:'POST',token,status:204});
      assert.equal((await call('/notifications',{token})).unread,0);
    });

    await t.test('new database route, schedule and fare changes surface without source edits',async()=>{
      const data={code:'TEST-CONNECT',name:'Test Connection',active:true,farePaisa:12345,
        stops:[{stopId:unserved.id,offsetMinutes:0},{stopId:2,offsetMinutes:44}],departures:[480]};
      const created=await call('/admin/routes',{method:'POST',body:data,token:admin.token,status:201});
      const next=(await search(unserved.id,2)).journeys[0];
      assert.equal(next.legs[0].routeId,created.id);
      assert.equal(next.durationMinutes,44);
      assert.equal(next.departureAt,'2030-01-01T03:00:00.000Z');
      assert.equal((await budget('123.44',unserved.id,2)).affordable.length,0);
      await db.query('UPDATE fares SET amount_paisa=8900 WHERE route_id=$1',[created.id]);
      await db.query('UPDATE schedules SET departure_minute=510 WHERE route_id=$1',[created.id]);
      const updated=(await budget('90',unserved.id,2)).affordable[0];
      assert.equal(updated.remainingPaisa,100);
      assert.equal((await call('/journeys/'+updated.id,{token})).legs[0].farePaisa,8900);
      assert.equal(updated.departureAt,'2030-01-01T03:30:00.000Z');
      await call('/admin/routes/'+created.id,{method:'PUT',token:admin.token,body:{...data,active:false}});
      assert.deepEqual((await search(unserved.id,2)).journeys,[]);
      await call('/admin/routes/'+created.id,{method:'DELETE',token:admin.token,status:409});
      const disposable=await call('/admin/routes',{method:'POST',token:admin.token,body:{...data,code:'TEST-DELETE'},status:201});
      await call('/admin/routes/'+disposable.id,{method:'DELETE',token:admin.token,status:204});
    });

    await t.test('driver assignment, position update, tracking and completion are persisted',async()=>{
      const trip=(await call('/driver/trips',{token:driver.token})).trips[0];
      await call('/driver/trips/'+trip.id+'/start',{method:'POST',token:secondDriver.token,status:404});
      const path='/driver/trips/'+trip.id;
      await call(path+'/end',{method:'POST',token:driver.token,status:409});
      assert.equal((await call(path+'/start',{method:'POST',token:driver.token})).status,'active');
      await call(path+'/start',{method:'POST',token:driver.token,status:409});
      const track=()=>call('/tracking?tripId='+trip.id,{token});
      const first=(await track()).buses[0];
      assert.equal(first.routeId,trip.routeId);
      await call(path+'/position',{method:'POST',token:driver.token});
      const second=(await track()).buses[0];
      assert.notEqual(second.latitude,first.latitude);
      await call(path+'/end',{method:'POST',token:driver.token});
      assert.deepEqual((await track()).buses,[]);
      assert.equal((await db.query('SELECT count(*)::int AS count FROM bus_positions WHERE trip_id=$1',[trip.id])).rows[0].count,2);
    });

    await t.test('database outage produces error and health recovers',async()=>{
      let healthy=true;
      const recovering={query:(...args)=>{
        if(!healthy) throw Object.assign(new Error('disconnected'),{code:'ECONNREFUSED'});
        return db.query(...args);
      }};
      const server=createApp(recovering,{secret,sessionHours:1}).listen(0,'127.0.0.1');
      try {
        await once(server,'listening');
        const health='http://127.0.0.1:'+server.address().port+'/api/health';
        healthy=false;
        assert.equal((await fetch(health)).status,503);
        healthy=true;
        assert.equal((await fetch(health)).status,200);
      } finally { await new Promise(resolve=>server.close(resolve)); }
    });
  } finally {
    if (httpServer) await new Promise(resolve=>httpServer.close(resolve));
    await db.end();
    await adminDb.query('DROP DATABASE ' + dbName);
    await adminDb.end();
  }
});
