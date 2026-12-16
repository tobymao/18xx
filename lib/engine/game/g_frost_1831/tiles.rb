# frozen_string_literal: true

module Engine
  module Game
    module GFrost1831
      module Tiles
        # rubocop:disable Layout/LineLength
        TILES = {
          '7' => 5,
          '8' => 10,
          '9' => 10,

          '3' => 1,
          '4' => 1,
          '58' => 3,

          '5' => 2,
          '57' => 3,
          '6' => 4,

          'O1' => {
            'count' => 2,
            'color' => 'yellow',
            'code' => 'city=revenue:20;city=revenue:20;path=a:0,b:_0;path=a:2,b:_0;path=a:1,b:_1;path=a:3,b:_1;label=OO',
          },
          '404' => {
            'count' => 2,
            'color' => 'yellow',
            'code' => 'city=revenue:20;city=revenue:20;path=a:1,b:_0;path=a:3,b:_0;path=a:0,b:_1;path=a:4,b:_1;label=OO',
          },

          '23' => 3,
          '24' => 3,
          '25' => 2,
          '26' => 1,
          '27' => 1,
          '28' => 1,
          '29' => 1,
          '16' => 1,
          '17' => 1,
          '18' => 1,
          '19' => 1,
          '20' => 1,
          '21' => 1,
          '22' => 1,

          '141' => 1,
          '142' => 1,

          '14' => 4,
          '15' => 2,
          '619' => 3,

          '215' => {
            'count' => 2,
            'color' => 'green',
            'code' => 'city=revenue:30;city=revenue:30;path=a:1,b:_0;path=a:3,b:_0;path=a:0,b:_1;path=a:4,b:_1;label=OO',
          },
          'O2' => {
            'count' => 2,
            'color' => 'green',
            'code' => 'city=revenue:30;city=revenue:30;path=a:0,b:_0;path=a:2,b:_0;path=a:1,b:_1;path=a:3,b:_1;label=OO',
          },

          'NL11' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'city=revenue:50,slots:2;city=revenue:50;path=a:0,b:_0;path=a:3,b:_0;path=a:5,b:_0;path=a:1,b:_1;label=NL;upgrade=cost:50',
          },
          'NL12' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'city=revenue:50,slots:2;city=revenue:50;path=a:0,b:_0;path=a:1,b:_0;path=a:3,b:_0;path=a:5,b:_1;label=NL;upgrade=cost:50',
          },
          'NL13' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'city=revenue:50,slots:2;city=revenue:50;path=a:3,b:_0;path=a:4,b:_0;path=a:5,b:_0;path=a:1,b:_1;label=NL;upgrade=cost:50',
          },
          'GJ1' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'city=revenue:40,slots:2;path=a:0,b:_0;path=a:2,b:_0;path=a:5,b:_0;label=GJ;upgrade=cost:50',
          },

          '39' => 1,
          '40' => 1,
          '41' => 2,
          '42' => 2,
          '43' => 1,
          '44' => 1,
          '45' => 1,
          '46' => 1,
          '47' => 1,

          '145' => 1,

          '611' => 4,

          '218' => {
            'count' => 3,
            'color' => 'brown',
            'code' => 'city=revenue:40,slots:2;path=a:0,b:_0;path=a:1,b:_0;path=a:3,b:_0;path=a:4,b:_0',
          },

          'X7' => {
            'count' => 2,
            'color' => 'brown',
            'code' => 'city=revenue:50,slots:2;path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;label=OO',
          },

          'NL2' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'city=revenue:70,slots:3;path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;label=NL;upgrade=cost:50',
          },
          'GJ2' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'city=revenue:60,slots:2;path=a:0,b:_0;path=a:1,b:_0;path=a:3,b:_0;path=a:4,b:_0;label=GJ;upgrade=cost:50',
          },
          '246' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'city=revenue:60,slots:2;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;label=FT',
          },

          '915' => {
            'count' => 2,
            'color' => 'gray',
            'code' => 'city=revenue:50,slots:3;path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0',
          },

          'NL3' => {
            'count' => 1,
            'color' => 'gray',
            'code' => 'city=revenue:80,slots:4;path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;label=NL',
          },
          'GJ3' => {
            'count' => 1,
            'color' => 'gray',
            'code' => 'city=revenue:70,slots:2;path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;path=a:5,b:_0;label=GJ',
          },
        }.freeze
        # rubocop:enable Layout/LineLength
      end
    end
  end
end
