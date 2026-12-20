import 'dart:math';

import 'models.dart';

const Map<String, Waypoint> kPlaces = {
  'Medchal': Waypoint(name: 'Medchal', lat: 17.629, lng: 78.481),
  'Kompally': Waypoint(name: 'Kompally', lat: 17.540, lng: 78.487),
  'Miyapur': Waypoint(name: 'Miyapur', lat: 17.497, lng: 78.358),
  'JNTU': Waypoint(name: 'JNTU', lat: 17.494, lng: 78.391),
  'Kukatpally': Waypoint(name: 'Kukatpally', lat: 17.485, lng: 78.411),
  'Kondapur': Waypoint(name: 'Kondapur', lat: 17.460, lng: 78.364),
  'Hitech City': Waypoint(name: 'Hitech City', lat: 17.4435, lng: 78.3772),
  'Madhapur': Waypoint(name: 'Madhapur', lat: 17.4483, lng: 78.3915),
  'Gachibowli': Waypoint(name: 'Gachibowli', lat: 17.4401, lng: 78.3489),
  'Financial District':
      Waypoint(name: 'Financial District', lat: 17.415, lng: 78.340),
  'Jubilee Hills': Waypoint(name: 'Jubilee Hills', lat: 17.4325, lng: 78.407),
  'Banjara Hills': Waypoint(name: 'Banjara Hills', lat: 17.4156, lng: 78.4347),
  'Ameerpet': Waypoint(name: 'Ameerpet', lat: 17.4375, lng: 78.4483),
  'Begumpet': Waypoint(name: 'Begumpet', lat: 17.444, lng: 78.467),
  'Secunderabad': Waypoint(name: 'Secunderabad', lat: 17.4399, lng: 78.4983),
  'Tarnaka': Waypoint(name: 'Tarnaka', lat: 17.4286, lng: 78.5296),
  'Uppal': Waypoint(name: 'Uppal', lat: 17.4058, lng: 78.5591),
  'LB Nagar': Waypoint(name: 'LB Nagar', lat: 17.3457, lng: 78.5522),
  'Charminar': Waypoint(name: 'Charminar', lat: 17.3616, lng: 78.4747),
  'Mehdipatnam': Waypoint(name: 'Mehdipatnam', lat: 17.395, lng: 78.44),
};

const List<List<String>> kCorridors = [
  ['Miyapur', 'Kondapur', 'Gachibowli', 'Financial District'],
  [
    'Miyapur',
    'JNTU',
    'Hitech City',
    'Madhapur',
    'Jubilee Hills',
    'Banjara Hills',
  ],
  [
    'Kukatpally',
    'Madhapur',
    'Hitech City',
    'Gachibowli',
    'Financial District',
  ],
  ['Medchal', 'Kompally', 'Secunderabad', 'Begumpet', 'Ameerpet', 'Madhapur'],
  [
    'Uppal',
    'Tarnaka',
    'Secunderabad',
    'Begumpet',
    'Ameerpet',
    'Madhapur',
    'Hitech City',
    'Gachibowli',
  ],
  [
    'LB Nagar',
    'Charminar',
    'Mehdipatnam',
    'Jubilee Hills',
    'Hitech City',
    'Gachibowli',
    'Financial District',
  ],
];

const List<({String name, bool isWoman})> _driverProfiles = [
  (name: 'Ravi Kumar', isWoman: false),
  (name: 'Sneha Reddy', isWoman: true),
  (name: 'Arjun Nair', isWoman: false),
  (name: 'Priya Sharma', isWoman: true),
  (name: 'Karthik Rao', isWoman: false),
  (name: 'Ananya Verma', isWoman: true),
  (name: 'Vikram Joshi', isWoman: false),
  (name: 'Divya Menon', isWoman: true),
  (name: 'Suresh Babu', isWoman: false),
  (name: 'Meera Iyer', isWoman: true),
  (name: 'Rahul Deshmukh', isWoman: false),
  (name: 'Kavya Gupta', isWoman: true),
  (name: 'Nikhil Patel', isWoman: false),
  (name: 'Pooja Kulkarni', isWoman: true),
  (name: 'Aditya Singh', isWoman: false),
  (name: 'Lakshmi Devi', isWoman: true),
  (name: 'Rohan Mehta', isWoman: false),
  (name: 'Swathi Naidu', isWoman: true),
  (name: 'Manoj Tiwari', isWoman: false),
  (name: 'Neha Agarwal', isWoman: true),
  (name: 'Siddharth Rao', isWoman: false),
  (name: 'Harika Varma', isWoman: true),
  (name: 'Deepak Chary', isWoman: false),
  (name: 'Keerthi Prasad', isWoman: true),
];

List<Driver> createSeedDrivers({int seed = 42}) {
  final rng = Random(seed);
  final drivers = <Driver>[];

  for (var i = 0; i < 24; i++) {
    final corridorIdx = i % kCorridors.length; // 4 drivers per corridor
    final corridorNames = kCorridors[corridorIdx];
    final slotInCorridor = i ~/ kCorridors.length; // 0..3

    // Ensure slot 0 covers the full corridor, slot 1 starts from the origin,
    // and slots 2-3 cover varied sub-routes of at least 3 waypoints.
    int startIdx;
    int endIdx;
    final minLen = min(3, corridorNames.length);
    if (slotInCorridor == 0) {
      startIdx = 0;
      endIdx = corridorNames.length - 1;
    } else if (slotInCorridor == 1) {
      startIdx = 0;
      final extra = corridorNames.length - minLen;
      endIdx = (minLen - 1) + (extra > 0 ? rng.nextInt(extra + 1) : 0);
    } else {
      final maxStart = corridorNames.length - minLen;
      startIdx = maxStart > 0 ? rng.nextInt(maxStart + 1) : 0;
      final minEnd = startIdx + minLen - 1;
      final extra = corridorNames.length - 1 - minEnd;
      endIdx = minEnd + (extra > 0 ? rng.nextInt(extra + 1) : 0);
    }

    final route = corridorNames
        .sublist(startIdx, endIdx + 1)
        .map((name) => kPlaces[name]!)
        .toList();

    final profile = _driverProfiles[i];
    final isCar = (slotInCorridor % 3 != 2) && (rng.nextDouble() < 0.8);
    final type = isCar ? 'car' : 'bike';
    final seats = isCar ? 1 + rng.nextInt(3) : 1; // car: 1-3, bike: 1
    // Spread departure times across 7:30 AM (450) to 9:50 AM (590)
    final departureMinutes = 455 + slotInCorridor * 25 + rng.nextInt(55);
    final ridesMwf = rng.nextDouble() < 0.30; // most Mon-Fri, some Mon/Wed/Fri
    final days = ridesMwf ? [0, 2, 4] : [0, 1, 2, 3, 4];
    final reliability = 62 + rng.nextInt(38); // 62..99
    final trips = 40 + rng.nextInt(401); // 40..440
    final verified = rng.nextDouble() < 0.65;

    drivers.add(
      Driver(
        id: 'drv_${(i + 1).toString().padLeft(2, '0')}',
        name: profile.name,
        type: type,
        corridorIndex: corridorIdx + 1,
        route: route,
        departureMinutes: departureMinutes,
        days: days,
        reliability: reliability,
        trips: trips,
        seats: seats,
        verified: verified,
        isWoman: profile.isWoman,
      ),
    );
  }

  return drivers;
}
