# frozen_string_literal: true

module Engine
  module Game
    module G1832
      module Map
        LAYOUT = :pointy

        LOCATION_NAMES = {
          'A7' => 'Louisville',
          'A21' => 'Richmond',
          'B2' => 'Kansas City',
          'B14' => 'West Virgina Coal Fields',
          'B18' => 'Lynchburg',
          'B24' => 'Norfolk',
          'C3' => 'Jackson',
          'C7' => 'Nashville',
          'C11' => 'Knoxville',
          'C17' => 'Winston Salem & Greensboro',
          'D4' => 'Corinth',
          'D8' => 'Chattanooga',
          'D16' => 'Charlotte',
          'D20' => 'Raleigh',
          'E17' => 'Columbia',
          'E21' => 'Wilmington',
          'F6' => 'Birmingham',
          'F10' => 'Atlanta',
          'F14' => 'Augusta',
          'G3' => 'Meridian',
          'G9' => 'Columbus',
          'G11' => 'Macon',
          'G17' => 'Charleston',
          'H6' => 'Montgomery',
          'H8' => 'Eufaula',
          'H16' => 'Savannah',
          'I3' => 'Mobile',
          'J2' => 'New Orleans',
          'J4' => 'Pensacola',
          'J10' => 'Tallahassee',
          'J12' => 'Valdosta',
          'J14' => 'Jacksonville',
          'L14' => 'Orlando',
          'M13' => 'Tampa',
          'M15' => 'Lakeland & Winter Haven',
          'N16' => 'Miami',
        }.freeze

        TILES = {
          # yellow
          '1' => 1,
          '2' => 1,
          '3' => {
            'count' => 3,
            'color' => 'yellow',
            'code' => 'town=revenue:10,to_city:1;path=a:0,b:_0;path=a:_0,b:1',
          },
          '4' => {
            'count' => 4,
            'color' => 'yellow',
            'code' => 'town=revenue:10,to_city:1;path=a:0,b:_0;path=a:_0,b:3',
          },
          '5' => 2,
          '6' => 2,
          '7' => 7,
          '8' => 20,
          '9' => 20,
          '55' => 1,
          '56' => 1,
          '57' => 5,
          '58' => {
            'count' => 4,
            'color' => 'yellow',
            'code' => 'town=revenue:10,to_city:1;path=a:0,b:_0;path=a:_0,b:2',
          },
          '69' => 1,
          # green
          '14' => 4,
          '15' => 4,
          '16' => 1,
          '17' => 1,
          '18' => 1,
          '19' => 1,
          '20' => 1,
          '23' => 4,
          '24' => 4,
          '25' => 1,
          '26' => 1,
          '27' => 1,
          '28' => 1,
          '29' => 1,
          '141' => 1,
          '142' => 1,
          '143' => 1,
          '144' => 1,
          '190' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'city=revenue:40,loc:2;city=revenue:40,loc:0;city=revenue:40,loc:4;'\
                      'path=a:3,b:_1;path=a:0,b:_1;path=a:5,b:_0;path=a:2,b:_0;'\
                      'path=a:4,b:_2;path=a:1,b:_2;label=A',
          },

          # brown
          '39' => 1,
          '40' => 1,
          '41' => 3,
          '42' => 3,
          '43' => 2,
          '44' => 1,
          '45' => 2,
          '46' => 2,
          '47' => 2,
          '63' => 4,
          '70' => 1,
          '145' => 1,
          '146' => 1,
          '147' => 1,
          '191' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'city=revenue:60,slots:4;path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;'\
                      'path=a:5,b:_0;label=A',
          },
          '193' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'city=revenue:40,slots:2;path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0;label=S',
          },
          '611' => {
            'count' => 2,
            'color' => 'brown',
            'code' => 'city=revenue:40,slots:2;path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;label=Y',
          },
        }.freeze

        HEXES = {
          white: {
            %w[B6 B8 B20 B22 C5 C19 C21 C23 D2 D14 D18 D22 E3 E5 E15 E19 F2 F4 F12 F16 F18 G5 G7 G13 H2 H4 H10 H12 H14 I5 I7 I9
               I11 I13 J8 K13] => '',
            %w[C7 D16 D20 F6] => 'city=revenue:0',
            %w[B18 E17 G3 H8 J12] => 'town=revenue:0',
            %w[M15 C17] => 'town=revenue:0;town=revenue:0',
            %w[H6 G9 G11 L14] => 'town=revenue:0,boom:1',
            %w[D6 E7 E9 F8] => 'upgrade=cost:40,terrain:mountain',
            %w[B10 B12 C9 D10 E11] => 'upgrade=cost:60,terrain:mountain',
            %w[B16 C15] => 'upgrade=cost:70,terrain:mountain',
            %w[D12 C13] => 'upgrade=cost:80,terrain:mountain',
            %w[B4 E13 K15 L16] => 'upgrade=cost:40,terrain:water',
            %w[G15 I15 N14] => 'upgrade=cost:60,terrain:water',
            %w[E23 F20 G19 J6 K9 K11 L12 N12] => 'upgrade=cost:80,terrain:water',
            %w[D4 C3] => 'town=revenue:0;upgrade=cost:40,terrain:water',
            ['C11'] => 'city=revenue:0;upgrade=cost:60,terrain:water',
            %w[D8 F14] => 'town=revenue:0,boom:1;upgrade=cost:40,terrain:water',
            ['E21'] => 'town=revenue:0;icon=image:port,sticky:1,loc:0.5',
            ['G17'] => 'city=revenue:0;upgrade=cost:60,terrain:water;icon=image:port,sticky:1,loc:0.5;future_label=label:Y,'\
                       'color:brown',
            ['H16'] => 'city=revenue:0;upgrade=cost:60,terrain:water;icon=image:port,sticky:1,loc:0.5;future_label=label:S,'\
                       'color:brown',
            %w[I3 J10] => 'city=revenue:0;icon=image:port,sticky:1,loc:0.5',
            ['J14'] => 'city=revenue:0;icon=image:port,sticky:1,loc:0.5;future_label=label:Y,color:brown',
            ['J4'] => 'town=revenue:0;upgrade=cost:80,terrain:water;icon=image:port,sticky:1,loc:0.5',
            ['M13'] => 'city=revenue:0;upgrade=cost:40,terrain:water;icon=image:port,sticky:1,loc:0.5',
          },
          red: {
            %w[A7 A21] => 'offboard=revenue:yellow_30|brown_50;path=a:5,b:_0;path=a:0,b:_0',
            ['B2'] => 'offboard=revenue:yellow_30|brown_50|gray_60;path=a:5,b:_0;path=a:4,b:_0',
            ['N16'] => 'offboard=revenue:yellow_20|brown_30|gray_50;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0;'\
                       'icon=image:port,sticky:1,loc:0.5;icon=image:1832/FECR_key_west,loc:2.5',
          },
          yellow: {
            ['F10'] => 'city=revenue:20;city=revenue:20;city=revenue:20;path=a:4,b:_0;path=a:0,b:_1;path=a:2,b:_2;label=A;',
          },
          gray: {
            ['B14'] => 'town=revenue:yellow_40|brown_60;path=a:0,b:_0;path=a:1,b:_0;path=a:4,b:_0;path=a:5,b:_0',
            ['I1'] => 'path=a:4,b:5',
            ['B24'] => 'city=revenue:yellow_20|brown_40|gray_50;path=a:1,b:_0;path=a:0,b:_0;icon=image:port,sticky:1,loc:0.5',
            ['J2'] => 'city=revenue:yellow_20|brown_30|gray_50;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;'\
                      'icon=image:port,sticky:1,loc:0.5',
            ['M17'] => 'path=a:2,b:0',
          },
        }.freeze
      end
    end
  end
end
