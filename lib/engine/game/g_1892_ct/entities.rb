# frozen_string_literal: true

module Engine
  module Game
    module G1892CT
      module Entities
        COMPANIES = [
          {
            name: 'Alexandria Tramway Company',
            value: 50,
            revenue: 10,
            desc: 'Owner receives 10 per train taking revenue from Alexandria.',
            sym: 'ATCo',
            color: nil,
          },
          {
            name: 'Cairo Tramway Company',
            value: 50,
            revenue: 10,
            desc: 'Owner receives 10 per train taking revenue from Cairo.',
            sym: 'CTCo',
            color: nil,
          },
          {
            name: 'Panhellenic Steam Navigation',
            value: 20,
            revenue: 10,
            desc: 'Closes in Black phase. Owning corporation\'s trains gain +10 revenue per port '\
                  '(Alexandria, Beirut, Jaffa, Haifa, Port Sayid).',
            sym: 'PhSN',
            color: nil,
          },
          {
            name: 'Beirut Tramway and Lighting Company',
            value: 50,
            revenue: 10,
            desc: 'Owner receives 10 per train taking revenue from Beirut.',
            sym: 'BTLC',
            color: nil,
          },
          {
            name: 'Suez Canal Maintenance Co.',
            value: 30,
            revenue: 10,
            desc: 'No special power.',
            sym: 'SCMC',
            color: nil,
          },
          {
            name: 'Damascus Tramway and Electricity Company',
            value: 50,
            revenue: 15,
            desc: 'Owner receives 10 per train taking revenue from Damascus.',
            sym: 'DT&E',
            color: nil,
          },
          {
            name: 'Compagnie Universelle du Canal Maritime de Suez',
            value: 100,
            revenue: 10,
            desc: 'Builds bridge over north Suez Canal (closes company). Owner does this for free. '\
                  'Other players can pay full price, half of which goes to owner.',
            sym: 'CdCS',
            color: nil,
          },
          {
            name: 'Swamp Drainage & Overbuild Specialists',
            value: 20,
            revenue: 10,
            desc: 'Owner builds over swamps for 10 instead of terrain cost. '\
                  'Other players can pay owner 20 for the service.',
            sym: 'SD&O',
            color: nil,
          },
          {
            name: 'Mountain & Bridge Specialists',
            value: 20,
            revenue: 10,
            desc: 'Owner builds over mountains and rivers for 10 instead of terrain cost. '\
                  'Other players can pay owner 20 for the service.',
            sym: 'MB&S',
            color: nil,
          },
          {
            name: 'Deutsche Atlas Linie',
            value: 20,
            revenue: 15,
            desc: 'Closes in Black phase. Owning corporation\'s trains gain +10 revenue per port '\
                  '(Alexandria, Beirut, Jaffa, Haifa).',
            sym: 'DALi',
            color: nil,
          },
          {
            name: 'Dorman Long Egypt Co.',
            value: 100,
            revenue: 0,
            desc: 'Builds bridge over south Suez Canal. Pays 50 to owner and closes company.',
            sym: 'DLEg',
            color: nil,
          },
          {
            name: 'Sinai-Suez Survey Co.',
            value: 50,
            revenue: 0,
            desc: 'Places green Oil Fields tile on Abu Rudeis when owner decides. Closes company.',
            sym: 'SSSC',
            color: nil,
          },
          {
            name: 'Atid Navigation Co.',
            value: 20,
            revenue: 10,
            desc: 'Owning corporation\'s trains gain +10 revenue per port '\
                  '(Alexandria, Jaffa, Haifa, Port Sayid).',
            sym: 'ANCo',
            color: nil,
          },
        ].freeze

        CORPORATIONS = [
          {
            float_percent: 20,
            sym: 'ENR',
            name: 'Egyptian National Railways',
            logo: '1892CT/ENR',
            simple_logo: '1892CT/ENR',
            tokens: [0, 40, 60, 100],
            coordinates: 'B21',
            color: '#d81e3e',
          },
          {
            float_percent: 20,
            sym: 'DHR',
            name: 'Damascus-Hama Railway',
            logo: '1892CT/DHR',
            simple_logo: '1892CT/DHR',
            tokens: [0, 40, 40],
            coordinates: 'P13',
            color: '#0189d1',
          },
          {
            float_percent: 20,
            sym: 'JJR',
            name: 'Jaffa-Jerusalem Railway',
            logo: '1892CT/JJR',
            simple_logo: '1892CT/JJR',
            tokens: [0, 40, 40],
            coordinates: 'L17',
            color: '#f0e000',
            text_color: 'black',
          },
          {
            float_percent: 20,
            sym: 'HJZ',
            name: 'Hejaz Railway',
            logo: '1892CT/HJZ',
            simple_logo: '1892CT/HJZ',
            tokens: [0, 40, 40],
            coordinates: 'P13',
            color: '#00a993',
          },
          {
            float_percent: 20,
            sym: 'JVR',
            name: 'Jezreel Valley Railway',
            logo: '1892CT/JVR',
            simple_logo: '1892CT/JVR',
            tokens: [0, 40, 40],
            coordinates: 'L15',
            color: '#f48221',
          },
          {
            float_percent: 20,
            sym: 'ER',
            name: 'Eastern Railway',
            logo: '1892CT/ER',
            simple_logo: '1892CT/ER',
            tokens: [0, 40, 40],
            coordinates: 'N3',
            color: '#6f533e',
          },
          {
            float_percent: 20,
            sym: 'TSL',
            name: 'Tripoli-Saida Line',
            logo: '1892CT/TSL',
            simple_logo: '1892CT/TSL',
            tokens: [0, 40, 40],
            coordinates: 'N9',
            color: '#7b3ea3',
          },
          {
            float_percent: 20,
            sym: 'PR',
            name: 'Palestine Railways',
            logo: '1892CT/PR',
            simple_logo: '1892CT/PR',
            tokens: [0, 40, 40],
            coordinates: 'L15',
            color: '#37383a',
          },
        ].freeze
      end
    end
  end
end
