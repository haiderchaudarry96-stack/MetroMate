-- Upgrade untouched demo departures in place so scheduled trip references stay valid.
CREATE TEMP TABLE coordinated_demo_routes ON COMMIT DROP AS
WITH offsets(code, name, delay_minutes) AS (
  VALUES ('MM-01', 'Campus Shuttle', 0),
         ('MM-02', 'Green City Bus', 35),
         ('MM-03', 'Campus Express', 0),
         ('MM-04', 'Canal Connector', 20),
         ('MM-05', 'City Loop East', 75),
         ('MM-06', 'D Ground Return', 110),
         ('MM-07', 'Station Express', 65),
         ('MM-08', 'Campus Return', 40),
         ('MM-09', 'City Green Return', 0)
)
SELECT r.id, o.delay_minutes
FROM routes r
JOIN offsets o ON o.code = r.code AND o.name = r.name
WHERE (SELECT array_agg(s.departure_minute ORDER BY s.departure_minute)
       FROM schedules s WHERE s.route_id = r.id) = ARRAY[360, 660, 960, 1260];

UPDATE schedules s
SET departure_minute = s.departure_minute + r.delay_minutes
FROM coordinated_demo_routes r
WHERE s.route_id = r.id AND r.delay_minutes <> 0;

INSERT INTO schedules (route_id, departure_minute)
SELECT r.id, additional.minute + r.delay_minutes
FROM coordinated_demo_routes r
CROSS JOIN (VALUES (480), (780), (1080), (1170)) AS additional(minute);
