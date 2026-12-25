// Made by tools/signs.py: the rows of art/signs.webp, and how much of its row each fills.
export enum Sign { none = -1, home = 0, stamford = 1, harding = 2, shed = 3, etihad = 4, moon = 5, anfield = 6, kop = 7, alone = 8, trafford = 9, united = 10, stretford = 11, emirates = 12, arsenal = 13, clockEnd = 14, chelsea = 15, city = 16, liverpool = 17, arrivals = 18, police = 19, welcome = 20, blues = 21, gunners = 22, glory = 23 }
export const kSignSpan: StaticArray<f32> = [0.4463, 0.6677, 0.9480, 0.5156, 0.5959, 0.4192, 0.3018, 0.3047, 0.9675, 0.5393, 0.7573, 0.5796, 0.6829, 0.3250, 0.3979, 0.3171, 0.6541, 0.3928, 0.3450, 0.2524, 0.3547, 0.6616, 0.8516, 0.4829];
export const kSignRatio: f32 = 16; // width to height of a full row
