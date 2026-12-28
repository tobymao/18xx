# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      module Entities
        MINOR_POWERS = {
          'A' => ['On merger, the bank pays the', 'major its share value in cash.'],
          'B' => ['Upgrades of tiles without a city', 'cost only 1 tile point.'],
          'C' => ['Each OR, may operate first or last', 'within its operating group.'],
          'D' => [
            'Token any city, even unreachable,',
            'except a metropolis or red zone.',
            'That city pays its trains £20 more.',
            'Phase 5: place a new £40 token.',
          ],
          'E' => [
            'Blue (water) terrain: 33% off,',
            'or 50% with a 20% zone discount.',
            '+1 tile point/OR: yellow on blue.',
          ],
          'F' => [
            'Green (mountain/hill): 33% off,',
            'or 50% with a 20% zone discount.',
            '+1 tile point/OR: yellow on green.',
          ],
          'G' => ['+2 tile points every OR.'],
          'H' => ['Each OR, ignore 1 sea zone for', 'city limits (2 in Phases 7-8).'],
          'J' => ['10% off trains and Pullmans.'],
          'K' => ['Mail Contract: each OR, treasury', 'gets £20/40/50/60 in phases', '2/3-4/5-6/7-8.'],
          'L' => ['One train gets +1 city, +1 town.'],
          'M' => ['Free Pullman when Phase 4 starts.', '£15 for each Pullman it sells.'],
        }.freeze

        MINOR_PRIVATE_DESCS = MINOR_POWERS.to_h do |sym, lines|
          [sym, "Exchange in a Stock Round to float Minor #{sym}.\n#{lines.join(' ')}"]
        end.freeze

        MINOR_ABILITIES = MINOR_POWERS.transform_values do |lines|
          lines.map { |line| { type: 'description', description: line } }
        end.freeze

        COMPANIES = [
          # -----------------------------------------------------------------------
          # Row 1 — £20 privates (no special abilities)
          # -----------------------------------------------------------------------
          {
            name: 'Robert Stephenson and Company',
            sym: 'RSC',
            value: 20,
            revenue: 5,
            desc: 'No special abilities. No markers or tokens.',
            auction_row: 1,
          },
          {
            name: 'Ponts et Chaussees',
            sym: 'PeC',
            value: 20,
            revenue: 5,
            desc: 'No special abilities. No markers or tokens.',
            auction_row: 1,
          },
          # -----------------------------------------------------------------------
          # Row 2 — £40 privates
          # -----------------------------------------------------------------------
          {
            name: 'Wien Südbahnhof',
            sym: 'WS',
            value: 40,
            revenue: 10,
            desc: 'During any RR\'s Place Token step, the owner may place one station token from any '\
                  'controlled RR on the map for free (sea-zone crossing costs still apply). '\
                  'If also owning the White Cliffs Ferry, this private may pay for that token\'s placement cost. '\
                  'The private is removed from the game when it is used.',
            abilities: [
              {
                type: 'token',
                owner_type: 'player',
                when: 'owning_player_token',
                hexes: [],
                from_owner: true,
                connected: true,
                discount: 1,
                count: 1,
                closed_when_used_up: true,
                special_only: true,
              },
            ],
            auction_row: 2,
          },
          {
            name: 'Barclay, Bevan, Barclay and Tritton',
            sym: 'BBBT',
            value: 40,
            revenue: 10,
            desc: 'Exercise one of three abilities, once. '\
                  '(1) On your own stock action in any SR, or during a controlled RR\'s OR, re-set the par value of '\
                  'one regional or major you own that has a par marker, to another valid par value for its type '\
                  '(a major\'s share value does not move). '\
                  '(2) At any time during a SR, reserve one treasury share of a RR you are president of: '\
                  'no one else may buy it. Once it is the last share in that treasury, you may buy it or '\
                  'receive it for merging in a minor you own. '\
                  'For a regional both secondary shares must still be in its treasury. '\
                  '(3) At any time during a SR, choose one RR: its share value cannot move DOWN for the rest of '\
                  'that SR. The private is removed from the game after (1), when the share reserved with (2) '\
                  'leaves the treasury, or when the SR of (3) ends.',
            abilities: [
              {
                type: 'choose_ability',
                owner_type: 'player',
                when: 'owning_player_or_turn',
                count: 1,
              },
            ],
            auction_row: 2,
          },
          # -----------------------------------------------------------------------
          # Row 3 — £60 privates
          # -----------------------------------------------------------------------
          {
            name: 'Star Harbor Trading Company',
            sym: 'SHTC',
            value: 60,
            revenue: 15,
            desc: 'One marker and one token. During a controlled RR\'s Place Token step, place the token in any '\
                  'non-Metropolis port city at no cost (does not consume a token position). '\
                  'The owning RR may use this city as a private or public port for sea crossings. '\
                  'The owning RR\'s trains do not count this city toward their city limit or collect revenue there, '\
                  'and other RRs\' tokens in the city do not block them. '\
                  'The token city need not be reachable but may not serve as the sole token on a route. '\
                  'It may be used to lay track but not to place further tokens. '\
                  'The private is removed from the game when the token is placed.',
            abilities: [
              {
                type: 'token',
                owner_type: 'player',
                when: 'owning_player_token',
                hexes: [],
                extra_slot: true,
                connected: false,
                count: 1,
                special_only: true,
                price: 0,
              },
            ],
            auction_row: 3,
          },
          {
            name: 'Central Circle Transport Corporation',
            sym: 'CCTC',
            value: 60,
            revenue: 15,
            desc: 'One marker and one token. During a controlled RR\'s Place Token step, place the token in any '\
                  'non-Metropolis non-port city at no cost (does not consume a token position). '\
                  'The owning RR\'s trains do not count this city toward their city limit or collect revenue there, '\
                  'and other RRs\' tokens in the city do not block them. '\
                  'The token city need not be reachable but may not serve as the sole token on a route. '\
                  'It may be used to lay track but not to place further tokens. '\
                  'The private is removed from the game when the token is placed.',
            abilities: [
              {
                type: 'token',
                owner_type: 'player',
                when: 'owning_player_token',
                hexes: [],
                extra_slot: true,
                connected: false,
                count: 1,
                special_only: true,
                price: 0,
              },
            ],
            auction_row: 3,
          },
          {
            name: 'White Cliffs Ferry',
            sym: 'WCF',
            value: 60,
            revenue: 15,
            desc: 'From Train Phase 5, during the Place Token step of a RR they control, the owner may place one of that '\
                  'RR\'s station tokens in an extra token position in Lille, paid from the RR\'s treasury '\
                  '(Wien Südbahnhof may pay for it) and with no connection to Lille needed. This uses the RR\'s '\
                  'Place Token step, and the private is removed from the game. '\
                  'Until then the ferry through Lille stays open to every RR '\
                  'even when Lille is full; afterwards only RRs with a token in Lille (or the Central Circle '\
                  'token) may take the ferry to London or pass through Lille from London. If a national\'s '\
                  'formation removes the token, the ferry through Lille is open to every RR again. See §11.2.2 and '\
                  '§14.7.',
            abilities: [
              {
                type: 'token',
                owner_type: 'player',
                when: 'owning_player_token',
                after_phase: '4',
                hexes: ['N31'],
                extra_slot: true,
                from_owner: true,
                connected: false,
                count: 1,
                closed_when_used_up: true,
                special_only: true,
                discount: 0,
              },
            ],
            auction_row: 3,
          },
          # -----------------------------------------------------------------------
          # Row 4 — £80 + £100 + £120 privates (HMLC, BBE, SML)
          # -----------------------------------------------------------------------
          {
            name: 'Hochberg Mining and Lumber Company',
            sym: 'HMLC',
            value: 80,
            revenue: 20,
            desc: 'One token. During a controlled RR\'s Track Lay step, place the token on any rough-terrain hex '\
                  'with a construction cost of at least £45. The hex may contain track or one town, which the token '\
                  'replaces, but not two towns, a city, a grand city or a metropolis. '\
                  'Turn the private face-down to indicate placement. Any RR controlled by the private\'s owner may '\
                  'count the token as a town when running a route through the hex, collecting £10 (Phase 2), '\
                  '£20 (Phase 3–4), £40 (Phase 5–6) or £60 (Phase 7–8).',
            abilities: [
              {
                type: 'assign_hexes',
                hexes: [],
                count: 1,
                when: 'owning_player_track',
                owner_type: 'player',
              },
            ],
            auction_row: 4,
          },
          {
            name: 'Brandt and Brandau, Engineers',
            sym: 'BBE',
            value: 100,
            revenue: 25,
            desc: 'Four tokens. Up to two tokens may be used per OR by the owner, across one or two controlled RRs, '\
                  'during their Track Lay step. Place a token on a rough-terrain hex and lay a yellow tile there '\
                  'at no terrain cost (tile points are still spent; the tile may be immediately upgraded). '\
                  'Only the owner\'s RRs may use track on hexes bearing these tokens. '\
                  'Turn the private face-down when the last token is placed; it is removed from the game '\
                  'when no tokens remain on the map. To remove a token, another RR must pay the printed terrain '\
                  'cost (shown on the tile), less any construction discounts, and expend one tile point '\
                  '(two for a metropolis), without placing track. '\
                  'Nationals skip the terrain cost but still expend tile points.',
            abilities: [
              {
                type: 'tile_lay',
                owner_type: 'player',
                when: 'owning_player_track',
                free: true,
                reachable: true,
                special: false,
                count: 4,
                count_per_or: 2,
                tiles: [],
                hexes: [],
              },
            ],
            auction_row: 4,
          },
          {
            name: 'Swift Metropolitan Line',
            sym: 'SML',
            value: 120,
            revenue: 0,
            desc: 'One marker. From Train Phase 4 onward, the owner designates one controlled RR to receive '\
                  'a preserved 2+2 train taken from the rusted pool. The marker is placed on that train. '\
                  'This train does not count against the train limit, cannot run on track already used by '\
                  'the RR\'s other trains in the same OR, and can never be sold. '\
                  'If held by a minor, the train transfers to the major when the minor merges. '\
                  'The private is removed from the game when it is used.',
            abilities: [
              {
                type: 'choose_ability',
                owner_type: 'player',
                when: 'owning_player_or_turn',
                after_phase: '3',
                choices: { preserve: 'Preserve a rusted 2+2' },
              },
            ],
            auction_row: 4,
          },
          # -----------------------------------------------------------------------
          # Rows 5–7 — Minor-exchange companies (float all 12 minors)
          # Row 5: A B C  |  Row 6: D E F G  |  Row 7: H J K L M
          # -----------------------------------------------------------------------
          {
            name: 'Golden Bell Marketplace',
            sym: 'C',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['C'],
            auction_row: 5,
            abilities: [
              {
                type: 'exchange',
                corporations: %w[C],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: 'Great Western Steamship Company',
            sym: 'H',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['H'],
            auction_row: 7,
            abilities: [
              {
                type: 'exchange',
                corporations: %w[H],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: 'Vermilion Seal Couriers',
            sym: 'K',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['K'],
            auction_row: 7,
            abilities: [
              {
                type: 'exchange',
                corporations: %w[K],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: 'Compagnie Internationale des Wagons-Lits',
            sym: 'M',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['M'],
            auction_row: 7,
            abilities: [
              {
                type: 'exchange',
                corporations: %w[M],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: 'Silver Banner Line',
            sym: 'A',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['A'],
            auction_row: 5,
            abilities: [
              {
                type: 'exchange',
                corporations: %w[A],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: 'Orange Scroll Surveyors',
            sym: 'B',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['B'],
            auction_row: 5,
            abilities: [
              {
                type: 'exchange',
                corporations: %w[B],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: 'Green Junction Mercantile',
            sym: 'D',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['D'],
            auction_row: 6,
            abilities: [
              {
                type: 'assign_hexes',
                hexes: [],
                count: 1,
                when: 'track',
                owner_type: 'corporation',
              },
              {
                type: 'exchange',
                corporations: %w[D],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: 'Blue Coast Bridge Construction Company',
            sym: 'E',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['E'],
            auction_row: 6,
            abilities: [
              {
                type: 'exchange',
                corporations: %w[E],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: 'White Peak Mountain Railway',
            sym: 'F',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['F'],
            auction_row: 6,
            abilities: [
              {
                type: 'exchange',
                corporations: %w[F],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: 'Indigo Foundry and Iron Works',
            sym: 'G',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['G'],
            auction_row: 6,
            abilities: [
              {
                type: 'exchange',
                corporations: %w[G],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: 'Grey Locomotive Works',
            sym: 'J',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['J'],
            auction_row: 7,
            abilities: [
              {
                type: 'exchange',
                corporations: %w[J],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: 'Krasnaya Strela',
            sym: 'L',
            value: 120,
            revenue: 0,
            desc: MINOR_PRIVATE_DESCS['L'],
            auction_row: 7,
            abilities: [
              {
                type: 'exchange',
                corporations: %w[L],
                owner_type: 'player',
                from: %w[ipo],
              },
            ],
          },
          {
            name: '1st Concession',
            sym: 'CON1',
            value: 30,
            revenue: 0,
            type: :concession,
            abilities: [{ type: 'no_buy' }],
            desc: 'Right to take the first action in the Concession RR Phase.',
            auction_row: 8,
          },
          {
            name: '2nd Concession',
            sym: 'CON2',
            value: 20,
            revenue: 0,
            type: :concession,
            abilities: [{ type: 'no_buy' }],
            desc: 'Right to take the second action in the Concession RR Phase.',
            auction_row: 9,
          },
          {
            name: '3rd Concession',
            sym: 'CON3',
            value: 20,
            revenue: 0,
            type: :concession,
            abilities: [{ type: 'no_buy' }],
            desc: 'Right to take the third action in the Concession RR Phase.',
            auction_row: 9,
          },
          {
            name: '4th Concession',
            sym: 'CON4',
            value: 10,
            revenue: 0,
            type: :concession,
            abilities: [{ type: 'no_buy' }],
            desc: 'Right to take the fourth action in the Concession RR Phase.',
            auction_row: 10,
          },
          {
            name: '5th Concession',
            sym: 'CON5',
            value: 10,
            revenue: 0,
            type: :concession,
            abilities: [{ type: 'no_buy' }],
            desc: 'Right to take the fifth action in the Concession RR Phase.',
            auction_row: 10,
          },
          {
            name: '6th Concession',
            sym: 'CON6',
            value: 10,
            revenue: 0,
            type: :concession,
            abilities: [{ type: 'no_buy' }],
            desc: 'Right to take the sixth action in the Concession RR Phase.',
            auction_row: 10,
          },
          {
            name: '7th Concession',
            sym: 'CON7',
            value: 0,
            revenue: 0,
            type: :concession,
            abilities: [{ type: 'no_buy' }],
            desc: 'Right to take the seventh action in the Concession RR Phase.',
            auction_row: 11,
          },
          {
            name: '8th Concession',
            sym: 'CON8',
            value: 0,
            revenue: 0,
            type: :concession,
            abilities: [{ type: 'no_buy' }],
            desc: 'Right to take the eighth action in the Concession RR Phase.',
            auction_row: 11,
          },
          {
            name: '9th Concession',
            sym: 'CON9',
            value: 0,
            revenue: 0,
            type: :concession,
            abilities: [{ type: 'no_buy' }],
            desc: 'Right to take the ninth action in the Concession RR Phase.',
            auction_row: 11,
          },
          {
            name: '10th Concession',
            sym: 'CON10',
            value: 0,
            revenue: 0,
            type: :concession,
            abilities: [{ type: 'no_buy' }],
            desc: 'Right to take the tenth action in the Concession RR Phase.',
            auction_row: 11,
          },
          {
            name: 'Mail Contract',
            sym: 'MAIL',
            value: 0,
            revenue: 20,
            desc: 'Held by Minor K and passes with it to the major that absorbs it. Paid to the owning '\
                  'RR\'s treasury at the start of each OR, not as part of train revenue: £20 (Phase 2), '\
                  '£40 (Phases 3-4), £50 (Phases 5-6), £60 (Phases 7-8).',
            abilities: [
              { type: 'revenue_change', revenue: 40, on_phase: '3' },
              { type: 'revenue_change', revenue: 50, on_phase: '5' },
              { type: 'revenue_change', revenue: 60, on_phase: '7' },
            ],
          },
        ].freeze

        CORPORATIONS = [
          # -----------------------------------------------------------------------
          # Minors — all 12 (A–M, excluding I)
          # -----------------------------------------------------------------------
          {
            name: 'Silver Banner Line',
            logo: '18_oe/A',
            sym: 'A',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            max_ownership_percent: 100,
            color: '#666666',
            abilities: MINOR_ABILITIES['A'],
          },
          {
            name: 'Orange Scroll Surveyors',
            logo: '18_oe/B',
            sym: 'B',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            max_ownership_percent: 100,
            color: '#F08080',
            text_color: 'black',
            abilities: MINOR_ABILITIES['B'],
          },
          {
            name: 'Golden Bell Marketplace',
            logo: '18_oe/C',
            sym: 'C',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            max_ownership_percent: 100,
            color: '#66CDAA',
            text_color: 'black',
            abilities: MINOR_ABILITIES['C'],
          },
          {
            name: 'Green Junction Mercantile',
            logo: '18_oe/D',
            sym: 'D',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            max_ownership_percent: 100,
            color: '#3CB371',
            text_color: 'black',
            abilities: MINOR_ABILITIES['D'],
          },
          {
            name: 'Blue Coast Bridge Construction Company',
            logo: '18_oe/E',
            sym: 'E',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            max_ownership_percent: 100,
            color: '#6495ED',
            text_color: 'black',
            abilities: [
              MINOR_ABILITIES['E'].first.merge(count_per_or: 1),
              *MINOR_ABILITIES['E'].drop(1),
            ],
          },
          {
            name: 'White Peak Mountain Railway',
            logo: '18_oe/F',
            sym: 'F',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            color: '#888888',
            text_color: 'black',
            max_ownership_percent: 100,
            abilities: [
              MINOR_ABILITIES['F'].first.merge(count_per_or: 1),
              *MINOR_ABILITIES['F'].drop(1),
            ],
          },
          {
            name: 'Indigo Foundry and Iron Works',
            logo: '18_oe/G',
            sym: 'G',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            color: '#9370DB',
            text_color: 'black',
            max_ownership_percent: 100,
            abilities: MINOR_ABILITIES['G'],
          },
          {
            name: 'Great Western Steamship Company',
            logo: '18_oe/H',
            sym: 'H',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            max_ownership_percent: 100,
            color: '#5F9EA0',
            text_color: 'black',
            abilities: MINOR_ABILITIES['H'],
          },
          {
            name: 'Grey Locomotive Works',
            logo: '18_oe/J',
            sym: 'J',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            max_ownership_percent: 100,
            color: '#aaaaaa',
            text_color: 'black',
            abilities: [
              {
                type: 'train_discount',
                discount: 0.1,
                trains: [],
                round_up: true,
                description: MINOR_POWERS['J'].first,
              },
            ],
          },
          {
            name: 'Vermilion Seal Couriers',
            logo: '18_oe/K',
            sym: 'K',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            max_ownership_percent: 100,
            color: '#CD5C5C',
            abilities: MINOR_ABILITIES['K'],
          },
          {
            name: 'Krasnaya Strela',
            logo: '18_oe/L',
            sym: 'L',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            max_ownership_percent: 100,
            color: '#FA8072',
            text_color: 'black',
            abilities: MINOR_ABILITIES['L'],
          },
          {
            name: 'Compagnie Internationale des Wagons-Lits',
            logo: '18_oe/M',
            sym: 'M',
            tokens: [0, 20],
            type: 'minor',
            shares: [100],
            float_percent: 100,
            max_ownership_percent: 100,
            color: '#87CEFA',
            text_color: 'black',
            abilities: MINOR_ABILITIES['M'],
          },
          # -----------------------------------------------------------------------
          # Regionals — United Kingdom (UK)
          # -----------------------------------------------------------------------
          {
            name: 'London and North Western Railway',
            logo: '18_oe/LNWR',
            sym: 'LNWR',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'J27',
            color: '#333333',
            always_market_price: true,
          },
          {
            name: 'Great Western Railway',
            logo: '18_oe/GWR',
            sym: 'GWR',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'L25',
            color: '#8B0000',
            always_market_price: true,
          },
          {
            name: 'Great Southern and Western Railway',
            logo: '18_oe/GSWR',
            sym: 'GSWR',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'I20',
            color: '#000080',
            always_market_price: true,
          },
          # -----------------------------------------------------------------------
          # Regionals — France / Belgium (FR)
          # -----------------------------------------------------------------------
          {
            name: 'CF Paris a Lyon et a la Mediterranee',
            logo: '18_oe/PLM',
            sym: 'PLM',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'U34',
            color: '#4B0082',
            always_market_price: true,
          },
          {
            name: 'CF du Midi',
            logo: '18_oe/MIDI',
            sym: 'MIDI',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'U24',
            color: '#0000CD',
            always_market_price: true,
          },
          {
            name: "CF de l'Ouest",
            logo: '18_oe/OU',
            sym: 'OU',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'Q26',
            color: '#FF4500',
            always_market_price: true,
          },
          {
            name: 'SNCF Belges',
            logo: '18_oe/BEL',
            sym: 'BEL',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'N35',
            color: '#555555',
            always_market_price: true,
          },
          # -----------------------------------------------------------------------
          # Regionals — Prussia / Holland / Switzerland (PHS)
          # -----------------------------------------------------------------------
          {
            name: 'Berlin Hamburger Bahn',
            logo: '18_oe/BHB',
            sym: 'BHB',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'K46',
            color: '#666666',
            always_market_price: true,
          },
          {
            name: 'Preußische Ostbahn',
            logo: '18_oe/POB',
            sym: 'POB',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'L53',
            color: '#8B4513',
            always_market_price: true,
          },
          {
            name: 'Königlich Sächsische Staatseisenbahnen',
            logo: '18_oe/KSS',
            sym: 'KSS',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'N49',
            color: '#228B22',
            always_market_price: true,
          },
          {
            name: 'Königlich Bayerische Staatseisenbahnen',
            logo: '18_oe/KBS',
            sym: 'KBS',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'R47',
            color: '#4682B4',
            always_market_price: true,
          },
          # -----------------------------------------------------------------------
          # Regionals — Austria-Hungary (AH)
          # -----------------------------------------------------------------------
          {
            name: 'Österreichische Südbahn',
            logo: '18_oe/SB',
            sym: 'SB',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'R55',
            color: '#DC143C',
            always_market_price: true,
          },
          {
            name: 'Magyar Allamvasutak',
            logo: '18_oe/MAV',
            sym: 'MAV',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'S60',
            color: '#222222',
            always_market_price: true,
          },
          # -----------------------------------------------------------------------
          # Regionals — Italy (IT)
          # -----------------------------------------------------------------------
          {
            name: "Societa per le Ferrovie dell'Alta Italia",
            logo: '18_oe/SFAI',
            sym: 'SFAI',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'V41',
            color: '#654321',
            always_market_price: true,
          },
          {
            name: 'Societa per le strade ferrate romane',
            logo: '18_oe/SFR',
            sym: 'SFR',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'Z47',
            color: '#2E8B57',
            always_market_price: true,
          },
          # -----------------------------------------------------------------------
          # Regionals — Spain / Portugal (SP)
          # -----------------------------------------------------------------------
          {
            name: 'Caminos de Hierro del Norte de Espana',
            logo: '18_oe/CHN',
            sym: 'CHN',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'Z27',
            color: '#A0522D',
            always_market_price: true,
          },
          {
            name: 'Cia de los Ferrocarriles de Madrid a Zaragoza y Alicante',
            logo: '18_oe/MZA',
            sym: 'MZA',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'AD17',
            color: '#FFD700',
            text_color: 'black',
            always_market_price: true,
          },
          {
            name: 'Companhia Real dos Caminhos de Ferro Portugueses',
            logo: '18_oe/RCP',
            sym: 'RCP',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'Z1',
            color: '#006400',
            always_market_price: true,
          },
          # -----------------------------------------------------------------------
          # Regionals — Russia (RU)
          # -----------------------------------------------------------------------
          {
            name: 'Petersburgo-Moskovskaya Zheleznaya Doroga',
            logo: '18_oe/MSP',
            sym: 'MSP',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'C74',
            color: '#B22222',
            always_market_price: true,
          },
          {
            name: 'Moskovsko-Kiyevo-Voronezhskaya Zheleznaya Doroga',
            logo: '18_oe/MKV',
            sym: 'MKV',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'O80',
            color: '#D2691E',
            always_market_price: true,
          },
          {
            name: 'Libavo-Romenskaya Zheleznaya Doroga',
            logo: '18_oe/LRZD',
            sym: 'LRZD',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'J73',
            color: '#800080',
            always_market_price: true,
          },
          {
            name: 'Droga Zelazna Warszawsko-Wiedenska',
            logo: '18_oe/WW',
            sym: 'WW',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'M62',
            color: '#1E90FF',
            always_market_price: true,
          },
          # -----------------------------------------------------------------------
          # Regionals — Scandinavia / Denmark / Norway (SC)
          # -----------------------------------------------------------------------
          {
            name: 'Det Sjaellandske Jernbaneselskab',
            logo: '18_oe/DSJ',
            sym: 'DSJ',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'I50',
            color: '#444444',
            always_market_price: true,
          },
          {
            name: 'Bergslagernas Järnvägar',
            logo: '18_oe/BJV',
            sym: 'BJV',
            tokens: [0, 20],
            type: 'regional',
            shares: [50, 25, 25],
            float_percent: 50,
            max_ownership_percent: 100,
            coordinates: 'F49',
            color: '#FFFACD',
            text_color: 'black',
            always_market_price: true,
          },
        ].freeze
      end
    end
  end
end
