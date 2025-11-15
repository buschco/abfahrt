import fs from "node:fs";
import csv from "csv-parser";
import { performance } from "node:perf_hooks";

function keyBy(items, getKey) {
  const result = {};

  items.forEach((item) => {
    const key = getKey(item);
    result[key] = item;
  });

  return result;
}

const vagStops = keyBy(
  JSON.parse(fs.readFileSync("./vgn/vag-stops.json").toString()).Haltestellen,
  (stop) => stop.VGNKennung.toString(),
);

const stops = await loadCSV("./vgn/stops.txt");
const stopTimes = await loadCSV("./vgn/stop_times.txt");
const trips = await loadCSV("./vgn/trips.txt");
const routes = await loadCSV("./vgn/routes.txt");

function loadCSV(filename) {
  return new Promise((resolve) => {
    const results = [];
    fs.createReadStream(filename, { encoding: "utf-8" })
      .pipe(
        csv({
          mapHeaders: ({ header }) => header.trim(),
        }),
      )
      .on("data", (data) => results.push(data))
      .on("end", () => resolve(results));
  });
}

let validStops = {};

stops.forEach((stop) => {
  const id = stop.stop_id;

  if (stop.parent_station.length > 0) {
    validStops[stop.parent_station] = {
      ...validStops[stop.parent_station],
      childStops: [...(validStops[stop.parent_station]?.childStops ?? []), id],
    };
  } else {
    validStops[id] = {
      id,
      ...validStops[id],
      ...stop,
    };
  }
});

const stopNameToId = {};
const duplicateStops = {};

Object.values(validStops).forEach((stop) => {
  if (stopNameToId[stop.stop_name] != null) {
    duplicateStops[stop.id] = stop.stop_name;
  } else {
    stopNameToId[stop.stop_name] = stop.id;
  }
});

console.log(`merging ${Object.keys(duplicateStops).length} stops`);

Object.values(validStops).forEach((stop) => {
  if (duplicateStops[stop.id] == null) return;

  const parentId = validStops[stopNameToId[stop.stop_name]].id;

  validStops[parentId] = {
    ...validStops[parentId],
    childStops: [...(validStops[parentId]?.childStops ?? []), stop.id],
  };

  delete validStops[stop.id];
});

const tripsByStopId = {};

let start = performance.now();

stopTimes.forEach((stopTime) => {
  tripsByStopId[stopTime.stop_id] = [
    ...(tripsByStopId[stopTime.stop_id] ?? []),
    stopTime["trip_id"],
  ];
});

console.log(`grouped stopTimes  in ${Math.round(performance.now() - start)}ms`);

start = performance.now();

const tripsById = {};

start = performance.now();

trips.forEach((trip) => {
  tripsById[trip.trip_id] = [...(tripsById[trip.trip_id] ?? []), trip];
});

console.log(`grouped trips in ${Math.round(performance.now() - start)}ms`);

let missing = [];
let found = [];
let foundMultipleTimes = [];

validStops = Object.values(validStops)
  .map((stop) => {
    //stop times
    // trip_id: '1.T0.1-1-j25-1.128.H',
    // arrival_time: '05:46:00',
    // departure_time: '05:46:00',
    // stop_id: 'de:09574:7870:1:1',
    // stop_sequence: '4',
    // stop_headsign: '',
    // pickup_type: '0',
    // drop_off_type: '0'

    // stop -> stoptime -> trip -> route ->

    const [, , vagId] = stop.stop_id.split(":");

    if (vagStops[vagId] == null) {
      missing.push(stop.stop_id);
      return;
    } else {
      if (found.includes(stop.stop_id)) {
        foundMultipleTimes.push(stop.stop_id);
      } else {
        found.push(stop.stop_id);
      }
    }

    const tripsForThisStation = [
      ...(tripsByStopId[stop.id] ?? []),
      ...(stop.childStops?.flatMap((stopId) => tripsByStopId[stopId] ?? []) ??
        []),
    ];

    const routesForThisStation = [];

    tripsForThisStation.forEach((tripId) => {
      // trips
      // 'route_id': '11-1-j25-1',
      // service_id: 'T3#3',
      // trip_id: '10.T3.11-1-j25-1.1.H',
      // trip_headsign: 'Nürnberg Langwasser Süd',
      // direction_id: '0',
      // block_id: ''
      const trips = tripsById[tripId] ?? [];

      // routes
      // 'route_id': '11-2-j25-10',
      // agency_id: '',
      // route_short_name: 'U2',
      // route_long_name: 'Röthenbach - Rothenburger Str. - Plärrer - Hauptbahnhof - Flughafen',
      // route_desc: 'U-Bahn',
      // route_type: '1'

      trips.forEach((trip) => {
        const routeId = trip.route_id;
        if (routesForThisStation.includes(routeId)) return;
        routesForThisStation.push(routeId);
      });
    });

    return {
      ...stop,
      vagId,
      routes: routesForThisStation
        .map((routeId) => routes.find((r) => routeId === r["route_id"]))
        .filter(Boolean),
    };
  })
  .filter(Boolean);

console.log(
  `got ${validStops.reduce(
    (sum, stop) => (stop.routes?.length ?? 0) + sum,
    0,
  )} routes on ${validStops.length} stops`,
);

console.log(`${missing.length}/${validStops.length} VAG/VGN`);
console.log(`VGN -> VAG ${found.length}`);
console.log(`${foundMultipleTimes.length} might be duplicates in VGN`);

fs.writeFileSync(
  "vgn-static.json",
  JSON.stringify(
    validStops.sort((a, b) => a.stop_name.localeCompare(b.stop_name)),
    undefined,
    2,
  ),
);

process.exit(0);
